-- ====================== LOOP PRINCIPAL =============================
local function onHeartbeat()
    local now = serverNow()

    if CONFIG.Debug then
        local lcDiag = LocalPlayer.Character
        if lcDiag then
            local prev = state.diagLocalAttrs
            if not prev then
                prev = {}
                state.diagLocalAttrs = prev
            end
            for i = 1, #CVHUB_DIAG_ATTRS do
                local k = CVHUB_DIAG_ATTRS[i]
                local v = lcDiag:GetAttribute(k)
                if v ~= prev[k] then
                    prev[k] = v
                    cvhubDiag(state, true, string.format("ATTR %s=%s", k, tostring(v)))
                end
            end
        end
    end

    -- Verifica se a última tentativa de counter realmente iniciou o M2
    if state.counterVerifyAt and os.clock() >= state.counterVerifyAt then
        verifyCounterAttempt()
    end

    -- Counter pendente
    if state.pendingCounterAt and os.clock() >= state.pendingCounterAt then
        tryFireCounter()
    end

    -- AP BREAKER roda independente do Auto Parry/Auto Counter
    pcall(updateAPBreaker)

    if not CONFIG.AutoParry or not Block then
        if state.heldBlock then
            releaseBlock("parry-off")
        end
        return
    end

    local char = getLocalChar()
    if not char then
        state.hits = {}
        state.heldBlock = false
        state.blockReleaseAt = 0
        return
    end

    -- Limpa hits cujo tempo de bloqueio já venceu
    for i = #state.hits, 1, -1 do
        local h = state.hits[i]
        if h.t + h.tail < now then
            table.remove(state.hits, i)
        end
    end
    if #state.hits > 1 then
        table.sort(state.hits, function(a, b)
            return a.t < b.t
        end)
    end

    if #state.hits == 0 then
        if state.heldBlock and now >= state.blockReleaseAt then
            releaseBlock("done")
        end
        return
    end

    local cur = state.hits[1]
    if cur.miss then
        -- Miss chance: esse golpe foi sorteado para NÃO levar parry.
        if CONFIG.Debug then
            log(string.format("Parry ignorado (Miss chance) | %s de %s", tostring(cur.kind), tostring(cur.src and cur.src.Name)))
        end
        table.remove(state.hits, 1)
        if state.heldBlock and now >= state.blockReleaseAt then
            releaseBlock("done")
        end
        return
    end
    -- O Block.lua envia o timestamp de servidor do cliente junto com o
    -- Activated. Disparar ~cvhubPressLead(CONFIG) antes do golpe mantem o
    -- timestamp dentro da janela de perfect block (0.125s), mesmo com ping.
    local pressLead = cvhubPressLead(CONFIG)
    local pressAt = cur.t - pressLead

    if state.heldBlock then
        -- "Idade" do bloqueio (timestamp de servidor enviado pelo Block.lua)
        -- no momento em que o golpe chega.
        local age = cur.t - state.blockStartedAt
        if age >= -0.03 and age <= 0.118 then
            -- Coberto pela janela de perfect block aberta pelo nosso Block()?
            -- Só estende o tempo de segurar o block.
            if cur.t + cur.tail > state.blockReleaseAt then
                state.blockReleaseAt = cur.t + cur.tail
            end
            table.remove(state.hits, 1)
        elseif (cur.t - now) > (pressLead + 0.05) then
            -- Dá tempo de soltar e apertar de novo na hora certa
            releaseBlock("re-press")
        else
            -- Muito em cima da hora: mantém o block (bloqueio normal) e marca como tratado
            if cur.t + cur.tail > state.blockReleaseAt then
                state.blockReleaseAt = cur.t + cur.tail
            end
            table.remove(state.hits, 1)
        end

        if state.heldBlock and now >= state.blockReleaseAt then
            releaseBlock("done")
        end
    else
        if now >= pressAt then
            -- SISTEMA DE RANGE/FOV: para M1 revalida distância e FOV antes do Block().
            -- Para Crit (M2) só confirma que o agressor ainda existe/está vivo:
            -- o crit tem dash/lunge e um windup longo, então o inimigo pode
            -- terminar longe/atrás de você na hora do block e ainda assim o
            -- golpe acertar. Range e FOV do crit já foram checados no início dele.
            local inRange = true
            local cancelReason = nil
            if CONFIG.RangeCheckAtPress and cur.src then
                local okSrc, dist = pcall(getDistance, cur.src, char)
                local aliveOk, alive = pcall(isAlive, cur.src)
                local valid = okSrc and dist ~= nil and aliveOk and alive and cur.src.Parent ~= nil
                if not valid then
                    inRange = false
                    cancelReason = "não está mais válido"
                elseif cur.kind ~= "Crit" then
                    if dist > CONFIG.ParryRange then
                        inRange = false
                        cancelReason = string.format("fora do alcance (%.1f > %.1f)", dist, CONFIG.ParryRange)
                    else
                        -- FOV do Auto Parry: se o agressor saiu do campo de visão, não prende o block
                        local hitFOV = (type(cur.fov) == "number") and cur.fov or CONFIG.ParryFOV
                        if hitFOV < 359.5 and not isInFOV(cur.src, hitFOV) and CONFIG.LokSpeedBlatant ~= true then
                            inRange = false
                            cancelReason = string.format("fora do FOV (%d graus)", math.floor(hitFOV + 0.5))
                        end
                    end
                else
                    -- Crit com Lok Speed: revalida o FOV no press (a câmera foi
                    -- puxada durante o windup pra colocar o atacante no FOV).
                    if (tonumber(CONFIG.LokSpeed) or 0) > 0 then
                        local hitFOV = (type(cur.fov) == "number") and cur.fov or CONFIG.ParryFOV
                        if hitFOV < 359.5 and not isInFOV(cur.src, hitFOV) and CONFIG.LokSpeedBlatant ~= true then
                            inRange = false
                            cancelReason = string.format("fora do FOV (%d graus)", math.floor(hitFOV + 0.5))
                        end
                    end
                end
            end
            local facingStrictDot = nil
            if (tonumber(CONFIG.FacingStrictness) or 0) > 0 then
                facingStrictDot = math.clamp(CONFIG.FacingStrictness / 100, 0, 0.999)
            end
            if inRange and CONFIG.OnlyFacingMe and cur.kind == "M1" and cur.src then
                local willHit, whyHit = cvhubM1WouldHit(
                    cur.src, char, getStyleKey(cur.src), cur.combo,
                    cur.t, now, getCombatConfig, getCombatUtils, facingStrictDot
                )
                if not willHit then
                    inRange = false
                    cancelReason = "Only Facing Me: " .. tostring(whyHit)
                    cvhubDiag(state, CONFIG.Debug, string.format(
                        "ONLYFACINGME M1 cancel src=%s combo=%s style=%s reason=%s hitIn=%.3f",
                        cur.src.Name, tostring(cur.combo), tostring(getStyleKey(cur.src)),
                        tostring(whyHit), cur.t - now
                    ))
                end
            end
            if inRange and cur.src then
                local facingOk, facingWhy = cvhubFacingStrictCheck(cur.src, char)
                if not facingOk then
                    inRange = false
                    cancelReason = "Facing Strictness: " .. tostring(facingWhy)
                    cvhubDiag(state, CONFIG.Debug, string.format(
                        "FACINGSTRICT cancel src=%s kind=%s style=%s %s hitIn=%.3f",
                        cur.src.Name, tostring(cur.kind), tostring(getStyleKey(cur.src)),
                        tostring(facingWhy), cur.t - now
                    ))
                end
            end
            if not inRange then
                if CONFIG.Debug then
                    log(string.format("Block cancelado: agressor %s (%s)", tostring(cancelReason or "fora do alcance"), tostring(cur.kind)))
                end
                table.remove(state.hits, 1)
            else
                local releaseAt = now + 0.05
                if cur.t + cur.tail > releaseAt then
                    releaseAt = cur.t + cur.tail
                end
                if pressBlock(cur.kind, releaseAt, cur.src) and state.heldBlock then
                    if cur.t + cur.tail > state.blockReleaseAt then
                        state.blockReleaseAt = cur.t + cur.tail
                    end
                    cvhubDiag(state, CONFIG.Debug, string.format(
                        "PRESS kind=%s now=%.3f hitAt=%.3f hitIn=%.3f pressLead=%.3f lat=%.3f",
                        tostring(cur.kind), now, cur.t, cur.t - now, pressLead, cvhubLatency(state, getPing)
                    ))
                    if CONFIG.Debug then
                        log(string.format("Block() para %s | hit em %.3fs", cur.kind, cur.t - now))
                    end
                    table.remove(state.hits, 1)
                elseif now > cur.t + 0.04 then
                    -- Não deu para prensar (sem Equip, cooldown, etc.)
                    table.remove(state.hits, 1)
                end
            end
        end
    end
end

track(RunService.Heartbeat:Connect(function()
    pcall(onHeartbeat)
end))

