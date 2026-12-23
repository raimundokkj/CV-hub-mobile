-- Remove o aviso antigo "CV Hub erro ao carregar" (inclusive de uma execução
-- anterior que falhou durante o carregamento do jogo e ficou preso na tela).
local function cvhubClearLoadErrorUi()
    local function clear(container)
        if not container then return end
        local ok, list = pcall(function() return container:GetChildren() end)
        if not ok or type(list) ~= "table" then return end
        for _, child in ipairs(list) do
            local nm = child and child.Name
            if nm == "CVHubLoadError" or nm == "CVHubMenu" or nm == "CVHub_ESP" or nm == "CVHubESP" then
                pcall(function() child:Destroy() end)
            end
        end
    end
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok then clear(hui) end
    end
    local okCg, cg = pcall(function() return game:GetService("CoreGui") end)
    if okCg then clear(cg) end
    local okPlayers, players = pcall(function() return game:GetService("Players") end)
    local lp = okPlayers and players and players.LocalPlayer or nil
    if lp then
        local okPg, pg = pcall(function()
            return lp:FindFirstChildOfClass("PlayerGui") or lp:FindFirstChild("PlayerGui")
        end)
        if okPg then clear(pg) end
    end
end

