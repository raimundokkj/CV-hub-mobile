-- ================== SISTEMA DE RANGE / FOV (VISUAL) =================
-- Criados só no cliente (não replicam pro servidor/outros jogadores):
--   disco/anel vermelho = alcance do Auto Parry
--   disco/anel azul     = alcance do Auto Counter
--   cone vermelho/azul  = FOV do Auto Parry / Auto Counter (ângulo na horizontal,
--                         alinhado com a direção da câmera)
local rangeFolder = nil
local parryDisc = nil
local counterDisc = nil
local parryCone = {}
local counterCone = {}
local CONE_SEGMENTS = 20
local lastParryD = 0
local lastCounterD = 0
local rangeRayParams = nil

local function ensureRangeParts()
    if rangeFolder then
        return
    end
    local folder = Instance.new("Folder")
    folder.Name = "GakuranAutoCombat_Range"
    folder.Parent = Workspace
    rangeFolder = folder

    local function makeDisc(name, color)
        local part = Instance.new("Part")
        part.Name = name
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = false
        part.Massless = true
        part.Locked = true
        part.Material = Enum.Material.SmoothPlastic
        part.Color = color
        part.Transparency = 0.88
        part.Shape = Enum.PartType.Cylinder
        part.TopSurface = Enum.SurfaceType.Smooth
        part.BottomSurface = Enum.SurfaceType.Smooth
        part.Size = Vector3.new(0.06, 2, 2)
        part.Parent = folder
        return part
    end

    local function makeCone(name, color)
        local parts = {}
        for i = 1, CONE_SEGMENTS do
            local part = Instance.new("Part")
            part.Name = string.format("%s_%02d", name, i)
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = false
            part.CanTouch = false
            part.CastShadow = false
            part.Massless = true
            part.Locked = true
            part.Material = Enum.Material.SmoothPlastic
            part.Color = color
            part.Transparency = 1
            part.TopSurface = Enum.SurfaceType.Smooth
            part.BottomSurface = Enum.SurfaceType.Smooth
            part.Size = Vector3.new(1, 0.06, 1)
            part.Parent = folder
            parts[i] = part
        end
        return parts
    end

    parryDisc = makeDisc("ParryRange", Color3.fromRGB(255, 86, 86))
    counterDisc = makeDisc("CounterRange", Color3.fromRGB(86, 160, 255))
    parryCone = makeCone("ParryFOV", Color3.fromRGB(255, 86, 86))
    counterCone = makeCone("CounterFOV", Color3.fromRGB(86, 160, 255))
end

local function hideDisc(part)
    if part then
        part.Transparency = 1
    end
end

local function hideCone(parts)
    if not parts then
        return
    end
    for i = 1, #parts do
        parts[i].Transparency = 1
    end
end

-- Desenha o FOV como um leque/cone de segmentos no chão, apontando na direção
-- "fwd". FOV 360 não desenha cone (o disco cheio representa o círculo todo).
local function updateCone(parts, visible, fovDeg, radius, originPos, fwd, right, yOffset)
    if not visible or not parts or #parts == 0 or radius <= 0 then
        hideCone(parts)
        return
    end
    local fov = math.clamp(tonumber(fovDeg) or 360, 1, 360)
    if fov >= 359.5 then
        hideCone(parts)
        return
    end
    local n = #parts
    local slice = math.rad(fov) / n
    local half = math.rad(fov) * 0.5
    local length = math.max(1, radius)
    local width = 2 * length * math.sin(slice * 0.5) + 0.18
    for i = 1, n do
        local ang = -half + (i - 0.5) * slice
        local dir = fwd * math.cos(ang) + right * math.sin(ang)
        local mx = originPos.X + dir.X * length * 0.5
        local mz = originPos.Z + dir.Z * length * 0.5
        -- micro-deslocamento no Y por segmento evita z-fighting entre os feixes
        local y = originPos.Y + yOffset + (i - 1) * 0.002
        local part = parts[i]
        part.Size = Vector3.new(width, 0.06, length)
        part.CFrame = CFrame.lookAt(
            Vector3.new(mx, y, mz),
            Vector3.new(mx + dir.X, y, mz + dir.Z)
        )
        part.Transparency = 0.84
    end
end

local function updateRangeIndicator()
    local showRings = CONFIG.ShowRangeIndicator
    local showFOV = CONFIG.ShowFOVIndicator
    if not showRings and not showFOV then
        hideDisc(parryDisc)
        hideDisc(counterDisc)
        hideCone(parryCone)
        hideCone(counterCone)
        return
    end

    local char = getLocalChar()
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not char or not root or not root:IsA("BasePart") then
        hideDisc(parryDisc)
        hideDisc(counterDisc)
        hideCone(parryCone)
        hideCone(counterCone)
        return
    end

    ensureRangeParts()

    -- Acha o chão abaixo do jogador; fallback = 2.6 studs abaixo do HRP
    local floorY = root.Position.Y - 2.6
    if not rangeRayParams then
        rangeRayParams = RaycastParams.new()
        rangeRayParams.FilterType = Enum.RaycastFilterType.Exclude
        rangeRayParams.IgnoreWater = true
    end
    rangeRayParams.FilterDescendantsInstances = { char, rangeFolder }
    local hit = Workspace:Raycast(root.Position + Vector3.new(0, 1, 0), Vector3.new(0, -14, 0), rangeRayParams)
    if hit then
        floorY = hit.Position.Y
    end

    local parryOn = CONFIG.AutoParry and (CONFIG.ParryM1 or CONFIG.ParryCrit) and CONFIG.ParryRange > 0
    local counterOn = CONFIG.AutoCounter and CONFIG.CounterRange > 0
    local parryFOV = tonumber(CONFIG.ParryFOV) or 360
    local counterFOV = tonumber(CONFIG.CounterFOV) or 360

    local function applyDisc(part, on, radius, lastD)
        if not on or radius <= 0 then
            part.Transparency = 1
            return lastD
        end
        part.Transparency = 0.88
        local d = math.max(1, radius * 2)
        if math.abs(d - lastD) > 0.05 then
            part.Size = Vector3.new(0.06, d, d)
            return d
        end
        return lastD
    end

    -- Disco aparece quando o "mostrar anéis" está ligado, ou quando "mostrar FOV"
    -- está ligado e o FOV é 360 (círculo inteiro).
    local parryDiscOn = parryOn and (showRings or (showFOV and parryFOV >= 359.5))
    local counterDiscOn = counterOn and (showRings or (showFOV and counterFOV >= 359.5))
    lastParryD = applyDisc(parryDisc, parryDiscOn, CONFIG.ParryRange, lastParryD)
    lastCounterD = applyDisc(counterDisc, counterDiscOn, CONFIG.CounterRange, lastCounterD)

    local base = Vector3.new(root.Position.X, floorY + 0.05, root.Position.Z)
    local rot = CFrame.Angles(0, 0, math.rad(90))
    parryDisc.CFrame = CFrame.new(base + Vector3.new(0, 0.04, 0)) * rot
    counterDisc.CFrame = CFrame.new(base + Vector3.new(0, 0.02, 0)) * rot

    -- Direção horizontal do FOV = direção da câmera (fallback: personagem)
    local fwd = nil
    local cam = Workspace.CurrentCamera
    if cam then
        local lv = cam.CFrame.LookVector
        local flat = Vector3.new(lv.X, 0, lv.Z)
        if flat.Magnitude > 0.05 then
            fwd = flat.Unit
        end
    end
    if not fwd then
        local lv = root.CFrame.LookVector
        local flat = Vector3.new(lv.X, 0, lv.Z)
        if flat.Magnitude > 0.05 then
            fwd = flat.Unit
        end
    end
    if not fwd then
        fwd = Vector3.new(0, 0, -1)
    end
    local right = Vector3.new(-fwd.Z, 0, fwd.X)

    local parryConeOn = showFOV and parryOn and parryFOV < 359.5
    local counterConeOn = showFOV and counterOn and counterFOV < 359.5
    updateCone(parryCone, parryConeOn, parryFOV, CONFIG.ParryRange, base, fwd, right, 0.08)
    updateCone(counterCone, counterConeOn, counterFOV, CONFIG.CounterRange, base, fwd, right, 0.10)
end

track(RunService.Heartbeat:Connect(function()
    pcall(updateRangeIndicator)
end))

