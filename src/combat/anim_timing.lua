-- ==================== HELPERS DE ANIMAÇÃO / TIMING M1 ===============
local M1_ANIM_NAMES = { "1stM1", "2ndM1", "3rdM1", "4thM1" }
local APB_ANIM_NAMES = { "1stM1" } -- AP Breaker usa somente o 1stM1

local function getStyleKey(model)
    local CAU = getCombatAnimationUtils()
    if CAU then
        local ok, style = pcall(function()
            local plr = Players:GetPlayerFromCharacter(model)
            if plr then
                return CAU.GetPlayerCombatStyle(plr)
            end
            return CAU.GetCombatStyleForCharacter(model)
        end)
        if ok and type(style) == "string" and style ~= "" then
            return string.lower(style)
        end
    end
    return "basic"
end

local function getAttackSpeed(model)
    local CU = getCombatUtils()
    if CU and type(CU.GetCharacterAttackSpeedMultiplier) == "function" then
        local ok, spd = pcall(CU.GetCharacterAttackSpeedMultiplier, model)
        if ok and type(spd) == "number" and spd > 0 then
            return spd
        end
    end
    return 1
end

local function getStyleAnimSpeed(model, combo, attackSpeed)
    local CC = getCombatConfig()
    if CC and type(CC.GetStyleM1AnimSpeed) == "function" then
        local ok, s = pcall(CC.GetStyleM1AnimSpeed, getStyleKey(model), combo, attackSpeed)
        if ok and type(s) == "number" and s > 0 then
            return s
        end
    end
    return 1
end

local function getM1HitWindup(model, combo)
    local attackSpeed = getAttackSpeed(model)
    local style = getStyleKey(model)
    local CC = getCombatConfig()
    if CC and type(CC.GetScaledStyleM1HitboxDelay) == "function" then
        local ok, delay = pcall(CC.GetScaledStyleM1HitboxDelay, style, combo, attackSpeed)
        if ok and type(delay) == "number" and delay > 0 then
            return delay, attackSpeed, style
        end
    end
    return 0.3 / attackSpeed, attackSpeed, style
end

local function getM1ComboFromAnimation(model, animationId)
    local CAU = getCombatAnimationUtils()
    if not CAU or type(animationId) ~= "string" or animationId == "" then
        return nil
    end
    local ok, folder = pcall(CAU.GetCombatAnimsFolderForCharacter, model)
    if not ok or not folder then
        return nil
    end
    for i = 1, #M1_ANIM_NAMES do
        local a = folder:FindFirstChild(M1_ANIM_NAMES[i])
        if a and a:IsA("Animation") and a.AnimationId == animationId then
            return i
        end
    end
    return nil
end

