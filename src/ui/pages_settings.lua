-- ================= PÁGINA: SETTINGS ================================
currentPage = addPage("settings", "SETTINGS")
addSection("KEYBINDS")
addKeybindRow("Tecla do Auto Parry", "parry")
addSegmented("Modo do Auto Parry", {
    { label = "Toggle", value = "toggle" },
    { label = "Hold", value = "hold" },
}, function()
    return CONFIG.ParryActivationMode
end, setParryActivationMode)
addKeybindRow("Tecla do Auto Counter", "counter")
addKeybindRow("Tecla do AP Breaker", "breaker")
addKeybindRow("Tecla do Dsync", "dsync")

addKeybindRow("Tecla da Virada do R", "rturn")
addInfo("Clique no botão da tecla e aperte a nova tecla ou botão do mouse (Esc cancela).\nToggle = aperta e alterna ON/OFF; Hold = só fica ON enquanto segura.\nRightShift mostra/oculta a UI • F6 liga/desliga tudo • F9 abre o console do Roblox.\nMobile: use a barra touch (TUDO / PARRY / COUNTER / APB / DSYNC) ou os toggles do menu.", 65)

addSection("DSYNC")
addToggle("Dsync (oponentes veem você parado/lagado)", function()
    return CONFIG.DSync
end, setDsync)
addSlider("Offset do Dsync (studs)", 0.5, 5.0, 0.1, 1, " studs",
    function() return CONFIG.DSyncOffsetStuds end,
    function(v) CONFIG.DSyncOffsetStuds = v end)
local dsyncStatus = addInfo("", 26)
addRefresh(function()
    if CONFIG.DSync and state.dsyncActive then
        dsyncStatus.Text = "Estado: ATIVO — oponentes veem você parado/lagado"
    elseif not (dsyncHookMetamethod and dsyncCheckCaller) then
        dsyncStatus.Text = "Estado: desligado (executor sem hookmetamethod/checkcaller)"
    else
        dsyncStatus.Text = "Estado: desligado"
    end
end)
addInfo("Dsync: na tela dos oponentes você fica parado/lagado na posição antiga, mas no seu cliente continua andando e batendo. Usa hook de CFrame (hookmetamethod) do executor. Tecla padrão: F11 (configure em Tecla do Dsync).", 44)

addSection("VISUAL")
addToggle("Mostrar anéis de alcance no chão", function()
    return CONFIG.ShowRangeIndicator
end, function(v)
    CONFIG.ShowRangeIndicator = v
end)
addToggle("Mostrar FOV em cone no chão", function()
    return CONFIG.ShowFOVIndicator
end, function(v)
    CONFIG.ShowFOVIndicator = v
end)
addToggle("Minha vida + cooldown do R (canto inferior esquerdo)", function()
    return CONFIG.ShowOwnHealth ~= false
end, function(v)
    CONFIG.ShowOwnHealth = v and true or false
end)
addToggle("ESP dos jogadores (vida, estilo e cooldown do M2)", function()
    return CONFIG.ShowPlayerESP ~= false
end, function(v)
    CONFIG.ShowPlayerESP = v and true or false
end)
if UserInputService.TouchEnabled == true then
    addToggle("Mostrar barra touch (mobile)", function()
        return CONFIG.MobileControls ~= false
    end, function(v)
        CONFIG.MobileControls = v and true or false
        if state.mobile and state.mobile.refresh then
            state.mobile.refresh()
        end
    end)
end

addSection("AJUSTES")
addToggle("Revalidar alcance ao executar", function()
    return CONFIG.RangeCheckAtPress
end, function(v)
    CONFIG.RangeCheckAtPress = v
end)
addToggle("Debug interno (sem console)", function()
    return CONFIG.Debug
end, function(v)
    CONFIG.Debug = v
end)
addToggle("Auto salvar configurações", function()
    return CONFIG.AutoSave
end, function(v)
    CONFIG.AutoSave = v and true or false
    if CONFIG.AutoSave then
        cfgSaveNow(true)
    end
end)
addToggle("Esconder console do Roblox (travar F9)", function()
    return CONFIG.HideDevConsole
end, function(v)
    CONFIG.HideDevConsole = v and true or false
    if CONFIG.HideDevConsole then
        hideDevConsole()
    end
end)
addSlider("Compensação de ping", 0.0, 2.0, 0.1, 1, "x",
    function() return CONFIG.PingCompensation end,
    function(v) CONFIG.PingCompensation = v end)
addInfo("Config é salva automaticamente em CVHub_config.lua (writefile/readfile) e recarregada na próxima injeção.", 26)
state.cfgStatusLbl = addInfo("", 24)
addRefresh(function()
    if not state.cfgStatusLbl then return end
    local base = "AutoSave: " .. (CONFIG.AutoSave and "ON" or "OFF")
    if CONFIG._cfgSavedAt then
        base = base .. " | último save: " .. tostring(CONFIG._cfgSavedAt)
    end
    base = base .. " | carregado no load: " .. (CONFIG._cfgLoaded and "sim" or "não")
    if CONFIG._cfgErr then
        base = base .. " | ERRO: " .. tostring(CONFIG._cfgErr)
    end
    state.cfgStatusLbl.Text = base
end)

addSection("SCRIPT")
local unloadBtn = new("TextButton", {
    BackgroundColor3 = Color3.fromRGB(92, 32, 38),
    AutoButtonColor = true,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextColor3 = Color3.fromRGB(255, 230, 230),
    Text = "Descarregar script (Unload)",
    Parent = currentPage.frame,
})
place(unloadBtn, 46)
new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = unloadBtn
new("UIStroke", { Color = THEME.accent, Thickness = 1, Transparency = 0.25 }).Parent = unloadBtn
unloadBtn.MouseButton1Click:Connect(function()
    state.runHome(function()
        if unloadScript then
            unloadScript()
        end
    end)
end)
addInfo("RightShift mostra/oculta toda a UI do CV Hub (inclusive o ícone).\nBotão \"–\" minimiza no ícone flutuante; arraste pela barra de título para mover.\nMobile: o menu se ajusta à tela; use a barra touch flutuante para ligar/desligar sem teclado.", 46)

selectPage("parry")

