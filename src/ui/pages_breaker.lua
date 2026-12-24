-- ================= PÁGINA: AP BREAKER ==============================
UI.page("breaker", "AP Breaker", "bolt", function() return CONFIG.APBreaker end)

UI.sub("AP Breaker")
UI.group("AP Breaker", "bolt", "L")
UI.toggle("Ligado", function() return CONFIG.APBreaker end, setAPBreaker)
UI.keybind("Tecla", "breaker")
UI.slider("Intervalo", 30, 1000, 1, 0, " ms",
    function() return CONFIG.APBreakerDelayMs end,
    function(v) CONFIG.APBreakerDelayMs = math.floor(v + 0.5) end)

UI.group("Estado", "info", "R")
UI.status(function()
    if not CONFIG.APBreaker then
        return "Desligado"
    end
    return string.format("ATIVO. Animações falsas tocadas: %d", state.apBreakerCount or 0)
end)
UI.help("Somente animações falsas: carrega e toca apenas a animação 1stM1 do jogo no nosso Animator (parando e tocando de novo a cada intervalo), sem chamar M1, sem remotes de combate, sem hitbox, dano ou passos. As animações do personagem replicam para os inimigos, e o Auto Parry deles (que escuta as animações, o nosso também) reage.")
