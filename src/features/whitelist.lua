-- ========================== WHITELIST ===============================
-- Vale pro Auto Parry e pro Auto Counter. Modos (CONFIG.WhitelistMode):
--   "off"    = reage a todo mundo;
--   "only"   = reage só a quem está marcado (sem ninguém marcado aqui, não reage a ninguém);
--   "ignore" = reage a todo mundo menos a quem está marcado.
-- A marca é pelo UserId (CONFIG.WhitelistIds = "123,456"), então vale entre servidores.
state.white = { marked = {} }
do
    local MAX_MARKED = 40
    local AIM_RANGE = 60
    local W = state.white

    for id in string.gmatch(CONFIG.WhitelistIds, "%d+") do
        W.marked[id] = true
    end

    local function save()
        local ids = {}
        for id in pairs(W.marked) do
            ids[#ids + 1] = id
        end
        table.sort(ids)
        CONFIG.WhitelistIds = table.concat(ids, ",")
        pcall(cfgSaveNow, true)   -- igual às teclas: grava mesmo com o Salvar sozinho desligado
    end

    local function idOf(plr)
        return string.format("%d", plr.UserId)
    end

    function W.isMarked(plr)
        return W.marked[idOf(plr)] == true
    end

    -- Quantos marcados estão neste servidor.
    function W.present()
        local n = 0
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer and W.isMarked(plr) then
                n = n + 1
            end
        end
        return n
    end

    function W.allows(model)
        local mode = CONFIG.WhitelistMode
        if mode ~= "only" and mode ~= "ignore" then
            return true
        end
        local plr = Players:GetPlayerFromCharacter(model)
        local marked = plr ~= nil and W.isMarked(plr)
        if mode == "ignore" then
            return not marked, "marcado na whitelist pra ignorar"
        end
        return marked, "fora da whitelist"
    end

    -- Etiqueta e cor de quem está marcado, pro ESP (nil = sem marca).
    local MARKS = {
        only = { "ALVO", Color3.fromRGB(255, 70, 70) },
        ignore = { "IGNORADO", Color3.fromRGB(90, 200, 130) },
        off = { "MARCADO", Color3.fromRGB(170, 170, 180) },   -- whitelist desligada
    }
    function W.mark(plr)
        if not CONFIG.WhitelistMark or not W.isMarked(plr) then
            return nil
        end
        local m = MARKS[CONFIG.WhitelistMode] or MARKS.off
        return m[1], m[2]
    end

    function W.toggle(plr)
        local id = idOf(plr)
        if W.marked[id] then
            W.marked[id] = nil
        else
            local n = 0
            for _ in pairs(W.marked) do
                n = n + 1
            end
            if n >= MAX_MARKED then
                state.plog.add("info", "Whitelist cheia", "máximo de " .. MAX_MARKED .. " marcados")
                return false
            end
            W.marked[id] = true
        end
        save()
        state.plog.add("info", (W.marked[id] and "Marcado: " or "Desmarcado: ") .. plr.Name)
        return W.marked[id] == true
    end

    function W.clear()
        W.marked = {}
        save()
    end

    -- Quem está mais perto do meio da tela.
    function W.aimed()
        local cam = Workspace.CurrentCamera
        local best, bestDot = nil, 0.5   -- até 60 graus do meio
        if not cam then
            return nil
        end
        for _, plr in ipairs(Players:GetPlayers()) do
            local hrp = plr ~= LocalPlayer and plr.Character and getHRP(plr.Character)
            if hrp then
                local to = hrp.Position - cam.CFrame.Position
                local dot = to.Magnitude > 0.1 and to.Magnitude <= AIM_RANGE + 20 and to.Unit:Dot(cam.CFrame.LookVector) or -1
                if dot > bestDot then
                    best, bestDot = plr, dot
                end
            end
        end
        return best
    end

    -- Tecla: marca/desmarca quem está na mira. Marcar com ela desligada já liga "só os marcados".
    function W.toggleAimed()
        local plr = W.aimed()
        if not plr then
            state.plog.add("info", "Whitelist: ninguém na mira")
            return
        end
        if W.toggle(plr) and CONFIG.WhitelistMode == "off" then
            CONFIG.WhitelistMode = "only"
        end
        if refreshUI then
            refreshUI()
        end
    end
end
