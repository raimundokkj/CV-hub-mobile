-- ================= PÁGINA: CUSTOM (TEMA DO MENU) ====================
UI.page("custom", "Custom", "drop")

UI.sub("Tema")
UI.group("Temas prontos", "drop", "L")
UI.presets()

UI.group("Fundo do menu", "layers", "R")
UI.toggle("Degradê", function()
    return CONFIG.CustomGradient
end, function(v)
    CONFIG.CustomGradient = v and true or false
    applyTheme()
end)
UI.slider("Ângulo do degradê", 0, 360, 1, 0, "°",
    function() return CONFIG.CustomGradientAngle end,
    function(v)
        CONFIG.CustomGradientAngle = math.floor(v + 0.5)
        applyTheme()
    end)
UI.slider("Transparência", 0.00, 0.60, 0.01, 2, "",
    function() return CONFIG.CustomBackgroundTransparency end,
    function(v)
        CONFIG.CustomBackgroundTransparency = v
        applyTheme()
    end)

UI.sub("Cores")
UI.group("Destaque", "drop", "L")
UI.colorSliders("CustomAccent")
UI.group("Fundo", "drop", "R")
UI.colorSliders("CustomBackground")
UI.group("Painel", "drop", "L")
UI.colorSliders("CustomPanel")
UI.group("Fim do degradê", "drop", "R")
UI.colorSliders("CustomGradientColor")
