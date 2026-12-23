-- ====================== CONTROLES (estado) =========================
local refreshUI = nil   -- atribuída pelo menu (UI) mais abaixo
local toggleMenu = nil  -- atribuída pelo menu (UI) mais abaixo
local unloadScript = nil -- atribuída no CLEANUP (botão de unload do menu)

local function setAutoParry(v)
    v = v and true or false
    CONFIG.AutoParry = v
    if not v then
        state.hits = {}

        releaseBlock("off")
    end
    if refreshUI then
        refreshUI()
    end
end

local function setParryActivationMode(mode)
    mode = (mode == "hold") and "hold" or "toggle"
    CONFIG.ParryActivationMode = mode
    if mode == "hold" and CONFIG.AutoParry then
        setAutoParry(false) -- no modo hold só liga enquanto a tecla está pressionada
    end
    if refreshUI then
        refreshUI()
    end
end

local function setAPBreaker(v)
    v = v and true or false
    CONFIG.APBreaker = v
    state.apBreakerNextAt = 0
    if v then
        state.apBreakerCount = 0
        state.apBreakerAnimIndex = 0
    else
        stopAPBreaker()
    end
    if refreshUI then
        refreshUI()
    end
end

local function setDsync(v)
    v = v and true or false
    if v then
        if not installDsyncHook() then
            CONFIG.DSync = false
            state.dsyncActive = false
            log("[Gakuran AC] Dsync indisponível: executor sem hookmetamethod/checkcaller")
            if refreshUI then
                refreshUI()
            end
            return
        end
    end
    CONFIG.DSync = v
    state.dsyncActive = v
    if not v then
        state.dsyncLoc = nil
        state.dsyncPrevLook = nil
    end
    if refreshUI then
        refreshUI()
    end
end

local function setAutoCounter(v)
    v = v and true or false
    CONFIG.AutoCounter = v
    if not v then
        state.pendingCounterAt = nil
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterPreferModule = false
        state.counterSrc = nil
        state.counterAttempts = 0
        state.counterVerifyAt = nil
        state.counterBaseBusy = nil
    end
    if refreshUI then
        refreshUI()
    end
end

local function setAutoAll(v)
    v = v and true or false
    CONFIG.AutoParry = v
    CONFIG.AutoCounter = v
    if not v then
        state.hits = {}
        state.pendingCounterAt = nil
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterPreferModule = false
        state.counterSrc = nil
        state.counterAttempts = 0
        state.counterVerifyAt = nil
        state.counterBaseBusy = nil
        state.apBreakerNextAt = 0
        releaseBlock("off")
    end
    if refreshUI then
        refreshUI()
    end
end

-- Opção própria: liga/desliga a virada do R (usada pelo toggle, tecla e UI).
state.setRTurn = function(v)
    v = v and true or false
    RTURN_ENABLED = v
    CONFIG.RTurnEnabled = v
    if not v and state.rTurn then
        state.rTurn.finish()
    end
    if refreshUI then
        refreshUI()
    end
end

