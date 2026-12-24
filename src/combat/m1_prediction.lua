-- ===================== HITBOX DO GOLPE ==============================
-- Mesma conta do jogo: caixa do M1.lua (tamanho e distância pela altura, alcance do
-- Balance1219, passo do estilo) contra o corpo do BodyShape (raio de 2,25 studs).
-- A folga foi medida em lutas do servidor (23/12): dos socos que acertaram, a caixa seca
-- pega 75%, com 2 studs 90%, com 3 studs 94%. O resto é lag do outro: ver state.tune.widen.
local cvhubHitbox = {
    BODY_RADIUS = 2.25,        -- BodyShape.Touches: 5.0625 = 2.25²
    M1_MARGIN = 3,
    CRIT_MARGIN = 4,           -- crit tem investida e tamanho por estilo
    CRIT_BACK = 6,             -- crit em área também pega do lado e atrás
    SPEED_MAX = 60,            -- acima disso é teleporte ou tranco da rede
}

-- Tudo que muda por golpe, lido uma vez quando ele começa.
-- reachSeen = maior distância em que esse golpe já acertou alguém (auto tune), ou nil.
function cvhubHitbox.shape(kind, style, configKey, combo, attacker, CC, CU, balance, reachSeen)
    local function call(fn, default, ...)
        if type(fn) ~= "function" then
            return default
        end
        local ok, v = pcall(fn, ...)
        return ok and type(v) == "number" and v == v and v or default
    end
    CC, CU = CC or {}, CU or {}
    local crit = kind == "Crit"
    local height = call(CU.GetCharacterHeight, nil, attacker)
    local sizeMul = call(CU.GetHitboxSizeMultiplier, 1, height)
    local reach = crit and 1 or call(balance and balance.M1Reach, 1, style, combo or 1)
    local offset = call(CC.GetStyleHitboxForwardOffset, crit and 3 or 4, crit and configKey or style, crit and "M2" or "M1")
        * call(CU.GetHitboxOffsetMultiplier, 1, height) * reach
    local size = Vector3.new(4 * sizeMul, 4 * sizeMul, 4 * sizeMul * reach)
    if type(CU.ExtendMeleeHitbox) == "function" then
        local ok, s, o = pcall(CU.ExtendMeleeHitbox, attacker, size, offset)
        if ok and typeof(s) == "Vector3" and type(o) == "number" then
            size, offset = s, o
        end
    end
    local step
    if crit then
        step = call(CC.GetStyleM2StepForwardStuds, 0, configKey)
    else
        step = call(CC.GetStyleM1StepForwardStuds, 0, style, combo or 1)
    end
    local front = offset + size.Z / 2 + step
    if crit then   -- o tamanho da caixa do crit fica no servidor: usa o que já foi visto acertar
        front = math.max(front, cvhubHitbox.CRIT_BACK, (reachSeen or 0) - cvhubHitbox.BODY_RADIUS)
    end
    return {
        halfX = size.X / 2,
        halfY = size.Y / 2,
        front = front,
        back = math.min(1, offset - size.Z / 2),   -- o jogo estica a caixa até encostar no corpo
        height = height,
    }
end

-- Quanto falta (studs) pra caixa encostar em mim. <= 0 = encosta.
-- x/y/z = eu no espaço do atacante (z = pra frente dele).
function cvhubHitbox.gap(shape, x, y, z, bodyY)
    local dx = math.max(math.abs(x) - shape.halfX, 0)
    local dz = math.max(shape.back - z, z - shape.front, 0)
    local dy = math.max(y - bodyY * 1.5 - shape.halfY, -(y + bodyY * 1.1) - shape.halfY, 0)
    return math.max(math.sqrt(dx * dx + dz * dz) - cvhubHitbox.BODY_RADIUS, dy)
end

-- Velocidade medida pela posição: a AssemblyLinearVelocity dos outros chega zerada.
function cvhubHitbox.track(pose, now, pos)
    local dt = pose.t and (now - pose.t) or math.huge
    if dt > 0.4 then
        pose.t, pose.p, pose.vel = now, pos, Vector3.new(0, 0, 0)
    elseif dt >= 0.08 then
        local v = (pos - pose.p) / dt
        pose.vel = v.Magnitude <= cvhubHitbox.SPEED_MAX and v or Vector3.new(0, 0, 0)
        pose.t, pose.p = now, pos
    end
end

-- O golpe pega em mim? hit = { kind, shape, facedMe }; lead = segundos até ele sair.
-- Devolve: pega?, quanto faltou (studs), distância, se a caixa em si (com o ângulo) pegou.
function cvhubHitbox.check(hit, aRoot, aVel, myRoot, myVel, lead, latency, margin)
    lead = math.clamp(lead, 0, 0.35)
    -- O que eu vejo dele já é velho (latência) e o M1 sai 0.1 s à frente do movimento.
    local shift = aVel * (lead + latency + 0.1) - myVel * math.max(0, lead - latency)
    local delta = (myRoot.Position + myRoot.CFrame.LookVector * 0.6) - aRoot.Position
    local cf = aRoot.CFrame
    local bodyY = myRoot.Size.Y
    local best, bestBox = math.huge, math.huge
    for _, d in ipairs({ delta, delta - shift }) do   -- parado onde está ou seguindo o movimento
        local x, y, z = d:Dot(cf.RightVector), d.Y, d:Dot(cf.LookVector)
        local gap = cvhubHitbox.gap(hit.shape, x, y, z, bodyY)
        bestBox = math.min(bestBox, gap)
        if hit.kind == "Crit" or hit.facedMe then
            -- Já esteve virado pra mim neste golpe (pode girar de novo) ou é crit em área:
            -- vale a distância, não o ângulo.
            local flat = math.sqrt(x * x + z * z)
            local dy = cvhubHitbox.gap(hit.shape, 0, y, hit.shape.front, bodyY)
            gap = math.min(gap, math.max(flat - hit.shape.front - cvhubHitbox.BODY_RADIUS, dy))
        end
        best = math.min(best, gap)
    end
    local flat = Vector3.new(delta.X, 0, delta.Z).Magnitude
    return best <= margin, best - margin, flat, bestBox <= margin
end
