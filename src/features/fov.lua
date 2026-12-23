-- ============================ FOV (VISÃO) ==========================
-- Origem = posição do jogador; direção "para frente" no plano horizontal =
-- direção da câmera (fallback: direção do personagem).
local function getFovFrame()
    local char = getLocalChar()
    if not char then
        return nil, nil
    end
    local hrp = getHRP(char)
    if not hrp then
        return nil, nil
    end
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
        local lv = hrp.CFrame.LookVector
        local flat = Vector3.new(lv.X, 0, lv.Z)
        if flat.Magnitude > 0.05 then
            fwd = flat.Unit
        end
    end
    if not fwd then
        fwd = Vector3.new(0, 0, -1)
    end
    return hrp.Position, fwd
end

-- Retorna true se targetModel está dentro do FOV (graus, 30..360).
-- 360 (ou >= 359.5) = qualquer direção. O ângulo é medido na horizontal.
local function isInFOV(targetModel, fovDeg)
    if type(fovDeg) ~= "number" or fovDeg >= 359.5 then
        return true
    end
    fovDeg = math.clamp(fovDeg, 1, 360)
    local targetHRP = getHRP(targetModel)
    if not targetHRP then
        return false
    end
    local origin, fwd = getFovFrame()
    if not origin or not fwd then
        return false
    end
    local to = targetHRP.Position - origin
    local flat = Vector3.new(to.X, 0, to.Z)
    if flat.Magnitude < 0.001 then
        return true
    end
    local cosAngle = math.clamp(fwd:Dot(flat.Unit), -1, 1)
    return cosAngle >= math.cos(math.rad(fovDeg * 0.5)) - 1e-4
end

local function resolveCharacter(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local plr = Players:FindFirstChild(name)
    if plr and plr:IsA("Player") and plr.Character then
        return plr.Character
    end
    local direct = Workspace:FindFirstChild(name)
    if direct and direct:IsA("Model") then
        return direct
    end
    local folder = Workspace:FindFirstChild("Players")
    if folder then
        local inFolder = folder:FindFirstChild(name)
        if inFolder and inFolder:IsA("Model") then
            return inFolder
        end
    end
    return nil
end

local function canUseCombat(char)
    if not char then
        return false
    end
    if char:GetAttribute("Equip") ~= true then
        return false
    end
    if char:GetAttribute("Ragdoll") == true then return false end
    if char:GetAttribute("Downed") == true then return false end
    if char:GetAttribute("GuardBroken") == true then return false end
    return true
end

