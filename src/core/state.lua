-- ============================ ESTADO ===============================
local state = {
    hits = {},                -- golpes que podem levantar a guarda (ver addHit em combat/parry.lua)
    skipped = {},             -- ignorados que ainda vão pro console (ver addHit)
    incoming = {},            -- últimos golpes vistos, inclusive os ignorados (console e auto tune)
    poses = setmetatable({}, { __mode = "k" }), -- [model] = posição/velocidade medidas (hitbox)
    heldBlock = false,        -- true = a guarda levantada é nossa
    guard = nil,              -- { at = hora do aperto, mode, covers = golpes cobertos, defended }
    pendingCounterAt = nil,   -- os.clock() do M2 agendado
    pendingCounterSrc = nil,  -- personagem que disparou o crit (para revalidar o range)
    pendingCounterFOV = nil,  -- FOV usado quando o counter foi agendado
    counterPreferModule = false, -- após uma tecla R não confirmar, tenta o módulo M2 primeiro
    counterAttempts = 0,      -- tentativas da tentativa de counter atual
    counterSrc = nil,         -- alvo da tentativa atual
    counterVerifyAt = nil,    -- os.clock() para verificar se o M2 pegou
    counterBaseBusy = nil,    -- valor de CritBusyUntil antes da tentativa
    lastCounterAt = -1e9,
    lastCritBroadcast = setmetatable({}, { __mode = "k" }), -- [model] = os.clock()
    lastM1Broadcast = setmetatable({}, { __mode = "k" }),   -- [model] = os.clock() (fallback animação)
    lastSprintAt = setmetatable({}, { __mode = "k" }),      -- [model] = os.clock() (detecta dropkick do Dragon)
    lastCritSpeed = setmetatable({}, { __mode = "k" }),     -- [model] = postSpeed do ultimo StyleCritWindup (fallback sem evento)
    apBreakerNextAt = 0,      -- os.clock() da próxima animação falsa
    apBreakerCount = 0,       -- contador de animações falsas tocadas
    apBreakerHolding = false, -- true enquanto o AP Breaker está ativo
    apBreakerAnimIndex = 0,   -- índice do combo (1..4) da última animação falsa
    apBreakerCurrentTrack = nil, -- track de animação falsa tocando agora
    selfM1Windups = 0,        -- M1Windup do próprio personagem recebidos do servidor
    lastSelfWindupAt = 0,     -- os.clock() do último M1Windup próprio
    dsyncActive = false,      -- true enquanto o Dsync está ativo
    dsyncLoc = nil,           -- CFrame "real" escondido dos oponentes
    dsyncPrevLook = nil,      -- LookVector anterior (auto-pause em giro rápido)
    dsyncHooked = false,      -- hook de __index instalado
    dsyncOriginalIndex = nil, -- __index original do game
    seenResults = {},         -- [id do evento] = true (o mesmo resultado chega por dois canais)
    broadcasts = 0,           -- avisos de M1 recebidos: com o canal vivo, soco sem aviso é isca
    parries = 0,
    counters = 0,
    measuredLatency = nil,    -- latencia de ida medida pelo serverStart do M1Windup
    latencySamples = nil,     -- amostras recentes de latencia de ida
}

-- Identidade do executor: callbacks vindos do engine (input, botoes, threads)
-- as vezes rodam com identidade baixa e falham ao mexer em propriedades de
-- UI ("lacking capability Plugin"), gerando erro no F9. runHome sobe para a
-- identidade do executor (>= 8), executa dentro de pcall e restaura no fim.
do
    local homeId = 8
    if identityGetter then
        local okId, vId = pcall(identityGetter)
        if okId and type(vId) == "number" and vId > 8 then
            homeId = vId
        end
    end
    state.homeIdentity = homeId
    state.runHome = function(fn)
        local restoreHome = pushIdentity(homeId)
        local okRun, errRun = pcall(fn)
        if restoreHome then restoreHome() end
        return okRun, errRun
    end
end
local conns = {}
local function track(conn)
    conns[#conns + 1] = conn
    return conn
end

