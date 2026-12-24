-- ================ SOLTAR O MEU M1 PRA DEFENDER ======================
-- Quando o jogador aperta F, o jogo solta o M1 ANTES de levantar a guarda. O Auto Parry chama
-- só o Block, então com o M1 apertado o servidor continuava socando por mim e recusava a guarda
-- sem avisar. Aqui o clique fica solto enquanto um golpe chega antes do meu soco, e volta
-- sozinho depois. Usa a função do próprio jogo (M1.Hold), então vale pra mouse, toque e controle.
state.myM1 = { want = false, paused = false, threat = false }
do
    local MARGIN = 0.05
    local H = state.myM1
    local M1 = safeRequirePath(ReplicatedStorage, { "CombatSystemClient", "Combat", "Base", "M1" })
    local original = type(M1) == "table" and rawget(M1, "Hold")
    local active = type(original) == "function" and not (table.isfrozen and table.isfrozen(M1))

    local function hold(mode, ...)
        if not active then
            return original(mode, ...)   -- descarregado, mas alguém ainda guarda esta função
        elseif mode == "Start" then
            H.want, H.char = true, LocalPlayer.Character
            if H.threat then
                H.paused = true
                return
            end
        elseif mode == "Stop" then
            H.want, H.paused = false, false
        end
        return original(mode, ...)
    end

    -- Um soco que saia agora só acerta daqui a isto. Golpe que chega antes ganha de mim.
    function H.reach(char, latency)
        return latency + getM1HitWindup(char, 1) + MARGIN
    end

    function H.setThreat(on)
        if not active or H.threat == on then
            return
        end
        H.threat = on
        local char = LocalPlayer.Character
        if H.char ~= char then
            H.want, H.paused = false, false   -- morri segurando: o boneco novo não herda o clique
        end
        if on and H.want then
            H.paused = true
            pcall(original, "Stop")
        elseif not on and H.paused then
            H.paused = false
            -- Morto não bate; caído, quem retoma é o próprio jogo quando eu levantar.
            if getLocalChar() and char:GetAttribute("Ragdoll") ~= true and char:GetAttribute("Downed") ~= true then
                pcall(original, "Start")
            end
        end
    end

    function H.restore()
        H.setThreat(false)
        if type(M1) == "table" and M1.Hold == hold then
            M1.Hold = original
        end
        active = false
    end

    if active then
        H.char = LocalPlayer.Character
        H.want = H.char ~= nil and H.char:GetAttribute("M1Hold") == true
        M1.Hold = hold
    end
end
