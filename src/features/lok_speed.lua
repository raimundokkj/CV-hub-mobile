-- ===================== LOK SPEED (CÂMERA NO FOV DO PARRY) ============
-- Só puxa a câmera quando um inimigo está PRESTES A BATER (telegrafo de
-- M1Windup / StyleCritWindup / fallback do crit) e ele está FORA do FOV do
-- Auto Parry (mesma referência do isInFOV: direção horizontal da câmera).
-- Puxa suave no eixo Y (mantém pitch/roll/posição) até ele entrar no FOV;
-- dentro do FOV não interfere. Prioriza o atacante válido mais próximo.
-- Slider 0..20 (CONFIG.LokSpeed): 0 = desligado; 20 = velocidade máxima.
-- Humanize (CONFIG.LokSpeedHumanize): rampa de aceleração/frenagem suave.
state.lokSpeed = (function()
    local BIND = "GakuranAutoCombat_LokSpeed"
    local attacks = {}
    local cur = { target = nil, vel = 0, lastStep = nil, speedVar = 1 }

    local function wrap(a)
        return (a + math.pi) % (2 * math.pi) - math.pi
    end
    local function isValidEnemy(m, localChar)
        if not m or m == localChar or not m:IsA("Model") then
            return false
        end
        if not m.Parent or not m:IsDescendantOf(Workspace) then
            return false
        end
        local hum = m:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then
            return false
        end
        if m:GetAttribute("Ragdoll") == true or m:GetAttribute("Downed") == true then
            return false
        end
        return m:FindFirstChild("HumanoidRootPart") ~= nil
    end

    -- Chamado nos telegrafos de golpe: o inimigo "vai bater".
    local function onAttack(model)
        local speed = math.clamp(tonumber(CONFIG.LokSpeed) or 0, 0, 100)
        if speed <= 0 or not model then
            return
        end
        local lc = getLocalChar()
        if not isValidEnemy(model, lc) then
            return
        end
        local hrp = lc and lc:FindFirstChild("HumanoidRootPart")
        local ehrp = model:FindFirstChild("HumanoidRootPart")
        if not hrp or not ehrp then
            return
        end
        -- Só se o atacante estiver dentro do alcance configurado do Lok
        -- Speed (evita puxar a câmera pra luta de outros jogadores longe).
        local maxDist = math.clamp(tonumber(CONFIG.LokSpeedRange) or 45, 5, 200)
        if (ehrp.Position - hrp.Position).Magnitude > maxDist then
            return
        end
        local now = os.clock()
        attacks[model] = now + 1.0
        cur.speedVar = 0.9 + math.random() * 0.2
    end

    local function pickTarget(char, myPos, now)
        local best, bestD = nil, math.huge
        local maxDist = math.clamp(tonumber(CONFIG.LokSpeedRange) or 45, 5, 200)
        for m, exp in pairs(attacks) do
            if exp < now or not isValidEnemy(m, char) then
                attacks[m] = nil
            else
                local hrp = m:FindFirstChild("HumanoidRootPart")
                local d = (hrp.Position - myPos).Magnitude
                if d > maxDist then
                    attacks[m] = nil
                elseif d < bestD then
                    best, bestD = m, d
                end
            end
        end
        return best
    end

    local function step()
        local speed = math.clamp(tonumber(CONFIG.LokSpeed) or 0, 0, 100)
        if speed <= 0 then
            if next(attacks) ~= nil then
                attacks = {}
            end
            cur.vel = 0
            cur.target = nil
            return
        end

        local char = getLocalChar()
        if not char then
            return
        end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local cam = Workspace.CurrentCamera
        if not hrp or not cam then
            return
        end
        local now = os.clock()
        local enemy = pickTarget(char, hrp.Position, now)
        cur.target = enemy
        if not enemy then
            cur.vel = 0
            return
        end
        -- Mesma checagem do Auto Parry (isInFOV -> getFovFrame usa a direção
        -- horizontal da câmera). Já dentro do FOV: não interfere.
        if isInFOV(enemy, CONFIG.ParryFOV) then
            attacks[enemy] = nil
            cur.vel = 0
            return
        end
        local ehrp = enemy:FindFirstChild("HumanoidRootPart")
        if not ehrp then
            return
        end
        local camPos = cam.CFrame.Position
        local to = Vector3.new(ehrp.Position.X - camPos.X, 0, ehrp.Position.Z - camPos.Z)
        if to.Magnitude < 0.05 then
            return
        end
        local look = cam.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        if flat.Magnitude < 1e-3 then
            return
        end
        local curYaw = math.atan2(-flat.X, -flat.Z)
        local toYaw = math.atan2(-to.X, -to.Z)
        local diff = wrap(toYaw - curYaw)
        if math.abs(diff) < 0.002 then
            cur.vel = 0
            return
        end
        local dt = math.clamp(now - (cur.lastStep or (now - 0.016)), 0.001, 0.05)
        cur.lastStep = now
        -- 1..100: ~0.6 rad/s (~35°/s) no 1, ~5.4 rad/s (~310°/s) no 20
        -- (mesma sensação de antes) e até ~25 rad/s (~1430°/s) no 100.
        local rate = (0.35 + (speed / 100) * 24.65) * cur.speedVar
        local maxStep
        if CONFIG.LokSpeedHumanize ~= false then
            -- Humanize: acelera suave (rampa tau), freia ao chegar perto do
            -- FOV e varia levemente a velocidade por telegrafo.
            local targetVel = rate * math.clamp(math.abs(diff) / 0.35, 0.25, 1)
            local tau = 0.10
            cur.vel = cur.vel + (targetVel - cur.vel) * math.clamp(dt / tau, 0, 1)
            maxStep = cur.vel * dt
        else
            cur.vel = 0
            maxStep = rate * dt
        end
        local stepA = math.clamp(diff, -maxStep, maxStep)
        cam.CFrame = CFrame.new(camPos) * CFrame.Angles(0, stepA, 0) * (cam.CFrame - camPos)
    end

    pcall(function()
        RunService:UnbindFromRenderStep(BIND)
    end)
    RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, function(dt)
        pcall(step, dt)
    end)
    return {
        onAttack = onAttack,
        stop = function()
            pcall(function()
                RunService:UnbindFromRenderStep(BIND)
            end)
        end,
    }
end)()

