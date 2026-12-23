-- ================= PÁGINA: VIRADA DO R ============================
currentPage = addPage("rturn", "VIRADA R")

addSection("VIRADA DO R / M2 / HEAVY")
addToggle("Ativar virada no R (op\195\167\195\163o pr\195\179pria)", function()
    return RTURN_ENABLED
end, state.setRTurn)
addSlider("Back Turn Speed", 100, 1440, 10, 0, " \194\176/s",
    function() return math.floor((tonumber(CONFIG.RTurnSpeed) or TURN_SPEED or 780) + 0.5) end,
    function(v)
        TURN_SPEED = math.clamp(math.floor(v + 0.5), 0, 1440)
        CONFIG.RTurnSpeed = TURN_SPEED
    end)
addSlider("Turn Back Time", 20, 500, 5, 0, " ms",
    function() return math.floor((tonumber(CONFIG.RTurnBackTimeMs) or 130) + 0.5) end,
    function(v)
        CONFIG.RTurnBackTimeMs = math.clamp(math.floor(v + 0.5), 20, 500)
    end)
addSlider("Back Turn Lead", 0, 500, 5, 0, " ms",
    function() return math.floor((tonumber(CONFIG.RTurnLeadMs) or 100) + 0.5) end,
    function(v)
        local lead = math.clamp(math.floor(v + 0.5), 0, 500)
        CONFIG.RTurnLeadMs = lead
        RETURN_EARLY = lead / 1000
    end)
state.ui.rTurnStatus = addInfo("", 24)
addRefresh(function()
    if state.ui.rTurnStatus and state.rTurn and state.rTurn.getStatus then
        state.ui.rTurnStatus.Text = tostring(RTURN_ENABLED and "" or "(desligada) ") .. tostring(state.rTurn.getStatus())
    end
end)
addInfo("Ao apertar R, o personagem vira de costas na velocidade Back Turn Speed, volta a encarar o inimigo em Turn Back Time e fica virado pra ele durante o Back Turn Lead antes do hit. No boxe, ele fica de costas ate o primeiro hit real do M2; so depois disso volta a encarar o inimigo (Turn Back Time) e termina antes do proximo toque. O tempo do R e detectado pelo estilo equipado automaticamente.", 46)
