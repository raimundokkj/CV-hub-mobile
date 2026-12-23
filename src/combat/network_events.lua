-- ====================== EVENTOS DE REDE ============================
local function onPerfectBlocked(attackerName, victimName)
    cvhubDiag(state, CONFIG.Debug, string.format(
        "PERFECT_BLOCK attacker=%s victim=%s local=%s",
        tostring(attackerName), tostring(victimName), tostring(LocalPlayer.Name)
    ))
    local lc = getLocalChar()
    local myName = LocalPlayer.Name
    if victimName == myName or (lc and victimName == lc.Name) then
        state.parries = state.parries + 1
        log(string.format("PERFECT BLOCK / PARRY! (atacante: %s)", tostring(attackerName)))
    end
end

local function onNetEvent(eventName, ...)
    if eventName == "M1Windup" then
        local charModel, animId, serverStart, hitTime, windup, speed = ...
        cvhubRecordLatency(state, serverStart, serverNow())
        state.diagM1Count = (state.diagM1Count or 0) + 1
        if state.diagM1Count <= 3 or (state.diagM1Count % 25) == 0 then
            cvhubDiag(state, CONFIG.Debug, string.format(
                "EVT M1Windup name=%s lag=%.3f measuredLat=%s samples=%s",
                tostring(charModel and charModel.Name), serverNow() - (tonumber(serverStart) or serverNow()),
                tostring(state.measuredLatency), tostring(state.latencySamples and #state.latencySamples or 0)
            ))
        end
        local lcNow = getLocalChar()
        if lcNow and charModel == lcNow then
            -- M1Windup do nosso próprio personagem: serve para confirmar que o
            -- servidor aceitou o swing e anunciou para todos (AP Breaker).
            state.selfM1Windups = (state.selfM1Windups or 0) + 1
            state.lastSelfWindupAt = os.clock()
        else
            handleM1Windup(charModel, animId, serverStart, hitTime, windup, speed)
        end

    elseif eventName == "StyleCritWindup" then
        local name, preSpeed, postSpeed, remapClip = ...
        handleCritWindup(name, preSpeed, postSpeed, remapClip)

    elseif eventName == "M2Hit" or eventName == "M2Blocked" or eventName == "M2GuardBroken" then
        local attackerName, victimName = ...
        if state.rTurn and type(state.rTurn.noteSelfHit) == "function" then
            state.rTurn.noteSelfHit(attackerName, victimName)
        end

    elseif eventName == "M1PerfectBlocked" or eventName == "M2PerfectBlocked" then
        local attackerName, victimName = ...
        onPerfectBlocked(attackerName, victimName)

    elseif eventName == "CombatPairCosmetic" then
        local cosmeticName, attackerName, defenderName = ...
        if cosmeticName == "M1PerfectBlocked" or cosmeticName == "M2PerfectBlocked" then
            onPerfectBlocked(attackerName, defenderName)
        end

    end
end

track(BroadcastURE.OnClientEvent:Connect(function(...)
    pcall(onNetEvent, ...)
end))
track(ClientRemote.OnClientEvent:Connect(function(...)
    pcall(onNetEvent, ...)
end))

