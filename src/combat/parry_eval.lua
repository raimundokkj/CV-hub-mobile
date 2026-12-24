-- ================= ESSE GOLPE PEGA EM MIM? ==========================
-- Roda todo quadro pra cada golpe que está pra sair. Devolve a hora do contato (servidor)
-- ou nil + o motivo. Nada aqui é definitivo: se ele virar ou chegar perto, passa a valer.
local LONG_WINDOW = 0.3     -- hitbox aberta mais que isso = golpe que viaja (voadora do dragon)
local TIGHT_MARGIN = 0.5
local BROADCASTS_TO_TRUST = 5

-- Medido em 23/12: de 50 golpes com o atacante em stun antes do impacto, nenhum acertou.
local function wasCancelled(h)
    return h.stopped or h.src:GetAttribute("Stunned") == true or h.src:GetAttribute("Ragdoll") == true
end

local function evaluateHit(h, now, char, latency)
    local src = h.src
    if not src.Parent or not isAlive(src) then
        return nil, "ele saiu ou morreu"
    end
    if wasCancelled(h) then
        return nil, "golpe cancelado: ele tomou stun"
    end
    if h.fallback and h.kind == "M1" and (state.broadcasts or 0) >= BROADCASTS_TO_TRUST
        and Players:GetPlayerFromCharacter(src) then   -- NPC pode não ter aviso
        return nil, "animação falsa: o servidor não anunciou o golpe"
    end
    if CONFIG.RangeCheckAtPress and h.kind == "M1" then
        local dist = getDistance(src, char)
        if dist and dist > CONFIG.ParryRange then
            return nil, string.format("saiu do alcance: %.0f studs", dist)
        end
    end
    if CONFIG.RangeCheckAtPress and (h.kind == "M1" or (tonumber(CONFIG.LokSpeed) or 0) > 0)
        and CONFIG.LokSpeedBlatant ~= true and not isInFOV(src, CONFIG.ParryFOV) then
        return nil, string.format("fora do FOV de %d graus", math.floor(CONFIG.ParryFOV + 0.5))
    end
    local facing, facingWhy = cvhubFacingStrictCheck(src, char)
    if not facing then
        return nil, "Facing Strictness: ele não tava virado pra ti (" .. facingWhy .. ")"
    end

    local first = math.max(h.t, now)
    local aRoot, myRoot = getHRP(src), getHRP(char)
    if not CONFIG.HitboxCheck or not aRoot or not myRoot then
        return first
    end
    local pose = state.poses[src]
    local vel = pose and pose.vel or Vector3.new(0, 0, 0)
    local myVel = myRoot.AssemblyLinearVelocity
    local margin = (h.kind == "Crit" and cvhubHitbox.CRIT_MARGIN or cvhubHitbox.M1_MARGIN) + state.tune.widen(h.name)
    local travels = h.dur > LONG_WINDOW
    local contact, missing, dist = nil, nil, nil
    local t = first
    repeat
        local inside, gap, flat, faced = cvhubHitbox.check(h, aRoot, vel, myRoot, myVel, t - now, latency, margin)
        h.facedMe = h.facedMe or faced
        if t == first then
            missing, dist = gap, flat
        end
        if inside then
            contact = contact or t
            -- Golpe que viaja: a hora é a de quando ele encosta, não a da folga.
            if not travels or gap + margin <= TIGHT_MARGIN then
                contact = t
                break
            end
        end
        t = t + 0.05
    until t > h.t + h.dur
    h.outside = contact == nil
    if contact then
        return contact
    end
    return nil, string.format("fora da hitbox: %.1f studs, faltou %.1f", dist, missing)
end
