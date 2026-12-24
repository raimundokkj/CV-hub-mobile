-- ================= PÁGINA: AUTO COUNTER ============================
UI.page("counter", "Counter", "swords", function() return CONFIG.AutoCounter end)

UI.sub("Auto Counter")
UI.group("Auto Counter", "swords", "L")
UI.toggle("Ligado", function() return CONFIG.AutoCounter end, setAutoCounter)
UI.keybind("Tecla", "counter")
UI.toggle("Usar a tecla R", function()
    return CONFIG.CounterUseKeyPress
end, function(v)
    CONFIG.CounterUseKeyPress = v
end)
UI.help("Usar a tecla R = aperta o R de verdade (input real). O delay é aplicado sempre que um novo crit inimigo é detectado. Todos os tempos são em ms.")

UI.group("Tempo", "clock", "R")
UI.slider("Delay do counter", 0, 2000, 1, 0, " ms",
    function() return CONFIG.CounterDelayMs end,
    function(v) CONFIG.CounterDelayMs = math.floor(v + 0.5) end)
UI.slider("Intervalo mínimo", 100, 3000, 1, 0, " ms",
    function() return CONFIG.CounterMinIntervalMs end,
    function(v) CONFIG.CounterMinIntervalMs = math.floor(v + 0.5) end)

UI.group("Alcance", "target", "L")
UI.slider("Alcance", 5, 100, 1, 0, " studs",
    function() return CONFIG.CounterRange end,
    function(v) CONFIG.CounterRange = math.floor(v + 0.5) end)
UI.slider("FOV", 30, 360, 5, 0, "°",
    function() return CONFIG.CounterFOV end,
    function(v) CONFIG.CounterFOV = math.clamp(math.floor(v + 0.5), 30, 360) end)
