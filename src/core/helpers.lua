-- ============================ HELPERS ==============================
local function serverNow()
    return Workspace:GetServerTimeNow()
end

local function getPing()
    local ok, p = pcall(function()
        return LocalPlayer:GetNetworkPing()
    end)
    if ok and type(p) == "number" then
        return p
    end
    return 0
end

cvhubDiag(state, CONFIG.Debug, string.format(
    "INIT AutoParry=%s ParryM1=%s ParryCrit=%s LeadMs=%.0f PingComp=%.2f getPing=%.4f toggleKey=%s block=%s m2=%s",
    tostring(CONFIG.AutoParry), tostring(CONFIG.ParryM1), tostring(CONFIG.ParryCrit),
    tonumber(CONFIG.ParryLeadMs) or 0, tonumber(CONFIG.PingCompensation) or 1,
    getPing(), tostring(CONFIG.ToggleParryKey), tostring(Block ~= nil), tostring(M2 ~= nil)
))

local function getLocalChar()
    local char = LocalPlayer.Character
    if not char or not char.Parent then
        return nil
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return nil
    end
    return char
end

local function getHRP(model)
    local hrp = model:FindFirstChild("HumanoidRootPart")
    if hrp and hrp:IsA("BasePart") then
        return hrp
    end
    return nil
end

local function isAlive(model)
    local hum = model:FindFirstChildOfClass("Humanoid")
    return hum ~= nil and hum.Health > 0
end

local function getDistance(a, b)
    local ha, hb = getHRP(a), getHRP(b)
    if not ha or not hb then
        return nil
    end
    return (ha.Position - hb.Position).Magnitude
end

-- Converte configurações de tempo (todas em ms no CONFIG/menu) para segundos.
local function msToSec(ms)
    return math.max(0, (tonumber(ms) or 0) / 1000)
end

