-- ====================== EVENTOS DE REDE ============================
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
            state.broadcasts = (state.broadcasts or 0) + 1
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
        onHitResult(eventName, ...)

    elseif eventName == "CombatPairCosmetic" then
        local cosmeticName, attackerName, defenderName, id = ...
        if type(cosmeticName) == "string" then
            onHitResult(cosmeticName, attackerName, defenderName, id)
        end

    elseif eventName == "StopCombatSounds" then
        onSwingStopped((...))

    elseif type(eventName) == "string" then
        onHitResult(eventName, ...)   -- M1Hit, M1Blocked, M1PerfectBlocked... o resto ele ignora
    end
end

track(BroadcastURE.OnClientEvent:Connect(function(...)
    pcall(onNetEvent, ...)
end))
track(ClientRemote.OnClientEvent:Connect(function(...)
    pcall(onNetEvent, ...)
end))

