-- ================= PAGINA: AP BREAKER ==============================
currentPage = addPage("breaker", "AP BREAKER")
addSection("AP BREAKER")
addToggle("AP Breaker (animações falsas M1)", function()
    return CONFIG.APBreaker
end, setAPBreaker)
addSlider("Intervalo entre animações falsas (ms)", 30, 1000, 1, 0, " ms",
    function() return CONFIG.APBreakerDelayMs end,
    function(v) CONFIG.APBreakerDelayMs = math.floor(v + 0.5) end)
local apbStatus = addInfo("", 26)
local apbCounts = addInfo("", 30)
local function refreshAPBStatus()
    if CONFIG.APBreaker then
        apbStatus.Text = "Estado: ATIVO — spam de animações M1 falsas (sem M1 real)"
        apbCounts.Text = string.format(
            "Animações M1 falsas tocadas: %d  (sem M1 real/remotes)",
            state.apBreakerCount or 0
        )
    else
        apbStatus.Text = "Estado: desligado"
        apbCounts.Text = ""
    end
end
addRefresh(refreshAPBStatus)
addInfo("Somente animações falsas: carrega e toca apenas a animação 1stM1 do jogo no nosso Animator (parando e tocando de novo a cada intervalo), sem chamar M1, sem remotes de combate, sem hitbox, dano ou passos. As animações do personagem replicam para os inimigos, e o Auto Parry deles (que escuta as animações — o nosso também) reage. Tecla padrão: F10 (configure em SETTINGS → KEYBINDS).", 62)

