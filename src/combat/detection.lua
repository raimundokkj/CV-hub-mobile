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

-- Por que esse golpe não deve levantar a guarda? nil = pode levantar.
local function skipReason(model, dist, range)
    local allowed, why = state.white.allows(model)
    if not allowed then
        return why
    end
    if dist > range then
        return string.format("longe: %.0f studs (alcance %d)", dist, range)
    end
    if not isInFOV(model, CONFIG.ParryFOV)
        and (tonumber(CONFIG.LokSpeed) or 0) <= 0 and CONFIG.LokSpeedBlatant ~= true then
        return string.format("fora do FOV de %d graus", math.floor(CONFIG.ParryFOV + 0.5))
    end
    return nil   -- com Lok Speed a câmera/personagem vira: o FOV é conferido de novo na hora
end

local function hitShape(kind, model, style, configKey, combo, key)
    local balance = cvhubCritSharedModule(state, ReplicatedStorage, safeRequirePath, "modBalance1219", { "Shared", "Config", "Balance1219" })
    return cvhubHitbox.shape(kind, style, configKey, combo, model, getCombatConfig(), getCombatUtils(), balance, state.tune.reach(key))
end

local M1_DURATION = 0.15   -- CombatConfig.M1.HitboxDuration
local M1_RECORD_RANGE = 30 -- além do alcance configurado, só anota até aqui (pro console)

local function registerM1(model, combo, t0, speed, fallback)
    local lc = getLocalChar()
    local dist = lc and getDistance(model, lc)
    if not dist or dist > math.max(CONFIG.ParryRange, M1_RECORD_RANGE) then
        return
    end
    local skip = skipReason(model, dist, CONFIG.ParryRange)
    if not skip and (tonumber(CONFIG.LokSpeed) or 0) > 0 and state.lokSpeed then
        pcall(state.lokSpeed.onAttack, model)
    end
    local style = getStyleKey(model)
    local key = style .. "|M" .. combo
    addHit({
        kind = "M1", src = model, style = style, key = key, combo = combo,
        t0 = t0, dur = M1_DURATION / math.max(0.5, speed or 1),
        shape = hitShape("M1", model, style, style, combo, key),
        fallback = fallback, skip = skip,
    })
end

local function handleM1Windup(charModel, animId, _, hitTime, _, speed)
    if not CONFIG.AutoParry or not CONFIG.ParryM1 then
        return
    end
    if typeof(charModel) ~= "Instance" or not charModel:IsA("Model") or type(hitTime) ~= "number" then
        return
    end
    if charModel == getLocalChar() or not isAlive(charModel) then
        return
    end
    state.lastM1Broadcast[charModel] = os.clock()
    registerM1(charModel, getM1ComboFromAnimation(charModel, animId) or 1, hitTime, tonumber(speed), false)
end

-- Crit de alguém. Com o Auto tune ligado, anota até a luta dos outros: é dali que ele
-- aprende o tempo e o alcance de cada estilo.
local function registerCrit(model, dist, fallback, preSpeed, postSpeed, remapClip)
    local critRange = math.max((tonumber(CONFIG.ParryRange) or 26) + 14, 70)   -- crit tem investida
    if not CONFIG.AutoTune and dist > critRange then
        return
    end
    local skip
    if not CONFIG.ParryCrit then
        skip = "Parar Crit tá desligado"
    else
        skip = skipReason(model, dist, critRange)
    end
    local wind, spd, dur, src, windList = cvhubCritResolveTiming(
        state, model, getStyleKey, getCombatConfig, getCombatUtils,
        safeRequirePath, ReplicatedStorage, preSpeed, postSpeed, remapClip,
        CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
    )
    if type(windList) ~= "table" or #windList == 0 then
        windList = { wind }
    end
    local style = getStyleKey(model)
    local configKey = style
    local awakened = state.modCombatAwakenedUtils   -- carregado pelo cvhubCritResolveTiming
    if awakened and type(awakened.ConfigKey) == "function" then
        local ok, k = pcall(awakened.ConfigKey, model, style)
        configKey = ok and type(k) == "string" and k ~= "" and k or style
    end
    local base = serverNow() - cvhubLatency(state, getPing)
    for i = 1, #windList do
        -- O aviso (e) e o atributo (a) erram diferente: cada um tem a sua correção.
        local key = string.format("%s|C%d%s", string.lower(configKey), i, fallback and "a" or "e")
        addHit({
            kind = "Crit", src = model, style = configKey, key = key, index = i, count = #windList,
            t0 = base + windList[i], dur = dur,
            shape = hitShape("Crit", model, style, configKey, nil, key),
            fallback = fallback, skip = skip, far = dist > critRange,
        })
    end
    if dist <= critRange then
        cvhubDiag(state, CONFIG.Debug, string.format(
            "CRIT %s estilo=%s dist=%.1f em=%.3f (%s) vel=%.2f dur=%.3f toques=%d ignorado=%s",
            model.Name, configKey, dist, wind, tostring(src), spd, dur, #windList, tostring(skip)))
    end
end

local function onCrit(model, fallback, preSpeed, postSpeed, remapClip)
    local lc = getLocalChar()
    if not lc or model == lc or not isAlive(model) then
        return
    end
    local dist = getDistance(model, lc)
    if not dist then
        return
    end
    local allowed = state.white.allows(model)
    if allowed and (tonumber(CONFIG.LokSpeed) or 0) > 0 and state.lokSpeed then
        pcall(state.lokSpeed.onAttack, model)
    end
    -- AUTO COUNTER (crit inimigo dentro do alcance e do FOV do counter)
    if CONFIG.AutoCounter and allowed and dist <= CONFIG.CounterRange then
        if isInFOV(model, CONFIG.CounterFOV) then
            scheduleCounter(model)
        else
            log(string.format("Counter ignorado: crit de %s fora do FOV (%d graus)",
                model.Name, math.floor(CONFIG.CounterFOV + 0.5)))
        end
    end
    if CONFIG.AutoParry then
        registerCrit(model, dist, fallback, preSpeed, postSpeed, remapClip)
    end
end

local function handleCritWindup(name, preSpeed, postSpeed, remapClip)
    local model = resolveCharacter(name)
    if not model then
        return
    end
    state.lastCritBroadcast[model] = os.clock()
    local post = tonumber(postSpeed)
    if post and post > 0 then
        state.lastCritSpeed[model] = post
    end
    onCrit(model, false, preSpeed, postSpeed, remapClip)
end

-- Fallback: quando o inimigo usa o crit, o servidor marca M2Cooldown = true nele.
local watched = setmetatable({}, { __mode = "k" })

local function onCritAttribute(model)
    local lastB = state.lastCritBroadcast[model]
    if lastB and (os.clock() - lastB) < 0.35 then
        return -- o StyleCritWindup já tratou esse crit
    end
    onCrit(model, true)
end

-- Reserva por ANIMAÇÃO: cobre o caso raro do aviso M1Windup se perder na rede (medido:
-- 1 em 400). Soco com animação e sem aviso é isca de AP Breaker: ver evaluateHit.
local function onCharacterAnimation(model, trackObj)
    if not CONFIG.AutoParry or not CONFIG.ParryM1 then
        return
    end
    if not model or not model:IsA("Model") or model == LocalPlayer.Character or not isAlive(model) then
        return
    end
    local anim = trackObj and trackObj.Animation
    local combo = getM1ComboFromAnimation(model, anim and anim.AnimationId)
    if not combo then
        return
    end
    local lastB = state.lastM1Broadcast[model]
    if lastB and (os.clock() - lastB) < 0.25 then
        return
    end
    local wind, speed = getM1HitWindup(model, combo)
    registerM1(model, combo, serverNow() - cvhubLatency(state, getPing) + wind, speed, true)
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

