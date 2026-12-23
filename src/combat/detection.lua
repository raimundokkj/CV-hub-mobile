-- ===================== DETECÇÃO DE GOLPES ==========================
-- Facing Strictness (0..100%): 0 = desligado. Acima de 0, o Auto Parry so
-- levanta o Block se o atacante estiver virado pra voce no momento do golpe.
-- Mapeamento: strictness 50 => dot >= 0.50 (~60 graus), 100 => ~2.5 graus.
local function cvhubFacingStrictCheck(attacker, localChar)
    local strict = tonumber(CONFIG.FacingStrictness) or 0
    if strict <= 0 then
        return true, "off"
    end
    if not attacker or not localChar then
        return true, "sem alvo"
    end
    local ok, dot = pcall(function()
        local aRoot = attacker:FindFirstChild("HumanoidRootPart")
        local lRoot = localChar:FindFirstChild("HumanoidRootPart")
        if not aRoot or not lRoot then
            return nil
        end
        local dx = lRoot.Position.X - aRoot.Position.X
        local dz = lRoot.Position.Z - aRoot.Position.Z
        local flatDist = math.sqrt(dx * dx + dz * dz)
        if flatDist < 1e-3 then
            return 1
        end
        local look = aRoot.CFrame.LookVector
        local lx = look.X
        local lz = look.Z
        local lookFlat = math.sqrt(lx * lx + lz * lz)
        if lookFlat < 1e-3 then
            return 1
        end
        return ((lx / lookFlat) * (dx / flatDist)) + ((lz / lookFlat) * (dz / flatDist))
    end)
    if not ok or type(dot) ~= "number" then
        return true, "sem geometria"
    end
    local need = math.clamp(strict / 100, 0, 0.999)
    if dot >= need then
        return true, string.format("dot=%.2f", dot)
    end
    return false, string.format("dot=%.2f < %.2f", dot, need)
end

local function handleM1Windup(charModel, animId, serverStart, hitTime, windup, speed)
    if not CONFIG.AutoParry or not CONFIG.ParryM1 then
        return
    end
    if typeof(charModel) ~= "Instance" or not charModel:IsA("Model") then
        return
    end
    if type(hitTime) ~= "number" then
        return
    end
    local lc = getLocalChar()
    if not lc or charModel == lc then
        return
    end
    if not isAlive(charModel) then
        return
    end
    state.lastM1Broadcast[charModel] = os.clock()
    local dist = getDistance(charModel, lc)

    if not dist or dist > CONFIG.ParryRange then
        return
    end
    -- Lok Speed: o cara vai bater; se estiver fora do FOV do Parry, puxa a câmera.
    if (tonumber(CONFIG.LokSpeed) or 0) > 0 and state.lokSpeed then
        pcall(state.lokSpeed.onAttack, charModel)
    end
    -- FOV do Auto Parry: M1 fora do campo de visão não ativa o parry
    -- (com Lok Speed ativo, agenda mesmo assim e revalida o FOV no press).
    if not isInFOV(charModel, CONFIG.ParryFOV) then
        if (tonumber(CONFIG.LokSpeed) or 0) <= 0 and CONFIG.LokSpeedBlatant ~= true then
            if CONFIG.Debug then
                log(string.format("M1 de %s ignorado: fora do FOV (%d graus)", charModel.Name, math.floor(CONFIG.ParryFOV + 0.5)))
            end
            return
        end
    end

    local hold = msToSec(CONFIG.BlockHoldAfterHitMs)
    local combo = getM1ComboFromAnimation(charModel, animId) or 1
    addHit(hitTime, hold, "M1", charModel, false, CONFIG.ParryFOV, combo)

    if CONFIG.Debug then
        log(string.format(
            "M1Windup de %s | dist=%.1f | acerta em %.3fs",
            charModel.Name, dist, hitTime - serverNow()
        ))
    end
end

local function handleCritWindup(name, preSpeed, postSpeed, remapClip)
    if type(name) ~= "string" then
        return
    end
    local model = resolveCharacter(name)
    local lc = getLocalChar()
    if not model or not lc then
        return
    end
    if model == lc then
        return
    end
    if not isAlive(model) then
        return
    end
    local dist = getDistance(model, lc)
    if not dist then
        return
    end


    if (tonumber(CONFIG.LokSpeed) or 0) > 0 and state.lokSpeed then
        pcall(state.lokSpeed.onAttack, model)
    end

    state.lastCritBroadcast[model] = os.clock()
    cvhubDiag(state, CONFIG.Debug, string.format(
        "EVT StyleCritWindup name=%s pre=%s post=%s clip=%s dist=%.2f autoParry=%s parryCrit=%s",
        tostring(name), tostring(preSpeed), tostring(postSpeed), tostring(remapClip),
        dist, tostring(CONFIG.AutoParry), tostring(CONFIG.ParryCrit)
    ))

    -- AUTO COUNTER (crit inimigo dentro do alcance e do FOV do counter)
    if CONFIG.AutoCounter and dist <= CONFIG.CounterRange then
        if isInFOV(model, CONFIG.CounterFOV) then
            scheduleCounter(model)
        elseif CONFIG.Debug then
            log(string.format("Counter ignorado: crit de %s fora do FOV (%d graus)",
                model.Name, math.floor(CONFIG.CounterFOV + 0.5)))
        end
    end

    -- AUTO PARRY do crit (perfect block na hitbox do crit)
    -- Crits (M2) costumam ter dash/lunge: aceita um alcance maior no telem (ex.: boxing).
    local critRange = math.max((tonumber(CONFIG.ParryRange) or 26) + 14, 70)
    if CONFIG.AutoParry and CONFIG.ParryCrit and dist <= critRange then
        if not isInFOV(model, CONFIG.ParryFOV) and (tonumber(CONFIG.LokSpeed) or 0) <= 0 and CONFIG.LokSpeedBlatant ~= true then
            if CONFIG.Debug then
                log(string.format("Parry do crit ignorado: %s fora do FOV (%d graus)",
                    model.Name, math.floor(CONFIG.ParryFOV + 0.5)))
            end
            return
        end
        local wind, spd, dur, windSrc, windList = cvhubCritResolveTiming(
            state, model, getStyleKey, getCombatConfig, getCombatUtils,
            safeRequirePath, ReplicatedStorage, preSpeed, postSpeed, remapClip,
            CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
        )
        do
            local spdEvt = tonumber(postSpeed)
            if spdEvt and spdEvt > 0 and state.lastCritSpeed then
                state.lastCritSpeed[model] = spdEvt
            end
            local hitTxt = {}
            for i = 1, #(windList or {}) do
                hitTxt[i] = string.format("%.3f", windList[i])
            end
            cvhubDiag(state, CONFIG.Debug, string.format(
                "CRIT timing model=%s style=%s wind=%.3f src=%s spd=%.2f dur=%.3f pre=%s post=%s clip=%s hits=[%s] lat=%.3f",
                model.Name, tostring(getStyleKey(model)), wind, tostring(windSrc), spd, dur,
                tostring(preSpeed), tostring(postSpeed), tostring(remapClip),
                table.concat(hitTxt, ","), cvhubLatency(state, getPing)
            ))
        end

        local lat = cvhubLatency(state, getPing)
        local baseNow = serverNow() - lat
        local hitStart = baseNow + wind
        if type(windList) ~= "table" or #windList == 0 then
            windList = { wind }
        end
        for i = 1, #windList do
            addHit(baseNow + windList[i], dur + msToSec(CONFIG.BlockHoldAfterHitMs), "Crit", model, false, CONFIG.ParryFOV)
        end

        if CONFIG.Debug then
            log(string.format(
                "StyleCritWindup de %s | dist=%.1f | in=%.3f out=%.3f clip=%.3f | wind=%.3f (%s) speed=%.2f | hitbox em %.3fs",
                model.Name, dist, tonumber(preSpeed) or 0, tonumber(postSpeed) or 0, tonumber(remapClip) or 0,
                wind, windSrc, spd, hitStart - serverNow()
            ))
        end
    end
end

-- Fallback: quando o inimigo usa o crit, o servidor marca M2Cooldown = true nele.
local watched = setmetatable({}, { __mode = "k" })

local function onCritAttribute(model)
    if not model or model == getLocalChar() then
        return
    end
    local lc = getLocalChar()
    if not lc or not isAlive(model) then
        return
    end
    local dist = getDistance(model, lc)
    if not dist then
        return
    end

    local lastB = state.lastCritBroadcast[model]
    if lastB and (os.clock() - lastB) < 0.35 then
        return -- o StyleCritWindup já tratou esse crit
    end
    if (tonumber(CONFIG.LokSpeed) or 0) > 0 and state.lokSpeed then
        pcall(state.lokSpeed.onAttack, model)
    end
    cvhubDiag(state, CONFIG.Debug, string.format(
        "EVT M2Cooldown model=%s dist=%.2f autoParry=%s parryCrit=%s lastB=%s",
        model.Name, dist, tostring(CONFIG.AutoParry), tostring(CONFIG.ParryCrit), tostring(lastB)
    ))

    if CONFIG.AutoCounter and dist <= CONFIG.CounterRange then
        if isInFOV(model, CONFIG.CounterFOV) then
            scheduleCounter(model)
        elseif CONFIG.Debug then
            log(string.format("Counter ignorado: crit de %s fora do FOV (%d graus)",
                model.Name, math.floor(CONFIG.CounterFOV + 0.5)))
        end
    end

    -- Crits (M2) costumam ter dash/lunge: aceita um alcance maior no telem (ex.: boxing).
    local critRange = math.max((tonumber(CONFIG.ParryRange) or 26) + 14, 70)
    if CONFIG.AutoParry and CONFIG.ParryCrit and dist <= critRange then
        if not isInFOV(model, CONFIG.ParryFOV) and (tonumber(CONFIG.LokSpeed) or 0) <= 0 and CONFIG.LokSpeedBlatant ~= true then
            if CONFIG.Debug then
                log(string.format("Parry do crit ignorado: %s fora do FOV (%d graus)",
                    model.Name, math.floor(CONFIG.ParryFOV + 0.5)))
            end
            return
        end
        local wind, spd, dur, _, windList = cvhubCritResolveTiming(
            state, model, getStyleKey, getCombatConfig, getCombatUtils,
            safeRequirePath, ReplicatedStorage, nil, nil, nil,
            CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
        )
        do
            local hitTxt = {}
            for i = 1, #(windList or {}) do
                hitTxt[i] = string.format("%.3f", windList[i])
            end
            cvhubDiag(state, CONFIG.Debug, string.format(
                "FALLBACK attr timing model=%s style=%s wind=%.3f spd=%.2f dur=%.3f hits=[%s] lat=%.3f",
                model.Name, tostring(getStyleKey(model)), wind, spd, dur,
                table.concat(hitTxt, ","), cvhubLatency(state, getPing)
            ))
        end
        local lat = cvhubLatency(state, getPing)
        local baseNow = serverNow() - lat
        if type(windList) ~= "table" or #windList == 0 then
            windList = { wind }
        end
        for i = 1, #windList do
            addHit(baseNow + windList[i], dur + msToSec(CONFIG.BlockHoldAfterHitMs), "Crit", model, true, CONFIG.ParryFOV)
        end
        log(string.format("Crit (fallback atributo) de %s | dist=%.1f | wind=%.3fs", model.Name, dist, wind))
    end
end

-- Fallback por ANIMAÇÃO: detecta quando um inimigo começa uma animação de M1
-- (mesmo sem broadcast M1Windup, ex.: AP Breaker com animações falsas). O
-- timing do golpe é calculado com as mesmas funções de config do jogo.
local function onCharacterAnimation(model, trackObj)
    if not CONFIG.AutoParry or not CONFIG.ParryM1 then
        return
    end
    if not model or not model:IsA("Model") or model == LocalPlayer.Character then
        return
    end
    local anim = trackObj and trackObj.Animation
    local animId = anim and anim.AnimationId
    if type(animId) ~= "string" or animId == "" then
        return
    end
    local lc = getLocalChar()
    if not lc or not isAlive(model) then
        return
    end

    local combo = getM1ComboFromAnimation(model, animId)
    if not combo then
        return
    end

    -- Se o broadcast M1Windup desse personagem chegou agora, ele é mais preciso.
    local lastB = state.lastM1Broadcast[model]
    if lastB and (os.clock() - lastB) < 0.25 then
        return
    end

    local dist = getDistance(model, lc)
    if not dist or dist > CONFIG.ParryRange then
        return
    end
    if not isInFOV(model, CONFIG.ParryFOV) then
        if CONFIG.Debug then
            log(string.format(
                "Animação M1 de %s ignorada: fora do FOV (%d graus)",
                model.Name, math.floor(CONFIG.ParryFOV + 0.5)
            ))
        end
        return
    end

    local wind = getM1HitWindup(model, combo)
    local hitTime = serverNow() + wind
    local hold = msToSec(CONFIG.BlockHoldAfterHitMs)
    -- fallback = true: se chegar o broadcast M1Windup real, ele substitui este hit
    addHit(hitTime, hold, "M1", model, true, CONFIG.ParryFOV, combo)

    if CONFIG.Debug then
        log(string.format(
            "Animação M1 de %s (combo %d) | dist=%.1f | acerta em %.3fs",
            model.Name, combo, dist, wind
        ))
    end
end

local watchedAnimators = setmetatable({}, { __mode = "k" })

local function attachCharacterAnimator(model, animator)
    if not animator or watchedAnimators[animator] then
        return
    end
    watchedAnimators[animator] = true
    track(animator.AnimationPlayed:Connect(function(trackObj)
        pcall(onCharacterAnimation, model, trackObj)
    end))
end

local function hookCharacterAnimations(model)
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum then
        task.delay(0.25, function()
            if model.Parent then
                hookCharacterAnimations(model)
            end
        end)
        return
    end
    local animator = hum:FindFirstChildOfClass("Animator")
    if animator then
        attachCharacterAnimator(model, animator)
    else
        track(hum.ChildAdded:Connect(function(child)
            if child:IsA("Animator") then
                attachCharacterAnimator(model, child)
            end
        end))
        task.delay(0.25, function()
            if model.Parent then
                local a = hum:FindFirstChildOfClass("Animator")
                if a then
                    attachCharacterAnimator(model, a)
                end
            end
        end)
    end
end

local function watchCharacter(model)
    if not model or not model:IsA("Model") or watched[model] then
        return
    end
    if model == LocalPlayer.Character then
        return
    end
    watched[model] = true
    -- Conexão guardada em `conns` via `track` (definido acima)
    track(model:GetAttributeChangedSignal("M2Cooldown"):Connect(function()
        pcall(function()
            if model:GetAttribute("M2Cooldown") == true then
                onCritAttribute(model)
            end
        end)
    end))
    if model:GetAttribute("Sprinting") == true then
        state.lastSprintAt[model] = os.clock()
    end
    track(model:GetAttributeChangedSignal("Sprinting"):Connect(function()
        pcall(function()
            if model:GetAttribute("Sprinting") == true then
                state.lastSprintAt[model] = os.clock()
            end
        end)
    end))
    pcall(hookCharacterAnimations, model)
end

