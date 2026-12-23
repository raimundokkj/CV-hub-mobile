-- ===================== LOK SPEED BLATANTE (GIRA O PERSONAGEM) ========
-- Na hora do hit (quando o Auto Parry prensa o Block), se o agressor
-- estiver FORA do FOV do Auto Parry, gira o PERSONAGEM (HRP) na direção
-- dele com velocidade máxima configurável (CONFIG.LokSpeedBlatantSpeed em
-- graus/s, aplicada por frame com dt, nunca instantânea). Não mexe na câmera.
state.blatantTurn = (function()
    local BIND = "GakuranAutoCombat_LokBlatant"
    local active = nil

    local function wrap(a)
        return (a + math.pi) % (2 * math.pi) - math.pi
    end
    local function stop()
        local s = active
        if not s then
            return
        end
        active = nil
        pcall(function()
            RunService:UnbindFromRenderStep(BIND)
        end)
        if s.hum and s.hum.Parent and s.prevAutoRotate ~= nil then
            pcall(function()
                if s.hum.AutoRotate == false then
                    s.hum.AutoRotate = s.prevAutoRotate
                end
            end)
        end
    end

    local function start(attacker)
        if CONFIG.LokSpeedBlatant ~= true then
            return
        end
        local speed = math.clamp(tonumber(CONFIG.LokSpeedBlatantSpeed) or 540, 0, 2880)
        if speed <= 0 or not attacker then
            return
        end
        local char = getLocalChar()
        if not char or char == attacker then
            return
        end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then
            return
        end
        -- Só vira se o agressor estiver FORA do FOV do Auto Parry.
        if isInFOV(attacker, CONFIG.ParryFOV) then
            return
        end
        stop()
        local hum = char:FindFirstChildOfClass("Humanoid")
        local s = {
            char = char,
            hum = hum,
            target = attacker,
            untilAt = os.clock() + 0.7,
            yaw = math.atan2(-hrp.CFrame.LookVector.X, -hrp.CFrame.LookVector.Z),
            prevAutoRotate = nil,
        }
        if hum then
            s.prevAutoRotate = hum.AutoRotate
            pcall(function()
                hum.AutoRotate = false
            end)
        end
        active = s
        local function step(dt)
            local cur = active
            if not cur then
                return
            end
            local c = getLocalChar()
            local hrp2 = c and c:FindFirstChild("HumanoidRootPart")
            local t = cur.target
            local thum = t and t:FindFirstChildOfClass("Humanoid")
            if not hrp2 or c ~= cur.char or not t or not t.Parent or not thum
                or thum.Health <= 0 or os.clock() >= cur.untilAt then
                stop()
                return
            end
            local thrp = t:FindFirstChild("HumanoidRootPart")
            if not thrp then
                stop()
                return
            end
            local to = Vector3.new(thrp.Position.X - hrp2.Position.X, 0, thrp.Position.Z - hrp2.Position.Z)
            if to.Magnitude < 1e-3 then
                stop()
                return
            end
            local targetYaw = math.atan2(-to.X, -to.Z)
            local diff = wrap(targetYaw - cur.yaw)
            if math.abs(diff) < 0.015 then
                stop()
                return
            end
            local maxStep = math.rad(speed) * math.clamp(dt or 0.016, 0.001, 0.05)
            cur.yaw = cur.yaw + math.clamp(diff, -maxStep, maxStep)
            hrp2.CFrame = CFrame.new(hrp2.Position) * CFrame.Angles(0, cur.yaw, 0)
            pcall(function()
                hrp2.AssemblyAngularVelocity = Vector3.zero
            end)
            if cur.hum and cur.hum.AutoRotate == true then
                pcall(function()
                    cur.hum.AutoRotate = false
                end)
            end
        end
        pcall(function()
            RunService:UnbindFromRenderStep(BIND)
        end)
        RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, function(dt)
            pcall(step, dt)
        end)
    end

    return { start = start, stop = stop }
end)()

