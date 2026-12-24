-- ============================ CONFIG ===============================
local CONFIG = {
    -- Toggles iniciais
    AutoParry   = true,
    AutoCounter = true,

    -- ----- SISTEMA DE RANGE / FOV -----
    RangeCheckAtPress = true,   -- revalida distância e FOV na hora de prender o Block / disparar o M2
    ShowRangeIndicator = true,  -- anéis no chão: vermelho = parry, azul = counter
    ShowFOVIndicator = true,    -- mostra o FOV como um cone no chão (para o usuário ver/ajustar)

    -- ----- ESP / HUD (vida, estilo e cooldown do M2/R) -----
    ShowPlayerESP = true,       -- ESP nos jogadores: vida, estilo e cooldown do M2
    ESPRange = 150,             -- até quantos studs o ESP aparece (a marca da whitelist ignora isso)
    ShowOwnHealth = true,       -- sua vida + cooldown do R no canto inferior esquerdo

    -- FOV (campo de visão em graus, 30 a 360) baseado na direção da câmera.
    -- 360 = considera inimigos em qualquer direção. Se o inimigo (M1 ou crit/M2)
    -- estiver FORA do FOV, o parry/counter correspondente NÃO é ativado.
    ParryFOV = 360,             -- FOV do Auto Parry (M1 e crit M2)
    CounterFOV = 360,           -- FOV do Auto Counter (crit M2 do inimigo)

    -- Modo da tecla do Auto Parry:
    --   "toggle" = aperta a tecla e alterna ON/OFF
    --   "hold"   = só fica ON enquanto a tecla estiver segurada
    ParryActivationMode = "toggle",

    -- ----- AP BREAKER (spam de animação M1 para ativar o Auto Parry inimigo) -----
    APBreaker = false,         -- liga/desliga o spam de animações falsas
    APBreakerDelayMs = 150,    -- intervalo entre ativações do M1 (ms) - o jogo limita ~4-8/s

    -- Teclas de atalho (Enum.KeyCode ou string, ex: "F7") - configuráveis em SETTINGS
    ToggleParryKey   = "F7",
    ToggleCounterKey = "F8",
    ToggleAllKey     = "F6",    -- liga/desliga tudo (F9 fica livre para abrir o console do Roblox)
    APBreakerKey     = "F10",   -- liga/desliga o AP Breaker
    ToggleRTurnKey    = "F5",   -- liga/desliga a virada do R (opção própria)
    MenuKey          = "RightShift", -- abre/fecha o menu
    ShowMenuOnStart  = true,

    -- ----- AUTO PARRY -----
    HitboxCheck = true,        -- só levanta a guarda pro golpe cuja hitbox (altura, estilo, passo) alcança você
    ReleaseMyM1 = true,        -- solta o meu M1 enquanto um golpe chega antes do meu soco (senão a guarda é recusada)
    AutoTune = true,           -- antecedência pelo ping medido + tempo do crit e alcance aprendidos por estilo
    WhitelistMode = "off",     -- "off" = todo mundo, "only" = só os marcados, "ignore" = menos os marcados
    WhitelistIds = "",         -- UserIds marcados, separados por vírgula
    WhitelistMark = true,      -- contorno e etiqueta em cima de quem está marcado
    WhitelistKey = "F4",       -- marca/desmarca quem está na mira
    FacingStrictness = 0,      -- 0..100%: 0 = desligado (parry em qualquer direcao); >0 = so da parry se o atacante estiver virado pra voce (quanto maior, mais estrito)
    ParryM1   = true,          -- parar M1 dos inimigos
    ParryCrit = true,          -- tentar parar o crit (M2) dos inimigos
    ParryRange = 26,           -- distância máx. (studs) para considerar o inimigo
    ParryLeadMs = 60,          -- ms ANTES do golpe para apertar o block
                               -- (60 ms = meio da janela de perfect block de 125 ms)
    BlockHoldAfterHitMs = 160, -- mantém o block apertado por + este tempo (ms) após o golpe
    ParryMissChance = 0,       -- 0..100%: chance de NÃO dar parry em um golpe (0 = rage/dá parry em tudo; 100 = nunca)
    ParryCfgV = 3,             -- versao do config do parry (migracao)

    -- ----- AUTO COUNTER -----
    CounterDelayMs = 100,      -- delay (ms) depois do início do crit inimigo p/ apertar M2
    CounterRange = 36,         -- distância máx. do inimigo que disparou o crit
    CounterMinIntervalMs = 600, -- intervalo mínimo (ms) entre tentativas automáticas de M2
    CounterUseKeyPress = true, -- true = tenta a tecla R (input real) primeiro; false = vai direto no M2.OnM2Activated()
    CounterKey = "R",          -- fallback de tecla caso não consiga ler o keybind "Heavy" do jogo
    CounterMaxAttempts = 3,    -- tentativas se o M2 não confirmar (ex.: lockout curto após soltar o block)
    CounterRetryDelayMs = 50,  -- espera (ms) entre tentativas

    -- ----- VIRADA DO R (opção configurável; espelha os tuneis do topo) -----
    RTurnEnabled = true,       -- liga/desliga a virada do R
    RTurnSpeed = 780,          -- Back Turn Speed (graus/s)
    RTurnBackTimeMs = 130,     -- Turn Back Time (ms): tempo da volta ate encarar o inimigo
    RTurnLeadMs = 100,         -- Back Turn Lead (ms): antecedencia antes do hit
    RTurnSideAngle = 180,      -- legado (virada sempre de 180 graus)
    RTurnSide = "dir",         -- "dir" ou "esq"
    RTurnHitDelay = 0.45,      -- legado/fallback do tempo ate o hit
    RTurnReturnEarly = 0.10,   -- legado
    RTurnSmooth = 0,           -- legado
    RTurnStyle = "custom",     -- legado
    RTurnCfgV = 5,             -- versao do config da virada (migracao)
    RTurnPreset = "custom",    -- legado


    LokSpeed = 0,              -- 0..100: puxa a câmera pro inimigo quando ele VAI BATER e está FORA do FOV do Parry (0 = desligado; 100 = máx)
    LokSpeedRange = 45,        -- distância máx. (studs) do atacante para o Lok Speed puxar a câmera
    LokSpeedBlatant = false,   -- Lok Speed Blatante: no hit, se o agressor estiver FORA do FOV do Parry, gira o PERSONAGEM na direção dele
    LokSpeedBlatantSpeed = 540, -- velocidade máx. do giro do Lok Speed Blatante (graus/s, por frame com dt)
    LokSpeedHumanize = true,   -- suaviza o movimento da câmera (rampa de aceleração/frenagem)

    -- ----- TIMING / AJUSTES FINOS -----
    -- GetNetworkPing() do Roblox é latência de ida (cliente -> servidor).
    -- O script compensa isso automaticamente ao agendar o Block() e o
    -- cálculo do crit (ver comentários no loop). PingCompensation é só
    -- um multiplicador de segurança (1.0 = usa o ping reportado).
    -- Se o parry sair tarde, aumente (ex: 1.2). Se sair cedo, diminua.
    PingCompensation = 1.0,
    CritFallbackWindupMs = 450, -- ms - usado só quando cai no fallback do atributo M2Cooldown
    CritDefaultHitboxDurationMs = 150, -- ms - M2.HitboxDuration padrão (dividido pelo speed)

    -- ----- CUSTOM (aparência do menu CV Hub) -----
    HideDevConsole = false,    -- true = esconde o console do Roblox (F9); false = F9 abre normal
    HideConsoleV = 0,          -- versao da migracao do bloqueio do console (F9)
    CustomAccent = Color3.fromRGB(255, 86, 86),        -- cor de destaque
    CustomBackground = Color3.fromRGB(10, 10, 12),     -- fundo do menu
    CustomPanel = Color3.fromRGB(24, 24, 28),          -- painéis/linhas
    CustomGradient = false,                            -- degradê no fundo
    CustomGradientColor = Color3.fromRGB(45, 15, 38),  -- cor final do degradê
    CustomGradientAngle = 35,                          -- ângulo do degradê (graus)
    CustomBackgroundTransparency = 0.0,                -- 0 = opaco, 0.5 = bem transparente
    MenuWidth = 0,                                     -- tamanho escolhido puxando o canto do menu (0 = automático)
    MenuHeight = 0,

    -- ----- DSYNC (dessincronização: oponentes veem você parado/lagado) -----
    DSync = false,             -- liga/desliga o dsync
    DSyncKey = "F11",          -- tecla para ligar/desligar o dsync
    DSyncOffsetStuds = 2.0,    -- offset usado no truque de CFrame (studs)

    -- ----- AUTO SAVE -----
    AutoSave = true,           -- salva/carrega as configurações automaticamente
    CfgSaveV = 2,              -- versão do auto save (migração)
    MenuThemeV = 1,            -- vira 2 depois da troca do fundo padrão (ver config_io)

    -- ----- MOBILE / TOUCH -----
    LogFilter = "mine",        -- console do parry: "mine" = só golpes em mim, "all" = com os ignorados
    LogOverlay = false,        -- janelinha do console do parry na tela
    LogOverlayX = 0,           -- onde ela foi largada (0 = lugar padrão)
    LogOverlayY = 0,

    MobileControls = true,     -- mostra a barra touch (TUDO / PARRY / COUNTER / APB / DSYNC) em dispositivos touch

    Debug = true,              -- logs internos (memória) - NUNCA imprime no console do Roblox
}

