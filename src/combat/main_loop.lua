-- ====================== LOOP PRINCIPAL =============================
local PARRY_COVER = 0.118     -- janela de parry do jogo é 0.125 s; sobra pra um quadro
local BLOCK_COOLDOWN = 0.5    -- soltar sem ter defendido nada trava a guarda por isso
local EMPTY_HOLD = 0.15       -- a hitbox fica aberta esse tempo: o golpe pode pegar no fim dela
local EVAL_AHEAD = 0.65       -- só mede a hitbox perto da hora (e enxerga além da recarga)
local LATE_PRESS = 0.03
local LATE_ARRIVE = 0.02      -- guarda que chega depois disso não defende e ainda gera recarga
local EARLIEST = 0.122        -- apertar antes disso cai fora da janela de parry e vira bloqueio
local ARRIVE_SLACK = 0.005
local FORGET_AFTER = 0.45

local function coverHit(guard, h, contact, late)
    h.contact, h.pressedAt, h.late = contact, guard.at, late
    guard.covers[#guard.covers + 1] = h
end

-- Mede cada golpe pendente e devolve os que pegam em mim e ainda não têm guarda, por hora.
local function pendingHits(now, char, latency)
    local ready = {}
    for i = #state.hits, 1, -1 do
        local h = state.hits[i]
        if h.result or now > h.t + h.dur + FORGET_AFTER then
            table.remove(state.hits, i)
            onHitExpired(h)
        elseif not h.pressedAt and h.t - now < EVAL_AHEAD and now <= (h.landedAt or h.t + h.dur) + LATE_PRESS then
            local root = h.src.Parent and getHRP(h.src)
            if root then
                state.poses[h.src] = state.poses[h.src] or {}
                cvhubHitbox.track(state.poses[h.src], now, root.Position)
            end
            local contact, why = evaluateHit(h, now, char, latency)
            h.why = why
            if contact then
                if now > h.t and contact <= now + 0.02 then
                    h.landedAt = h.landedAt or contact   -- já encostou: levantar depois disso é à toa
                end
                h.contact = h.landedAt or contact
                ready[#ready + 1] = h
            end
        end
    end
    for i = #state.skipped, 1, -1 do
        local h = state.skipped[i]
        if h.result or now > h.t + h.dur + FORGET_AFTER then
            table.remove(state.skipped, i)
            onHitExpired(h)
        end
    end
    table.sort(ready, function(a, b) return a.contact < b.contact end)
    return ready
end

-- A guarda só defende golpe de frente (FAQ do jogo). Anota pra onde eu olhava no contato e
-- se o servidor já tinha confirmado o parry, pro console e pro auto tune não culparem o tempo.
local function noteGuard(guard, now, char)
    local perfect = char:GetAttribute("PerfectBlocking") == true
    -- Entrei livre e travei sem tomar stun: o meu soco chegou no servidor antes da guarda.
    local swinging = guard.idle and not char:GetAttribute("Stunned") and (char:GetAttribute("CantAnything") or char:GetAttribute("M1"))
    local mine = getHRP(char)
    for _, h in ipairs(guard.covers) do
        if not h.result then
            h.perfect = h.perfect or perfect
            h.swinging = h.swinging or (swinging and not h.perfect and now <= h.contact)
            local his = h.src.Parent and getHRP(h.src)
            if mine and his and now <= h.contact then
                local to, look = his.Position - mine.Position, mine.CFrame.LookVector
                h.side = math.deg(math.abs(math.atan2(look.X * to.Z - look.Z * to.X, look.X * to.X + look.Z * to.Z)))
            end
        end
    end
end

-- Guarda alta: cobre o que cai na janela dela e decide a hora de soltar.
local function holdGuard(guard, ready, now, char, lead, latency)
    noteGuard(guard, now, char)
    if guard.mode == "normal" and char:GetAttribute("Blocking") ~= true then
        -- O jogo derrubou a guarda (stun, guarda quebrada...). O aviso do Unblock anterior
        -- também apaga o atributo por um instante, então espera um pouco antes de acreditar.
        guard.lostAt = guard.lostAt or now
        local stunned = char:GetAttribute("Stunned") == true or char:GetAttribute("GuardBroken") == true
        if stunned or now - guard.lostAt > 0.12 then
            for _, h in ipairs(guard.covers) do
                if not h.result and h.contact > now then
                    h.pressedAt, h.late = nil, nil   -- ainda não chegou: volta pra fila
                end
            end
            releaseBlock("o jogo derrubou")
            return
        end
    else
        guard.lostAt = nil
    end

    local nextHit = nil
    for _, h in ipairs(ready) do
        if h.contact - guard.at <= PARRY_COVER and not h.miss then
            coverHit(guard, h, h.contact, false)
        elseif not h.miss then
            nextHit = nextHit or h
        end
    end

    local tail = msToSec(CONFIG.BlockHoldAfterHitMs)
    local releaseAt, landed = guard.at + 0.05, true
    for _, h in ipairs(guard.covers) do
        releaseAt = math.max(releaseAt, h.contact + (h.result and tail or math.max(tail, EMPTY_HOLD)))
        landed = landed and (h.result ~= nil or now >= h.contact + latency + 0.06)
    end

    if not nextHit then
        if now >= releaseAt then
            releaseBlock("pronto")
        end
        return
    end
    -- Vem outro golpe fora da janela deste aperto. Soltar e apertar de novo dá parry, mas só
    -- depois que o golpe coberto caiu, e só se não for entrar em recarga.
    local untilPress = nextHit.contact - lead - now
    if landed and (guard.defended or untilPress > BLOCK_COOLDOWN + 0.02) then
        releaseBlock("próximo golpe")
    elseif nextHit.contact - now <= 0.02 then
        coverHit(guard, nextHit, nextHit.contact, true)   -- não deu: pelo menos bloqueia
    end
end

-- Já é a hora de apertar? Meio quadro de folga pra cada lado, sem passar da janela do parry.
-- Se esperar o próximo quadro fizer a guarda chegar depois do golpe, aperta já: com ping
-- muito alto pode sair bloqueio, mas não sai dano.
local function isPressTime(contact, now, dt, lead, latency)
    if now + dt > contact - latency - ARRIVE_SLACK then
        return true
    end
    return now + dt / 2 >= contact - lead and now >= contact - math.max(EARLIEST, lead)
end

-- Tem golpe que chega antes de um soco meu que saísse agora?
local function mustHoldM1(ready, now, char, latency)
    if not CONFIG.ReleaseMyM1 then
        return false
    elseif state.guard then
        return true
    end
    -- Quem está na beirada da hitbox entra e sai dela a cada quadro: decidido, vale até a hora
    -- do golpe. Só um cancelamento devolve o clique antes.
    local held = state.myM1.hit
    if held and not held.result and now <= held.contact and held.src.Parent and isAlive(held.src) and not wasCancelled(held) then
        return true
    end
    state.myM1.hit = nil
    local reach = state.myM1.reach(char, latency)
    for _, h in ipairs(ready) do
        if not h.miss and h.contact - now <= reach then
            state.myM1.hit = h
            return true
        end
    end
    return false
end

local function parryStep(now, dt, char)
    local latency = cvhubLatency(state, getPing)
    local lead = state.tune.lead(latency)
    local ready = pendingHits(now, char, latency)
    state.myM1.setThreat(mustHoldM1(ready, now, char, latency))
    if state.guard then
        holdGuard(state.guard, ready, now, char, lead, latency)
    end
    if state.guard then
        return
    end
    for _, h in ipairs(ready) do
        if not isPressTime(h.contact, now, dt, lead, latency) then
            return
        end
        if h.miss then
            h.why = "miss chance: sorteado pra não dar parry"
            table.remove(state.hits, table.find(state.hits, h))
            onHitExpired(h)
        elseif now + latency > h.contact + LATE_ARRIVE then
            h.why = h.heldUp or "não dava mais tempo da guarda chegar no servidor"
        else
            if pressBlock(h, now, char) then
                h.delayed = h.heldUp ~= nil and now > h.contact - lead + dt
                coverHit(state.guard, h, h.contact, false)
            end
            return
        end
    end
end

local function onHeartbeat(dt)
    local now = serverNow()

    if CONFIG.Debug then
        local lcDiag = LocalPlayer.Character
        if lcDiag then
            local prev = state.diagLocalAttrs
            if not prev then
                prev = {}
                state.diagLocalAttrs = prev
            end
            for i = 1, #CVHUB_DIAG_ATTRS do
                local k = CVHUB_DIAG_ATTRS[i]
                local v = lcDiag:GetAttribute(k)
                if v ~= prev[k] then
                    prev[k] = v
                    cvhubDiag(state, true, string.format("ATTR %s=%s", k, tostring(v)))
                end
            end
        end
    end

    -- Verifica se a última tentativa de counter realmente iniciou o M2
    if state.counterVerifyAt and os.clock() >= state.counterVerifyAt then
        verifyCounterAttempt()
    end

    -- Counter pendente
    if state.pendingCounterAt and os.clock() >= state.pendingCounterAt then
        tryFireCounter()
    end

    -- AP BREAKER roda independente do Auto Parry/Auto Counter
    pcall(updateAPBreaker)

    if not CONFIG.AutoParry or not Block then
        releaseBlock("parry-off")
        state.myM1.setThreat(false)
        return
    end
    local char = getLocalChar()
    if not char then
        state.hits, state.skipped = {}, {}
        releaseBlock("sem personagem")
        state.myM1.setThreat(false)
        return
    end
    parryStep(now, tonumber(dt) or 0, char)
end

track(RunService.Heartbeat:Connect(function(dt)
    local ok, err = pcall(onHeartbeat, dt)
    if not ok then
        state.myM1.setThreat(false)   -- um erro aqui não pode deixar o jogador sem bater
        cvhubDiag(state, CONFIG.Debug, "ERRO no loop: " .. tostring(err))
    end
end))

