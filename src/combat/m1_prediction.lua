local function cvhubM1WouldHit(attacker, localChar, style, combo, hitTime, nowServer, getCombatConfig, getCombatUtils, facingDot)
    if not attacker or not localChar then
        return true, "sem alvo"
    end
    local function flagTrue(name)
        local ok, v = pcall(function()
            return localChar:GetAttribute(name)
        end)
        return ok and v == true
    end
    if flagTrue("IFRAMES") then return false, "IFRAMES" end
    if flagTrue("EvasiveIFrames") then return false, "EvasiveIFrames" end
    if flagTrue("PerfectBlocking") then return false, "PerfectBlocking" end
    if flagTrue("Blocking") then return false, "Blocking" end
    if flagTrue("Downed") then return false, "Downed" end

    local CU = getCombatUtils()
    local CC = getCombatConfig()
    if not CU or not CC then
        return true, "sem config"
    end
    local aRoot = attacker:FindFirstChild("HumanoidRootPart")
    local lRoot = localChar:FindFirstChild("HumanoidRootPart")
    if not aRoot or not lRoot then
        return true, "sem root"
    end

    local height = nil
    if type(CU.GetCharacterHeight) == "function" then
        local ok, h = pcall(CU.GetCharacterHeight, attacker)
        if ok and type(h) == "number" then
            height = h
        end
    end
    local sizeMul = 1
    if height and type(CU.GetHitboxSizeMultiplier) == "function" then
        local ok, v = pcall(CU.GetHitboxSizeMultiplier, height)
        if ok and type(v) == "number" and v > 0 then
            sizeMul = v
        end
    end
    local offsetMul = 1
    if height and type(CU.GetHitboxOffsetMultiplier) == "function" then
        local ok, v = pcall(CU.GetHitboxOffsetMultiplier, height)
        if ok and type(v) == "number" and v > 0 then
            offsetMul = v
        end
    end

    local boxSize = Vector3.new(4, 4, 4) * sizeMul
    local forwardOffset = 4 * offsetMul
    if type(CC.GetStyleHitboxForwardOffset) == "function" then
        local ok, v = pcall(CC.GetStyleHitboxForwardOffset, style, "M1")
        if ok and type(v) == "number" then
            forwardOffset = v * offsetMul
        end
    end
    if type(CU.ExtendMeleeHitbox) == "function" then
        local ok, newSize, newOffset = pcall(CU.ExtendMeleeHitbox, attacker, boxSize, forwardOffset)
        if ok then
            if typeof(newSize) == "Vector3" then
                boxSize = newSize
            end
            if type(newOffset) == "number" then
                forwardOffset = newOffset
            end
        end
    end
    local gap = (forwardOffset - (boxSize.Z * 0.5)) - 1
    if gap > 0 then
        boxSize = boxSize + Vector3.new(0, 0, gap)
        forwardOffset = forwardOffset - (gap * 0.5)
    end

    local stepStuds = 0
    if type(CC.GetStyleM1StepForwardStuds) == "function" then
        local ok, v = pcall(CC.GetStyleM1StepForwardStuds, style, combo or 1)
        if ok and type(v) == "number" and v > 0 then
            stepStuds = v
        end
    end

    local dt = math.clamp((tonumber(hitTime) or nowServer) - nowServer, 0, 0.4)
    local aVel = aRoot.AssemblyLinearVelocity
    if typeof(aVel) ~= "Vector3" then
        aVel = Vector3.new(0, 0, 0)
    end
    local lVel = lRoot.AssemblyLinearVelocity
    if typeof(lVel) ~= "Vector3" then
        lVel = Vector3.new(0, 0, 0)
    end
    local aPos = aRoot.Position + (aVel * dt)
    local lPos = lRoot.Position + (lVel * dt)
    local cf = CFrame.new(aPos) * aRoot.CFrame.Rotation * CFrame.new(0, 0, -forwardOffset)
    local okPt, p = pcall(function()
        return cf:PointToObjectSpace(lPos)
    end)
    if not okPt or typeof(p) ~= "Vector3" then
        return true, "sem geometria"
    end

    local margin = 1.4
    local maxX = (boxSize.X * 0.5) + margin
    local maxY = (boxSize.Y * 0.5) + margin
    local maxZ = (boxSize.Z * 0.5) + margin + math.min(stepStuds, 8) * 0.8
    if math.abs(p.X) <= maxX and math.abs(p.Y) <= maxY and math.abs(p.Z) <= maxZ then
        return true, "dentro"
    end
    -- Fallback generoso: se o atacante está virado para mim (cone frontal
    -- do jogo, dot >= 0.2) e dentro do alcance do golpe, considera que o
    -- hit vai pegar em mim (evita falso negativo em M1 com passo/dash).
    local lFlat = Vector3.new(lPos.X - aPos.X, 0, lPos.Z - aPos.Z)
    local distFlat = lFlat.Magnitude
    local aLook = aRoot.CFrame.LookVector
    local lookFlat = Vector3.new(aLook.X, 0, aLook.Z)
    if distFlat > 1e-3 and lookFlat.Magnitude > 1e-3 then
        local dot = lookFlat.Unit:Dot(lFlat.Unit)
        local reach = forwardOffset + (boxSize.Z * 0.5) + math.min(stepStuds, 8) + 4.5
        local coneDot = (type(facingDot) == "number" and facingDot >= 0) and facingDot or 0.2
        if dot >= coneDot and distFlat <= reach then
            return true, "cone"
        end
    end
    return false, string.format("fora dx=%.2f dy=%.2f dz=%.2f", p.X, p.Y, p.Z)
end

