end

local cvHubOk, cvHubErr = pcall(CVHubMain)
if not cvHubOk then
    -- Fallback visual (nunca imprime no console): mostra o erro na tela para
    -- ajudar a diagnosticar caso algo impeça o CV Hub de carregar.
    pcall(function()
        pcall(cvhubClearLoadErrorUi)
        local Players = game:GetService("Players")
        local parent = nil
        local okCg, cg = pcall(function()
            return game:GetService("CoreGui")
        end)
        if okCg and cg then
            parent = cg
        else
            parent = Players.LocalPlayer:WaitForChild("PlayerGui")
        end
        local gui = Instance.new("ScreenGui")
        gui.Name = "CVHubLoadError"
        gui.ResetOnSpawn = false
        gui.DisplayOrder = 2147483647
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0, 460, 0, 110)
        lbl.Position = UDim2.new(0, 20, 0, 20)
        lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
        lbl.TextColor3 = Color3.fromRGB(255, 130, 130)
        lbl.Font = Enum.Font.GothamMedium
        lbl.TextSize = 13
        lbl.TextWrapped = true
        lbl.Text = "CV Hub erro ao carregar: " .. tostring(cvHubErr)
        lbl.Parent = gui
        gui.Parent = parent
    end)
end
