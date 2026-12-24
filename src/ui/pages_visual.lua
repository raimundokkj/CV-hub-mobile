-- ================= PÁGINA: VISUAL ==================================
UI.page("visual", "Visual", "eye")

UI.sub("Visual")
UI.group("Na tela", "eye", "L")
UI.toggle("ESP dos jogadores", function()
    return CONFIG.ShowPlayerESP ~= false
end, function(v)
    CONFIG.ShowPlayerESP = v and true or false
end)
UI.slider("Alcance do ESP", 20, 500, 10, 0, " studs", function()
    return CONFIG.ESPRange
end, function(v)
    CONFIG.ESPRange = v
end)
UI.toggle("Minha vida e cooldown", function()
    return CONFIG.ShowOwnHealth ~= false
end, function(v)
    CONFIG.ShowOwnHealth = v and true or false
end)
UI.help("ESP: vida, estilo e cooldown do M2 dos jogadores até o alcance escolhido. Minha vida e cooldown: sua vida e o cooldown do R no canto inferior esquerdo.")

UI.group("No chão", "target", "R")
UI.toggle("Anéis de alcance", function()
    return CONFIG.ShowRangeIndicator
end, function(v)
    CONFIG.ShowRangeIndicator = v
end)
UI.toggle("Cone do FOV", function()
    return CONFIG.ShowFOVIndicator
end, function(v)
    CONFIG.ShowFOVIndicator = v
end)
UI.help("Vermelho = Auto Parry, azul = Counter. Só aparece com a função ligada.")
