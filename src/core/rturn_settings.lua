-- ===================== VIRADA DO R (TUNEIS) =========================
-- Ao apertar R: AutoRotate=false, gira o HRP no eixo Y até o alvo com
-- velocidade máxima TURN_SPEED (graus/s, aplicada por frame com dt no
-- RenderStepped, nunca instantâneo): vira SIDE_ANGLE graus para o lado do
-- inimigo mais próximo, espera HIT_DELAY - RETURN_EARLY segundos e volta a
-- encarar o inimigo recalculando o ângulo todo frame até o hit; no fim o
-- AutoRotate é religado.
RTURN_ENABLED = true  -- liga/desliga a virada do R
TURN_SPEED = 780      -- Back Turn Speed (graus/s)
SIDE_ANGLE = 180      -- virada de costas (180 graus)
HIT_DELAY = 0.45      -- fallback do tempo ate o hit (o estilo e detectado sozinho)
RETURN_EARLY = 0.10   -- Back Turn Lead (segundos antes do hit)
RTURN_SMOOTH = 0      -- legado (volta completa dentro do Turn Back Time)

