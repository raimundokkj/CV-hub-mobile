-- ================= PÁGINA: AUTO COUNTER ============================
currentPage = addPage("counter", "COUNTER")
addSection("AUTO COUNTER")
addToggle("Auto Counter", function()
    return CONFIG.AutoCounter
end, setAutoCounter)
addToggle("Counter pela tecla R (input real)", function()
    return CONFIG.CounterUseKeyPress
end, function(v)
    CONFIG.CounterUseKeyPress = v
end)
addSlider("Delay do counter (ms)", 0, 2000, 1, 0, " ms",
    function() return CONFIG.CounterDelayMs end,
    function(v) CONFIG.CounterDelayMs = math.floor(v + 0.5) end)
addSlider("Alcance do counter", 5, 100, 1, 0, " studs",
    function() return CONFIG.CounterRange end,
    function(v) CONFIG.CounterRange = math.floor(v + 0.5) end)
addSlider("FOV do Auto Counter (graus)", 30, 360, 5, 0, "°",
    function() return CONFIG.CounterFOV end,
    function(v) CONFIG.CounterFOV = math.clamp(math.floor(v + 0.5), 30, 360) end)
addSlider("Intervalo mínimo entre M2", 100, 3000, 1, 0, " ms",
    function() return CONFIG.CounterMinIntervalMs end,
    function(v) CONFIG.CounterMinIntervalMs = math.floor(v + 0.5) end)

addInfo("Todos os tempos são em ms (passo de 1 ms). O delay é aplicado sempre que um novo crit inimigo é detectado.", 26)

