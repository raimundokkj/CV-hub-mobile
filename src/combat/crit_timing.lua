-- ===================== TIMING DO CRIT (M2) ==========================
-- O evento StyleCritWindup carrega os mesmos tres numeros usados pelo
-- CritCinematicFx.Windup do jogo: (preSpeed, postSpeed, clipThreshold).
-- O contato/hitbox real acontece em clipThreshold / preSpeed (que ja inclui
-- o piso CritWindupFloor). Quando o evento nao chega (estilos sem FX temporal
-- ou pacote unreliable perdido), calculamos o timing pelo CombatConfig do jogo.
local function cvhubCritSharedModule(state, rs, safeRequirePath, key, names)
    local cached = state[key]
    if cached == nil then
        cached = safeRequirePath(rs, names) or false
        state[key] = cached
    end
    if cached then
        return cached
    end
    return nil
end

local function cvhubCritTimingFromConfig(state, model, getStyleKey, getCombatConfig, getCombatUtils, safeRequirePath, rs, speedHint)
    local CC = getCombatConfig()
    if not CC then
        return nil
    end
    local style = getStyleKey(model)
    local configKey = style
    local awakened = cvhubCritSharedModule(state, rs, safeRequirePath, "modCombatAwakenedUtils", { "Shared", "Utils", "CombatAwakenedUtils" })
    if awakened and type(awakened.ConfigKey) == "function" then
        local ok, key = pcall(awakened.ConfigKey, model, style)
        if ok and type(key) == "string" and key ~= "" then
            configKey = key
        end
    end
    local speed = tonumber(speedHint)
    if (not speed or speed <= 0) and state and state.lastCritSpeed then
        local lastSp = state.lastCritSpeed[model]
        if type(lastSp) == "number" and lastSp > 0 then
            speed = lastSp
        end
    end
    if not speed or speed <= 0 then
        speed = 1
        local CU = getCombatUtils()
        if CU and type(CU.GetCharacterAttackSpeedMultiplier) == "function" then
            local ok, v = pcall(CU.GetCharacterAttackSpeedMultiplier, model)
            if ok and type(v) == "number" and v > 0 then
                speed = v
            end
        end
        if CC and type(CC.CapStyleM2HeightSpeed) == "function" then
            local ok, v = pcall(CC.CapStyleM2HeightSpeed, configKey, speed)
            if ok and type(v) == "number" and v > 0 then
                speed = v
            end
        end
        if CC and type(CC.GetStyleNumber) == "function" then
            local ok, v = pcall(CC.GetStyleNumber, configKey, "M2SwingSpeed", 1)
            if ok and type(v) == "number" and v > 0 then
                speed = speed * v
            end
        end
    end
    -- Dragon (base): R correndo (sprint + M2) usa o dropkick, com delay/hitbox
    -- proprios (M2SprintHitboxDelay), bem mais rapido que o M2 parado.
    local sprintDelay = nil
    local sprintDur = nil
    local wasSprinting = false
    if model and type(model.GetAttribute) == "function" then
        wasSprinting = model:GetAttribute("Sprinting") == true
        if not wasSprinting and state and state.lastSprintAt then
            local ts = state.lastSprintAt[model]
            if type(ts) == "number" and (os.clock() - ts) <= 0.35 then
                wasSprinting = true
            end
        end
    end
    if wasSprinting and CC and type(CC.GetStyleNumber) == "function" then
        local launchMul = 0
        local okL, vL = pcall(CC.GetStyleNumber, configKey, "M2SprintLaunchSpeedMultiplier", 0)
        if okL and type(vL) == "number" then
            launchMul = vL
        end
        if launchMul > 0 then
            local okD, vD = pcall(CC.GetStyleNumber, configKey, "M2SprintHitboxDelay", 0)
            if okD and type(vD) == "number" and vD > 0 then
                sprintDelay = vD
                local okDur, vDur = pcall(CC.GetStyleNumber, configKey, "M2SprintHitboxDuration", 0)
                if okDur and type(vDur) == "number" and vDur > 0 then
                    sprintDur = vDur
                end
            end
        end
    end
    local delay = nil
    if CC and type(CC.GetStyleM2HitboxDelay) == "function" then
        local variantId = nil
        local step = cvhubCritSharedModule(state, rs, safeRequirePath, "modCombatStepUtils", { "Shared", "Utils", "CombatStepUtils" })
        if step and type(step.ResolveM2VariantId) == "function" then
            local ok, v = pcall(step.ResolveM2VariantId, style, model)
            if ok and type(v) == "string" then
                variantId = v
            end
        end
        local hakariDouble = (style == "hakari" and model:GetAttribute("HakariM2DoubleWindow") == true)
        local ok, v = pcall(CC.GetStyleM2HitboxDelay, configKey, hakariDouble, variantId)
        if ok and type(v) == "number" then
            delay = v
        end
    end
    if not delay and CC and type(CC.GetStyleNumber) == "function" then
        local ok, v = pcall(CC.GetStyleNumber, configKey, "M2HitboxDelay", 0.3)
        if ok and type(v) == "number" then
            delay = v
        end
    end
    if not delay then
        local d = CC and type(CC.M2) == "table" and CC.M2.DefaultHitboxDelay
        delay = (type(d) == "number" and d) or 0.3
    end
    if sprintDelay then
        delay = sprintDelay
    end
    local windup
    if CC and type(CC.GetScaledHitboxDelay) == "function" then
        local ok, v = pcall(CC.GetScaledHitboxDelay, delay, speed)
        if ok and type(v) == "number" then
            windup = v
        end
    end
    if not windup then
        local extra = 0.012
        if CC and type(CC.Shared) == "table" and type(CC.Shared.HitboxWindupExtra) == "number" then
            extra = CC.Shared.HitboxWindupExtra
        end
        windup = (delay + extra) / math.max(0.05, speed)
    end
    local floor = 0
    if CC and type(CC.M2) == "table" and type(CC.M2.MinWindup) == "number" then
        floor = CC.M2.MinWindup
    end
    local tuning = cvhubCritSharedModule(state, rs, safeRequirePath, "modBalance1212Tuning", { "Shared", "Config", "Balance1212Tuning" })
    if tuning and type(tuning.CritWindupFloor) == "function" then
        local ok, v = pcall(tuning.CritWindupFloor, style, floor, speed)
        if ok and type(v) == "number" and v > 0 then
            floor = v
        end
    end
    local hitWindup = math.max(windup or 0, floor or 0)
    if hitWindup <= 0 then
        hitWindup = 0.4
    end
    local hitDur = 0.15 / math.max(0.05, speed)
    if CC and type(CC.GetStyleM2HitboxDuration) == "function" then
        local ok, v = pcall(CC.GetStyleM2HitboxDuration, configKey)
        if ok and type(v) == "number" and v > 0 then
            hitDur = v / math.max(0.05, speed)
        end
    end
    if sprintDur then
        hitDur = sprintDur / math.max(0.05, speed)
    end
    -- Multi-hit (ex.: Jin V1/V2, Hakari, etc.): mesma lógica do startCrit
    -- (extra do piso + delay escalado de cada toque).
    local multi = nil
    if CC and type(CC.GetStyleM2MultiHitDelays) == "function" then
        local boxingSingle = (style == "boxing" and configKey == style)
        if not boxingSingle then
            local ok, v = pcall(CC.GetStyleM2MultiHitDelays, configKey)
            if ok and type(v) == "table" and #v >= 2 then
                multi = v
            end
        end
    end
    local extraFloor = math.max(0, (floor or 0) - (windup or 0))
    local windList = {}
    if multi then
        for i = 1, #multi do
            local d = tonumber(multi[i]) or 0
            local s = nil
            if CC and type(CC.GetScaledHitboxDelay) == "function" then
                local ok, v = pcall(CC.GetScaledHitboxDelay, d, speed)
                if ok and type(v) == "number" then
                    s = v
                end
            end
            if not s then
                local ex = 0.012
                if CC and type(CC.Shared) == "table" and type(CC.Shared.HitboxWindupExtra) == "number" then
                    ex = CC.Shared.HitboxWindupExtra
                end
                s = (d + ex) / math.max(0.05, speed)
            end
            windList[#windList + 1] = math.clamp(extraFloor + s, 0.03, 3.0)
        end
    else
        windList[1] = math.clamp(hitWindup, 0.03, 3.0)
    end
    -- Jin V2 (awakened): o crit tem 2 toques (primeiro + golpe final) mesmo
    -- sem M2MultiHitDelays no config; usa o espaçamento do Jin base.
    local lstyle = string.lower(tostring(style or ""))
    if lstyle == "jin" and configKey ~= style and #windList == 1 then
        local spacing = 0.491
        if CC and type(CC.GetStyleM2MultiHitDelays) == "function" then
            local ok, baseDelays = pcall(CC.GetStyleM2MultiHitDelays, style)
            if ok and type(baseDelays) == "table" and #baseDelays >= 2 then
                local first = tonumber(baseDelays[1]) or 0
                local last = tonumber(baseDelays[#baseDelays]) or 0
                local sp = last - first
                if sp > 0.1 then
                    spacing = sp
                end
            end
        end
        windList[2] = math.clamp(windList[1] + (spacing / math.max(0.05, speed)), 0.03, 3.0)
    end
    table.sort(windList)
    return hitWindup, speed, hitDur, windList
end

-- Traduz os argumentos do StyleCritWindup (preSpeed, postSpeed, remapClip)
-- para o instante real do contato/hitbox. O config do jogo (mesmas funcoes do
-- startCrit) da o windup e a lista de multi-hits; postSpeed e' a velocidade
-- real do ataque (preSpeed pode ser so a velocidade "paced" do windup quando
-- o piso CritWindupFloor esta ativo, ex.: 0.75 = 0.30/0.40). O primeiro
-- contato do evento (clip/pre) ancora o primeiro hit.
local function cvhubCritResolveTiming(state, model, getStyleKey, getCombatConfig, getCombatUtils, safeRequirePath, rs, preSpeed, postSpeed, remapClip, defaultDurMs, fallbackWindupMs)
    local pre = tonumber(preSpeed)
    local post = tonumber(postSpeed)
    local clip = tonumber(remapClip)
    local durMs = tonumber(defaultDurMs) or 150
    local spd = (post and post > 0) and post or ((pre and pre > 0) and pre or 1)
    local speedHint = nil
    if post and post > 0 then
        speedHint = post
    elseif pre and pre > 0 then
        speedHint = pre
    end
    local wCfg, sCfg, dCfg, listCfg = cvhubCritTimingFromConfig(
        state, model, getStyleKey, getCombatConfig, getCombatUtils,
        safeRequirePath, rs, speedHint
    )
    if wCfg and wCfg > 0 then
        local outSpd = (sCfg and sCfg > 0) and sCfg or spd
        local outDur = dCfg or (durMs / 1000 / math.max(outSpd, 0.05))
        local list = {}
        if type(listCfg) == "table" then
            for i = 1, #listCfg do
                local v = tonumber(listCfg[i])
                if v and v > 0 then
                    list[#list + 1] = math.clamp(v, 0.03, 3.0)
                end
            end
        end
        if #list == 0 then
            list[1] = math.clamp(wCfg, 0.03, 3.0)
        end
        local src = "config"
        if clip and clip > 0 and pre and pre > 0 then
            local eventWind = clip / pre
            if eventWind > 0 then
                local ew = math.clamp(eventWind, 0.03, 3.0)
                local shift = ew - list[1]
                if math.abs(shift) > 0.0005 then
                    for i = 1, #list do
                        list[i] = math.clamp(list[i] + shift, 0.03, 3.0)
                    end
                end
                src = "event+config"
            end
        end
        return math.clamp(list[1], 0.03, 3.0), outSpd, math.clamp(outDur, 0.05, 0.85), src, list
    end
    if clip and clip > 0 and pre and pre > 0 then
        local wind = math.clamp(clip / pre, 0.03, 1.5)
        local dur = durMs / 1000 / math.max(spd, 0.05)
        return wind, spd, math.clamp(dur, 0.05, 0.65), "event", { wind }
    end
    local w = math.clamp((tonumber(fallbackWindupMs) or 450) / 1000, 0.03, 1.5)
    local dur = durMs / 1000 / math.max(spd, 0.05)
    return w, spd, math.clamp(dur, 0.05, 0.65), "fallback", { w }
end

