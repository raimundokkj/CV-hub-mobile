-- ==================== WATCH DE PERSONAGENS =========================
local function watchPlayer(plr)
    if plr == LocalPlayer then
        return
    end
    track(plr.CharacterAdded:Connect(function(char)
        watchCharacter(char)
    end))
    if plr.Character then
        watchCharacter(plr.Character)
    end
end

for _, plr in ipairs(Players:GetPlayers()) do
    watchPlayer(plr)
end
track(Players.PlayerAdded:Connect(watchPlayer))

local playersFolder = Workspace:FindFirstChild("Players")
if playersFolder then
    for _, child in ipairs(playersFolder:GetChildren()) do
        if child:IsA("Model") then
            watchCharacter(child)
        end
    end
    track(playersFolder.ChildAdded:Connect(function(child)
        if child:IsA("Model") then
            watchCharacter(child)
        end
    end))
end

track(Workspace.ChildAdded:Connect(function(child)
    if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
        watchCharacter(child)
    end
end))

track(LocalPlayer.CharacterAdded:Connect(function()
    state.hits, state.skipped = {}, {}
    releaseBlock("renasceu")   -- limpa a hora do aperto que o Block.lua guardou
    state.pendingCounterAt = nil
    state.pendingCounterSrc = nil
    state.pendingCounterFOV = nil
    state.counterPreferModule = false
    state.counterSrc = nil
    state.counterAttempts = 0
    state.counterVerifyAt = nil
    state.counterBaseBusy = nil
    state.apBreakerNextAt = 0
    state.apBreakerHolding = false
    state.apBreakerCurrentTrack = nil
    state.dsyncLoc = nil
    state.dsyncPrevLook = nil
end))

