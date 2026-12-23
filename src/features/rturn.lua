-- ===================== VIRADA DO R (SÓ O PERSONAGEM) ================
-- Estilo LocalScript: ao apertar R, desliga Humanoid.AutoRotate e gira o
-- HumanoidRootPart no eixo Y com velocidade máxima TURN_SPEED (graus/s,
-- aplicada por frame com dt no RenderStepped, nunca instantâneo):
--   - vira SIDE_ANGLE graus para o lado do inimigo mais próximo;
--   - espera HIT_DELAY - RETURN_EARLY segundos;
--   - volta a encarar o inimigo recalculando o ângulo todo frame até o hit;
--   - no fim religa o AutoRotate.
-- Tuneis no topo do arquivo: TURN_SPEED, SIDE_ANGLE, HIT_DELAY, RETURN_EARLY.
state.rTurn = (function()
    local active = nil
    local conn = nil
    local statusText = "Virada R: aguardando R"

    local function wrap(a)
        return (a + math.pi) % (2 * math.pi) - math.pi
    end
    local function flatUnit(v)
        local f = Vector3.new(v.X, 0, v.Z)
        if f.Magnitude < 1e-4 then
            return nil
        end
        return f.Unit
    end
    local function nearestEnemy(char, myPos)
        local best, bestD = nil, math.huge
        local function consider(m)
            if not m or m == char or not m:IsA("Model") then
                return
            end
            local hum = m:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then
                return
            end
            local hrp = m:FindFirstChild("HumanoidRootPart")
            if not hrp then
                return
            end
            local d = (hrp.Position - myPos).Magnitude
            if d < bestD then
                best, bestD = m, d
            end
        end
        local plist = Players:GetPlayers()
        for i = 1, #plist do
            local plr = plist[i]
            if plr ~= LocalPlayer then
                consider(plr.Character)
            end
        end
        local ok, kids = pcall(function()
            return Workspace:GetChildren()
        end)
        if ok and type(kids) == "table" then
            for i = 1, #kids do
                local c = kids[i]
                if c:IsA("Model") then
                    consider(c)
                elseif c:IsA("Folder") and c.Name ~= "Camera" then
                    local ok2, subs = pcall(function()
                        return c:GetChildren()
                    end)
                    if ok2 and type(subs) == "table" then
                        for j = 1, #subs do
                            if subs[j]:IsA("Model") then
                                consider(subs[j])
                            end
                        end
                    end
                end
            end
        end
        return best, bestD
    end

    local function finish()
        local s = active
        if not s then
            return
        end
        active = nil
        if conn then
            pcall(function()
                RunService:UnbindFromRenderStep("GakuranAutoCombat_RTurn")
            end)
            conn = nil
        end
        if s.hum and s.hum.Parent then
            pcall(function()
                s.hum.AutoRotate = true
            end)
        end
    end

    local function start(char)
        if not RTURN_ENABLED then
            return
        end
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then
            return
        end
        finish()
        local styleKey = "basic"
        local okStyle, sk = pcall(getStyleKey, char)
        if okStyle and type(sk) == "string" then
            styleKey = sk
        end
        local hitDelayR = nil
        local firstHitR = nil
        local nextGapR = nil
        if type(cvhubCritTimingFromConfig) == "function" then
            local okW, w, spdW, durW, listW = pcall(cvhubCritTimingFromConfig, state, char, getStyleKey, getCombatConfig, getCombatUtils, safeRequirePath, ReplicatedStorage)
            if okW and type(w) == "number" and w > 0 then
                hitDelayR = w
                if string.lower(tostring(styleKey or "")) == "boxing" then
                    -- Boxe: o M2 tem mais de um toque. O retorno so comeca
                    -- depois do primeiro hit real (evento M2Hit); aqui so
                    -- estimamos o intervalo ate o proximo toque.
                    local firstHit = w
                    local gap = nil
                    if type(listW) == "table" and #listW >= 2 then
                        local second = tonumber(listW[2])
                        if second and second > firstHit then
                            gap = second - firstHit
                        end
                    end
                    if not gap then
                        -- Boxing V1 nao traz M2MultiHitDelays no config: o 2o
                        -- toque cai ~1 hitbox delay escalado depois do 1o.
                        local rawD = nil
                        local CC = getCombatConfig and getCombatConfig() or nil
                        if CC and type(CC.GetStyleM2HitboxDelay) == "function" then
                            local okD, d = pcall(CC.GetStyleM2HitboxDelay, "boxing")
                            if okD and type(d) == "number" and d > 0 then
                                rawD = d
                            end
                        end
                        gap = 0.442
                        local spd = math.max(0.05, tonumber(spdW) or 1)
                        if CC and type(CC.GetScaledHitboxDelay) == "function" then
                            local okG, g = pcall(CC.GetScaledHitboxDelay, rawD or 0.43, spd)
                            if okG and type(g) == "number" and g > 0 then
                                gap = g
                            elseif rawD then
                                gap = rawD / spd
                            end
                        elseif rawD then
                            gap = rawD / spd
                        end
                    end
                    if type(gap) == "number" and gap > 0 then
                        firstHitR = firstHit
                        nextGapR = gap
                        hitDelayR = firstHit + gap
                    end
                end
            end
        end
        if not hitDelayR then
            local styleDelays = { boxing = 0.442, karate = 0.500, ali = 0.542, taijutsu = 0.550, basic = 0.617, kyokushin = 0.650 }
            hitDelayR = styleDelays[styleKey] or math.max(0.02, tonumber(HIT_DELAY) or 0.45)
        end
        local clampedHit = math.clamp(hitDelayR, 0.08, 3.0)
        local clampedFirst = firstHitR and math.clamp(firstHitR, 0, clampedHit) or 0
        local boxGap = firstHitR and (tonumber(nextGapR) or math.max(0, clampedHit - clampedFirst)) or 0
        local s = {
            char = char,
            hum = hum,
            pressAt = os.clock(),
            yaw = math.atan2(-hrp.CFrame.LookVector.X, -hrp.CFrame.LookVector.Z),
            hitDelay = clampedHit,
            notBefore = clampedFirst,
            firstEst = clampedFirst,
            boxing = firstHitR ~= nil,
            boxGap = boxGap,
            hitSeen = false,
            enemy = nearestEnemy(char, hrp.Position),
        }
        hum.AutoRotate = false
        active = s
        statusText = string.format("Virada R: %.0f graus/s | volta %.0fms | lead %.0fms",
            tonumber(CONFIG.RTurnSpeed) or TURN_SPEED or 780,
            tonumber(CONFIG.RTurnBackTimeMs) or 130,
            tonumber(CONFIG.RTurnLeadMs) or 100)
        -- RenderStep na prioridade Last: roda DEPOIS do personagem/camera do
        -- jogo, entao a rotacao nao briga com o facing/anim do M2 (sem tremer).
        local stepFn = (function(dt)
            local cur = active
            if not cur then
                return
            end
            local c = getLocalChar()
            local hrp2 = c and c:FindFirstChild("HumanoidRootPart")
            if not hrp2 or c ~= cur.char or not cur.hum.Parent then
                finish()
                return
            end
            local myPos = hrp2.Position
            -- Mantem o inimigo travado no do aperto do R (evita trocar de
            -- alvo e tremer quando dois estao quase na mesma distancia);
            -- so reescolhe se ele morrer/sumir.
            local enemy = cur.enemy
            local ehum = enemy and enemy:FindFirstChildOfClass("Humanoid")
            if not enemy or not ehum or ehum.Health <= 0 or not enemy.Parent then
                enemy = nearestEnemy(c, myPos)
                cur.enemy = enemy
            end
            local ehrp = enemy and enemy:FindFirstChild("HumanoidRootPart")
            if not ehrp then
                finish()
                return
            end
            local to = flatUnit(ehrp.Position - myPos)
            if not to then
                finish()
                return
            end
            local enemyYaw = math.atan2(-to.X, -to.Z)
            local elapsed = os.clock() - cur.pressAt
            local dirSign = (CONFIG.RTurnSide == "esq") and -1 or 1
            local goal = enemyYaw + math.pi * dirSign
            local turnSpeed = math.max(0, tonumber(CONFIG.RTurnSpeed) or TURN_SPEED or 780)
            local waitingBoxHit = cur.boxing and not cur.hitSeen
            if waitingBoxHit then
                -- Boxe: fica virado de costas ate o primeiro hit real do M2
                -- (evento M2Hit). Se o M2 nao acertar (whiff), solta depois.
                local timeout = math.max(0.3, (tonumber(cur.firstEst) or 0.45) + 0.6)
                if elapsed > timeout then
                    finish()
                    return
                end
            end
            local hitDelay = math.max(0.08, tonumber(cur.hitDelay) or tonumber(HIT_DELAY) or 0.45)
            local backTime = math.clamp((tonumber(CONFIG.RTurnBackTimeMs) or 130) / 1000, 0.02, 1.0)
            local lead = math.clamp((tonumber(CONFIG.RTurnLeadMs) or 100) / 1000, 0, math.max(0, hitDelay - 0.02))
            local notBefore = math.clamp(tonumber(cur.notBefore) or 0, 0, hitDelay)
            local returnEnd, returnStart
            if waitingBoxHit then
                returnEnd = hitDelay
                returnStart = hitDelay
            else
                returnEnd = math.max(notBefore, hitDelay - lead)
                returnStart = math.max(notBefore, returnEnd - backTime)
                if returnStart > returnEnd then
                    returnStart = returnEnd
                end
            end
            if waitingBoxHit or elapsed < returnStart then
                -- Fase 1: vira de costas (180 graus do inimigo) na velocidade Back Turn Speed.
                local diff = wrap(goal - cur.yaw)
                local maxStep = math.rad(turnSpeed) * dt
                if maxStep > 0 then
                    cur.yaw = cur.yaw + math.clamp(diff, -maxStep, maxStep)
                end
            elseif elapsed < returnEnd then
                -- Fase 2: volta a encarar o inimigo em Turn Back Time.
                local remaining = math.max(0.001, returnEnd - elapsed)
                local diff = wrap(enemyYaw - cur.yaw)
                cur.yaw = cur.yaw + diff * math.clamp(dt / remaining, 0, 1)
            else
                -- Fase 3: encarando o inimigo durante o Back Turn Lead ate o hit.
                cur.yaw = enemyYaw
            end
            hrp2.CFrame = CFrame.new(myPos) * CFrame.Angles(0, cur.yaw, 0)
            pcall(function()
                hrp2.AssemblyAngularVelocity = Vector3.zero
            end)
            if cur.hum.AutoRotate == true then
                cur.hum.AutoRotate = false
            end
            if (not waitingBoxHit) and elapsed >= hitDelay then
                finish()
            end
        end)
        conn = true
        pcall(function()
            RunService:UnbindFromRenderStep("GakuranAutoCombat_RTurn")
        end)
        RunService:BindToRenderStep("GakuranAutoCombat_RTurn", Enum.RenderPriority.Last.Value, function(dt)
            pcall(stepFn, dt)
        end)
    end

    local bindConn = UserInputService.InputBegan:Connect(function(input, processed)
        state.runHome(function()
            if not RTURN_ENABLED then
                return
            end
            local kc = input.KeyCode
            if kc ~= Enum.KeyCode.R and kc ~= Enum.KeyCode.ButtonR1 then
                return
            end
            local okF, focused = pcall(function()
                return UserInputService:GetFocusedTextBox()
            end)
            if okF and focused then
                return
            end
            local char = getLocalChar()
            if char then
                start(char)
            end
        end)
    end)

    return {
        finish = finish,
        start = start,
        isActive = function()
            return active ~= nil
        end,
        -- Alinha o timing do boxe ao primeiro hit real do M2 local (evento M2Hit).
        noteSelfHit = function(attackerName, victimName)
            local s = active
            if not s or not s.boxing then
                return
            end
            local myName = LocalPlayer.Name
            if attackerName ~= myName and attackerName ~= (s.char and s.char.Name) then
                return
            end
            local nowAt = os.clock() - s.pressAt
            if not s.hitSeen then
                if nowAt < 0.03 then
                    return
                end
                local gap = tonumber(s.boxGap) or 0.442
                if gap <= 0 then
                    gap = 0.442
                end
                s.hitSeen = true
                s.firstHitAt = nowAt
                s.notBefore = nowAt
                s.hitDelay = nowAt + gap
                s.boxGap = gap
            else
                -- Segundo toque real: encerra a virada junto com o fim do golpe.
                local first = tonumber(s.firstHitAt) or nowAt
                if nowAt > first + 0.02 and nowAt < (tonumber(s.hitDelay) or nowAt) then
                    s.hitDelay = nowAt
                end
            end
        end,
        getStatus = function()
            return statusText
        end,
        destroy = function()
            finish()
            if bindConn then
                pcall(function()
                    bindConn:Disconnect()
                end)
                bindConn = nil
            end
        end,
    }
end)()

