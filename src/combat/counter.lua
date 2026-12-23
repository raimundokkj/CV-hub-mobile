-- ========================= AUTO COUNTER ============================
local function getCounterDelaySeconds()
    return math.max(0, (tonumber(CONFIG.CounterDelayMs) or 0) / 1000)
end

local function scheduleCounter(src)
    if not CONFIG.AutoCounter or not M2 then
        return
    end

    -- Se o R (M2/Heavy) estiver em cooldown, NÃO agenda o counter:
    -- prioriza o Auto Parry e só usa o R quando ele sair do cooldown.
    local lcR = getLocalChar()
    if lcR then
        local rCooling = lcR:GetAttribute("M2Cooldown") == true
        local rEndsAt = tonumber(lcR:GetAttribute("M2CooldownEndsAt"))
        if not rCooling and rEndsAt and rEndsAt > serverNow() then
            rCooling = true
        end
        if rCooling then
            log("Counter ignorado: R (M2) em cooldown - priorizando Auto Parry")
            return
        end
    end
    local now = os.clock()
    if state.pendingCounterAt and state.pendingCounterAt > now then
        return
    end
    if state.counterVerifyAt then
        return
    end
    if (now - state.lastCounterAt) < msToSec(CONFIG.CounterMinIntervalMs) then
        return
    end
    local delay = getCounterDelaySeconds()
    state.lastCounterAt = now
    state.counterAttempts = 0
    state.counterPreferModule = false
    state.counterSrc = src
    state.pendingCounterAt = now + delay
    state.pendingCounterSrc = src
    state.pendingCounterFOV = CONFIG.CounterFOV
    log(string.format("Counter agendado em %dms", math.floor(delay * 1000 + 0.5)))
end

-- Lê o keybind real de "Heavy" (M2) do jogo (padrão = R; respeita rebind do jogador)
local function resolveCounterKey()
    local okKb, kbKey = pcall(function()
        local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Keybinds"))
        return Keybinds.Key("Heavy", "kb")
    end)
    if okKb and typeof(kbKey) == "EnumItem" then
        return kbKey
    end
    local ok, key = pcall(function()
        return Enum.KeyCode[tostring(CONFIG.CounterKey or "R")]
    end)
    if ok and key then
        return key
    end
    return Enum.KeyCode.R
end

local function sendVimKey(down, key)
    if not VirtualInputManager then
        return false
    end
    local ok = pcall(function()
        VirtualInputManager:SendKeyEvent(down, key, false, game)
    end)
    return ok
end

-- Tenta enviar o evento de tecla; se o VIM recusar na identidade padrão do
-- executor, tenta de novo com identidade elevada (alguns executores exigem).
local function sendVimKeyAnyIdentity(down, key)
    if sendVimKey(down, key) then
        return true
    end
    local restore = pushIdentity(8)
    local ok = sendVimKey(down, key)
    if restore then
        restore()
    end
    return ok
end

-- Emula a tecla física (mesmo caminho do R apertado na mão: CAS -> CombatInputReplication)
local function pressGameKey(key)
    if typeof(key) ~= "EnumItem" then
        return false
    end
    local hold = 0.07
    if key.EnumType == Enum.KeyCode and VirtualInputManager then
        if sendVimKeyAnyIdentity(true, key) then
            task.delay(hold, function()
                sendVimKeyAnyIdentity(false, key)
            end)
            return true
        end
    end
    -- Fallback: funções keypress/keyrelease de alguns executores
    if type(keypress) == "function" and type(keyrelease) == "function" then
        local name = key.Name
        local ok = pcall(keypress, name)
        if not ok then
            ok = pcall(keypress, string.lower(name))
        end
        if ok then
            task.delay(hold, function()
                if not pcall(keyrelease, name) then
                    pcall(keyrelease, string.lower(name))
                end
            end)
            return true
        end
    end
    return false
end

-- Chama a MESMA função que o input do jogo (tecla R / M2) chama.
-- O módulo M2 faz require() de outros ModuleScripts por dentro; se o thread
-- do executor tiver identidade alta, o require falha com
-- "Cannot require a non-RobloxScript module from a RobloxScript".
-- Por isso baixamos a identidade para 2 (nível de LocalScript do jogo) só
-- durante a chamada e restauramos em seguida.
local function callM2Module()
    if not M2 or type(M2.OnM2Activated) ~= "function" then
        return false
    end
    local restore = pushIdentity(2)
    local ok, err = pcall(M2.OnM2Activated)
    if restore then
        restore()
    end
    if not ok then
        log("[Gakuran AC] M2.OnM2Activated erro:", err)
        return false
    end
    return true
end

