-- ================= BLOQUEIO DO CONSOLE DO ROBLOX (F9) ==============
-- Os erros vermelhos de MaterialService/PBR são do próprio jogo e não da
-- para apagar do log do engine; o jeito é manter o Developer Console do
-- Roblox fechado/escondido. Isso esconde TODAS as mensagens no F9.
local function hideDevConsole()
    if not CONFIG.HideDevConsole then
        return
    end
    pcall(StarterGui.SetCore, StarterGui, "DevConsoleVisible", false)
    pcall(StarterGui.SetCore, StarterGui, "DeveloperConsoleVisible", false)
end

local devConsoleGuardAlive = true
task.spawn(function()
    while devConsoleGuardAlive do
        hideDevConsole()
        RunService.Heartbeat:Wait()
    end
end)

local function log(...)
    if not CONFIG.Debug then
        return
    end
    local n = select("#", ...)
    local msg = ""
    if n == 1 then
        msg = tostring((...))
    elseif n > 1 then
        local ok, formatted = pcall(string.format, tostring((...)), select(2, ...))
        msg = ok and formatted or tostring((...))
    end
    debugLogBuffer[#debugLogBuffer + 1] = msg
    if #debugLogBuffer > DEBUG_LOG_MAX then
        table.remove(debugLogBuffer, 1)
    end
end

