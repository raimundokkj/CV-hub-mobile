-- ======================= MÓDULOS DO JOGO ===========================
local CombatBase = ReplicatedStorage:WaitForChild("CombatSystemClient")
    :WaitForChild("Combat")
    :WaitForChild("Base")

-- Carrega os módulos do jogo com identidade de LocalScript (2): com identidade
-- alta o require() de módulos que fazem require() por dentro pode falhar (o
-- que deixava o M2 = nil e o hook do R sem instalar).
local restoreM1 = pushIdentity(2)
local okBlock, Block = pcall(require, CombatBase:WaitForChild("Block"))
if restoreM1 then
    restoreM1()
end
if not okBlock or type(Block) ~= "table" then
    log("[Gakuran AC] Não consegui carregar o módulo Block do jogo:", Block)
    Block = nil
    CONFIG.AutoParry = false
end

restoreM1 = pushIdentity(2)
local okM2, M2 = pcall(require, CombatBase:WaitForChild("M2"))
if restoreM1 then
    restoreM1()
end
if not okM2 or type(M2) ~= "table" then
    log("[Gakuran AC] Não consegui carregar o módulo M2 do jogo:", M2)
    M2 = nil
end

restoreM1 = pushIdentity(2)
local okM1, M1 = pcall(require, CombatBase:WaitForChild("M1"))
if restoreM1 then
    restoreM1()
end
if not okM1 or type(M1) ~= "table" then
    log("[Gakuran AC] Não consegui carregar o módulo M1 do jogo:", M1)
    M1 = nil
    CONFIG.APBreaker = false
end

-- Módulos extras do jogo (carregados sob demanda, com timeout, para nunca
-- travar o carregamento do script). Usados para calcular o timing do M1 e
-- localizar as animações de ataque (AP Breaker + Auto Parry por animação).
local function safeRequirePath(root, names)
    local obj = root
    for i = 1, #names do
        local child = obj:FindFirstChild(names[i])
        if not child then
            local okW, waited = pcall(function()
                return obj:WaitForChild(names[i], 2)
            end)
            child = okW and waited or nil
        end
        if not child then
            return nil
        end
        obj = child
    end
    local restore = pushIdentity(2)
    local ok, mod = pcall(require, obj)
    if restore then
        restore()
    end
    if ok and type(mod) == "table" then
        return mod
    end
    return nil
end

local CombatAnimationUtilsCache = nil
local CombatConfigCache = nil
local CombatUtilsCache = nil

local function getCombatAnimationUtils()
    if CombatAnimationUtilsCache == nil then
        CombatAnimationUtilsCache = safeRequirePath(ReplicatedStorage, { "Shared", "Utils", "CombatAnimationUtils" }) or false
    end
    return CombatAnimationUtilsCache or nil
end

local function getCombatConfig()
    if CombatConfigCache == nil then
        CombatConfigCache = safeRequirePath(ReplicatedStorage, { "Shared", "Config", "CombatConfig" }) or false
    end
    return CombatConfigCache or nil
end

local function getCombatUtils()
    if CombatUtilsCache == nil then
        local function isUtils(m)
            return type(m) == "table" and type(rawget(m, "GetCharacterHeight")) == "function"
        end
        local mod = nil
        if ReplicatedStorage:FindFirstChild("Packages") then
            mod = safeRequirePath(ReplicatedStorage, { "Packages", "CombatUtils" })
        end
        -- O jogo tira a pasta Packages do ReplicatedStorage depois de carregar. Sem este
        -- módulo a altura e a velocidade de ataque de todo mundo viravam 1.
        if not isUtils(mod) and type(getloadedmodules) == "function" then
            local ok, list = pcall(getloadedmodules)
            for _, m in ipairs(ok and list or {}) do
                if m.Name == "CombatUtils" then
                    local restore = pushIdentity(2)
                    local okReq, res = pcall(require, m)
                    if restore then
                        restore()
                    end
                    if okReq and isUtils(res) then
                        mod = res
                        break
                    end
                end
            end
        end
        if not isUtils(mod) and Block and type(debug.getupvalues) == "function" then
            local ok, ups = pcall(debug.getupvalues, Block.ApplyLocalParriedStun)
            for _, v in pairs(ok and type(ups) == "table" and ups or {}) do
                if isUtils(v) then
                    mod = v
                    break
                end
            end
        end
        CombatUtilsCache = isUtils(mod) and mod or false
    end
    return CombatUtilsCache or nil
end

