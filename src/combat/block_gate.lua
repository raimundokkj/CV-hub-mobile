-- ================== O JOGO DEIXA LEVANTAR A GUARDA? =================
-- Block.Block() recusa calado: sem erro e sem retorno. Pior, a primeira chamada grava a
-- hora do aperto e ela só zera no Unblock(), então insistir enquanto está travado manda
-- pro servidor um aperto velho. Aqui ficam as mesmas condições do Block.lua, na mesma
-- ordem. Devolve o modo ("normal", "buffer" ou "slam") ou nil + o motivo pro console.
local function cvhubBlockGate(char, isDashing)
    local function is(name)
        return char:GetAttribute(name) == true
    end
    local function has(name)
        local v = char:GetAttribute(name)
        return v ~= nil and v ~= false
    end
    if not is("Equip") then return nil, "tu tava com o modo de luta desligado" end
    if is("Ragdoll") then return nil, "tu tava caído" end
    if is("GuardBroken") then return nil, "tua guarda tava quebrada" end
    if is("Downed") then return nil, "tu tava derrubado" end
    local states = char:FindFirstChild("States")
    for _, name in ipairs({ "BeingCarried", "BeingGripped" }) do
        local holder = states and states:FindFirstChild(name)
        if holder and holder:IsA("ObjectValue") and holder.Value ~= nil then
            return nil, "tu tava sendo carregado"
        end
    end
    if isDashing then return nil, "tu tava no dash" end
    if is("BlockCooldown") then return nil, "guarda em recarga (0,5 s depois de levantar à toa)" end
    if is("GrabSlamDefend") then return "slam" end

    local grappleExit = is("GrappleExit")
    if is("ParryBuffered") and not is("ParryWindowDisabled") and not grappleExit and not is("Grappling")
        and (is("Stunned") or is("CantAnything")) then
        if is("PerfectBlocking") then return nil, "o parry anterior ainda tava valendo" end
        return "buffer"   -- o jogo aceita parry dentro do stun logo depois de tomar um golpe
    end
    if has("Blocking") then return nil, "tu tava segurando o F" end
    if is("SpecTimeSlowed") then return nil, "tempo parado" end
    if is("Grappling") then return nil, "tu tava agarrado" end
    local free = grappleExit or is("Parried")
    if has("M1") or (has("CantAnything") and not free and not has("Stunned")) then
        return nil, "tu tava no meio do teu golpe"
    end
    if has("Stunned") and not free then return nil, "tu tava em stun" end
    if has("CantAnything") and not free then return nil, "tu tava travado" end
    if is("Greenzone") then return nil, "zona segura" end
    if is("RpCombatLocked") or is("StaffModPeaceMode") then return nil, "luta travada aqui" end
    return "normal"
end
