-- ================= PÁGINA: VIRADA DO R ============================
UI.page("rturn", "Virada R", "rotate", function() return RTURN_ENABLED end)

UI.sub("Virada R")
UI.group("Virada do R", "rotate", "L")
UI.toggle("Ligada", function() return RTURN_ENABLED end, state.setRTurn)
UI.keybind("Tecla", "rturn")
UI.slider("Back Turn Speed", 100, 1440, 10, 0, " °/s",
    function() return math.floor((tonumber(CONFIG.RTurnSpeed) or TURN_SPEED or 780) + 0.5) end,
    function(v)
        TURN_SPEED = math.clamp(math.floor(v + 0.5), 0, 1440)
        CONFIG.RTurnSpeed = TURN_SPEED
    end)
UI.slider("Turn Back Time", 20, 500, 5, 0, " ms",
    function() return math.floor((tonumber(CONFIG.RTurnBackTimeMs) or 130) + 0.5) end,
    function(v)
        CONFIG.RTurnBackTimeMs = math.clamp(math.floor(v + 0.5), 20, 500)
    end)
UI.slider("Back Turn Lead", 0, 500, 5, 0, " ms",
    function() return math.floor((tonumber(CONFIG.RTurnLeadMs) or 100) + 0.5) end,
    function(v)
        local lead = math.clamp(math.floor(v + 0.5), 0, 500)
        CONFIG.RTurnLeadMs = lead
        RETURN_EARLY = lead / 1000
    end)

UI.group("Estado", "info", "R")
UI.status(function()
    return (RTURN_ENABLED and "" or "(desligada) ") .. tostring(state.rTurn.getStatus())
end)
UI.help("Ao apertar R, o personagem vira de costas na velocidade Back Turn Speed, volta a encarar o inimigo em Turn Back Time e fica virado pra ele durante o Back Turn Lead antes do hit.\n\nNo boxe, ele fica de costas até o primeiro hit real do M2; só depois disso volta a encarar o inimigo (Turn Back Time) e termina antes do próximo toque. O tempo do R é detectado pelo estilo equipado automaticamente.")
