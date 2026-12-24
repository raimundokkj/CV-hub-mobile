-- ================= O QUE ACONTECEU COM CADA GOLPE ===================
-- O servidor avisa todo golpe que acerta (M1Hit, M2Blocked...). Daqui saem o console com
-- o motivo, o aprendizado do auto tune e a decisão de quando dá pra soltar a guarda.
local RESULTS = { Hit = "hit", Blocked = "block", GuardBroken = "hit", PerfectBlocked = "parry" }
local MATCH_M1, MATCH_CRIT = 0.35, 0.95   -- agarrão só dá dano ~0.7 s depois de pegar

local SIDE_DEGREES = 60   -- o ângulo certo fica no servidor; daqui pra cima o console avisa

local function moveTitle(h)
    if h.kind == "M1" then
        return string.format("M1 %d (%s) de %s", h.combo or 1, h.style, h.name)
    end
    local which = (h.count or 1) > 1 and string.format(" %d/%d", h.index, h.count) or ""
    return string.format("Crit%s (%s) de %s", which, h.style, h.name)
end

local function findIncoming(attackerName, kind, observed, mine)
    local best, bestGap = nil, kind == "M1" and MATCH_M1 or MATCH_CRIT
    for _, h in ipairs(state.incoming) do
        if h.name == attackerName and h.kind == kind and not (mine and h.result) then
            local gap = math.abs(observed - h.t)
            if gap <= bestGap and observed > h.t - MATCH_M1 then
                best, bestGap = h, gap
            end
        end
    end
    return best
end

-- Por que tomei / por que não foi parry.
local function resultReason(h, result, observed)
    if not h.pressedAt then
        return h.why or "o golpe chegou antes da hora de levantar"
    end
    local early = math.floor((observed - h.pressedAt) * 1000 + 0.5)
    if result == "parry" then
        return string.format("levantei %d ms antes", early)
    elseif h.late then
        return string.format("a guarda já tava alta por outro golpe (%d ms)", early)
    elseif result == "hit" and h.swinging then
        return "o teu soco chegou no servidor antes da guarda, e ele não deixa defender no meio do soco"
    elseif h.delayed then
        return string.format("só consegui levantar %d ms antes: %s", early, h.heldUp)
    elseif result == "hit" and (h.perfect or (h.side or 0) > SIDE_DEGREES) then
        local side = math.floor((h.side or 0) + 0.5)
        if side > SIDE_DEGREES then
            return string.format("guarda na hora certa, mas ele tava a %d° do teu lado: ela só defende de frente", side)
        end
        return string.format("guarda na hora certa (%d ms, ele a %d°) e o servidor não contou", early, side)
    elseif result == "block" then
        return string.format("levantei %d ms antes: %s", early, early > 125 and "cedo demais, virou bloqueio" or "não contou como parry")
    end
    return string.format("levantei %d ms antes: %s", early, early < 60 and "tarde demais" or "chegou a tempo, mas o servidor recusou a guarda")
end

local function onHitResult(eventName, attackerName, victimName, id)
    local move, outcome = string.match(eventName, "^(M[12])(%a+)$")
    local result = outcome and RESULTS[outcome]
    if not result or type(attackerName) ~= "string" then
        return
    end
    -- O mesmo resultado chega pelos dois canais, com o mesmo id.
    if type(id) == "string" then
        if state.seenResults[id] then
            return
        end
        state.seenResults[id] = true
        state.seenCount = (state.seenCount or 0) + 1
        if state.seenCount > 1000 then   -- os dois canais chegam juntos: não precisa lembrar de tudo
            state.seenResults, state.seenCount = { [id] = true }, 1
        end
    end
    local lc = getLocalChar()
    local mine = victimName == LocalPlayer.Name or (lc ~= nil and victimName == lc.Name)
    local kind = move == "M1" and "M1" or "Crit"
    local observed = serverNow() - cvhubLatency(state, getPing)
    local h = findIncoming(attackerName, kind, observed, mine)

    if h and kind == "Crit" then
        local victim = resolveCharacter(victimName)
        local dist = victim and h.src.Parent and getDistance(h.src, victim)
        state.tune.sample(h, observed, dist)
    end
    if not mine then
        return
    end
    if result == "parry" then
        state.parries = state.parries + 1
    end
    if state.guard then
        state.guard.defended = true   -- defendeu ou tomou: soltar agora não dá recarga
    end
    if h then
        h.result = result
        local notTiming = result == "hit" and (h.perfect or h.swinging or (h.side or 0) > SIDE_DEGREES)
        if h.pressedAt and not h.late and not h.delayed and not notTiming then
            state.tune.learnLead(result, observed - h.pressedAt, cvhubLatency(state, getPing))
        elseif result == "hit" and h.outside then
            state.tune.missed(h.name)
        end
    end
    if not CONFIG.AutoParry then
        return
    end
    local label = result == "parry" and "PARRY" or (result == "block" and "BLOQUEOU" or (outcome == "GuardBroken" and "GUARDA QUEBRADA" or "TOMEI"))
    if h then
        state.plog.add(result, label .. ": " .. moveTitle(h), resultReason(h, result, observed))
    else
        state.plog.add(result, string.format("%s: %s de %s", label, kind, attackerName), "o jogo não avisou esse golpe")
    end
end

-- Golpe que passou sem resultado: não acertou ninguém ou não era comigo.
local function onHitExpired(h)
    if h.result then
        return
    end
    if h.pressedAt then
        state.plog.add("skip", "Passou: " .. moveTitle(h), "levantei a guarda e ele não encostou")
    elseif h.why then
        state.plog.add("skip", "Não levantei: " .. moveTitle(h), h.why)
    end
end

-- O servidor manda cortar os sons do golpe quando ele é interrompido (medido: 0 de 45
-- socos acertaram depois disso). No crit nem sempre é cancelamento, então só vale pro M1.
local function onSwingStopped(name)
    local now = serverNow()
    for _, h in ipairs(state.hits) do
        if h.name == name and h.kind == "M1" and now < h.t then
            h.stopped = true
        end
    end
end
