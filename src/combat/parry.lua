-- ========================= BLOCK (PARRY) ===========================
local function releaseBlock(reason)
    if not state.heldBlock then
        return
    end
    state.heldBlock = false
    state.blockReleaseAt = 0
    if Block then
        local ok, err = pcall(Block.Unblock)
        if not ok then
            log("[Gakuran AC] Block.Unblock erro:", err)
        elseif reason then
            log("Unblock (" .. tostring(reason) .. ")")
        end
    end
end

local function pressBlock(kind, releaseAt, attacker)
    if not Block or not CONFIG.AutoParry then
        return false
    end

    local char = getLocalChar()
    if not char or not canUseCombat(char) then
        return false
    end
    if not state.heldBlock and char:GetAttribute("Blocking") == true then
        -- Já existe um bloqueio ativo (provavelmente o jogador segurando F).
        -- Não mexemos nele para não atrapalhar o input manual.
        return false
    end

    if attacker and state.blatantTurn then
        pcall(state.blatantTurn.start, attacker)
    end
    local ok, err = pcall(Block.Block)
    if not ok then
        log("[Gakuran AC] Block.Block erro:", err)
        return false
    end
    -- Block.Block() retorna sem erro quando BlockCooldown esta ativo. Nesse
    -- caso devolvemos false para o heartbeat tentar de novo no proximo frame
    -- (importante em multi-hits: o 2o hit pode cair ~0.4s depois do 1o).
    if char:GetAttribute("BlockCooldown") == true then
        cvhubDiag(state, CONFIG.Debug, string.format(
            "BLOCK_REFUSED kind=%s cooldown=%s blocking=%s stunned=%s parryBuf=%s guardBroken=%s",
            tostring(kind), tostring(char:GetAttribute("BlockCooldown")),
            tostring(char:GetAttribute("Blocking")), tostring(char:GetAttribute("Stunned")),
            tostring(char:GetAttribute("ParryBuffered")), tostring(char:GetAttribute("GuardBroken"))
        ))
        return false
    end

    -- Mantem o mesmo "credito" de input que o CombatInputReplication do jogo grava.
    local credit = rawget(_G, "__GakuranAcCombatInputCreditAt")
    if type(credit) ~= "table" then
        credit = {}
        rawset(_G, "__GakuranAcCombatInputCreditAt", credit)
    end
    credit["Block.Activated"] = (type(tick) == "function") and tick() or os.clock()

    local now = serverNow()
    state.heldBlock = true
    state.blockStartedAt = now
    state.blockReleaseAt = releaseAt or (now + 0.3)
    cvhubDiag(state, CONFIG.Debug, string.format(
        "BLOCK_PRESS kind=%s now=%.3f blockingAttr=%s equip=%s guard=%s parryDisabled=%s",
        tostring(kind), now, tostring(char:GetAttribute("Blocking")), tostring(char:GetAttribute("Equip")),
        tostring(char:GetAttribute("GuardBroken")), tostring(char:GetAttribute("ParryWindowDisabled"))
    ))
    -- Obs.: o próprio Block.lua, depois de min(ping*2+0.2, 0.7)s, limpa o
    -- atributo "Blocking" sozinho se o servidor não confirmar (BlockAck).
    -- Não precisamos de verificação extra aqui; apenas seguramos até
    -- blockReleaseAt e então chamamos Block.Unblock().
    return true
end

local function addHit(hitTime, tail, kind, src, fallback, fov, combo)
    if type(hitTime) ~= "number" or hitTime ~= hitTime then
        return
    end

    local now = serverNow()
    if hitTime < now - 0.05 then
        return -- golpe já passou
    end
    if hitTime > now + 2.5 then
        return -- longe demais (lixo/outro contexto)
    end

    -- Remove hit de fallback do mesmo personagem (o broadcast é mais preciso)
    if not fallback and src then
        for i = #state.hits, 1, -1 do
            local h = state.hits[i]
            if h.fallback and h.src == src then
                table.remove(state.hits, i)
            end
        end
    end

    -- Dedupe (mesmo tipo e mesmo instante)
    for _, h in ipairs(state.hits) do
        if h.kind == kind and math.abs(h.t - hitTime) < 0.02 then
            return
        end
    end

    local missChance = math.clamp(tonumber(CONFIG.ParryMissChance) or 0, 0, 100)
    state.hits[#state.hits + 1] = {
        t = hitTime,
        tail = math.max(0.02, tail or msToSec(CONFIG.BlockHoldAfterHitMs)),
        kind = kind or "?",
        src = src,
        fallback = fallback and true or false,
        fov = (type(fov) == "number") and fov or CONFIG.ParryFOV,
        combo = combo,
        miss = (missChance > 0) and (math.random() * 100 < missChance) or false,
    }
end

