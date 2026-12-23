-- ================= PÁGINA: CUSTOM (TEMA DO MENU) ====================
currentPage = addPage("custom", "CUSTOM")
addSection("CUSTOM • PRESETS")
addPresetGrid(COLOR_PRESETS)
addSection("CUSTOM • PRÉVIA")
addThemePreview()
addSection("CUSTOM • CORES (RGB 0–255)")
addInfo("As cores mudam na hora em todo o menu CV Hub. Ajuste R, G e B de cada parte:", 26)
addColorSliders("CustomAccent", "Destaque")
addColorSliders("CustomBackground", "Fundo")
addColorSliders("CustomPanel", "Painel")
addSection("CUSTOM • DEGRADÊ")
addToggle("Degradê no fundo do menu", function()
    return CONFIG.CustomGradient
end, function(v)
    CONFIG.CustomGradient = v and true or false
    applyTheme()
end)
addSlider("Ângulo do degradê", 0, 360, 1, 0, "°",
    function() return CONFIG.CustomGradientAngle end,
    function(v)
        CONFIG.CustomGradientAngle = math.floor(v + 0.5)
        applyTheme()
    end)
addColorSliders("CustomGradientColor", "Degradê")
addSlider("Transparência do fundo", 0.00, 0.60, 0.01, 2, "",
    function() return CONFIG.CustomBackgroundTransparency end,
    function(v)
        CONFIG.CustomBackgroundTransparency = v
        applyTheme()
    end)

