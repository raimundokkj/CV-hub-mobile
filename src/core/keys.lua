-- ========================= TECLAS ==================================
local function resolveKey(v)
    return cvhubResolveBind(v)
end

local keys = {
    parry   = resolveKey(CONFIG.ToggleParryKey),
    counter = resolveKey(CONFIG.ToggleCounterKey),
    all     = resolveKey(CONFIG.ToggleAllKey),
    breaker = resolveKey(CONFIG.APBreakerKey),
    rturn   = resolveKey(CONFIG.ToggleRTurnKey),
    dsync   = resolveKey(CONFIG.DSyncKey),
    menu    = resolveKey(CONFIG.MenuKey),
    whitelist = resolveKey(CONFIG.WhitelistKey),
}

-- Captura de tecla no menu (SETTINGS): quando capturingBind ~= nil, a próxima
-- tecla apertada vira a tecla do Auto Parry ou do Auto Counter.
local capturingBind = nil -- "parry" | "counter"
local function startKeyCapture(slot)
    capturingBind = slot
    if refreshUI then
        refreshUI()
    end
end

local function applyCapturedKey(kc)
    local slot = capturingBind
    if not slot then
        return false
    end
    capturingBind = nil
    if kc and kc ~= Enum.KeyCode.Unknown then
        local name = tostring(kc.Name)
        if slot == "parry" then
            CONFIG.ToggleParryKey = name
            keys.parry = kc
        elseif slot == "counter" then
            CONFIG.ToggleCounterKey = name
            keys.counter = kc
        elseif slot == "breaker" then
            CONFIG.APBreakerKey = name
            keys.breaker = kc
        elseif slot == "dsync" then
            CONFIG.DSyncKey = name
            keys.dsync = kc
        elseif slot == "rturn" then
            CONFIG.ToggleRTurnKey = name
            keys.rturn = kc
        elseif slot == "whitelist" then
            CONFIG.WhitelistKey = name
            keys.whitelist = kc
        end
        log(string.format(
            "[Gakuran AC] Tecla do %s definida: %s",
            slot == "parry" and "Auto Parry" or (slot == "counter" and "Auto Counter" or (slot == "breaker" and "AP Breaker" or (slot == "rturn" and "Virada do R" or (slot == "whitelist" and "Whitelist" or "Dsync")))),
            tostring(name)
        ))
    end
    if refreshUI then
        refreshUI()
    end
    -- Salva na hora no CVHub_config.lua (não depende do loop de auto-save).
    pcall(cfgSaveNow, true)
    return true
end

local lastAllToggleAt = -1e9
local function triggerToggleAll()
    local t = os.clock()
    if (t - lastAllToggleAt) < 0.15 then
        return
    end
    lastAllToggleAt = t
    local newVal = not (CONFIG.AutoParry and CONFIG.AutoCounter)
    setAutoAll(newVal)
    log(("[Gakuran AC] Auto Parry + Counter: %s"):format(newVal and "ON" or "OFF"))
end

local function handleParryKeyDown()
    if CONFIG.ParryActivationMode == "hold" then
        if not CONFIG.AutoParry then
            setAutoParry(true)
            log("[Gakuran AC] Auto Parry: ON (hold)")
        end
    else
        setAutoParry(not CONFIG.AutoParry)
        log(("[Gakuran AC] Auto Parry: %s"):format(CONFIG.AutoParry and "ON" or "OFF"))
    end
end

local function handleParryKeyUp()
    if CONFIG.ParryActivationMode == "hold" and CONFIG.AutoParry then
        setAutoParry(false)
        log("[Gakuran AC] Auto Parry: OFF (hold solto)")
    end
end

-- F6 = toggle-all do script (ContextActionService com prioridade + fallback)
if keys.all and keys.all.EnumType == Enum.KeyCode then
    pcall(function()
        ContextActionService:BindActionAtPriority(
            "GakuranAutoCombat_ToggleAll",
            function(_, inputState)
                if inputState == Enum.UserInputState.Begin then
                    if state.runHome then
                        state.runHome(function()
                            hideDevConsole()
                            triggerToggleAll()
                        end)
                    end
                end
                return Enum.ContextActionResult.Sink
            end,
            false,
            Enum.ContextActionPriority.High.Value + 100,
            keys.all
        )
    end)
end

track(UserInputService.InputBegan:Connect(function(input, processed)
    state.runHome(function()
        local kc = input.KeyCode
        -- Captura de keybind vem antes do "processed" e de qualquer atalho.
        if capturingBind then
            if kc == Enum.KeyCode.Escape then
                capturingBind = nil
                if refreshUI then refreshUI() end
                return
            end
            local bind = cvhubBindFromInput(input)
            if bind then
                applyCapturedKey(bind)
            end
            return
        end
        if processed then
            -- Mesmo se o CoreGui "consumir" o F6, ainda executa o toggle-all e
            -- garante que o console (se o bloqueio estiver ligado) fique escondido.
            if cvhubMatchesBind(keys.all, input) then
                hideDevConsole()
                triggerToggleAll()
            end
            return
        end
        if cvhubMatchesBind(keys.menu, input) then
            if toggleMenu then
                toggleMenu()
            end
        elseif cvhubMatchesBind(keys.parry, input) then
            handleParryKeyDown()
        elseif cvhubMatchesBind(keys.counter, input) then
            setAutoCounter(not CONFIG.AutoCounter)
            log(("[Gakuran AC] Auto Counter: %s"):format(CONFIG.AutoCounter and "ON" or "OFF"))
        elseif cvhubMatchesBind(keys.breaker, input) then
            setAPBreaker(not CONFIG.APBreaker)
            log(("[Gakuran AC] AP Breaker: %s"):format(CONFIG.APBreaker and "ON" or "OFF"))
        elseif cvhubMatchesBind(keys.dsync, input) then
            setDsync(not CONFIG.DSync)
            log(("[Gakuran AC] Dsync: %s"):format(CONFIG.DSync and "ON" or "OFF"))
        elseif cvhubMatchesBind(keys.rturn, input) then
            state.setRTurn(not RTURN_ENABLED)
            log(("[Gakuran AC] Virada do R: %s"):format(RTURN_ENABLED and "ON" or "OFF"))
        elseif cvhubMatchesBind(keys.whitelist, input) then
            state.white.toggleAimed()
        elseif cvhubMatchesBind(keys.all, input) then
            hideDevConsole()
            triggerToggleAll()
        end
    end)
end))

track(UserInputService.InputEnded:Connect(function(input)
    state.runHome(function()
        if cvhubMatchesBind(keys.parry, input) then
            handleParryKeyUp()
        end
    end)
end))

