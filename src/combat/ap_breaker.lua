local fakeAnimTracks = setmetatable({}, { __mode = "k" })

local function stopAPBreaker()
    if state.apBreakerCurrentTrack then
        local track = state.apBreakerCurrentTrack
        state.apBreakerCurrentTrack = nil
        pcall(function()
            track:Stop(0.05)
        end)
    end
    state.apBreakerHolding = false
end

-- Toca uma das animações M1 do jogo no nosso Animator (1stM1..4thM1).
-- Não é M1 real: não mexe em atributos de combate, não chama módulos de M1
-- e não dispara nenhum remote — é só a animação do personagem.
local function playFakeM1Animation(char, combo)
    local CAU = getCombatAnimationUtils()
    if not CAU then
        return false
    end
    local okFolder, folder = pcall(CAU.GetCombatAnimsFolderForCharacter, char)
    if not okFolder or not folder then
        return false
    end
    local anim = folder:FindFirstChild(APB_ANIM_NAMES[combo])
    if not anim or not anim:IsA("Animation") then
        return false
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then
        return false
    end
    local animator = hum:FindFirstChildOfClass("Animator")
    if not animator then
        return false
    end

    local perChar = fakeAnimTracks[char]
    if not perChar then
        perChar = {}
        fakeAnimTracks[char] = perChar
    end
    local track = perChar[anim]
    if not track then
        local okLoad, loaded = pcall(function()
            return animator:LoadAnimation(anim)
        end)
        if not okLoad or not loaded then
            return false
        end
        track = loaded
        pcall(function()
            track.Looped = false
            track.Priority = Enum.AnimationPriority.Action
        end)
        perChar[anim] = track
    end

    -- Para a animação anterior (mesmo que seja a mesma) antes de tocar de novo,
    -- garantindo que um novo AnimationPlayed seja disparado nos outros clientes.
    if state.apBreakerCurrentTrack then
        local prev = state.apBreakerCurrentTrack
        pcall(function()
            prev:Stop(0.03)
        end)
    end

    local attackSpeed = getAttackSpeed(char)
    local speed = math.max(0.5, attackSpeed * getStyleAnimSpeed(char, combo, attackSpeed))
    local okPlay = pcall(function()
        track:Play(0.04, 1, speed)
    end)
    if not okPlay then
        return false
    end
    state.apBreakerCurrentTrack = track
    return true
end

-- AP BREAKER: SOMENTE animações falsas — nenhum M1 real.
-- Não chama M1.Hold/OnM1Activated e não envia ServerCheck/HoldActivated.
-- Apenas toca as animações M1 do jogo no nosso Animator; como acontece no
-- M1 normal, as animações do personagem local replicam para os outros
-- clientes, e os scripts de Auto Parry inimigos que escutam as animações
-- (Animator.AnimationPlayed) reagem — sem hitbox, dano, passos ou remotes.
local function updateAPBreaker()
    if not CONFIG.APBreaker then
        if state.apBreakerHolding then
            stopAPBreaker()
        end
        return
    end
    local char = getLocalChar()
    if not char then
        if state.apBreakerHolding then
            stopAPBreaker()
        end
        return
    end
    local now = os.clock()
    if now < (state.apBreakerNextAt or 0) then
        return
    end
    local delayMs = math.max(30, tonumber(CONFIG.APBreakerDelayMs) or 150)
    state.apBreakerNextAt = now + delayMs / 1000
    state.apBreakerHolding = true
    state.apBreakerAnimIndex = ((state.apBreakerAnimIndex or 0) % #APB_ANIM_NAMES) + 1
    if playFakeM1Animation(char, state.apBreakerAnimIndex) then
        state.apBreakerCount = (state.apBreakerCount or 0) + 1
        if CONFIG.Debug and (state.apBreakerCount == 1 or state.apBreakerCount % 20 == 0) then
            log(string.format(
                "AP Breaker: animação M1 falsa #%d (combo %d)",
                state.apBreakerCount, state.apBreakerAnimIndex
            ))
        end
    end
end

