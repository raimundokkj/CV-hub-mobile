-- ========================= DSYNC (DESSINCRONIZAÇÃO) ================
-- Os oponentes veem você parado/lagado na posição antiga enquanto no seu
-- cliente você continua andando/batendo. Usa hook no __index de CFrame do
-- HumanoidRootPart: para scripts do jogo (checkcaller == false), a leitura de
-- root.CFrame retorna a posição "antiga" (dsyncLoc), enquanto o seu cliente
-- lê o CFrame real. O loop a cada Heartbeat troca o CFrame por um instante
-- (offset) e restaura, mantendo o servidor/outros clientes dessincronizados.
local dsyncHookMetamethod, dsyncNewCClosure, dsyncCheckCaller
do
    local env = (getgenv and getgenv()) or _G
    local function findExecFn(name)
        local f = rawget(_G, name)
        if type(f) == "function" then
            return f
        end
        if type(env) == "table" and type(env[name]) == "function" then
            return env[name]
        end
        local synEnv = rawget(_G, "syn")
        if type(synEnv) == "table" and type(synEnv[name]) == "function" then
            return synEnv[name]
        end
        return nil
    end
    dsyncHookMetamethod = findExecFn("hookmetamethod")
    dsyncNewCClosure = findExecFn("newcclosure")
    dsyncCheckCaller = findExecFn("checkcaller")
end

local function installDsyncHook()
    if state.dsyncHooked then
        return true
    end
    if type(dsyncHookMetamethod) ~= "function" or type(dsyncCheckCaller) ~= "function" then
        return false
    end
    local ok, original = pcall(function()
        local orig
        local callback = function(self, key)
            if state.dsyncActive and key == "CFrame" and state.dsyncLoc then
                local okc, isCaller = pcall(dsyncCheckCaller)
                if not (okc and isCaller) then
                    local lp = LocalPlayer
                    local char = lp and lp.Character
                    if char then
                        local root = char:FindFirstChild("HumanoidRootPart")
                        if root and self == root then
                            return state.dsyncLoc
                        end
                    end
                end
            end
            if orig then
                return orig(self, key)
            end
            return nil
        end
        if type(dsyncNewCClosure) == "function" then
            local okWrap, wrapped = pcall(dsyncNewCClosure, callback)
            if okWrap and type(wrapped) == "function" then
                callback = wrapped
            end
        end
        orig = dsyncHookMetamethod(game, "__index", callback)
        return orig
    end)
    if ok and type(original) == "function" then
        state.dsyncOriginalIndex = original
        state.dsyncHooked = true
        return true
    end
    return false
end

local dsyncLoopAlive = true
if CONFIG.DSync then
    if installDsyncHook() then
        state.dsyncActive = true
    else
        CONFIG.DSync = false
    end
end

task.spawn(function()
    while dsyncLoopAlive do
        RunService.Heartbeat:Wait()
        if state.dsyncActive then
            local char = getLocalChar()
            if char then
                local root = char:FindFirstChild("HumanoidRootPart")
                if root and root:IsA("BasePart") then
                    local realCF = root.CFrame
                    if state.dsyncOriginalIndex then
                        local okOrig, cf = pcall(state.dsyncOriginalIndex, root, "CFrame")
                        if okOrig and typeof(cf) == "CFrame" then
                            realCF = cf
                        end
                    end
                    local look = realCF.LookVector
                    local skip = false
                    if state.dsyncPrevLook then
                        local dot = math.clamp(state.dsyncPrevLook:Dot(look), -1, 1)
                        if math.deg(math.acos(dot)) > 15 then
                            skip = true
                        end
                    end
                    state.dsyncPrevLook = look
                    state.dsyncLoc = realCF
                    if not skip then
                        local off = tonumber(CONFIG.DSyncOffsetStuds) or 2
                        if off < 0 then
                            off = 0
                        end
                        root.CFrame = realCF * CFrame.new(0, 0, -off)
                        RunService.RenderStepped:Wait()
                        if root.Parent then
                            root.CFrame = realCF
                        end
                    end
                end
            end
        else
            state.dsyncPrevLook = nil
            state.dsyncLoc = nil
        end
    end
end)

