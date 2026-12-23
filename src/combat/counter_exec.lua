local function estimateCounterHitAt(char, pressAt)
    local wind = nil
    local ok, w = pcall(
        cvhubCritResolveTiming,
        state, char, getStyleKey, getCombatConfig, getCombatUtils,
        safeRequirePath, ReplicatedStorage,
        nil, nil, nil,
        CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
    )
    if ok and type(w) == "number" and w > 0 then
        wind = w
    end
    if not wind then
        wind = 0.4
    end
    local lat = 0
    local okLat, l = pcall(cvhubLatency, state, getPing)
    if okLat and type(l) == "number" and l > 0 then
        lat = l
    end
    return pressAt + lat + wind
end

local function fireCounterInput()
    local keyFn = function()
        if not CONFIG.CounterUseKeyPress then
            return nil
        end
        local key = resolveCounterKey()
        if pressGameKey(key) then
            return "tecla " .. tostring(key)
        end
        return nil
    end
    local moduleFn = function()
        if callM2Module() then
            return "modulo M2.OnM2Activated"
        end
        return nil
    end
    -- 1) Caminho real do jogo: simula a tecla R (M2/Heavy)
    -- 2) Fallback: chama a função que o input do jogo chama
    -- Depois que uma tecla R não confirma, a próxima tentativa vai direto no módulo.
    if state.counterPreferModule then
        return moduleFn() or keyFn()
    end
    return keyFn() or moduleFn()
end

local function verifyCounterAttempt()
    state.counterVerifyAt = nil
    local char = getLocalChar()
    local busy = char and char:GetAttribute("CritBusyUntil")
    local ok = false
    if char then
        if typeof(busy) == "number" and busy ~= state.counterBaseBusy then
            ok = true
        elseif char:GetAttribute("M2Cooldown") == true and state.counterBaseBusy == nil then
            ok = true
        end
    end
    if ok then
        state.counters = state.counters + 1
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        state.counterPreferModule = false
        log("AUTO COUNTER confirmado (M2 iniciou)")
        return
    end
    if state.counterAttempts < (CONFIG.CounterMaxAttempts or 3) then
        -- tenta de novo (ex.: lockout curto de 0.15s depois de soltar o block)
        state.counterPreferModule = true
        local delayMs = math.max(0, tonumber(CONFIG.CounterRetryDelayMs) or 50)
        state.pendingCounterAt = os.clock() + delayMs / 1000
        state.pendingCounterSrc = state.counterSrc
        state.pendingCounterFOV = CONFIG.CounterFOV
        log(string.format("Counter não confirmou; nova tentativa em %dms", math.floor(delayMs + 0.5)))
    else
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        log("Counter não confirmou após as tentativas (cooldown/stun/bloqueio?)")
    end
end

local function tryFireCounter()
    state.pendingCounterAt = nil
    local src = state.pendingCounterSrc
    local pendingFOV = state.pendingCounterFOV or CONFIG.CounterFOV
    if not CONFIG.AutoCounter or not M2 then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    local char = getLocalChar()
    if not char then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    if char:GetAttribute("Equip") ~= true then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    local rCooling = char:GetAttribute("M2Cooldown") == true
    local rEndsAt = tonumber(char:GetAttribute("M2CooldownEndsAt"))
    if not rCooling and rEndsAt and rEndsAt > serverNow() then
        rCooling = true
    end
    if rCooling then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        log("Counter cancelado: R (M2) em cooldown - priorizando Auto Parry")
        return
    end


    -- SISTEMA DE RANGE + FOV: revalida o alvo na hora de disparar o M2
    if CONFIG.RangeCheckAtPress and src then
        local okSrc, dist = pcall(getDistance, src, char)
        local aliveOk, alive = pcall(isAlive, src)
        if not okSrc or not dist or not aliveOk or not alive or src.Parent == nil then
            log("Counter cancelado: alvo não está mais válido")
            state.pendingCounterSrc = nil
            state.pendingCounterFOV = nil
            state.counterAttempts = 0
            return
        end
        if dist > CONFIG.CounterRange then
            log(string.format("Counter cancelado: alvo fora do alcance (%.1f > %.1f)", dist, CONFIG.CounterRange))
            state.pendingCounterSrc = nil
            state.pendingCounterFOV = nil
            state.counterAttempts = 0
            return
        end
        if pendingFOV and pendingFOV < 359.5 and not isInFOV(src, pendingFOV) then
            log(string.format("Counter cancelado: alvo fora do FOV (%d graus)", math.floor(pendingFOV + 0.5)))
            state.pendingCounterSrc = nil
            state.pendingCounterFOV = nil
            state.counterAttempts = 0
            return
        end
    end

    -- Não soltar o block se um parry está prestes a acontecer / acontecendo agora
    local nowS = serverNow()
    local leadS = msToSec(CONFIG.ParryLeadMs)
    for _, h in ipairs(state.hits) do
        if nowS >= h.t - leadS - 0.02 and nowS <= h.t + 0.05 then
            state.pendingCounterAt = os.clock() + 0.03
            state.pendingCounterSrc = src
            state.pendingCounterFOV = pendingFOV
            return
        end
    end

    -- O M2 do jogo recusa se Blocking == true: se fomos nós que seguramos, solta
    if state.heldBlock then
        releaseBlock("counter")
    end
    if char:GetAttribute("Blocking") == true then
        -- Bloqueio manual do jogador: não dá para apertar R (M2) sem soltar o F dele.
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end

    state.counterAttempts = state.counterAttempts + 1
    state.counterSrc = src
    state.counterBaseBusy = char:GetAttribute("CritBusyUntil")
    local pressAt = os.clock()
    local how = fireCounterInput()
    if not how then
        log("Counter falhou: não conseguiu enviar a tecla nem chamar o módulo M2")
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    state.counterVerifyAt = os.clock() + 0.07
    log(string.format("AUTO COUNTER tentativa %d via %s", state.counterAttempts, how))
end

