-- ========================= BLOCK (PARRY) ===========================
local function releaseBlock(reason)
    if not state.heldBlock then
        return
    end
    state.heldBlock = false
    state.guard = nil
    if Block then
        local ok, err = pcall(Block.Unblock)
        if not ok then
            log("[Gakuran AC] Block.Unblock erro:", err)
        elseif reason then
            cvhubDiag(state, CONFIG.Debug, "UNBLOCK " .. tostring(reason))
        end
    end
end

-- Levanta a guarda pro golpe. false = o jogo não deixa agora (o motivo fica em hit.why
-- e o loop tenta de novo no próximo quadro).
local function pressBlock(hit, now, char)
    local evasive = state.modEvasive
    if evasive == nil then
        evasive = safeRequirePath(ReplicatedStorage, { "CombatSystemClient", "Combat", "Base", "Evasive" }) or false
        state.modEvasive = evasive
    end
    local okDash, dashing = pcall(function()
        return evasive and evasive.IsDashActive()
    end)
    local mode, why = cvhubBlockGate(char, okDash and dashing == true)
    if not mode then
        hit.why, hit.heldUp = why, why
        return false
    end
    if now < (state.blockRetryAt or 0) then
        return false
    end

    if hit.src and state.blatantTurn then
        pcall(state.blatantTurn.start, hit.src)
    end
    local ok, err = pcall(Block.Block)
    if not ok or (mode == "normal" and char:GetAttribute("Blocking") ~= true) then
        -- Recusou por algo que só o Block.lua sabe (ex.: 2 s depois de quebrarem a guarda).
        -- O Unblock limpa a hora do aperto, senão a próxima tentativa iria com hora velha.
        pcall(Block.Unblock)
        state.blockRetryAt = now + 0.03
        hit.why = "o jogo recusou a guarda"
        hit.heldUp = hit.why
        cvhubDiag(state, CONFIG.Debug, "BLOCK_REFUSED mode=" .. mode .. " err=" .. tostring(not ok and err or nil))
        return false
    end

    -- Primeiro de tudo: se algo abaixo falhar, o loop ainda sabe que tem guarda pra soltar.
    state.heldBlock = true
    state.guard = { at = now, mode = mode, covers = {}, defended = false, idle = not char:GetAttribute("CantAnything") }

    -- Mantem o mesmo "credito" de input que o CombatInputReplication do jogo grava.
    local credit = rawget(_G, "__GakuranAcCombatInputCreditAt")
    if type(credit) ~= "table" then
        credit = {}
        rawset(_G, "__GakuranAcCombatInputCreditAt", credit)
    end
    credit["Block.Activated"] = (type(tick) == "function") and tick() or os.clock()
    cvhubDiag(state, CONFIG.Debug, string.format("BLOCK_PRESS %s de %s modo=%s hitEm=%.3f",
        hit.kind, tostring(hit.name), mode, hit.t - now))
    return true
end

-- A guarda é precisa agora (alta esperando golpe, ou prestes a subir)? O counter espera.
local function parryBusy(now)
    for _, h in ipairs(state.guard and state.guard.covers or {}) do
        if not h.result and now <= h.contact + 0.05 then
            return true
        end
    end
    local lead = state.tune.lead(cvhubLatency(state, getPing)) + 0.02
    for _, h in ipairs(state.hits) do
        if h.contact and not h.pressedAt and not h.why and not h.miss
            and now >= h.contact - lead and now <= h.contact + 0.05 then
            return true
        end
    end
    return false
end

-- Registra um golpe que está vindo. hit = { kind = "M1"|"Crit", src, key, t0 = hora prevista
-- no servidor, dur, shape, combo, index, count, fallback, skip = motivo pra ignorar,
-- far = longe demais até pro console }.
-- Todos ficam em state.incoming (pro console e pro auto tune); em state.hits só os que
-- podem levantar a guarda.
local function addHit(hit)
    local now = serverNow()
    if type(hit.t0) ~= "number" or hit.t0 ~= hit.t0 or hit.t0 < now - 0.15 or hit.t0 > now + 3 then
        return
    end
    local incoming = state.incoming
    for i = #incoming, 1, -1 do
        local h = incoming[i]
        if h.src == hit.src and h.kind == hit.kind and not h.result then
            local same = math.abs(h.t0 - hit.t0) < 0.02
            if same and h.fallback == hit.fallback then
                return
            elseif h.fallback and not hit.fallback and math.abs(h.t0 - hit.t0) < 0.6 then
                -- O aviso do servidor é mais preciso que o palpite pela animação/atributo.
                table.remove(incoming, i)
                for _, list in ipairs({ state.hits, state.skipped }) do
                    local at = table.find(list, h)
                    if at then
                        table.remove(list, at)
                    end
                end
            elseif hit.fallback and not h.fallback and math.abs(h.t0 - hit.t0) < 0.3 then
                return
            end
        end
    end

    hit.name = hit.src.Name
    hit.t = hit.t0 + state.tune.bias(hit.key)
    local missChance = math.clamp(tonumber(CONFIG.ParryMissChance) or 0, 0, 100)
    hit.miss = missChance > 0 and math.random() * 100 < missChance
    hit.why = hit.skip
    incoming[#incoming + 1] = hit
    if #incoming > 150 then
        table.remove(incoming, 1)
    end
    if not hit.skip then
        state.hits[#state.hits + 1] = hit
    elseif not hit.far then
        state.skipped[#state.skipped + 1] = hit   -- só pra aparecer no console quando passar
    end
end
