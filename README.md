--[[
=====================================================================
  (Gakuran) — AUTO PARRY + AUTO COUNTER  (client-side, "safe" mode)
=====================================================================
  O que este script faz:
   * AUTO PARRY  -> usa o próprio módulo cliente do jogo
                    (CombatSystemClient.Combat.Base.Block):
                    chama Block.Block() / Block.Unblock(), que são
                    exatamente as funções que o bind de F (BlockInput)
                    do jogo chama. Nada de FireServer na mão.
   * AUTO COUNTER-> dispara o M2 do jogador quando um inimigo começa o
                    crit (M2) dele: tenta a tecla R (input real) e, se
                    não confirmar, chama o próprio M2.OnM2Activated() do
                    jogo (com a identidade do thread ajustada para 2).
                    O delay é configurado em MILISSEGUNDOS (CounterDelayMs).
   * GIRO DE CÂMERA (opcional) -> no instante em que o Auto Counter aperta
                     o R, gira a câmera até o ângulo configurado (30° a
                     360°) e volta, com velocidade de ida e de volta
                     ajustáveis (aba COUNTER > Câmera no Counter).
   * VIRADA NO R / M2 / HEAVY (opcional, aba COUNTER) -> usada em todo
                     R/M2/Heavy enquanto ativa: manual (tecla, gamepad ou
                     botão touch) e o R do Auto Counter. A cada R,
                     vira o personagem pelos graus configurados (HeavyTurnDeg:
                     0 = encara o inimigo, 90 = de lado, 180 = de costas) para
                     o lado escolhido (HeavyTurnSide) e, depois do atraso
                     configurado (HeavyPullDelayMs), puxa de volta para o
                     oponente durante HeavyPullMs: gira até encarar o inimigo
                     e avança a posição na direção dele (HeavyPullStuds). O
                     personagem fica re-aplicando a rotação a cada frame
                     durante o R para vencer o auto-rotate/shift-lock. Usa o
                     M2.OnM2Activated() do jogo, o bind da tecla Heavy, o
                     atributo CritBusyUntil e os eventos reais
                     (StyleCritWindup, CombatM2Swing, CombatM2Response); não
                     mexe na câmera nem em outras teclas.
   * LOOK SPEED DO AUTO PARRY (aba PARRY) -> 0..100; na hora em que o Auto
                     Parry prensa o Block, puxa a mira (câmera) na direção do
                     agressor (0 = não puxa). Config: ParryLookSpeed.
   * FOCO EM UM ALVO (1V1, aba PARRY) -> escolhe uma pessoa (a mais próxima
                     da mira dentro do FOV/alcance) e só reage a ela: Auto
                     Parry, Auto Counter e a virada/puxão do R ignoram quem
                     atacar por trás ou de fora do foco. Tecla do foco
                     (padrão T) alterna manualmente entre os jogadores/NPCs
                     próximos. Config: FocusLock, FocusRange, FocusFOV,
                     FocusKey.

  FOV (campo de visão):
   * ParryFOV e CounterFOV vão de 30 a 360 graus (direção da câmera).
     Se o inimigo (M1 ou crit/M2) estiver fora do FOV, o parry/counter
     correspondente não é ativado. 360 = qualquer direção.
   * No momento de prender o Block, o range/FOV só é revalidado para M1;
     o crit (M2) costuma ter dash/lunge e windup longo, então range/FOV
     do crit são checados no início dele.

  Como detecta os golpes (só escuta os eventos que o servidor já
  manda para todo mundo — não modifica nada do jogo):
   * "M1Windup" (CombatBroadcastURE) -> traz o instante exato (tempo
     de servidor) em que o M1 do inimigo vai acertar.
   * "StyleCritWindup" (CombatBroadcastURE) -> traz os coeficientes de
     velocidade/remap do crit (preSpeed, postSpeed, clipThreshold). O
     contato real acontece em clipThreshold / preSpeed segundos depois
     do início (já com o piso CritWindupFloor aplicado pelo servidor).
   * Fallback: atributo "M2Cooldown" no personagem do inimigo (para
     estilos sem FX temporal do crit ou se o pacote unreliable se perder),
     calculando o windup pelas mesmas funções do CombatConfig do jogo.

  Regras do jogo que o script respeita (extraídas do cliente):
   * Janela de perfect block = 0.125s após o Block.Activated chegar
     no servidor (CombatConfig.Block.PerfectBlockWindow).
   * Block.lua já tem throttle (0.033s), cooldown (BlockCooldown),
     checagens de Equip/Ragdoll/Stunned/GuardBroken/ParryAttackLockout,
     etc. Então só chamamos Block.Block() perto do golpe.
   * M2.OnM2Activated() já recusa se estiver Blocking, em cooldown,
     stunado, etc.

  Teclas (mude em CONFIG):
   * F7 = liga/desliga Auto Parry
   * F8 = liga/desliga Auto Counter
   * F6 = liga/desliga os dois
=====================================================================
]]

-- ===================== SUPORTE MOBILE (fora do CVHubMain) ============
-- Fica fora do CVHubMain para nao estourar o limite de locals do Lua/Luau.
local function cvhubInitMenuLayout(deps)
    local state = deps.state
    local main = deps.main
    local uis = deps.uis
    local ws = deps.workspace
    local scaleObj = deps.new("UIScale", { Scale = 1, Parent = main })
    local m = {
        bar = nil,
        btns = {},
        parryHeld = false,
        moved = false,
        lastW = -1,
        lastH = -1,
        scaleObj = scaleObj,
    }
    state.mobile = m
    m.updateLayout = function(force)
        local cam = ws.CurrentCamera
        local vp = cam and cam.ViewportSize or uis.ViewportSize
        if not vp then return end
        local vw = tonumber(vp.X) or 1280
        local vh = tonumber(vp.Y) or 720
        if vw <= 0 or vh <= 0 then return end
        if not force and vw == m.lastW and vh == m.lastH then return end
        m.lastW, m.lastH = vw, vh
        local isTouch = uis.TouchEnabled == true
        local topInset = isTouch and 44 or 0
        local scale = math.clamp((vw - 16) / 660, 0.55, 1)
        local availH = math.max(180, vh - topInset - 16)
        local logicalH = math.min(540, availH / scale)
        scaleObj.Scale = scale
        main.Size = UDim2.new(0, 660, 0, logicalH)
        local absW = 660 * scale
        local absH = logicalH * scale
        if not m.moved then
            local px = (vw - absW) * 0.5
            local py = topInset + math.max(0, (vh - topInset - absH) * 0.5)
            main.Position = UDim2.new(0, math.floor(px + 0.5), 0, math.floor(py + 0.5))
        else
            local curX = (main.Position and main.Position.X and main.Position.X.Offset) or 0
            local curY = (main.Position and main.Position.Y and main.Position.Y.Offset) or 0
            local maxX = math.max(0, vw - absW)
            local maxY = math.max(topInset, vh - absH)
            main.Position = UDim2.new(
                0, math.floor(math.clamp(curX, 0, maxX) + 0.5),
                0, math.floor(math.clamp(curY, topInset, maxY) + 0.5)
            )
        end
    end
    m.updateLayout(true)
    return m
end

local function cvhubSetupMobile(deps)
    local state = deps.state
    local config = deps.config
    local theme = deps.theme
    local menuGui = deps.menuGui
    local new = deps.new
    local addRefresh = deps.addRefresh
    local track = deps.track
    local log = deps.log
    local uis = deps.uis
    local mobile = state.mobile
    if not mobile then return end

    local bar = new("Frame", {
        Name = "MobileQuickBar",
        Position = UDim2.new(1, -310, 0, 52),
        Size = UDim2.new(0, 302, 0, 50),
        BackgroundColor3 = theme.bg,
        BackgroundTransparency = 0.10,
        BorderSizePixel = 0,
        Visible = config.MobileControls ~= false,
        ZIndex = 40,
        Parent = menuGui,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 12) }).Parent = bar
    new("UIStroke", { Color = theme.stroke, Thickness = 1, Transparency = 0.25 }).Parent = bar
    mobile.bar = bar

    local handle = new("TextButton", {
        Name = "DragHandle",
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(0, 20, 1, 0),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextColor3 = theme.subtext,
        Text = "≡",
        ZIndex = 42,
        Parent = bar,
    })

    local function makeBtn(key, label, x)
        local b = new("TextButton", {
            Name = "MobileBtn_" .. key,
            Position = UDim2.new(0, x, 0, 7),
            Size = UDim2.new(0, 52, 0, 36),
            BackgroundColor3 = theme.panel,
            AutoButtonColor = true,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamBold,
            TextSize = 9,
            TextColor3 = theme.subtext,
            Text = label,
            ZIndex = 42,
            Parent = bar,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 8) }).Parent = b
        new("UIStroke", { Color = theme.stroke, Thickness = 1, Transparency = 0.4 }).Parent = b
        mobile.btns[key] = b
        return b
    end

    local btnAll     = makeBtn("all",     "TUDO",    22)
    local btnParry   = makeBtn("parry",   "PARRY",   77)
    local btnCounter = makeBtn("counter", "COUNTER", 132)
    local btnAPB     = makeBtn("apb",     "APB",     187)
    local btnDsync   = makeBtn("dsync",   "DSYNC",   242)

    local function setStyle(btn, on)
        if not btn then return end
        btn.BackgroundColor3 = on and theme.accent or theme.panel
        btn.TextColor3 = on and theme.onAccent or theme.subtext
    end

    local function refresh()
        if not bar then return end
        bar.Visible = (config.MobileControls ~= false) and (uis.TouchEnabled == true)
        setStyle(btnAll, config.AutoParry and config.AutoCounter)
        setStyle(btnParry, config.AutoParry)
        setStyle(btnCounter, config.AutoCounter)
        setStyle(btnAPB, config.APBreaker)
        setStyle(btnDsync, config.DSync)
    end
    mobile.refresh = refresh

    btnAll.MouseButton1Click:Connect(function()
        deps.triggerToggleAll()
        refresh()
    end)
    btnCounter.MouseButton1Click:Connect(function()
        deps.setAutoCounter(not config.AutoCounter)
        log(("[Gakuran AC] Auto Counter: %s"):format(config.AutoCounter and "ON" or "OFF"))
        refresh()
    end)
    btnAPB.MouseButton1Click:Connect(function()
        deps.setAPBreaker(not config.APBreaker)
        log(("[Gakuran AC] AP Breaker: %s"):format(config.APBreaker and "ON" or "OFF"))
        refresh()
    end)
    btnDsync.MouseButton1Click:Connect(function()
        deps.setDsync(not config.DSync)
        log(("[Gakuran AC] Dsync: %s"):format(config.DSync and "ON" or "OFF"))
        refresh()
    end)

    -- PARRY: Toggle = toque liga/desliga; Hold = segure o botao enquanto mira.
    local parryHeld = false
    btnParry.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            if config.ParryActivationMode == "hold" then
                parryHeld = true
                mobile.parryHeld = true
                if not config.AutoParry then
                    deps.setAutoParry(true)
                    refresh()
                end
            end
        end
    end)
    btnParry.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            if parryHeld then
                parryHeld = false
                mobile.parryHeld = false
                if config.AutoParry then
                    deps.setAutoParry(false)
                    refresh()
                end
            end
        end
    end)
    btnParry.MouseButton1Click:Connect(function()
        if config.ParryActivationMode ~= "hold" then
            deps.setAutoParry(not config.AutoParry)
            log(("[Gakuran AC] Auto Parry: %s"):format(config.AutoParry and "ON" or "OFF"))
            refresh()
        end
    end)
    track(uis.InputEnded:Connect(function(input)
        if parryHeld and (input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1) then
            parryHeld = false
            mobile.parryHeld = false
            if config.AutoParry then
                deps.setAutoParry(false)
                refresh()
            end
        end
    end))

    -- Arrastar a barra pela alca "≡".
    local mobileDrag = nil
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1 then
            mobileDrag = {
                x = bar.AbsolutePosition.X,
                y = bar.AbsolutePosition.Y,
                px = input.Position.X,
                py = input.Position.Y,
            }
        end
    end)
    track(uis.InputChanged:Connect(function(input)
        if mobileDrag and (input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseMovement) then
            local dx = input.Position.X - mobileDrag.px
            local dy = input.Position.Y - mobileDrag.py
            bar.Position = UDim2.new(0, math.floor(mobileDrag.x + dx + 0.5), 0, math.floor(mobileDrag.y + dy + 0.5))
        end
    end))
    track(uis.InputEnded:Connect(function(input)
        if mobileDrag and (input.UserInputType == Enum.UserInputType.Touch
            or input.UserInputType == Enum.UserInputType.MouseButton1) then
            mobileDrag = nil
        end
    end))

    addRefresh(refresh)
    refresh()
end

-- ===================== TIMING DO CRIT (M2) ==========================
-- O evento StyleCritWindup carrega os mesmos tres numeros usados pelo
-- CritCinematicFx.Windup do jogo: (preSpeed, postSpeed, clipThreshold).
-- O contato/hitbox real acontece em clipThreshold / preSpeed (que ja inclui
-- o piso CritWindupFloor). Quando o evento nao chega (estilos sem FX temporal
-- ou pacote unreliable perdido), calculamos o timing pelo CombatConfig do jogo.
local function cvhubCritSharedModule(state, rs, safeRequirePath, key, names)
    local cached = state[key]
    if cached == nil then
        cached = safeRequirePath(rs, names) or false
        state[key] = cached
    end
    if cached then
        return cached
    end
    return nil
end

local function cvhubCritTimingFromConfig(state, model, getStyleKey, getCombatConfig, getCombatUtils, safeRequirePath, rs, speedHint)
    local CC = getCombatConfig()
    if not CC then
        return nil
    end
    local style = getStyleKey(model)
    local configKey = style
    local awakened = cvhubCritSharedModule(state, rs, safeRequirePath, "modCombatAwakenedUtils", { "Shared", "Utils", "CombatAwakenedUtils" })
    if awakened and type(awakened.ConfigKey) == "function" then
        local ok, key = pcall(awakened.ConfigKey, model, style)
        if ok and type(key) == "string" and key ~= "" then
            configKey = key
        end
    end
    local speed = tonumber(speedHint)
    if not speed or speed <= 0 then
        speed = 1
        local CU = getCombatUtils()
        if CU and type(CU.GetCharacterAttackSpeedMultiplier) == "function" then
            local ok, v = pcall(CU.GetCharacterAttackSpeedMultiplier, model)
            if ok and type(v) == "number" and v > 0 then
                speed = v
            end
        end
        if CC and type(CC.CapStyleM2HeightSpeed) == "function" then
            local ok, v = pcall(CC.CapStyleM2HeightSpeed, configKey, speed)
            if ok and type(v) == "number" and v > 0 then
                speed = v
            end
        end
        if CC and type(CC.GetStyleNumber) == "function" then
            local ok, v = pcall(CC.GetStyleNumber, configKey, "M2SwingSpeed", 1)
            if ok and type(v) == "number" and v > 0 then
                speed = speed * v
            end
        end
    end
    local delay = nil
    if CC and type(CC.GetStyleM2HitboxDelay) == "function" then
        local variantId = nil
        local step = cvhubCritSharedModule(state, rs, safeRequirePath, "modCombatStepUtils", { "Shared", "Utils", "CombatStepUtils" })
        if step and type(step.ResolveM2VariantId) == "function" then
            local ok, v = pcall(step.ResolveM2VariantId, style, model)
            if ok and type(v) == "string" then
                variantId = v
            end
        end
        local hakariDouble = (style == "hakari" and model:GetAttribute("HakariM2DoubleWindow") == true)
        local ok, v = pcall(CC.GetStyleM2HitboxDelay, configKey, hakariDouble, variantId)
        if ok and type(v) == "number" then
            delay = v
        end
    end
    if not delay and CC and type(CC.GetStyleNumber) == "function" then
        local ok, v = pcall(CC.GetStyleNumber, configKey, "M2HitboxDelay", 0.3)
        if ok and type(v) == "number" then
            delay = v
        end
    end
    if not delay then
        local d = CC and type(CC.M2) == "table" and CC.M2.DefaultHitboxDelay
        delay = (type(d) == "number" and d) or 0.3
    end
    local windup
    if CC and type(CC.GetScaledHitboxDelay) == "function" then
        local ok, v = pcall(CC.GetScaledHitboxDelay, delay, speed)
        if ok and type(v) == "number" then
            windup = v
        end
    end
    if not windup then
        local extra = 0.012
        if CC and type(CC.Shared) == "table" and type(CC.Shared.HitboxWindupExtra) == "number" then
            extra = CC.Shared.HitboxWindupExtra
        end
        windup = (delay + extra) / math.max(0.05, speed)
    end
    local floor = 0
    if CC and type(CC.M2) == "table" and type(CC.M2.MinWindup) == "number" then
        floor = CC.M2.MinWindup
    end
    local tuning = cvhubCritSharedModule(state, rs, safeRequirePath, "modBalance1212Tuning", { "Shared", "Config", "Balance1212Tuning" })
    if tuning and type(tuning.CritWindupFloor) == "function" then
        local ok, v = pcall(tuning.CritWindupFloor, style, floor, speed)
        if ok and type(v) == "number" and v > 0 then
            floor = v
        end
    end
    local hitWindup = math.max(windup or 0, floor or 0)
    if hitWindup <= 0 then
        hitWindup = 0.4
    end
    local hitDur = 0.15 / math.max(0.05, speed)
    if CC and type(CC.GetStyleM2HitboxDuration) == "function" then
        local ok, v = pcall(CC.GetStyleM2HitboxDuration, configKey)
        if ok and type(v) == "number" and v > 0 then
            hitDur = v / math.max(0.05, speed)
        end
    end
    return hitWindup, speed, hitDur
end

-- Traduz os argumentos do StyleCritWindup (preSpeed, postSpeed, remapClip)
-- para o instante real do contato/hitbox. A fonte principal passa a ser o
-- proprio CombatConfig do jogo (mesmas funcoes do startCrit); os argumentos
-- do evento ficam como fallback e para logs/velocidade.
local function cvhubCritResolveTiming(state, model, getStyleKey, getCombatConfig, getCombatUtils, safeRequirePath, rs, preSpeed, postSpeed, remapClip, defaultDurMs, fallbackWindupMs)
    local pre = tonumber(preSpeed)
    local post = tonumber(postSpeed)
    local clip = tonumber(remapClip)
    local durMs = tonumber(defaultDurMs) or 150
    local spd = (post and post > 0) and post or ((pre and pre > 0) and pre or 1)
    local wCfg, sCfg, dCfg = cvhubCritTimingFromConfig(
        state, model, getStyleKey, getCombatConfig, getCombatUtils,
        safeRequirePath, rs, nil
    )
    if wCfg and wCfg > 0 then
        local outSpd = (sCfg and sCfg > 0) and sCfg or spd
        local outDur = dCfg or (durMs / 1000 / math.max(outSpd, 0.05))
        return math.clamp(wCfg, 0.03, 1.5), outSpd, math.clamp(outDur, 0.05, 0.65), "config"
    end
    if clip and clip > 0 and pre and pre > 0 then
        -- Coeficientes do CritCinematicFx.Windup: o contato ocorre em clip/pre.
        local wind = math.clamp(clip / pre, 0.03, 1.5)
        local dur = durMs / 1000 / math.max(spd, 0.05)
        return wind, spd, math.clamp(dur, 0.05, 0.65), "event"
    end
    local w = (tonumber(fallbackWindupMs) or 450) / 1000
    local dur = durMs / 1000 / math.max(spd, 0.05)
    return math.clamp(w, 0.03, 1.5), spd, math.clamp(dur, 0.05, 0.65), "fallback"
end

-- Calibra a latencia de ida (servidor -> cliente) usando o serverStart que vem
-- no M1Windup. Isso evita depender de GetNetworkPing ser ida ou ida+volta.
local function cvhubRecordLatency(state, serverStart, nowServer)
    if type(serverStart) ~= "number" or type(nowServer) ~= "number" then
        return
    end
    local lag = nowServer - serverStart
    if lag <= 0 or lag > 0.75 then
        return
    end
    local list = state.latencySamples
    if not list then
        list = {}
        state.latencySamples = list
    end
    list[#list + 1] = lag
    if #list > 8 then
        table.remove(list, 1)
    end
    local lo, lo2 = math.huge, math.huge
    for i = 1, #list do
        local v = list[i]
        if v < lo then
            lo2 = lo
            lo = v
        elseif v < lo2 then
            lo2 = v
        end
    end
    state.measuredLatency = (#list >= 3 and lo2 or lo)
end

local function cvhubLatency(state, getPingFn)
    local measured = state.measuredLatency
    if type(measured) == "number" and measured > 0 then
        return measured
    end
    local p = 0
    if type(getPingFn) == "function" then
        local ok, v = pcall(getPingFn)
        if ok and type(v) == "number" and v > 0 then
            p = v
        end
    end
    -- Fallback enquanto nao houve M1Windup: metade do ping (RTT) como ida.
    return p * 0.5
end

-- Antecedencia total do Block. O Block.lua manda o timestamp do cliente
-- (GetServerTimeNow) junto com o Activated, entao o alvo seguro fica ~100ms
-- antes do golpe: cobre tanto validacao por timestamp quanto por chegada no
-- servidor em pings normais, sem passar da janela de 125ms.
local function cvhubPressLead(config)
    local leadS = math.max(0, (tonumber(config.ParryLeadMs) or 60) / 1000)
    local comp = math.clamp(tonumber(config.PingCompensation) or 1, 0.5, 1.5)
    local total = leadS + (0.035 * comp)
    return math.clamp(total, 0.04, 0.10)
end

-- Log de diagnostico em arquivo (somente com Debug ligado). Fica no workspace
-- do executor como CVHub_debug_log.txt; nao usa print/warn no console.
local CVHUB_DIAG_ATTRS = {
    "Blocking", "GuardBroken", "PerfectBlocking", "Parried", "ParryWindowDisabled",
    "ParryBuffered", "Stunned", "GrabSlamDefend", "Equip", "CantAnything", "M2Cooldown",
}

local function cvhubDiag(state, enabled, msg)
    if not enabled or type(writefile) ~= "function" then
        return
    end
    local buf = state.diagBuffer
    if not buf then
        buf = {}
        state.diagBuffer = buf
    end
    local now = (type(tick) == "function") and tick() or os.clock()
    buf[#buf + 1] = string.format("[%.3f] %s", now, tostring(msg))
    if #buf > 160 then
        table.remove(buf, 1)
    end
    pcall(writefile, "CVHub_debug_log.txt", table.concat(buf, "\n") .. "\n")
end

local function cvhubResolveBind(v)
    if typeof(v) == "EnumItem" then
        return v
    end
    if type(v) == "string" then
        local ok, key = pcall(function()
            return Enum.KeyCode[v]
        end)
        if ok and key then
            return key
        end
        ok, key = pcall(function()
            return Enum.UserInputType[v]
        end)
        if ok and key then
            return key
        end
    end
    return nil
end

local function cvhubMatchesBind(bind, input)
    if not bind or not input then
        return false
    end
    local etype = bind.EnumType
    if etype == Enum.KeyCode then
        return input.KeyCode == bind
    end
    if etype == Enum.UserInputType then
        return input.UserInputType == bind
    end
    return false
end

local function cvhubBindFromInput(input)
    if not input then
        return nil
    end
    local kc = input.KeyCode
    if kc and kc ~= Enum.KeyCode.Unknown then
        return kc
    end
    local ut = input.UserInputType
    if ut and ut ~= Enum.UserInputType.None then
        local ok, name = pcall(function()
            return ut.Name
        end)
        if ok and type(name) == "string" and string.match(name, "^MouseButton%d+$") then
            return ut
        end
    end
    return nil
end

local function cvhubM1WouldHit(attacker, localChar, style, combo, hitTime, nowServer, getCombatConfig, getCombatUtils)
    if not attacker or not localChar then
        return true, "sem alvo"
    end
    local function flagTrue(name)
        local ok, v = pcall(function()
            return localChar:GetAttribute(name)
        end)
        return ok and v == true
    end
    if flagTrue("IFRAMES") then return false, "IFRAMES" end
    if flagTrue("EvasiveIFrames") then return false, "EvasiveIFrames" end
    if flagTrue("PerfectBlocking") then return false, "PerfectBlocking" end
    if flagTrue("Blocking") then return false, "Blocking" end
    if flagTrue("Downed") then return false, "Downed" end

    local CU = getCombatUtils()
    local CC = getCombatConfig()
    if not CU or not CC then
        return true, "sem config"
    end
    local aRoot = attacker:FindFirstChild("HumanoidRootPart")
    local lRoot = localChar:FindFirstChild("HumanoidRootPart")
    if not aRoot or not lRoot then
        return true, "sem root"
    end

    local height = nil
    if type(CU.GetCharacterHeight) == "function" then
        local ok, h = pcall(CU.GetCharacterHeight, attacker)
        if ok and type(h) == "number" then
            height = h
        end
    end
    local sizeMul = 1
    if height and type(CU.GetHitboxSizeMultiplier) == "function" then
        local ok, v = pcall(CU.GetHitboxSizeMultiplier, height)
        if ok and type(v) == "number" and v > 0 then
            sizeMul = v
        end
    end
    local offsetMul = 1
    if height and type(CU.GetHitboxOffsetMultiplier) == "function" then
        local ok, v = pcall(CU.GetHitboxOffsetMultiplier, height)
        if ok and type(v) == "number" and v > 0 then
            offsetMul = v
        end
    end

    local boxSize = Vector3.new(4, 4, 4) * sizeMul
    local forwardOffset = 4 * offsetMul
    if type(CC.GetStyleHitboxForwardOffset) == "function" then
        local ok, v = pcall(CC.GetStyleHitboxForwardOffset, style, "M1")
        if ok and type(v) == "number" then
            forwardOffset = v * offsetMul
        end
    end
    if type(CU.ExtendMeleeHitbox) == "function" then
        local ok, newSize, newOffset = pcall(CU.ExtendMeleeHitbox, attacker, boxSize, forwardOffset)
        if ok then
            if typeof(newSize) == "Vector3" then
                boxSize = newSize
            end
            if type(newOffset) == "number" then
                forwardOffset = newOffset
            end
        end
    end
    local gap = (forwardOffset - (boxSize.Z * 0.5)) - 1
    if gap > 0 then
        boxSize = boxSize + Vector3.new(0, 0, gap)
        forwardOffset = forwardOffset - (gap * 0.5)
    end

    local stepStuds = 0
    if type(CC.GetStyleM1StepForwardStuds) == "function" then
        local ok, v = pcall(CC.GetStyleM1StepForwardStuds, style, combo or 1)
        if ok and type(v) == "number" and v > 0 then
            stepStuds = v
        end
    end

    local dt = math.clamp((tonumber(hitTime) or nowServer) - nowServer, 0, 0.4)
    local aVel = aRoot.AssemblyLinearVelocity
    if typeof(aVel) ~= "Vector3" then
        aVel = Vector3.new(0, 0, 0)
    end
    local lVel = lRoot.AssemblyLinearVelocity
    if typeof(lVel) ~= "Vector3" then
        lVel = Vector3.new(0, 0, 0)
    end
    local aPos = aRoot.Position + (aVel * dt)
    local lPos = lRoot.Position + (lVel * dt)
    local cf = CFrame.new(aPos) * aRoot.CFrame.Rotation * CFrame.new(0, 0, -forwardOffset)
    local okPt, p = pcall(function()
        return cf:PointToObjectSpace(lPos)
    end)
    if not okPt or typeof(p) ~= "Vector3" then
        return true, "sem geometria"
    end

    local margin = 1.4
    local maxX = (boxSize.X * 0.5) + margin
    local maxY = (boxSize.Y * 0.5) + margin
    local maxZ = (boxSize.Z * 0.5) + margin + math.min(stepStuds, 8) * 0.8
    if math.abs(p.X) <= maxX and math.abs(p.Y) <= maxY and math.abs(p.Z) <= maxZ then
        return true, "dentro"
    end
    return false, string.format("fora dx=%.2f dy=%.2f dz=%.2f", p.X, p.Y, p.Z)
end

-- ============================================================================
-- ESP / HUD (vida, estilo e cooldown do M2/R) — fora do CVHubMain p/ locals
-- ============================================================================
local function cvhubInitESP(deps)
    local config = deps.config or {}
    local theme = deps.theme or {}
    local players = deps.players
    local localPlayer = deps.localPlayer
    local Workspace = deps.workspace
    local RunService = deps.runService
    local menuGui = deps.menuGui
    if not (players and localPlayer and Workspace and RunService) then
        return { Destroy = function() end }
    end

    local parent = nil
    pcall(function()
        parent = menuGui and menuGui.Parent or nil
    end)
    if not parent then
        local okPG, pg = pcall(function() return localPlayer:WaitForChild("PlayerGui") end)
        if okPG then parent = pg end
    end

    -- Remove instância antiga (reinjeção segura)
    pcall(function()
        if parent then
            for _, ch in ipairs(parent:GetChildren()) do
                if ch ~= menuGui and ch:IsA("ScreenGui")
                    and (ch.Name == "CVHub_ESP" or ch.Name == "CVHubESP") then
                    ch:Destroy()
                end
            end
        end
    end)

    local espGui = Instance.new("ScreenGui")
    espGui.Name = "CVHub_ESP"
    espGui.ResetOnSpawn = false
    espGui.IgnoreGuiInset = true
    espGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local order = tonumber(menuGui and menuGui.DisplayOrder) or 999999
    espGui.DisplayOrder = math.max(1, order - 1)
    espGui.Enabled = true
    if type(syn) == "table" and type(syn.protect_gui) == "function" then
        pcall(syn.protect_gui, espGui)
    end
    local parentOk = false
    if parent then
        parentOk = pcall(function() espGui.Parent = parent end)
    end
    if not parentOk or espGui.Parent == nil then
        pcall(function() espGui.Parent = localPlayer:WaitForChild("PlayerGui") end)
    end
    if espGui.Parent == nil then
        return { Destroy = function() pcall(function() espGui:Destroy() end) end }
    end

    local P = {
        bg = Color3.fromRGB(11, 13, 19),
        panel = Color3.fromRGB(18, 22, 32),
        border = Color3.fromRGB(52, 62, 82),
        track = Color3.fromRGB(38, 45, 60),
        text = Color3.fromRGB(242, 245, 250),
        sub = Color3.fromRGB(154, 164, 184),
        ready = Color3.fromRGB(110, 231, 168),
        cool = Color3.fromRGB(255, 176, 88),
        style = Color3.fromRGB(164, 196, 255),
        danger = Color3.fromRGB(240, 86, 86),
        warn = Color3.fromRGB(255, 196, 80),
    }

    local function make(className, props, parentObj)
        local inst = Instance.new(className)
        if props then
            for k, v in pairs(props) do
                inst[k] = v
            end
        end
        if parentObj then
            inst.Parent = parentObj
        end
        return inst
    end
    local function corner(inst, radius)
        make("UICorner", { CornerRadius = UDim.new(0, radius or 5) }, inst)
    end
    local function addStroke(inst, color, thickness, transparency)
        return make("UIStroke", {
            Color = color or P.border,
            Thickness = thickness or 1,
            Transparency = transparency or 0.35,
        }, inst)
    end
    local function healthColor(pct)
        if pct > 0.6 then return P.ready end
        if pct > 0.3 then return P.warn end
        return P.danger
    end
    local function serverNow()
        local ok, t = pcall(function() return Workspace:GetServerTimeNow() end)
        if ok and type(t) == "number" then return t end
        return os.time()
    end
    local function getM2Total(model, styleKey)
        -- Fallback quando M2CooldownEndsAt não vem replicado. O valor real
        -- (M2CooldownEndsAt) é usado sempre que presente; 8s é o cooldown base.
        return 8
    end
    local function readStyleRaw(model, plr)
        local data = model and model:FindFirstChild("PlayerData")
        if data then
            local v = data:GetAttribute("CombatStyleOverride")
            if type(v) == "string" and v ~= "" then return v end
            v = data:GetAttribute("CombatStyle")
            if type(v) == "string" and v ~= "" then return v end
        end
        if model then
            local v = model:GetAttribute("CombatStyleOverride")
            if type(v) == "string" and v ~= "" then return v end
            v = model:GetAttribute("CombatStyle")
            if type(v) == "string" and v ~= "" then return v end
        end
        if plr then
            local v = plr:GetAttribute("CombatStyleOverride")
            if type(v) == "string" and v ~= "" then return v end
            v = plr:GetAttribute("CombatStyle")
            if type(v) == "string" and v ~= "" then return v end
        end
        return nil
    end
    local function styleKeyFromRaw(raw)
        if type(raw) == "string" and raw ~= "" then
            return string.lower(raw)
        end
        return "basic"
    end
    local function getStyleKeySafe(model)
        return styleKeyFromRaw(readStyleRaw(model, nil))
    end
    local function getStyleDisplay(plr, model)
        local raw = readStyleRaw(model, plr)
        if type(raw) ~= "string" or raw == "" then raw = "Basic" end
        local key = styleKeyFromRaw(raw)
        local display = raw
        if #display > 3 and display:sub(1, 3) == "Old" then
            display = display:sub(4)
        end
        display = display:gsub("(%l)(%u)", "%1 %2")
        return display, key
    end
    -- Retorna (restante, total, emCooldown). Usa M2Cooldown + M2CooldownEndsAt
    -- (atributos que o próprio cliente do jogo usa); se faltar EndsAt, estima
    -- pelo cooldown total do estilo.
    local function getM2State(entry, model, styleKey)
        local cooling = model:GetAttribute("M2Cooldown") == true
        local nowLocal = os.clock()
        local function total()
            local t = tonumber(entry.totalCooldown)
            if not t or t <= 0 then
                t = getM2Total(model, styleKey or getStyleKeySafe(model))
                entry.totalCooldown = t
            end
            return t
        end
        if not cooling then
            entry.wasCooling = false
            entry.fallbackUntil = 0
            return 0, tonumber(entry.totalCooldown) or 0, false
        end
        local endsAt = tonumber(model:GetAttribute("M2CooldownEndsAt"))
        if endsAt and endsAt > 0 then
            local rem = endsAt - serverNow()
            if rem > 0 then
                entry.wasCooling = true
                return rem, total(), true
            elseif rem > -0.5 then
                entry.wasCooling = true
                return 0, total(), true
            end
        end
        if entry.wasCooling ~= true or not entry.fallbackUntil or entry.fallbackUntil <= 0 then
            entry.totalCooldown = total()
            entry.fallbackUntil = nowLocal + entry.totalCooldown
        end
        entry.wasCooling = true
        local rem = entry.fallbackUntil - nowLocal
        if rem < 0 then rem = 0 end
        return rem, total(), true
    end

    -- ---------- HUD próprio (canto inferior esquerdo) ----------
    local selfPanel = make("Frame", {
        Name = "OwnStatus",
        Parent = espGui,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 18, 1, -18),
        Size = UDim2.new(0, 258, 0, 78),
        BackgroundColor3 = P.bg,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Visible = false,
        Active = false,
    })
    corner(selfPanel, 11)
    local selfStroke = addStroke(selfPanel, theme.accent or P.border, 1.2, 0.2)
    local selfAccent = make("Frame", {
        Parent = selfPanel,
        Position = UDim2.new(0, 0, 0, 8),
        Size = UDim2.new(0, 3, 0, 62),
        BackgroundColor3 = theme.accent or P.ready,
        BorderSizePixel = 0,
    })
    corner(selfAccent, 2)
    make("TextLabel", {
        Parent = selfPanel, Position = UDim2.new(0, 14, 0, 7), Size = UDim2.new(0, 120, 0, 12),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 9,
        TextColor3 = P.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = "SUA VIDA",
    })
    local selfHpText = make("TextLabel", {
        Name = "OwnHpText",
        Parent = selfPanel, Position = UDim2.new(1, -140, 0, 5), Size = UDim2.new(0, 126, 0, 16),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = P.text, TextXAlignment = Enum.TextXAlignment.Right, Text = "",
    })
    local selfHpTrack = make("Frame", {
        Parent = selfPanel, Position = UDim2.new(0, 14, 0, 25), Size = UDim2.new(1, -28, 0, 8),
        BackgroundColor3 = P.track, BorderSizePixel = 0,
    })
    corner(selfHpTrack, 4)
    local selfHpFill = make("Frame", {
        Name = "OwnHpFill",
        Parent = selfHpTrack, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = P.ready, BorderSizePixel = 0,
    })
    corner(selfHpFill, 4)
    make("TextLabel", {
        Parent = selfPanel, Position = UDim2.new(0, 14, 0, 38), Size = UDim2.new(0, 150, 0, 15),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10,
        TextColor3 = P.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = "R  (M2 / HEAVY)",
    })
    local selfRText = make("TextLabel", {
        Name = "OwnRText",
        Parent = selfPanel, Position = UDim2.new(1, -140, 0, 36), Size = UDim2.new(0, 126, 0, 16),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11,
        TextColor3 = P.ready, TextXAlignment = Enum.TextXAlignment.Right, Text = "",
    })
    local selfRTrack = make("Frame", {
        Parent = selfPanel, Position = UDim2.new(0, 14, 0, 61), Size = UDim2.new(1, -28, 0, 5),
        BackgroundColor3 = P.track, BorderSizePixel = 0,
    })
    corner(selfRTrack, 3)
    local selfRFill = make("Frame", {
        Name = "OwnRFill",
        Parent = selfRTrack, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = P.ready, BorderSizePixel = 0,
    })
    corner(selfRFill, 3)

    -- ---------- Tags dos jogadores ----------
    local tags = {}
    local function createTag(plr)
        local root = make("Frame", {
            Name = "CVHubPlayerTag",
            Parent = espGui,
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(0, 178, 0, 54),
            BackgroundColor3 = P.bg,
            BackgroundTransparency = 0.12,
            BorderSizePixel = 0,
            Visible = false,
            Active = false,
            ZIndex = 2,
        })
        corner(root, 7)
        local rootStroke = addStroke(root, P.border, 1, 0.35)
        local nameLbl = make("TextLabel", {
            Name = "PlayerName",
            Parent = root, Position = UDim2.new(0, 8, 0, 4), Size = UDim2.new(0, 102, 0, 17),
            BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11,
            TextColor3 = P.text, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 3,
        })
        local hpLbl = make("TextLabel", {
            Name = "PlayerHpText",
            Parent = root, Position = UDim2.new(1, -66, 0, 4), Size = UDim2.new(0, 58, 0, 17),
            BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10,
            TextColor3 = P.text, TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 3,
        })
        local barBack = make("Frame", {
            Parent = root, Position = UDim2.new(0, 8, 0, 23), Size = UDim2.new(1, -16, 0, 5),
            BackgroundColor3 = P.track, BorderSizePixel = 0, ZIndex = 3,
        })
        corner(barBack, 3)
        local barFill = make("Frame", {
            Name = "PlayerHpFill",
            Parent = barBack, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = P.ready,
            BorderSizePixel = 0, ZIndex = 4,
        })
        corner(barFill, 3)
        local styleLbl = make("TextLabel", {
            Name = "PlayerStyle",
            Parent = root, Position = UDim2.new(0, 8, 0, 32), Size = UDim2.new(0, 84, 0, 16),
            BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 10,
            TextColor3 = P.style, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 3,
        })
        local m2Lbl = make("TextLabel", {
            Name = "PlayerM2",
            Parent = root, Position = UDim2.new(1, -92, 0, 32), Size = UDim2.new(0, 84, 0, 16),
            BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10,
            TextColor3 = P.ready, TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 3,
        })
        return {
            root = root, stroke = rootStroke, nameLbl = nameLbl, hpLbl = hpLbl,
            barFill = barFill, styleLbl = styleLbl, m2Lbl = m2Lbl, player = plr,
            wasCooling = false, fallbackUntil = 0, totalCooldown = nil,
            styleAt = 0, styleKey = nil, lastName = nil, lastHpStr = nil,
            lastStyle = nil, lastM2Text = nil,
        }
    end

    local function updatePlayerTags()
        local show = config.ShowPlayerESP == true
        local cam = Workspace.CurrentCamera
        local nowL = os.clock()
        if show and cam then
            for _, plr in ipairs(players:GetPlayers()) do
                if plr ~= localPlayer and plr.Parent ~= nil then
                    local char = plr.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    local part = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
                    local tag = tags[plr]
                    if char and hum and part and hum.Health > 0 then
                        if not tag then
                            tag = createTag(plr)
                            tags[plr] = tag
                        end
                        local wp = part.Position + Vector3.new(0, 3.0, 0)
                        local okW, sp = pcall(function() return cam:WorldToViewportPoint(wp) end)
                        local vp = cam.ViewportSize
                        if okW and sp and sp.Z and sp.Z > 0 and vp
                            and sp.X >= -40 and sp.X <= vp.X + 40
                            and sp.Y >= -30 and sp.Y <= vp.Y + 90 then
                            tag.root.Visible = true
                            tag.root.Position = UDim2.new(0, math.floor(sp.X + 0.5), 0, math.floor(sp.Y + 0.5))
                            local disp = plr.DisplayName
                            if type(disp) ~= "string" or disp == "" then disp = plr.Name end
                            if tag.lastName ~= disp then
                                tag.lastName = disp
                                tag.nameLbl.Text = disp
                            end
                            local hp = tonumber(hum.Health) or 0
                            local maxHp = tonumber(hum.MaxHealth) or 100
                            if maxHp <= 0 then maxHp = 100 end
                            local pct = math.clamp(hp / maxHp, 0, 1)
                            local hpStr = string.format("%d/%d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))
                            if tag.lastHpStr ~= hpStr then
                                tag.lastHpStr = hpStr
                                tag.hpLbl.Text = hpStr
                            end
                            local hcol = healthColor(pct)
                            tag.barFill.Size = UDim2.new(pct, 0, 1, 0)
                            tag.barFill.BackgroundColor3 = hcol
                            tag.stroke.Color = hcol
                            tag.stroke.Transparency = 0.35
                            if nowL >= tag.styleAt then
                                tag.styleAt = nowL + 0.5
                                local styleName, styleKey = getStyleDisplay(plr, char)
                                if tag.styleKey ~= styleKey then
                                    tag.styleKey = styleKey
                                    tag.totalCooldown = nil
                                end
                                if tag.lastStyle ~= styleName then
                                    tag.lastStyle = styleName
                                    tag.styleLbl.Text = styleName
                                end
                            end
                            local rem, total, cooling = getM2State(tag, char, tag.styleKey)
                            local m2Text, m2Col
                            if cooling then
                                if rem > 0.05 then
                                    m2Text = string.format("M2 %.1fs", rem)
                                else
                                    m2Text = "M2 0.0s"
                                end
                                m2Col = P.cool
                            else
                                m2Text = "M2 PRONTO"
                                m2Col = P.ready
                            end
                            if tag.lastM2Text ~= m2Text then
                                tag.lastM2Text = m2Text
                                tag.m2Lbl.Text = m2Text
                            end
                            tag.m2Lbl.TextColor3 = m2Col
                        else
                            tag.root.Visible = false
                        end
                    elseif tag then
                        tag.root.Visible = false
                    end
                end
            end
        else
            for _, tag in pairs(tags) do
                if tag.root.Visible then tag.root.Visible = false end
            end
        end
        for plr, tag in pairs(tags) do
            if plr.Parent == nil then
                pcall(function() tag.root:Destroy() end)
                tags[plr] = nil
            end
        end
    end

    local ownEntry = { wasCooling = false, fallbackUntil = 0, totalCooldown = nil }
    local ownStyleKey = nil
    local ownStyleAt = 0
    local lastOwnHp, lastOwnRText = nil, nil
    local function updateSelf()
        local show = config.ShowOwnHealth == true
        local char = localPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (show and char and hum and hum.Health > 0) then
            if selfPanel.Visible then selfPanel.Visible = false end
            ownEntry.wasCooling = false
            ownEntry.fallbackUntil = 0
            return
        end
        selfPanel.Visible = true
        local nowL = os.clock()
        if nowL >= ownStyleAt then
            ownStyleAt = nowL + 0.5
            local key = getStyleKeySafe(char)
            if ownStyleKey ~= key then
                ownStyleKey = key
                ownEntry.totalCooldown = nil
            end
        end
        local hp = tonumber(hum.Health) or 0
        local maxHp = tonumber(hum.MaxHealth) or 100
        if maxHp <= 0 then maxHp = 100 end
        local pct = math.clamp(hp / maxHp, 0, 1)
        local hpStr = string.format("%d / %d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))
        if lastOwnHp ~= hpStr or selfHpText.Text ~= hpStr then
            lastOwnHp = hpStr
            selfHpText.Text = hpStr
        end
        local hcol = healthColor(pct)
        selfHpFill.Size = UDim2.new(pct, 0, 1, 0)
        selfHpFill.BackgroundColor3 = hcol
        local rem, total, cooling = getM2State(ownEntry, char, ownStyleKey)
        local rText, rCol, rFrac
        if cooling then
            rCol = P.cool
            rFrac = (total and total > 0) and math.clamp(rem / total, 0, 1) or 0
            if rem > 0.05 then
                rText = string.format("R %.1fs", rem)
            else
                rText = "R 0.0s"
            end
        else
            rText = "R PRONTO"
            rCol = P.ready
            rFrac = 1
        end
        if lastOwnRText ~= rText then
            lastOwnRText = rText
            selfRText.Text = rText
        end
        selfRText.TextColor3 = rCol
        selfRFill.Size = UDim2.new(rFrac, 0, 1, 0)
        selfRFill.BackgroundColor3 = rCol
        selfStroke.Color = theme.accent or P.border
        selfAccent.BackgroundColor3 = theme.accent or P.ready
    end

    local function updateAll()
        updatePlayerTags()
        updateSelf()
    end
    local conn = nil
    pcall(function()
        conn = RunService.RenderStepped:Connect(function()
            pcall(updateAll)
        end)
    end)
    if conn and deps.track then
        deps.track(conn)
    end
    -- Importante: NÃO chamar updateAll() sincronamente aqui. A primeira
    -- atualização acontece no próximo RenderStepped, evitando mexer em
    -- identidade/require de módulos do jogo na thread principal do executor.

    return {
        Gui = espGui,
        Update = updateAll,
        Destroy = function()
            if conn then
                pcall(function() conn:Disconnect() end)
                conn = nil
            end
            pcall(function() espGui:Destroy() end)
        end,
    }
end

local function cvhubSafeInitESP(deps)
    local ok, obj = pcall(cvhubInitESP, deps)
    if ok then
        return obj
    end
    return nil
end

-- Remove o aviso antigo "CV Hub erro ao carregar" (inclusive de uma execução
-- anterior que falhou durante o carregamento do jogo e ficou preso na tela).
local function cvhubClearLoadErrorUi()
    local function clear(container)
        if not container then return end
        local ok, list = pcall(function() return container:GetChildren() end)
        if not ok or type(list) ~= "table" then return end
        for _, child in ipairs(list) do
            local nm = child and child.Name
            if nm == "CVHubLoadError" or nm == "CVHubMenu" or nm == "CVHub_ESP" or nm == "CVHubESP" then
                pcall(function() child:Destroy() end)
            end
        end
    end
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok then clear(hui) end
    end
    local okCg, cg = pcall(function() return game:GetService("CoreGui") end)
    if okCg then clear(cg) end
    local okPlayers, players = pcall(function() return game:GetService("Players") end)
    local lp = okPlayers and players and players.LocalPlayer or nil
    if lp then
        local okPg, pg = pcall(function()
            return lp:FindFirstChildOfClass("PlayerGui") or lp:FindFirstChild("PlayerGui")
        end)
        if okPg then clear(pg) end
    end
end

local function CVHubMain()
local ENV = (getgenv and getgenv()) or _G
if ENV.GakuranAutoCombat and typeof(ENV.GakuranAutoCombat.Destroy) == "function" then
    pcall(ENV.GakuranAutoCombat.Destroy)
end
pcall(cvhubClearLoadErrorUi)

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
    MenuKey          = "RightShift", -- abre/fecha o menu
    ShowMenuOnStart  = true,

    -- ----- AUTO PARRY -----
    AntiBugM1 = true,           -- só ativa o parry de M1 se o hitbox do M1 for realmente acertar
    ParryM1   = true,          -- parar M1 dos inimigos
    ParryCrit = true,          -- tentar parar o crit (M2) dos inimigos
    ParryRange = 26,           -- distância máx. (studs) para considerar o inimigo
    ParryLeadMs = 60,          -- ms ANTES do golpe para apertar o block
                               -- (60 ms = meio da janela de perfect block de 125 ms)
    BlockHoldAfterHitMs = 160, -- mantém o block apertado por + este tempo (ms) após o golpe

    -- ----- AUTO COUNTER -----
    CounterDelayMs = 100,      -- delay (ms) depois do início do crit inimigo p/ apertar M2
    CounterRange = 36,         -- distância máx. do inimigo que disparou o crit
    CounterMinIntervalMs = 600, -- intervalo mínimo (ms) entre tentativas automáticas de M2
    CounterUseKeyPress = true, -- true = tenta a tecla R (input real) primeiro; false = vai direto no M2.OnM2Activated()
    CounterKey = "R",          -- fallback de tecla caso não consiga ler o keybind "Heavy" do jogo
    CounterMaxAttempts = 3,    -- tentativas se o M2 não confirmar (ex.: lockout curto após soltar o block)
    CounterRetryDelayMs = 50,  -- espera (ms) entre tentativas

    -- ----- CÂMERA NO COUNTER (giro ao usar o R) -----
    CounterCamSpin = false,        -- gira a câmera no instante em que o Auto Counter aperta o R
    CounterCamSpinDegrees = 180,   -- ângulo do giro (30 a 360 graus)
    CounterCamSpinOutSpeed = 360,  -- velocidade máxima da ida (graus por segundo)
    CounterCamSpinBackSpeed = 360, -- velocidade máxima da volta (graus por segundo)
    CounterCamSpinLeft = false,    -- true = gira para a esquerda; false = gira para a direita
    CounterCamReturnLeadMs = 0,    -- ms antes do hit para a câmera já estar de volta ao ponto original

    -- ----- VIRADA NO R / M2 / HEAVY (manual, independente do Auto Counter) -----
    -- Preset legit: vira 90° de lado em 0,2s, segura virado no windup e puxa
    -- de volta para o oponente em 0,55s avançando 3 studs no instante do hit.
    AutoFaceR = true,          -- liga/desliga: virada automática em todo R/M2/Heavy (tecla, gamepad, touch)
    AutoFaceRange = 16,        -- distância máx. (studs) para escolher o inimigo válido mais próximo
    AutoFaceSmoothMs = 200,    -- velocidade da virada: ms para girar 90° (0 = instantânea; até 2000 = bem devagar)
    HeavyTurnDeg = 90,         -- graus que vira no aperto do R (0 a 720: acima de 360 dá volta completa)
    HeavyTurnSide = "dir",     -- "esq" ou "dir": para que lado vira no aperto
    HeavyPullDelayMs = 120,    -- atraso (ms) de reserva depois do R para começar a puxar de volta (quando o hit ainda não é conhecido)
    HeavyPullMs = 800,         -- duração (ms) do puxão de volta: giro até o oponente + avanço (quanto maior, mais lento)
    HeavyPullStuds = 3,        -- distância máx. (studs) que avança/puxa até o oponente
    HeavySidePct = 75,         -- % do windup do R que o personagem fica virado de lado/costas antes de puxar

    -- ----- LOOK SPEED DO AUTO PARRY -----
    ParryLookSpeed = 50,       -- 0..100: puxa a mira (câmera) para o agressor na hora do parry (0 = não puxa)

    -- ----- FOCO EM UM ALVO (1V1) -----
    FocusLock = true,          -- só dá parry, counter e puxa o R no alvo focado (ignora quem bate por trás/fora)
    FocusRange = 30,           -- distância máx. (studs) para escolher/travar o foco
    FocusFOV = 120,            -- campo de visão (graus) para escolher o foco automático
    FocusKey = "T",            -- tecla para alternar o foco manual entre os jogadores/NPCs próximos
    AutoFaceCfgV = 7,          -- versão do config da virada do R (migração automática)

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
    CustomAccent = Color3.fromRGB(255, 86, 86),        -- cor de destaque
    CustomBackground = Color3.fromRGB(15, 17, 23),     -- fundo do menu
    CustomPanel = Color3.fromRGB(26, 30, 41),          -- painéis/linhas
    CustomGradient = true,                             -- degradê no fundo
    CustomGradientColor = Color3.fromRGB(45, 15, 38),  -- cor final do degradê
    CustomGradientAngle = 35,                          -- ângulo do degradê (graus)
    CustomBackgroundTransparency = 0.0,                -- 0 = opaco, 0.5 = bem transparente

    -- ----- DSYNC (dessincronização: oponentes veem você parado/lagado) -----
    DSync = false,             -- liga/desliga o dsync
    DSyncKey = "F11",          -- tecla para ligar/desligar o dsync
    DSyncOffsetStuds = 2.0,    -- offset usado no truque de CFrame (studs)

    -- ----- AUTO SAVE -----
    AutoSave = true,           -- salva/carrega as configurações automaticamente

    -- ----- MOBILE / TOUCH -----
    MobileControls = true,     -- mostra a barra touch (TUDO / PARRY / COUNTER / APB / DSYNC) em dispositivos touch

    Debug = true,              -- logs internos (memória) - NUNCA imprime no console do Roblox
}

-- ===================== CONFIG AUTO-SAVE (arquivo) ==================
-- Salva o CONFIG em um arquivo no workspace do executor (CVHub_config.lua)
-- e carrega automaticamente na próxima injeção, para não precisar configurar
-- tudo de novo. Funciona com writefile/readfile/isfile/loadstring.
local CONFIG_FILE = "CVHub_config.lua"

local function cfgSerialize()
    local lines = { "return {" }
    local keys = {}
    for k in pairs(CONFIG) do
        keys[#keys + 1] = k
    end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v = CONFIG[k]
        local tv = type(v)
        if tv == "boolean" then
            lines[#lines + 1] = string.format("    [%q] = %s,", k, tostring(v))
        elseif tv == "number" then
            local n = v
            if n ~= n or n == math.huge or n == -math.huge then
                n = 0
            end
            lines[#lines + 1] = string.format("    [%q] = %.6f,", k, n)
        elseif tv == "string" and #v <= 128 then
            lines[#lines + 1] = string.format("    [%q] = %q,", k, v)
        elseif typeof(v) == "Color3" then
            lines[#lines + 1] = string.format(
                "    [%q] = {__color = {%.6f, %.6f, %.6f}},",
                k, v.R, v.G, v.B
            )
        end
    end
    lines[#lines + 1] = "}"
    return table.concat(lines, "\n")
end

local function cfgApplyLoaded(data)
    if type(data) ~= "table" then
        return
    end
    for k, v in pairs(data) do
        local default = CONFIG[k]
        if default ~= nil then
            if type(default) == "boolean" and type(v) == "boolean" then
                CONFIG[k] = v
            elseif type(default) == "number" and type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge then
                CONFIG[k] = v
            elseif type(default) == "string" and type(v) == "string" and #v <= 64 and #v > 0 then
                CONFIG[k] = v
            elseif typeof(default) == "Color3" and type(v) == "table" and type(v.__color) == "table" then
                local c = v.__color
                CONFIG[k] = Color3.new(
                    math.clamp(tonumber(c[1]) or 0, 0, 1),
                    math.clamp(tonumber(c[2]) or 0, 0, 1),
                    math.clamp(tonumber(c[3]) or 0, 0, 1)
                )
            end
        end
    end
end

local function cfgLoad()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return false
    end
    local okFile, exists = pcall(isfile, CONFIG_FILE)
    if not okFile or not exists then
        return false
    end
    local okRead, src = pcall(readfile, CONFIG_FILE)
    if not okRead or type(src) ~= "string" or src == "" then
        return false
    end
    local loader = (type(loadstring) == "function") and loadstring or load
    if type(loader) ~= "function" then
        return false
    end
    local okLoad, chunk = pcall(loader, src)
    if not okLoad or type(chunk) ~= "function" then
        return false
    end
    if type(setfenv) == "function" then
        pcall(setfenv, chunk, {})
    end
    local okRun, data = pcall(chunk)
    if not okRun or type(data) ~= "table" then
        return false
    end
    cfgApplyLoaded(data)
    return true
end

cfgLoad()

-- Migração: em versões antigas o F6/"ligar tudo" desligava junto a virada
-- automática do R, e isso ficava salvo no CVHub_config.lua (AutoFaceR=false),
-- deixando a virada muda mesmo com o código novo. Se o config salvo é de
-- antes desta versão, religa a virada uma única vez (dá para desligar depois).
do
    local faceCfgV = tonumber(CONFIG.AutoFaceCfgV) or 0
    if faceCfgV < 2 then
        CONFIG.AutoFaceR = true
    end
    if faceCfgV < 3 then
        CONFIG.AutoFaceR = true
        local smoothSaved = tonumber(CONFIG.AutoFaceSmoothMs) or 0
        if smoothSaved < 250 then
            CONFIG.AutoFaceSmoothMs = 250
        end
    end
    if faceCfgV < 4 then
        CONFIG.AutoFaceR = true
        local smoothSaved2 = tonumber(CONFIG.AutoFaceSmoothMs) or 0
        if smoothSaved2 < 450 then
            CONFIG.AutoFaceSmoothMs = 450
        end
    end
    if faceCfgV < 5 then
        -- Preset legit pedido: aplica uma vez por cima de configs antigos.
        CONFIG.AutoFaceR = true
        CONFIG.AutoFaceRange = 16
        CONFIG.HeavyTurnDeg = 90
        CONFIG.HeavyTurnSide = "dir"
        CONFIG.AutoFaceSmoothMs = 200
        CONFIG.HeavyPullDelayMs = 120
        CONFIG.HeavyPullMs = 550
        CONFIG.HeavyPullStuds = 3
    end
    if faceCfgV < 6 then
        -- Volta mais lenta: preset com puxão de 800ms (linear, sem pico).
        CONFIG.AutoFaceR = true
        CONFIG.AutoFaceRange = 16
        CONFIG.HeavyTurnDeg = 90
        CONFIG.HeavyTurnSide = "dir"
        CONFIG.AutoFaceSmoothMs = 200
        CONFIG.HeavyPullDelayMs = 120
        CONFIG.HeavyPullMs = 800
        CONFIG.HeavyPullStuds = 3
    end
    if faceCfgV < 7 then
        CONFIG.AutoFaceR = true
        CONFIG.HeavySidePct = 75
    end
    CONFIG.AutoFaceCfgV = 7
end

-- Space/ButtonA sao o pulo padrao do jogo. Se o config antigo ficou com
-- AutoParry=false e a tecla Space, assume que foi desligado sem querer ao
-- pular e migra uma vez para F7. Depois o usuario pode redefinir livremente.
if (CONFIG.ToggleParryKey == "Space" or CONFIG.ToggleParryKey == "ButtonA") and CONFIG.AutoParry == false then
    CONFIG.ToggleParryKey = "F7"
    CONFIG.AutoParry = true
end

local configSaverAlive = true
local lastSavedConfigText = nil

local function cfgSaveNow(force)
    if type(writefile) ~= "function" then
        return false
    end
    local okSer, text = pcall(cfgSerialize)
    if not okSer or type(text) ~= "string" then
        return false
    end
    if not force and text == lastSavedConfigText then
        return true
    end
    local okWrite = pcall(writefile, CONFIG_FILE, text)
    if okWrite then
        lastSavedConfigText = text
    end
    return okWrite
end

task.spawn(function()
    task.wait(0.2)
    if CONFIG.AutoSave then
        cfgSaveNow(true)
    end
    while configSaverAlive do
        task.wait(0.5)
        if CONFIG.AutoSave then
            local okSer, text = pcall(cfgSerialize)
            if okSer and type(text) == "string" and text ~= lastSavedConfigText then
                cfgSaveNow(false)
            end
        end
    end
end)

-- ============================ SERVICES =============================
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace        = game:GetService("Workspace")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui       = game:GetService("StarterGui")
local VirtualInputManager = nil
do
    local ok, svc = pcall(function()
        return game:GetService("VirtualInputManager")
    end)
    if ok and svc then
        VirtualInputManager = svc
    else
        local ok2, svc2 = pcall(function()
            return game:FindService("VirtualInputManager")
        end)
        if ok2 and svc2 then
            VirtualInputManager = svc2
        end
    end
end

local LocalPlayer = Players.LocalPlayer

-- Alguns executores expõem setthreadidentity/setidentity. Chamar funções de
-- módulos do jogo (ex.: M2.OnM2Activated) de dentro do thread do executor
-- pode dar "Cannot require a non-RobloxScript module from a RobloxScript";
-- baixar a identidade para 2 (nível de LocalScript do jogo) durante a chamada
-- faz os require() internos do módulo funcionarem.
local identitySetter, identityGetter
do
    local setters = {
        setthreadidentity, setidentity, set_thread_identity, set_identity, setThreadIdentity,
    }
    local getters = {
        getthreadidentity, getidentity, get_thread_identity, get_identity, getThreadIdentity,
    }
    for i = 1, #setters do
        if type(setters[i]) == "function" then
            identitySetter = setters[i]
            break
        end
    end
    for i = 1, #getters do
        if type(getters[i]) == "function" then
            identityGetter = getters[i]
            break
        end
    end
    if not identitySetter and type(syn) == "table" then
        for _, name in ipairs({ "set_thread_identity", "setthreadidentity" }) do
            if type(syn[name]) == "function" then
                identitySetter = syn[name]
                break
            end
        end
    end
    if not identityGetter and type(syn) == "table" then
        for _, name in ipairs({ "get_thread_identity", "getthreadidentity" }) do
            if type(syn[name]) == "function" then
                identityGetter = syn[name]
                break
            end
        end
    end
end

-- Muda a identidade do thread e retorna uma função para restaurar (ou nil se
-- o executor não suportar).
local function pushIdentity(level)
    if not identitySetter then
        return nil
    end
    local old = nil
    if identityGetter then
        local ok, v = pcall(identityGetter)
        if ok and type(v) == "number" then
            old = v
        end
    end
    local ok = pcall(identitySetter, level)
    if not ok then
        return nil
    end
    return function()
        pcall(identitySetter, old or 8)
    end
end

-- Logs do script: mantidos apenas em memória, NUNCA vão para o console do
-- Roblox (print/warn apareceriam no Developer Console / logs do cliente).
local debugLogBuffer = {}
local DEBUG_LOG_MAX = 60

-- ================= BLOQUEIO DO CONSOLE DO ROBLOX (F9) ==============
-- Os erros vermelhos de MaterialService/PBR são do próprio jogo e não da
-- para apagar do log do engine; o jeito é manter o Developer Console do
-- Roblox fechado/escondido. Isso esconde TODAS as mensagens no F9.
local function hideDevConsole()
    if not CONFIG.HideDevConsole then
        return
    end
    pcall(StarterGui.SetCore, StarterGui, "DevConsoleVisible", false)
    pcall(StarterGui.SetCore, StarterGui, "DeveloperConsoleVisible", false)
end

local devConsoleGuardAlive = true
task.spawn(function()
    while devConsoleGuardAlive do
        hideDevConsole()
        RunService.Heartbeat:Wait()
    end
end)

local function log(...)
    if not CONFIG.Debug then
        return
    end
    local n = select("#", ...)
    local msg = ""
    if n == 1 then
        msg = tostring((...))
    elseif n > 1 then
        local ok, formatted = pcall(string.format, tostring((...)), select(2, ...))
        msg = ok and formatted or tostring((...))
    end
    debugLogBuffer[#debugLogBuffer + 1] = msg
    if #debugLogBuffer > DEBUG_LOG_MAX then
        table.remove(debugLogBuffer, 1)
    end
end

-- ======================= MÓDULOS DO JOGO ===========================
local CombatBase = ReplicatedStorage:WaitForChild("CombatSystemClient")
    :WaitForChild("Combat")
    :WaitForChild("Base")

-- Carrega os módulos do jogo com identidade de LocalScript (2): com identidade
-- alta o require() de módulos que fazem require() por dentro pode falhar (o
-- que deixava o M2 = nil e o hook do R sem instalar).
local restoreM1 = pushIdentity(2)
local okBlock, Block = pcall(require, CombatBase:WaitForChild("Block"))
if restoreM1 then
    restoreM1()
end
if not okBlock or type(Block) ~= "table" then
    log("[Gakuran AC] Não consegui carregar o módulo Block do jogo:", Block)
    Block = nil
    CONFIG.AutoParry = false
end

restoreM1 = pushIdentity(2)
local okM2, M2 = pcall(require, CombatBase:WaitForChild("M2"))
if restoreM1 then
    restoreM1()
end
if not okM2 or type(M2) ~= "table" then
    log("[Gakuran AC] Não consegui carregar o módulo M2 do jogo:", M2)
    M2 = nil
end

restoreM1 = pushIdentity(2)
local okM1, M1 = pcall(require, CombatBase:WaitForChild("M1"))
if restoreM1 then
    restoreM1()
end
if not okM1 or type(M1) ~= "table" then
    log("[Gakuran AC] Não consegui carregar o módulo M1 do jogo:", M1)
    M1 = nil
    CONFIG.APBreaker = false
end

-- Módulos extras do jogo (carregados sob demanda, com timeout, para nunca
-- travar o carregamento do script). Usados para calcular o timing do M1 e
-- localizar as animações de ataque (AP Breaker + Auto Parry por animação).
local function safeRequirePath(root, names)
    local obj = root
    for i = 1, #names do
        local child = obj:FindFirstChild(names[i])
        if not child then
            local okW, waited = pcall(function()
                return obj:WaitForChild(names[i], 2)
            end)
            child = okW and waited or nil
        end
        if not child then
            return nil
        end
        obj = child
    end
    local restore = pushIdentity(2)
    local ok, mod = pcall(require, obj)
    if restore then
        restore()
    end
    if ok and type(mod) == "table" then
        return mod
    end
    return nil
end

local CombatAnimationUtilsCache = nil
local CombatConfigCache = nil
local CombatUtilsCache = nil

local function getCombatAnimationUtils()
    if CombatAnimationUtilsCache == nil then
        CombatAnimationUtilsCache = safeRequirePath(ReplicatedStorage, { "Shared", "Utils", "CombatAnimationUtils" }) or false
    end
    return CombatAnimationUtilsCache or nil
end

local function getCombatConfig()
    if CombatConfigCache == nil then
        CombatConfigCache = safeRequirePath(ReplicatedStorage, { "Shared", "Config", "CombatConfig" }) or false
    end
    return CombatConfigCache or nil
end

local function getCombatUtils()
    if CombatUtilsCache == nil then
        CombatUtilsCache = safeRequirePath(ReplicatedStorage, { "Packages", "CombatUtils" }) or false
    end
    return CombatUtilsCache or nil
end

-- ===================== CANAIS DE BROADCAST =========================
local Network = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Network")
local BroadcastURE = Network:WaitForChild("CombatBroadcastURE")       -- UnreliableRemoteEvent
local ClientRemote = Network:WaitForChild("CombatClientRemoteEvent") -- RemoteEvent

-- ============================ ESTADO ===============================
local state = {
    hits = {},                -- { t = hitServerTime, tail = s, kind = "M1"|"Crit", src = model, fallback = bool }
    heldBlock = false,
    blockStartedAt = 0,       -- serverNow() no momento em que chamamos Block()
    blockReleaseAt = 0,       -- serverNow() estimado para soltar o block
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
    parries = 0,
    counters = 0,
    measuredLatency = nil,    -- latencia de ida medida pelo serverStart do M1Windup
    latencySamples = nil,     -- amostras recentes de latencia de ida
}

local conns = {}
local function track(conn)
    conns[#conns + 1] = conn
    return conn
end

-- ============================ HELPERS ==============================
local function serverNow()
    return Workspace:GetServerTimeNow()
end

local function getPing()
    local ok, p = pcall(function()
        return LocalPlayer:GetNetworkPing()
    end)
    if ok and type(p) == "number" then
        return p
    end
    return 0
end

cvhubDiag(state, CONFIG.Debug, string.format(
    "INIT AutoParry=%s ParryM1=%s ParryCrit=%s LeadMs=%.0f PingComp=%.2f getPing=%.4f toggleKey=%s block=%s m2=%s",
    tostring(CONFIG.AutoParry), tostring(CONFIG.ParryM1), tostring(CONFIG.ParryCrit),
    tonumber(CONFIG.ParryLeadMs) or 0, tonumber(CONFIG.PingCompensation) or 1,
    getPing(), tostring(CONFIG.ToggleParryKey), tostring(Block ~= nil), tostring(M2 ~= nil)
))

local function getLocalChar()
    local char = LocalPlayer.Character
    if not char or not char.Parent then
        return nil
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return nil
    end
    return char
end

local function getHRP(model)
    local hrp = model:FindFirstChild("HumanoidRootPart")
    if hrp and hrp:IsA("BasePart") then
        return hrp
    end
    return nil
end

local function isAlive(model)
    local hum = model:FindFirstChildOfClass("Humanoid")
    return hum ~= nil and hum.Health > 0
end

local function getDistance(a, b)
    local ha, hb = getHRP(a), getHRP(b)
    if not ha or not hb then
        return nil
    end
    return (ha.Position - hb.Position).Magnitude
end

-- Converte configurações de tempo (todas em ms no CONFIG/menu) para segundos.
local function msToSec(ms)
    return math.max(0, (tonumber(ms) or 0) / 1000)
end

-- ==================== HELPERS DE ANIMAÇÃO / TIMING M1 ===============
local M1_ANIM_NAMES = { "1stM1", "2ndM1", "3rdM1", "4thM1" }
local APB_ANIM_NAMES = { "1stM1" } -- AP Breaker usa somente o 1stM1

local function getStyleKey(model)
    local CAU = getCombatAnimationUtils()
    if CAU then
        local ok, style = pcall(function()
            local plr = Players:GetPlayerFromCharacter(model)
            if plr then
                return CAU.GetPlayerCombatStyle(plr)
            end
            return CAU.GetCombatStyleForCharacter(model)
        end)
        if ok and type(style) == "string" and style ~= "" then
            return string.lower(style)
        end
    end
    return "basic"
end

local function getAttackSpeed(model)
    local CU = getCombatUtils()
    if CU and type(CU.GetCharacterAttackSpeedMultiplier) == "function" then
        local ok, spd = pcall(CU.GetCharacterAttackSpeedMultiplier, model)
        if ok and type(spd) == "number" and spd > 0 then
            return spd
        end
    end
    return 1
end

local function getStyleAnimSpeed(model, combo, attackSpeed)
    local CC = getCombatConfig()
    if CC and type(CC.GetStyleM1AnimSpeed) == "function" then
        local ok, s = pcall(CC.GetStyleM1AnimSpeed, getStyleKey(model), combo, attackSpeed)
        if ok and type(s) == "number" and s > 0 then
            return s
        end
    end
    return 1
end

local function getM1HitWindup(model, combo)
    local attackSpeed = getAttackSpeed(model)
    local style = getStyleKey(model)
    local CC = getCombatConfig()
    if CC and type(CC.GetScaledStyleM1HitboxDelay) == "function" then
        local ok, delay = pcall(CC.GetScaledStyleM1HitboxDelay, style, combo, attackSpeed)
        if ok and type(delay) == "number" and delay > 0 then
            return delay, attackSpeed, style
        end
    end
    return 0.3 / attackSpeed, attackSpeed, style
end

local function getM1ComboFromAnimation(model, animationId)
    local CAU = getCombatAnimationUtils()
    if not CAU or type(animationId) ~= "string" or animationId == "" then
        return nil
    end
    local ok, folder = pcall(CAU.GetCombatAnimsFolderForCharacter, model)
    if not ok or not folder then
        return nil
    end
    for i = 1, #M1_ANIM_NAMES do
        local a = folder:FindFirstChild(M1_ANIM_NAMES[i])
        if a and a:IsA("Animation") and a.AnimationId == animationId then
            return i
        end
    end
    return nil
end

-- ============================ FOV (VISÃO) ==========================
-- Origem = posição do jogador; direção "para frente" no plano horizontal =
-- direção da câmera (fallback: direção do personagem).
local function getFovFrame()
    local char = getLocalChar()
    if not char then
        return nil, nil
    end
    local hrp = getHRP(char)
    if not hrp then
        return nil, nil
    end
    local fwd = nil
    local cam = Workspace.CurrentCamera
    if cam then
        local lv = cam.CFrame.LookVector
        local flat = Vector3.new(lv.X, 0, lv.Z)
        if flat.Magnitude > 0.05 then
            fwd = flat.Unit
        end
    end
    if not fwd then
        local lv = hrp.CFrame.LookVector
        local flat = Vector3.new(lv.X, 0, lv.Z)
        if flat.Magnitude > 0.05 then
            fwd = flat.Unit
        end
    end
    if not fwd then
        fwd = Vector3.new(0, 0, -1)
    end
    return hrp.Position, fwd
end

-- Retorna true se targetModel está dentro do FOV (graus, 30..360).
-- 360 (ou >= 359.5) = qualquer direção. O ângulo é medido na horizontal.
local function isInFOV(targetModel, fovDeg)
    if type(fovDeg) ~= "number" or fovDeg >= 359.5 then
        return true
    end
    fovDeg = math.clamp(fovDeg, 1, 360)
    local targetHRP = getHRP(targetModel)
    if not targetHRP then
        return false
    end
    local origin, fwd = getFovFrame()
    if not origin or not fwd then
        return false
    end
    local to = targetHRP.Position - origin
    local flat = Vector3.new(to.X, 0, to.Z)
    if flat.Magnitude < 0.001 then
        return true
    end
    local cosAngle = math.clamp(fwd:Dot(flat.Unit), -1, 1)
    return cosAngle >= math.cos(math.rad(fovDeg * 0.5)) - 1e-4
end

local function resolveCharacter(name)
    if type(name) ~= "string" or name == "" then
        return nil
    end
    local plr = Players:FindFirstChild(name)
    if plr and plr:IsA("Player") and plr.Character then
        return plr.Character
    end
    local direct = Workspace:FindFirstChild(name)
    if direct and direct:IsA("Model") then
        return direct
    end
    local folder = Workspace:FindFirstChild("Players")
    if folder then
        local inFolder = folder:FindFirstChild(name)
        if inFolder and inFolder:IsA("Model") then
            return inFolder
        end
    end
    return nil
end

local function canUseCombat(char)
    if not char then
        return false
    end
    if char:GetAttribute("Equip") ~= true then
        return false
    end
    if char:GetAttribute("Ragdoll") == true then return false end
    if char:GetAttribute("Downed") == true then return false end
    if char:GetAttribute("GuardBroken") == true then return false end
    return true
end

-- ===================== LOOK SPEED DO AUTO PARRY =====================
-- Na hora em que o Auto Parry prensa o Block, gira o PERSONAGEM (HRP) na
-- direção do agressor, sem mexer na câmera. 0 = desligado; 100 = mais rápido.
state.parryLook = (function()
    local BIND = "GakuranAutoCombat_ParryLook"
    local s = {
        active = false,
        target = nil,
        rate = 0,
        untilAt = 0,
        hum = nil,
        prevAutoRotate = nil,
        camRot = nil,
    }

    local function wrap(a)
        return (a + math.pi) % (2 * math.pi) - math.pi
    end

    local function stop()
        if not s.active then
            return
        end
        s.active = false
        if s.hum and s.prevAutoRotate ~= nil then
            pcall(function()
                if s.hum.Parent and s.hum.AutoRotate == false then
                    s.hum.AutoRotate = s.prevAutoRotate
                end
            end)
        end
        s.target = nil
        s.hum = nil
        s.prevAutoRotate = nil
        s.camRot = nil
        pcall(function()
            RunService:UnbindFromRenderStep(BIND)
        end)
    end

    local function step()
        if not s.active then
            return
        end
        local char = getLocalChar()
        local target = s.target
        if not char or not target or not target.Parent or os.clock() >= s.untilAt or not CONFIG.AutoParry then
            stop()
            return
        end
        local hrp = getHRP(char)
        local thrp = getHRP(target)
        if not hrp or not thrp then
            stop()
            return
        end
        local aimPart = target:FindFirstChild("Head") or thrp
        local aimPos = aimPart and aimPart.Position or thrp.Position
        local myPos = hrp.Position
        local dx = aimPos.X - myPos.X
        local dz = aimPos.Z - myPos.Z
        if math.abs(dx) + math.abs(dz) < 1e-3 then
            stop()
            return
        end
        local targetYaw = math.atan2(-dx, -dz)
        local curYaw = math.atan2(-hrp.CFrame.LookVector.X, -hrp.CFrame.LookVector.Z)
        local diff = wrap(targetYaw - curYaw)
        if math.abs(diff) < 0.015 then
            stop()
            return
        end
        local maxStep = s.rate * (1 / 60)
        local stepA = math.clamp(diff, -maxStep, maxStep)
        hrp.CFrame = CFrame.new(myPos) * CFrame.Angles(0, curYaw + stepA, 0)
        if s.hum then
            pcall(function()
                if s.hum.Parent and s.hum.AutoRotate == true then
                    s.hum.AutoRotate = false
                end
            end)
        end
        pcall(function()
            hrp.AssemblyAngularVelocity = Vector3.zero
        end)
        -- Garantia extra: a câmera fica travada na orientação de antes do
        -- giro (só a posição segue o jogo). Assim nem shift lock/first person
        -- ou qualquer script do jogo puxa a câmera junto com o personagem.
        local cam = Workspace.CurrentCamera
        if cam then
            if not s.camRot then
                s.camRot = cam.CFrame - cam.CFrame.Position
            end
            cam.CFrame = CFrame.new(cam.CFrame.Position) * s.camRot
        end
    end

    local function start(target)
        local speed = math.clamp(tonumber(CONFIG.ParryLookSpeed) or 0, 0, 100)
        if speed <= 0 or not target then
            return
        end
        stop()
        local char = getLocalChar()
        local hrp = char and getHRP(char)
        if not char or not hrp then
            return
        end
        local hum = char:FindFirstChildOfClass("Humanoid")
        s.active = true
        s.target = target
        s.rate = 0.4 + (speed / 100) * 9.6
        s.untilAt = os.clock() + 0.8
        s.hum = hum
        s.prevAutoRotate = nil
        s.camRot = nil
        if hum then
            s.prevAutoRotate = hum.AutoRotate
            pcall(function()
                hum.AutoRotate = false
            end)
        end
        pcall(function()
            RunService:UnbindFromRenderStep(BIND)
        end)
        RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, step)
    end

    return { start = start, stop = stop }
end)()

-- ===================== FOCO EM UM ALVO (1V1) ========================
-- Escolhe UMA pessoa para o script focar (a mais próxima da mira ou da frente
-- do personagem, dentro do FOV/alcance). Com o foco ligado, Auto Parry, Auto
-- Counter e a virada/puxão do R só reagem a esse alvo: quem atacar por trás ou
-- de fora é ignorado.
state.focusCtl = (function()
    local focus = { model = nil, manual = false, nextScanAt = 0 }

    local function isFocusable(model)
        if not model or model == getLocalChar() then
            return false
        end
        if not model:IsA("Model") or not model:IsDescendantOf(Workspace) then
            return false
        end
        local hum = model:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then
            return false
        end
        if model:GetAttribute("Ragdoll") == true or model:GetAttribute("Downed") == true then
            return false
        end
        return getHRP(model) ~= nil
    end

    -- Retorna angulo em relacao a camera (graus), distancia (studs) e angulo
    -- em relacao ao personagem (graus).
    local function angleAndDist(model)
        local me = getLocalChar()
        local myHrp = me and getHRP(me)
        local hrp = model and getHRP(model)
        if not myHrp or not hrp then
            return nil, nil, nil
        end
        local to = hrp.Position - myHrp.Position
        local flat = Vector3.new(to.X, 0, to.Z)
        local dist = flat.Magnitude
        if dist < 1e-3 then
            return 0, 0, 0
        end
        local dir = flat.Unit
        local fwd = nil
        local cam = Workspace.CurrentCamera
        if cam then
            local lv = cam.CFrame.LookVector
            local f = Vector3.new(lv.X, 0, lv.Z)
            if f.Magnitude > 0.05 then
                fwd = f.Unit
            end
        end
        if not fwd then
            local lv = myHrp.CFrame.LookVector
            local f = Vector3.new(lv.X, 0, lv.Z)
            if f.Magnitude > 0.05 then
                fwd = f.Unit
            else
                fwd = Vector3.new(0, 0, -1)
            end
        end
        local ang = math.deg(math.acos(math.clamp(fwd:Dot(dir), -1, 1)))
        local charFwd = nil
        local clv = myHrp.CFrame.LookVector
        local cf = Vector3.new(clv.X, 0, clv.Z)
        if cf.Magnitude > 0.05 then
            charFwd = cf.Unit
        end
        local charAng = 0
        if charFwd then
            charAng = math.deg(math.acos(math.clamp(charFwd:Dot(dir), -1, 1)))
        end
        return ang, dist, charAng
    end

    local function collectCandidates(range, fov, exclude)
        local cands = {}
        local seen = {}
        local function consider(m)
            if not m or seen[m] or m == exclude then
                return
            end
            seen[m] = true
            if not isFocusable(m) then
                return
            end
            local a, d, ca = angleAndDist(m)
            if not a or not d or d > range then
                return
            end
            local inCam = (fov >= 359.5) or (a <= fov * 0.5)
            local inChar = (ca ~= nil) and (ca <= 75)
            if not inCam and not inChar then
                return
            end
            local effective = math.min(a, ca or a)
            cands[#cands + 1] = { m = m, score = effective * 0.75 + d * 1.2 }
        end
        local plist = Players:GetPlayers()
        for i = 1, #plist do
            local plr = plist[i]
            if plr ~= LocalPlayer then
                consider(plr.Character)
            end
        end
        local okC, ch = pcall(function()
            return Workspace:GetChildren()
        end)
        if okC and type(ch) == "table" then
            for i = 1, #ch do
                local c = ch[i]
                if c:IsA("Model") and c:FindFirstChildOfClass("Humanoid") then
                    consider(c)
                elseif c:IsA("Folder") and c.Name ~= "Players" and c.Name ~= "Camera" then
                    local okS, subs = pcall(function()
                        return c:GetChildren()
                    end)
                    if okS and type(subs) == "table" then
                        for j = 1, #subs do
                            local s = subs[j]
                            if s:IsA("Model") and s:FindFirstChildOfClass("Humanoid") then
                                consider(s)
                            end
                        end
                    end
                end
            end
        end
        table.sort(cands, function(x, y)
            return x.score < y.score
        end)
        return cands
    end

    local function getRange()
        return math.clamp(tonumber(CONFIG.FocusRange) or 30, 5, 80)
    end

    local function getFov()
        return math.clamp(tonumber(CONFIG.FocusFOV) or 120, 30, 360)
    end

    local function getTarget()
        if not CONFIG.FocusLock then
            focus.model = nil
            return nil
        end
        local now = os.clock()
        local me = getLocalChar()
        local myHrp = me and getHRP(me)
        if not myHrp then
            focus.model = nil
            return nil
        end
        local range = getRange()
        local fov = getFov()
        local cur = focus.model
        if cur and not isFocusable(cur) then
            cur = nil
            if focus.manual then
                focus.manual = false
            end
        end
        if cur then
            local a, d, ca = angleAndDist(cur)
            if not d or d > range * 1.5 then
                cur = nil
            elseif not focus.manual then
                local farCam = (a and fov < 359.5 and a > math.max(fov * 0.5 + 20, 100))
                local farChar = (ca and ca > 110)
                if farCam and farChar then
                    cur = nil
                end
            end
        end
        if focus.manual then
            focus.model = cur
            return cur
        end
        if cur then
            focus.model = cur
            return cur
        end
        if now < focus.nextScanAt then
            return focus.model
        end
        focus.nextScanAt = now + 0.25
        local cands = collectCandidates(range, fov, nil)
        local best = cands[1] and cands[1].m or nil
        if best and best ~= focus.model then
            log("[Gakuran AC] Foco (1v1): " .. tostring(best.Name))
        end
        focus.model = best
        return best
    end

    local function allows(model)
        if not CONFIG.FocusLock then
            return true
        end
        if not model then
            return true
        end
        local ft = getTarget()
        if not ft then
            return false
        end
        return model == ft
    end

    local function cycle()
        if not CONFIG.FocusLock then
            return nil
        end
        local cands = collectCandidates(getRange(), getFov(), nil)
        if #cands == 0 then
            focus.model = nil
            focus.manual = false
            return nil
        end
        local idx = 0
        for i = 1, #cands do
            if cands[i].m == focus.model then
                idx = i
                break
            end
        end
        local nextIdx = (idx % #cands) + 1
        focus.model = cands[nextIdx].m
        focus.manual = true
        focus.nextScanAt = 0
        local a, d = angleAndDist(focus.model)
        log(string.format("[Gakuran AC] Foco manual: %s (%.1f studs, %.0f°)",
            tostring(focus.model.Name), d or 0, a or 0))
        return focus.model
    end

    local function setLock(on)
        CONFIG.FocusLock = on and true or false
        if not CONFIG.FocusLock then
            focus.model = nil
            focus.manual = false
        end
    end

    local function status()
        if not CONFIG.FocusLock then
            return "Foco (1v1): desligado"
        end
        local ft = getTarget()
        if not ft then
            return "Foco (1v1): nenhum alvo na frente (parry/counter/R ignoram quem atacar)"
        end
        local a, d = angleAndDist(ft)
        local mode = focus.manual and "manual (tecla)" or "automático"
        return string.format("Foco (1v1): %s | %.1f studs | %.0f° da mira | %s",
            tostring(ft.Name), d or 0, a or 0, mode)
    end

    local function clear()
        focus.model = nil
        focus.manual = false
        focus.nextScanAt = 0
    end

    return {
        get = getTarget,
        allows = allows,
        cycle = cycle,
        setLock = setLock,
        status = status,
        clear = clear,
    }
end)()

-- ========================= BLOCK (PARRY) ===========================
local function releaseBlock(reason)
    if not state.heldBlock then
        return
    end
    state.heldBlock = false
    state.blockReleaseAt = 0
    if Block then
        local ok, err = pcall(Block.Unblock)
        if not ok then
            log("[Gakuran AC] Block.Unblock erro:", err)
        elseif reason then
            log("Unblock (" .. tostring(reason) .. ")")
        end
    end
end

local function pressBlock(kind, releaseAt, attacker)
    if not Block or not CONFIG.AutoParry then
        return false
    end
    if attacker and not state.focusCtl.allows(attacker) then
        return false
    end
    local char = getLocalChar()
    if not char or not canUseCombat(char) then
        return false
    end
    if not state.heldBlock and char:GetAttribute("Blocking") == true then
        -- Já existe um bloqueio ativo (provavelmente o jogador segurando F).
        -- Não mexemos nele para não atrapalhar o input manual.
        return false
    end

    local ok, err = pcall(Block.Block)
    if not ok then
        log("[Gakuran AC] Block.Block erro:", err)
        return false
    end
    if attacker then
        pcall(state.parryLook.stop)
    end
    -- Mantem o mesmo "credito" de input que o CombatInputReplication do jogo grava.
    local credit = rawget(_G, "__GakuranAcCombatInputCreditAt")
    if type(credit) ~= "table" then
        credit = {}
        rawset(_G, "__GakuranAcCombatInputCreditAt", credit)
    end
    credit["Block.Activated"] = (type(tick) == "function") and tick() or os.clock()

    local now = serverNow()
    state.heldBlock = true
    state.blockStartedAt = now
    state.blockReleaseAt = releaseAt or (now + 0.3)
    cvhubDiag(state, CONFIG.Debug, string.format(
        "BLOCK_PRESS kind=%s now=%.3f blockingAttr=%s equip=%s guard=%s parryDisabled=%s",
        tostring(kind), now, tostring(char:GetAttribute("Blocking")), tostring(char:GetAttribute("Equip")),
        tostring(char:GetAttribute("GuardBroken")), tostring(char:GetAttribute("ParryWindowDisabled"))
    ))
    -- Obs.: o próprio Block.lua, depois de min(ping*2+0.2, 0.7)s, limpa o
    -- atributo "Blocking" sozinho se o servidor não confirmar (BlockAck).
    -- Não precisamos de verificação extra aqui; apenas seguramos até
    -- blockReleaseAt e então chamamos Block.Unblock().
    return true
end

local function addHit(hitTime, tail, kind, src, fallback, fov, combo)
    if type(hitTime) ~= "number" or hitTime ~= hitTime then
        return
    end
    if not state.focusCtl.allows(src) then
        return
    end
    local now = serverNow()
    if hitTime < now - 0.05 then
        return -- golpe já passou
    end
    if hitTime > now + 2.5 then
        return -- longe demais (lixo/outro contexto)
    end

    -- Remove hit de fallback do mesmo personagem (o broadcast é mais preciso)
    if not fallback and src then
        for i = #state.hits, 1, -1 do
            local h = state.hits[i]
            if h.fallback and h.src == src then
                table.remove(state.hits, i)
            end
        end
    end

    -- Dedupe (mesmo tipo e mesmo instante)
    for _, h in ipairs(state.hits) do
        if h.kind == kind and math.abs(h.t - hitTime) < 0.02 then
            return
        end
    end

    state.hits[#state.hits + 1] = {
        t = hitTime,
        tail = math.max(0.02, tail or msToSec(CONFIG.BlockHoldAfterHitMs)),
        kind = kind or "?",
        src = src,
        fallback = fallback and true or false,
        fov = (type(fov) == "number") and fov or CONFIG.ParryFOV,
        combo = combo,
    }
end

-- ========================= AUTO COUNTER ============================
local function getCounterDelaySeconds()
    return math.max(0, (tonumber(CONFIG.CounterDelayMs) or 0) / 1000)
end

local function scheduleCounter(src)
    if not CONFIG.AutoCounter or not M2 then
        return
    end
    if not state.focusCtl.allows(src) then
        return
    end
    -- Se o R (M2/Heavy) estiver em cooldown, NÃO agenda o counter:
    -- prioriza o Auto Parry e só usa o R quando ele sair do cooldown.
    local lcR = getLocalChar()
    if lcR then
        local rCooling = lcR:GetAttribute("M2Cooldown") == true
        local rEndsAt = tonumber(lcR:GetAttribute("M2CooldownEndsAt"))
        if not rCooling and rEndsAt and rEndsAt > serverNow() then
            rCooling = true
        end
        if rCooling then
            log("Counter ignorado: R (M2) em cooldown - priorizando Auto Parry")
            return
        end
    end
    local now = os.clock()
    if state.pendingCounterAt and state.pendingCounterAt > now then
        return
    end
    if state.counterVerifyAt then
        return
    end
    if (now - state.lastCounterAt) < msToSec(CONFIG.CounterMinIntervalMs) then
        return
    end
    local delay = getCounterDelaySeconds()
    state.lastCounterAt = now
    state.counterAttempts = 0
    state.counterPreferModule = false
    state.counterSrc = src
    state.pendingCounterAt = now + delay
    state.pendingCounterSrc = src
    state.pendingCounterFOV = CONFIG.CounterFOV
    log(string.format("Counter agendado em %dms", math.floor(delay * 1000 + 0.5)))
end

-- Lê o keybind real de "Heavy" (M2) do jogo (padrão = R; respeita rebind do jogador)
local function resolveCounterKey()
    local okKb, kbKey = pcall(function()
        local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Keybinds"))
        return Keybinds.Key("Heavy", "kb")
    end)
    if okKb and typeof(kbKey) == "EnumItem" then
        return kbKey
    end
    local ok, key = pcall(function()
        return Enum.KeyCode[tostring(CONFIG.CounterKey or "R")]
    end)
    if ok and key then
        return key
    end
    return Enum.KeyCode.R
end

local function sendVimKey(down, key)
    if not VirtualInputManager then
        return false
    end
    local ok = pcall(function()
        VirtualInputManager:SendKeyEvent(down, key, false, game)
    end)
    return ok
end

-- Tenta enviar o evento de tecla; se o VIM recusar na identidade padrão do
-- executor, tenta de novo com identidade elevada (alguns executores exigem).
local function sendVimKeyAnyIdentity(down, key)
    if sendVimKey(down, key) then
        return true
    end
    local restore = pushIdentity(8)
    local ok = sendVimKey(down, key)
    if restore then
        restore()
    end
    return ok
end

-- Emula a tecla física (mesmo caminho do R apertado na mão: CAS -> CombatInputReplication)
local function pressGameKey(key)
    if typeof(key) ~= "EnumItem" then
        return false
    end
    local hold = 0.07
    if key.EnumType == Enum.KeyCode and VirtualInputManager then
        if sendVimKeyAnyIdentity(true, key) then
            task.delay(hold, function()
                sendVimKeyAnyIdentity(false, key)
            end)
            return true
        end
    end
    -- Fallback: funções keypress/keyrelease de alguns executores
    if type(keypress) == "function" and type(keyrelease) == "function" then
        local name = key.Name
        local ok = pcall(keypress, name)
        if not ok then
            ok = pcall(keypress, string.lower(name))
        end
        if ok then
            task.delay(hold, function()
                if not pcall(keyrelease, name) then
                    pcall(keyrelease, string.lower(name))
                end
            end)
            return true
        end
    end
    return false
end

-- Chama a MESMA função que o input do jogo (tecla R / M2) chama.
-- O módulo M2 faz require() de outros ModuleScripts por dentro; se o thread
-- do executor tiver identidade alta, o require falha com
-- "Cannot require a non-RobloxScript module from a RobloxScript".
-- Por isso baixamos a identidade para 2 (nível de LocalScript do jogo) só
-- durante a chamada e restauramos em seguida.
local function callM2Module()
    if not M2 or type(M2.OnM2Activated) ~= "function" then
        return false
    end
    local restore = pushIdentity(2)
    local ok, err = pcall(M2.OnM2Activated)
    if restore then
        restore()
    end
    if not ok then
        log("[Gakuran AC] M2.OnM2Activated erro:", err)
        return false
    end
    return true
end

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

-- ========================= DSYNC (DESSINCRONIZAÇÃO) ================
-- Os oponentes veem você parado/lagado na posição antiga enquanto no seu
-- cliente você continua andando/batendo. Usa hook no __index de CFrame do
-- HumanoidRootPart: para scripts do jogo (checkcaller == false), a leitura de
-- root.CFrame retorna a posição "antiga" (dsyncLoc), enquanto o seu cliente
-- lê o CFrame real. O loop a cada Heartbeat troca o CFrame por um instante
-- (offset) e restaura, mantendo o servidor/outros clientes dessincronizados.
local dsyncHookMetamethod, dsyncNewCClosure, dsyncCheckCaller
do
    local env = (getgenv and getgenv()) or _G
    local function findExecFn(name)
        local f = rawget(_G, name)
        if type(f) == "function" then
            return f
        end
        if type(env) == "table" and type(env[name]) == "function" then
            return env[name]
        end
        local synEnv = rawget(_G, "syn")
        if type(synEnv) == "table" and type(synEnv[name]) == "function" then
            return synEnv[name]
        end
        return nil
    end
    dsyncHookMetamethod = findExecFn("hookmetamethod")
    dsyncNewCClosure = findExecFn("newcclosure")
    dsyncCheckCaller = findExecFn("checkcaller")
end

local function installDsyncHook()
    if state.dsyncHooked then
        return true
    end
    if type(dsyncHookMetamethod) ~= "function" or type(dsyncCheckCaller) ~= "function" then
        return false
    end
    local ok, original = pcall(function()
        local orig
        local callback = function(self, key)
            if state.dsyncActive and key == "CFrame" and state.dsyncLoc then
                local okc, isCaller = pcall(dsyncCheckCaller)
                if not (okc and isCaller) then
                    local lp = LocalPlayer
                    local char = lp and lp.Character
                    if char then
                        local root = char:FindFirstChild("HumanoidRootPart")
                        if root and self == root then
                            return state.dsyncLoc
                        end
                    end
                end
            end
            if orig then
                return orig(self, key)
            end
            return nil
        end
        if type(dsyncNewCClosure) == "function" then
            local okWrap, wrapped = pcall(dsyncNewCClosure, callback)
            if okWrap and type(wrapped) == "function" then
                callback = wrapped
            end
        end
        orig = dsyncHookMetamethod(game, "__index", callback)
        return orig
    end)
    if ok and type(original) == "function" then
        state.dsyncOriginalIndex = original
        state.dsyncHooked = true
        return true
    end
    return false
end

local dsyncLoopAlive = true
if CONFIG.DSync then
    if installDsyncHook() then
        state.dsyncActive = true
    else
        CONFIG.DSync = false
    end
end

task.spawn(function()
    while dsyncLoopAlive do
        RunService.Heartbeat:Wait()
        if state.dsyncActive then
            local char = getLocalChar()
            if char then
                local root = char:FindFirstChild("HumanoidRootPart")
                if root and root:IsA("BasePart") then
                    local realCF = root.CFrame
                    if state.dsyncOriginalIndex then
                        local okOrig, cf = pcall(state.dsyncOriginalIndex, root, "CFrame")
                        if okOrig and typeof(cf) == "CFrame" then
                            realCF = cf
                        end
                    end
                    local look = realCF.LookVector
                    local skip = false
                    if state.dsyncPrevLook then
                        local dot = math.clamp(state.dsyncPrevLook:Dot(look), -1, 1)
                        if math.deg(math.acos(dot)) > 15 then
                            skip = true
                        end
                    end
                    state.dsyncPrevLook = look
                    state.dsyncLoc = realCF
                    if not skip then
                        local off = tonumber(CONFIG.DSyncOffsetStuds) or 2
                        if off < 0 then
                            off = 0
                        end
                        root.CFrame = realCF * CFrame.new(0, 0, -off)
                        RunService.RenderStepped:Wait()
                        if root.Parent then
                            root.CFrame = realCF
                        end
                    end
                end
            end
        else
            state.dsyncPrevLook = nil
            state.dsyncLoc = nil
        end
    end
end)

-- ===================== GIRO DE CÂMERA NO COUNTER ====================
-- Gira a câmera durante o R (M2) e devolve para o ponto original antes do
-- hit. O giro é sempre 0 -> ângulo -> 0 (uma vez só), calculado por tempo
-- em cima de uma pose base fixa; nunca acumula rotação.
local COUNTER_CAM_BIND = "GakuranAutoCombat_CounterCamSpin"
local counterCamSpin = {
    active = false,
    captured = false,
    total = 0,
    dir = -1,
    outFrac = 0.5,
    natOut = 0,
    natBack = 0,
    natural = 0,
    startAt = 0,
    endAt = 0,
    useHead = false,
    pivotOffset = nil,
    basePivot = nil,
    baseCFrame = nil,
}

local function counterSpinCamera()
    local cam = Workspace.CurrentCamera
    if not cam then
        return nil
    end
    return cam
end

local function counterSpinHeadPos()
    local char = getLocalChar()
    if not char then
        return nil
    end
    local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
    if head then
        return head.Position
    end
    return nil
end

local function counterCamCaptureBase(cam)
    local s = counterCamSpin
    s.baseCFrame = cam.CFrame
    local headPos = counterSpinHeadPos()
    if headPos then
        s.useHead = true
        s.basePivot = headPos
        s.pivotOffset = cam.CFrame - headPos
    else
        s.useHead = false
        s.basePivot = cam.CFrame.Position
        s.pivotOffset = cam.CFrame - cam.CFrame.Position
    end
end

local function applyCounterCamOffset(offsetDeg)
    local s = counterCamSpin
    local cam = counterSpinCamera()
    if not cam or not s.pivotOffset or not s.baseCFrame then
        return
    end
    if offsetDeg <= 0.0001 then
        -- Ponto exato de antes do giro (sem depender de arredondamento).
        cam.CFrame = s.baseCFrame
        return
    end
    local pivot = s.basePivot
    if s.useHead then
        local hp = counterSpinHeadPos()
        if hp then
            pivot = hp
        end
    end
    if not pivot then
        return
    end
    local yaw = math.rad(s.dir * offsetDeg)
    cam.CFrame = CFrame.new(pivot) * CFrame.Angles(0, yaw, 0) * s.pivotOffset
end

local function counterSpinOffsetAt(t)
    local s = counterCamSpin
    local dur = s.endAt - s.startAt
    if dur <= 0 or s.total <= 0 then
        return 0
    end
    local p = (t - s.startAt) / dur
    if p <= 0 or p >= 1 then
        return 0
    end
    local fo = math.clamp(s.outFrac, 0.05, 0.95)
    if p <= fo then
        return s.total * (p / fo)
    end
    return s.total * (1 - (p - fo) / (1 - fo))
end

local function stopCounterCamSpin(restore)
    local s = counterCamSpin
    if not s.active then
        return
    end
    s.active = false
    if restore ~= false and s.captured then
        pcall(applyCounterCamOffset, 0)
    end
    s.captured = false
    s.baseCFrame = nil
    pcall(function()
        RunService:UnbindFromRenderStep(COUNTER_CAM_BIND)
    end)
end

local function counterCamRenderStep()
    local s = counterCamSpin
    if not s.active then
        return
    end
    local cam = counterSpinCamera()
    if not cam then
        stopCounterCamSpin(false)
        return
    end
    local now = os.clock()
    if now < s.startAt then
        return
    end
    if not s.captured then
        counterCamCaptureBase(cam)
        s.captured = true
    end
    local offset = counterSpinOffsetAt(now)
    applyCounterCamOffset(offset)
    if now >= s.endAt then
        applyCounterCamOffset(0)
        stopCounterCamSpin(false)
    end
end

local function startCounterCamSpin(hitAtClock)
    if not CONFIG.CounterCamSpin then
        return
    end
    local s = counterCamSpin
    local now = os.clock()
    local cam = counterSpinCamera()
    if not cam then
        return
    end

    local total = math.clamp(tonumber(CONFIG.CounterCamSpinDegrees) or 180, 30, 360)
    local outSpeed = math.max(1, tonumber(CONFIG.CounterCamSpinOutSpeed) or 360)
    local backSpeed = math.max(1, tonumber(CONFIG.CounterCamSpinBackSpeed) or 360)
    local lead = math.max(0, (tonumber(CONFIG.CounterCamReturnLeadMs) or 0) / 1000)
    local deadline = (tonumber(hitAtClock) or (now + 0.4)) - lead
    local available = deadline - now
    if available < 0.08 then
        if s.active then
            stopCounterCamSpin(true)
        end
        return
    end

    if s.active then
        if now < s.startAt then
            -- Ainda não começou: só reagenda para terminar no novo prazo.
            if s.natural <= available then
                s.startAt = deadline - s.natural
                if s.startAt < now then
                    s.startAt = now
                end
            else
                s.startAt = now
            end
            s.endAt = deadline
            return
        elseif now < s.endAt then
            -- Em andamento: mantém o offset atual e muda o prazo final.
            local oldDur = s.endAt - s.startAt
            local oldP = (oldDur > 0) and ((now - s.startAt) / oldDur) or 1
            local cur = counterSpinOffsetAt(now)
            local fo = math.clamp(s.outFrac, 0.05, 0.95)
            local frac = math.clamp(cur / math.max(s.total, 0.001), 0, 1)
            local newP
            if oldP <= fo then
                newP = frac * fo
            else
                newP = fo + (1 - frac) * (1 - fo)
            end
            newP = math.clamp(newP, 0, 0.999)
            local newStart = (now - newP * deadline) / (1 - newP)
            if newStart > now then
                newStart = now
            end
            s.startAt = newStart
            s.endAt = deadline
            return
        end
        -- Já terminou: libera para começar um novo giro (novo R).
        if s.captured then
            pcall(applyCounterCamOffset, 0)
        end
        s.active = false
        s.captured = false
        s.baseCFrame = nil
        pcall(function()
            RunService:UnbindFromRenderStep(COUNTER_CAM_BIND)
        end)
    end

    -- Limita o ângulo para nunca passar das velocidades configuradas: se o
    -- tempo até o hit for curto, o giro fica menor em vez de ficar acelerado.
    local perDegree = (1 / outSpeed) + (1 / backSpeed)
    local effTotal = math.min(total, available / perDegree)
    if effTotal < 6 then
        return
    end

    s.total = effTotal
    s.dir = CONFIG.CounterCamSpinLeft and 1 or -1
    s.natOut = effTotal / outSpeed
    s.natBack = effTotal / backSpeed
    s.natural = s.natOut + s.natBack
    s.outFrac = s.natOut / s.natural
    s.captured = false
    s.baseCFrame = nil
    s.startAt = deadline - s.natural
    if s.startAt < now then
        s.startAt = now
    end
    s.endAt = deadline
    if s.endAt <= s.startAt + 0.02 then
        s.endAt = s.startAt + 0.02
    end
    s.active = true
    RunService:BindToRenderStep(COUNTER_CAM_BIND, Enum.RenderPriority.Camera.Value + 1, counterCamRenderStep)
end

local function estimateCounterHitAt(char, pressAt)
    local wind = nil
    local ok, w = pcall(
        cvhubCritResolveTiming,
        state, char, getStyleKey, getCombatConfig, getCombatUtils,
        safeRequirePath, ReplicatedStorage,
        nil, nil, nil,
        CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
    )
    if ok and type(w) == "number" and w > 0 then
        wind = w
    end
    if not wind then
        wind = 0.4
    end
    local lat = 0
    local okLat, l = pcall(cvhubLatency, state, getPing)
    if okLat and type(l) == "number" and l > 0 then
        lat = l
    end
    return pressAt + lat + wind
end

local function fireCounterInput()
    local keyFn = function()
        if not CONFIG.CounterUseKeyPress then
            return nil
        end
        local key = resolveCounterKey()
        if pressGameKey(key) then
            return "tecla " .. tostring(key)
        end
        return nil
    end
    local moduleFn = function()
        if callM2Module() then
            return "modulo M2.OnM2Activated"
        end
        return nil
    end
    -- 1) Caminho real do jogo: simula a tecla R (M2/Heavy)
    -- 2) Fallback: chama a função que o input do jogo chama
    -- Depois que uma tecla R não confirma, a próxima tentativa vai direto no módulo.
    if state.counterPreferModule then
        return moduleFn() or keyFn()
    end
    return keyFn() or moduleFn()
end

local function verifyCounterAttempt()
    state.counterVerifyAt = nil
    local char = getLocalChar()
    local busy = char and char:GetAttribute("CritBusyUntil")
    local ok = false
    if char then
        if typeof(busy) == "number" and busy ~= state.counterBaseBusy then
            ok = true
        elseif char:GetAttribute("M2Cooldown") == true and state.counterBaseBusy == nil then
            ok = true
        end
    end
    if ok then
        state.counters = state.counters + 1
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        state.counterPreferModule = false
        log("AUTO COUNTER confirmado (M2 iniciou)")
        return
    end
    if state.counterAttempts < (CONFIG.CounterMaxAttempts or 3) then
        -- tenta de novo (ex.: lockout curto de 0.15s depois de soltar o block)
        state.counterPreferModule = true
        local delayMs = math.max(0, tonumber(CONFIG.CounterRetryDelayMs) or 50)
        state.pendingCounterAt = os.clock() + delayMs / 1000
        state.pendingCounterSrc = state.counterSrc
        state.pendingCounterFOV = CONFIG.CounterFOV
        log(string.format("Counter não confirmou; nova tentativa em %dms", math.floor(delayMs + 0.5)))
    else
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        log("Counter não confirmou após as tentativas (cooldown/stun/bloqueio?)")
    end
end

local function tryFireCounter()
    state.pendingCounterAt = nil
    local src = state.pendingCounterSrc
    local pendingFOV = state.pendingCounterFOV or CONFIG.CounterFOV
    if not CONFIG.AutoCounter or not M2 then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    local char = getLocalChar()
    if not char then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    if char:GetAttribute("Equip") ~= true then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    local rCooling = char:GetAttribute("M2Cooldown") == true
    local rEndsAt = tonumber(char:GetAttribute("M2CooldownEndsAt"))
    if not rCooling and rEndsAt and rEndsAt > serverNow() then
        rCooling = true
    end
    if rCooling then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        log("Counter cancelado: R (M2) em cooldown - priorizando Auto Parry")
        return
    end

    if src and not state.focusCtl.allows(src) then
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end

    -- SISTEMA DE RANGE + FOV: revalida o alvo na hora de disparar o M2
    if CONFIG.RangeCheckAtPress and src then
        local okSrc, dist = pcall(getDistance, src, char)
        local aliveOk, alive = pcall(isAlive, src)
        if not okSrc or not dist or not aliveOk or not alive or src.Parent == nil then
            log("Counter cancelado: alvo não está mais válido")
            state.pendingCounterSrc = nil
            state.pendingCounterFOV = nil
            state.counterAttempts = 0
            return
        end
        if dist > CONFIG.CounterRange then
            log(string.format("Counter cancelado: alvo fora do alcance (%.1f > %.1f)", dist, CONFIG.CounterRange))
            state.pendingCounterSrc = nil
            state.pendingCounterFOV = nil
            state.counterAttempts = 0
            return
        end
        if pendingFOV and pendingFOV < 359.5 and not isInFOV(src, pendingFOV) then
            log(string.format("Counter cancelado: alvo fora do FOV (%d graus)", math.floor(pendingFOV + 0.5)))
            state.pendingCounterSrc = nil
            state.pendingCounterFOV = nil
            state.counterAttempts = 0
            return
        end
    end

    -- Não soltar o block se um parry está prestes a acontecer / acontecendo agora
    local nowS = serverNow()
    local leadS = msToSec(CONFIG.ParryLeadMs)
    for _, h in ipairs(state.hits) do
        if nowS >= h.t - leadS - 0.02 and nowS <= h.t + 0.05 then
            state.pendingCounterAt = os.clock() + 0.03
            state.pendingCounterSrc = src
            state.pendingCounterFOV = pendingFOV
            return
        end
    end

    -- O M2 do jogo recusa se Blocking == true: se fomos nós que seguramos, solta
    if state.heldBlock then
        releaseBlock("counter")
    end
    if char:GetAttribute("Blocking") == true then
        -- Bloqueio manual do jogador: não dá para apertar R (M2) sem soltar o F dele.
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end

    state.counterAttempts = state.counterAttempts + 1
    state.counterSrc = src
    state.counterBaseBusy = char:GetAttribute("CritBusyUntil")
    local pressAt = os.clock()
    local counterHitAt = nil
    if CONFIG.CounterCamSpin then
        counterHitAt = estimateCounterHitAt(char, pressAt)
    end
    local how = fireCounterInput()
    if not how then
        stopCounterCamSpin()
        log("Counter falhou: não conseguiu enviar a tecla nem chamar o módulo M2")
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    if CONFIG.CounterCamSpin then
        startCounterCamSpin(counterHitAt)
    end
    state.counterVerifyAt = os.clock() + 0.07
    log(string.format("AUTO COUNTER tentativa %d via %s", state.counterAttempts, how))
end

-- ===================== VIRADA AUTOMÁTICA NO R (M2) =================
-- Fluxo real do R (M2/Heavy) no jogo:
--   1) Qualquer input do R (tecla Heavy/R, gamepad ou botão touch) chama
--      M2.OnM2Activated(). Lá dentro, ApplyM2StepForward() usa o
--      HRP.CFrame.LookVector para o avanço e startCrit() agenda o hitbox em
--      max(windup, floor) (ou nos delays de M2MultiHitDelays).
--   2) O servidor responde com CombatM2Swing(speed, isSwing, canceled) e
--      transmite StyleCritWindup(name, preSpeed, postSpeed, remapClip).
--   3) O hit real acontece no servidor em (início + windup); o resultado
--      volta em M2Hit/M2Blocked/M2GuardBroken e StyleCritImpact.
-- O hook fica em volta de M2.OnM2Activated (mesma função chamada por todos
-- os inputs): antes de chamar o original, giramos o HRP na hora para o
-- inimigo válido mais próximo (define a direção do avanço e do hitbox);
-- depois que startCrit confirma (CritBusyUntil mudou), agendamos a correção
-- suave que termina exatamente no instante previsto de cada hit. Nada aqui
-- mexe na câmera, em outras teclas ou em atributos do jogo.
-- Fica dentro de uma função própria para não estourar o limite de locals do
-- CVHubMain; para fora só expomos a tabela autoFace (1 local).
local autoFace = (function()
local AUTO_FACE_BIND = "GakuranAutoCombat_AutoFaceR"
local drive = {
    active = false,
    token = 0,
    char = nil,
    pressAt = 0,
    source = "",
    prevRot = nil,
    prevBusy = nil,
    pressYaw = nil,
    yaw = 0,
    hitTimes = {},
    confirmed = false,
    pullLeft = 0,
    pullDur = 0.09,
    pulled = false,
    stopAt = 0,
    lastStepAt = 0,
    hum = nil,
    prevAutoRotate = nil,
    rotated = false,
    enemyYaw = nil,
    spinDone = false,
    spinDoneAt = 0,
    spinDeadline = nil,
    pullFromYaw = nil,
    spinStartAt = 0,
    speedVar = 1,
    overshootAmt = 0,
    settling = false,
    settleFrom = 0,
    settleTo = 0,
    settleStart = 0,
    settleDur = 0.1,
}
local ownSwing = {
    active = false,
    token = 0,
    pressAt = 0,
    char = nil,
    hitTimes = {},
    speed = nil,
    source = "",
}

local function wrapAngleRad(a)
    return (a + math.pi) % (2 * math.pi) - math.pi
end

local function flatUnit(v)
    local flat = Vector3.new(v.X, 0, v.Z)
    if flat.Magnitude < 1e-4 then
        return nil
    end
    return flat.Unit
end

local function lookYaw(look)
    return math.atan2(-look.X, -look.Z)
end

local function rotateHRPYaw(hrp, delta)
    if not hrp or type(delta) ~= "number" or math.abs(delta) < 1e-5 then
        return
    end
    local pos = hrp.Position
    local rot = hrp.CFrame - pos
    hrp.CFrame = CFrame.new(pos) * CFrame.Angles(0, delta, 0) * rot
end

local statusText = "Auto R: aguardando R"
local function setStatus(s)
    statusText = tostring(s or "")
end

local function isAutoFaceValidTarget(model, localChar)
    if not model or model == localChar then
        return false
    end
    if not model:IsA("Model") or not model.Parent or not model:IsDescendantOf(Workspace) then
        return false
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then
        return false
    end
    if model:GetAttribute("Ragdoll") == true or model:GetAttribute("Downed") == true then
        return false
    end
    return getHRP(model) ~= nil
end

-- Lista de NPCs/bonecos (modelos com Humanoid fora dos jogadores), com cache
-- curto para não varrer o Workspace em todo RenderStep.
local npcCache = { at = -1, list = {} }
local function getNpcCandidates()
    local now = os.clock()
    if now - npcCache.at < 0.4 then
        return npcCache.list
    end
    npcCache.at = now
    local list = {}
    local function scan(container, depth)
        if not container or depth > 2 then
            return
        end
        local okSub, subs = pcall(function()
            return container:GetChildren()
        end)
        if not okSub or type(subs) ~= "table" then
            return
        end
        for i = 1, #subs do
            local s = subs[i]
            if s:IsA("Model") then
                if s:FindFirstChildOfClass("Humanoid") then
                    list[#list + 1] = s
                end
            elseif s:IsA("Folder") and s.Name ~= "Players" and s.Name ~= "Camera" then
                scan(s, depth + 1)
            end
        end
    end
    scan(Workspace, 0)
    npcCache.list = list
    return list
end

local function findNearestAutoFaceTarget(char, range)
    local hrp = getHRP(char)
    if not hrp then
        return nil, nil, nil
    end
    local myPos = hrp.Position
    if CONFIG.FocusLock then
        local ft = state.focusCtl.get()
        if not ft then
            return nil, nil, nil
        end
        local thrp = getHRP(ft)
        if not thrp then
            return nil, nil, nil
        end
        local d = (thrp.Position - myPos).Magnitude
        if d <= range then
            return ft, d, d
        end
        return nil, nil, d
    end
    local best, bestDist, nearestAny = nil, nil, nil
    local seen = {}
    local function consider(m)
        if not m or seen[m] then
            return
        end
        seen[m] = true
        if not isAutoFaceValidTarget(m, char) then
            return
        end
        local thrp = getHRP(m)
        if not thrp then
            return
        end
        local d = (thrp.Position - myPos).Magnitude
        if not nearestAny or d < nearestAny then
            nearestAny = d
        end
        if d <= range and (not bestDist or d < bestDist) then
            best = m
            bestDist = d
        end
    end
    local list = Players:GetPlayers()
    for i = 1, #list do
        local plr = list[i]
        if plr ~= LocalPlayer then
            consider(plr.Character)
        end
    end
    local npcs = getNpcCandidates()
    for i = 1, #npcs do
        consider(npcs[i])
    end
    return best, bestDist, nearestAny
end

local function getAutoFaceRange()
    return math.clamp(tonumber(CONFIG.AutoFaceRange) or 16, 1, 100)
end

local function getAutoFaceSmoothSec()
    return math.clamp((tonumber(CONFIG.AutoFaceSmoothMs) or 200) / 1000, 0, 5)
end

local function getHeavyTurnOffset()
    local deg = math.clamp(tonumber(CONFIG.HeavyTurnDeg) or 90, 0, 720)
    if deg <= 0.01 then
        return 0
    end
    local side = tostring(CONFIG.HeavyTurnSide or "dir")
    local sign = (side == "esq") and 1 or -1
    return math.rad(deg) * sign
end

local function getHeavyPullStuds()
    return math.clamp(tonumber(CONFIG.HeavyPullStuds) or 3, 0, 12)
end

local function unbindDriveStep()
    pcall(function()
        RunService:UnbindFromRenderStep(AUTO_FACE_BIND)
    end)
end

-- Para o acompanhamento do R. Se restore=true e o personagem ainda está
-- virado como nós deixamos no aperto, devolve a rotação de antes do R (R não
-- saiu / foi cancelado).
local function stopDrive(restore)
    local d = drive
    if not d.active then
        return
    end
    d.active = false
    d.token = d.token + 1
    unbindDriveStep()
    local char = d.char
    if char and d.hum and d.prevAutoRotate ~= nil then
        pcall(function()
            if d.hum.Parent and d.hum.AutoRotate == false then
                d.hum.AutoRotate = d.prevAutoRotate
            end
        end)
    end
    if restore and char and d.prevRot and d.rotated then
        local hrp = getHRP(char)
        if hrp then
            local cur = flatUnit(hrp.CFrame.LookVector)
            if cur then
                local ourLook = Vector3.new(-math.sin(d.yaw), 0, -math.cos(d.yaw))
                if cur:Dot(ourLook) >= 0.85 then
                    hrp.CFrame = CFrame.new(hrp.Position) * d.prevRot
                end
            end
        end
    end
    d.char = nil
    d.prevRot = nil
    d.prevBusy = nil
    d.pressYaw = nil
    d.hitTimes = {}
    d.hum = nil
    d.prevAutoRotate = nil
    d.rotated = false
    d.enemyYaw = nil
    d.spinDone = false
    d.spinDoneAt = 0
    d.spinDeadline = nil
    d.pullFromYaw = nil
end

-- Verifica se há alvo e só registra o status no aperto do R: a rotação em si
-- é feita pelo driveStep, suavemente, na velocidade configurada
-- (AutoFaceSmoothMs = ms para girar 90°).
local function aimAtNearestNow(char, reason)
    if not CONFIG.AutoFaceR or not char then
        return false
    end
    local hrp = getHRP(char)
    if not hrp then
        return false
    end
    local range = getAutoFaceRange()
    local target, dist, nearestAny = findNearestAutoFaceTarget(char, range)
    if not target then
        if nearestAny then
            setStatus(string.format("Auto R (%s): sem alvo em alcance (mais perto: %.1f de %d studs)",
                tostring(reason or "R"), nearestAny, math.floor(range + 0.5)))
        else
            setStatus(string.format("Auto R (%s): nenhum alvo válido por perto", tostring(reason or "R")))
        end
        return false
    end
    local thrp = getHRP(target)
    if not thrp then
        return false
    end
    local curLook = flatUnit(hrp.CFrame.LookVector)
    local toFlat = flatUnit(thrp.Position - hrp.Position)
    if not curLook or not toFlat then
        return false
    end
    local offset = getHeavyTurnOffset()
    local delta = wrapAngleRad((lookYaw(toFlat) + offset) - lookYaw(curLook))
    local deg = math.clamp(tonumber(CONFIG.HeavyTurnDeg) or 90, 0, 720)
    local kind = ""
    if deg > 180 then
        kind = string.format(" [giro de %.0f°]", deg)
    elseif deg >= 150 then
        kind = " [de costas]"
    elseif deg >= 45 then
        kind = " [de lado]"
    end
    if deg <= 180 and math.abs(delta) < math.rad(2) then
        setStatus(string.format("Auto R (%s): já virado para %s (%.0f°)%s",
            tostring(reason or "R"), target.Name, deg, kind))
        return true
    end
    local turnDeg = (deg > 180) and deg or math.deg(math.abs(delta))
    local smoothMs = math.floor(getAutoFaceSmoothSec() * 1000 + 0.5)
    setStatus(string.format("Auto R (%s): virando %.0f° para %s (%.1f studs) em ~%dms%s",
        tostring(reason or "R"), turnDeg, target.Name, dist or 0,
        math.floor(smoothMs * (turnDeg / 90) + 0.5), kind))
    log(string.format("Auto R: virada (%s) para %s | %.0f° | %.1f studs | %.0fms/90°%s",
        tostring(reason or "R"), target.Name, turnDeg, dist or 0, smoothMs, kind))
    return true
end

-- Chamado todo frame enquanto o R está rolando. Linha do tempo:
--   1) [aperto .. HeavyPullDelayMs]  -> mantém o personagem virado pelos
--      graus configurados (de lado / de costas), re-aplicando a cada frame
--      para vencer o auto-rotate/shift-lock do jogo.
--   2) [pullStart .. pullEnd]        -> puxa de volta para o oponente: gira
--      suavemente até encarar o inimigo e avança a posição na direção dele
--      (até HeavyPullStuds studs), terminando antes do hit.
--   3) depois                        -> continua encarando o inimigo até o fim
--      dos hits previstos.
local function driveStep()
    local d = drive
    if not d.active then
        return
    end
    if not CONFIG.AutoFaceR then
        stopDrive(false)
        return
    end
    local char = d.char
    local lc = getLocalChar()
    if not char or char ~= lc or not char.Parent then
        stopDrive(false)
        return
    end
    local hrp = getHRP(char)
    if not hrp then
        stopDrive(false)
        return
    end
    local now = os.clock()
    if now > d.stopAt then
        stopDrive(false)
        return
    end
    local dt = math.clamp(now - (d.lastStepAt or (now - 0.016)), 0.001, 0.05)
    d.lastStepAt = now

    local firstHit = d.hitTimes[1]
    local target, dist = findNearestAutoFaceTarget(char, getAutoFaceRange())
    local thrp = target and getHRP(target)
    local pos = hrp.Position
    local newPos = pos

    if thrp then
        local toFlat = flatUnit(thrp.Position - pos)
        if toFlat then
            local enemyRaw = lookYaw(toFlat)
            if d.enemyYaw == nil then
                d.yaw = enemyRaw + wrapAngleRad(d.yaw - enemyRaw)
                d.enemyYaw = enemyRaw
            else
                d.enemyYaw = d.enemyYaw + wrapAngleRad(enemyRaw - d.enemyYaw)
            end
            local enemyYaw = d.enemyYaw
            local offset = getHeavyTurnOffset()
            local delay = math.clamp((tonumber(CONFIG.HeavyPullDelayMs) or 120) / 1000, 0, 0.5)
            local pullMs = math.clamp((tonumber(CONFIG.HeavyPullMs) or 800) / 1000, 0.03, 3.0)
            local spinGoal = enemyYaw + offset
            if math.abs(offset) < 1e-4 then
                d.spinDone = true
                if d.spinDoneAt == 0 then
                    d.spinDoneAt = d.pressAt
                end
            end
            if not d.spinDone and not d.settling and math.abs(spinGoal - d.yaw) < 0.01 then
                d.spinDone = true
                d.spinDoneAt = now
            end
            local smooth = getAutoFaceSmoothSec()
            local maxRate = (smooth > 0.001) and (math.rad(90) / smooth) or nil

            -- O puxão termina `lead` antes do 1º hit (mira já no oponente para
            -- pegar os 2 hits). O personagem fica virado de lado/costas por
            -- "Tempo virado de lado (% do windup)" do windup; o puxão ocupa
            -- o resto (limitado também por HeavyPullMs).
            local pullStart, pullEnd, pullDurCur
            if firstHit then
                local lead = 0.03
                local endAt = firstHit - lead
                if endAt < d.pressAt + 0.06 then
                    endAt = d.pressAt + 0.06
                end
                local avail = math.max(0.05, endAt - d.pressAt)
                local holdPct = math.clamp((tonumber(CONFIG.HeavySidePct) or 75) / 100, 0.40, 0.92)
                local holdWindow = avail * holdPct
                -- Prazo para o giro inicial terminar: quanto antes ele chega
                -- no ângulo, mais tempo fica virado de lado/costas.
                d.spinDeadline = d.pressAt + holdWindow - 0.02
                pullDurCur = math.min(pullMs, math.max(0.06, avail - holdWindow))
                pullEnd = endAt
                pullStart = pullEnd - pullDurCur
                if d.stopAt < firstHit + 0.6 then
                    d.stopAt = firstHit + 0.6
                end
            else
                d.spinDeadline = nil
                pullStart = (d.spinDone and d.spinDoneAt or math.huge) + delay
                if d.spinDone and pullStart < d.spinDoneAt then
                    pullStart = d.spinDoneAt + delay
                end
                pullDurCur = pullMs
                pullEnd = pullStart + pullDurCur
            end

            local pullingNow = (now >= pullStart and now < pullEnd)
            if pullingNow then
                d.spinDone = true
                d.settling = false
                if d.spinDoneAt == 0 then
                    d.spinDoneAt = now
                end
                if not d.pullFromYaw then
                    d.pullFromYaw = d.yaw
                end
            else
                d.pullFromYaw = nil
            end

            if pullingNow then
                -- Puxão humanizado: ease-in-out suave (60% linear + 40%
                -- smoothstep) no giro e no avanço, sem pico de velocidade.
                local p = math.clamp((now - pullStart) / pullDurCur, 0, 1)
                local ss = p * p * (3 - 2 * p)
                local e = 0.6 * p + 0.4 * ss
                local fromYaw = d.pullFromYaw or (enemyYaw + offset)
                d.yaw = enemyYaw + (fromYaw - enemyYaw) * (1 - e)
                d.rotated = true
                local pullStuds = getHeavyPullStuds()
                if pullStuds > 0 and d.pullLeft > 0 then
                    local remain = (dist or 0) - 2.0
                    if remain > 0.05 then
                        local velFactor = 0.6 + 0.4 * (6 * p * (1 - p))
                        local stepLen = math.min(d.pullLeft, (pullStuds / pullDurCur) * dt * velFactor, remain)
                        if stepLen > 1e-4 then
                            newPos = pos + toFlat * stepLen
                            d.pullLeft = d.pullLeft - stepLen
                            if not d.pulled then
                                d.pulled = true
                                setStatus(string.format("Auto R (antes do hit): puxando para %s (%.1f studs em %dms)",
                                    target.Name, pullStuds, math.floor(pullDurCur * 1000 + 0.5)))
                            end
                        end
                    end
                end
            elseif now < pullStart then
                if not d.spinDone then
                    if d.settling then
                        local p = math.clamp((now - d.settleStart) / math.max(d.settleDur, 0.01), 0, 1)
                        local e = p * p * (3 - 2 * p)
                        d.yaw = d.settleFrom + (d.settleTo - d.settleFrom) * e
                        d.rotated = true
                        if p >= 1 then
                            d.yaw = spinGoal
                            d.settling = false
                            d.spinDone = true
                            d.spinDoneAt = now
                            if firstHit then
                                setStatus(string.format(
                                    "Auto R: giro de %.0f° completo; segurando virado até o hit para puxar para %s",
                                    math.deg(math.abs(offset)), target.Name))
                            else
                                setStatus(string.format(
                                    "Auto R: giro de %.0f° completo; puxando para %s em %dms",
                                    math.deg(math.abs(offset)), target.Name, math.floor(delay * 1000 + 0.5)))
                            end
                        end
                    elseif smooth <= 0.001 or not maxRate or now < d.spinStartAt then
                        -- 0 ms = instantâneo; antes do tempinho de reação
                        -- humana (35-70ms) o personagem ainda não girou.
                        if (smooth <= 0.001 or not maxRate) and now >= d.spinStartAt then
                            local dirSign = (offset >= 0) and 1 or -1
                            d.yaw = spinGoal + dirSign * d.overshootAmt
                            d.rotated = true
                            d.settling = true
                            d.settleFrom = d.yaw
                            d.settleTo = spinGoal
                            d.settleStart = now
                            d.settleDur = 0.09
                        end
                    else
                        local diffSpin = spinGoal - d.yaw
                        local absRem = math.abs(diffSpin)
                        local elapsed = now - d.spinStartAt
                        -- Acelera no começo e desacelera no fim (curva humana).
                        local accel = math.clamp(0.22 + 0.78 * (elapsed / 0.10), 0.22, 1)
                        local decel = math.clamp(0.30 + 0.70 * (absRem / 0.45), 0.30, 1)
                        local rate = maxRate * d.speedVar * accel * decel
                        if d.spinDeadline then
                            -- Se a velocidade configurada não terminar o giro
                            -- dentro da janela "virado de lado", acelera só o
                            -- necessário para chegar no ângulo e segurar nele.
                            local timeLeft = d.spinDeadline - now
                            if timeLeft < 0.02 then
                                timeLeft = 0.02
                            end
                            local needed = absRem / (timeLeft * math.max(d.speedVar, 0.5))
                            if needed > rate then
                                rate = needed
                            end
                        end
                        local maxStep = rate * dt
                        if absRem <= maxStep + 0.004 then
                            -- Encostou no ângulo: pequeno overshoot e acomoda
                            -- de volta (como um giro humano real).
                            local dirSign = (diffSpin >= 0) and 1 or -1
                            d.yaw = spinGoal + dirSign * d.overshootAmt
                            d.rotated = true
                            d.settling = true
                            d.settleFrom = d.yaw
                            d.settleTo = spinGoal
                            d.settleStart = now
                            d.settleDur = 0.09 + math.random() * 0.05
                        else
                            local step = math.clamp(diffSpin, -maxStep, maxStep)
                            if math.abs(step) > 1e-4 then
                                d.yaw = d.yaw + step
                                d.rotated = true
                            end
                        end
                    end
                else
                    -- Segurando virado de lado/de costas até o hit: leve
                    -- balanço de respiração para não parecer robô.
                    d.yaw = spinGoal + math.sin(now * 2.4) * 0.006
                end
            else
                -- Depois do puxão: encara o inimigo com aproximação suave.
                local diffEnd = enemyYaw - d.yaw
                if math.abs(diffEnd) < 0.01 then
                    d.yaw = enemyYaw
                elseif smooth <= 0.001 or not maxRate then
                    d.yaw = enemyYaw
                    d.rotated = true
                else
                    local stepEnd = math.clamp(diffEnd, -maxRate * dt, maxRate * dt)
                    if math.abs(stepEnd) > 1e-4 then
                        d.yaw = d.yaw + stepEnd
                        d.rotated = true
                    end
                end
            end
            if smooth > 0.001 and maxRate and maxRate > 0 then
                local need = (math.abs(enemyYaw - d.yaw) + ((not d.spinDone) and math.abs(offset) or 0)) / maxRate
                local extra = math.max(0, pullEnd - now)
                if d.stopAt < now + need + extra + d.settleDur + 0.6 then
                    d.stopAt = now + need + extra + d.settleDur + 0.6
                end
            end
        end
    end

    hrp.CFrame = CFrame.new(newPos) * CFrame.Angles(0, d.yaw, 0)
    -- Sem shift lock o Humanoid.AutoRotate fica ligado e o physics do
    -- personagem gira de volta para a direção de movimento depois do nosso
    -- RenderStep. Seguramos o AutoRotate em false só durante o R (restaurado
    -- em stopDrive) e zeramos a velocidade angular residual.
    if d.hum then
        pcall(function()
            if d.hum.Parent and d.hum.AutoRotate == true then
                d.hum.AutoRotate = false
            end
        end)
    end
    pcall(function()
        hrp.AssemblyAngularVelocity = Vector3.zero
    end)
end

local function startDrive(char, pressAt, source)
    if not CONFIG.AutoFaceR or not char then
        return nil
    end
    local hrp = getHRP(char)
    if not hrp then
        return nil
    end
    local d = drive
    if d.active then
        stopDrive(false)
    end
    local now = os.clock()
    d.token = d.token + 1
    d.active = true
    d.char = char
    d.pressAt = pressAt or now
    d.source = tostring(source or "R")
    d.prevRot = hrp.CFrame - hrp.Position
    d.prevBusy = char:GetAttribute("CritBusyUntil")
    d.pressYaw = nil
    d.rotated = false
    d.enemyYaw = nil
    d.spinDone = false
    d.spinDoneAt = 0
    d.spinDeadline = nil
    d.settling = false
    d.pullFromYaw = nil
    -- Humanização: pequeno tempo de reação (35-70ms), variação de
    -- velocidade por aperto (±12%) e overshoot de ~0,7°-1,5° que acomoda.
    d.spinStartAt = d.pressAt + 0.035 + math.random() * 0.035
    d.speedVar = 0.88 + math.random() * 0.24
    d.overshootAmt = 0.012 + math.random() * 0.014
    d.settleFrom = 0
    d.settleTo = 0
    d.settleStart = 0
    d.settleDur = 0.1
    d.yaw = lookYaw(hrp.CFrame.LookVector)
    local hum = char:FindFirstChildOfClass("Humanoid")
    d.hum = hum
    d.prevAutoRotate = nil
    if hum then
        d.prevAutoRotate = hum.AutoRotate
        pcall(function()
            hum.AutoRotate = false
        end)
    end
    d.hitTimes = {}
    d.confirmed = false
    d.pulled = false
    d.pullLeft = getHeavyPullStuds()
    d.stopAt = d.pressAt + 1.4
    d.lastStepAt = now
    unbindDriveStep()
    RunService:BindToRenderStep(AUTO_FACE_BIND, Enum.RenderPriority.Last.Value, driveStep)
    return d
end

local function setDriveHits(hitTimes)
    local d = drive
    if not d.active then
        return
    end
    d.hitTimes = hitTimes or {}
    d.confirmed = true
    local last = d.hitTimes[#d.hitTimes]
    if last and d.stopAt < last + 0.3 then
        d.stopAt = last + 0.3
    end
end

-- Mesmos cálculos do startCrit() do M2.lua, a partir do CombatConfig do jogo:
--   windup = GetScaledHitboxDelay(delay, speed)
--   floor  = CritWindupFloor(style, M2.MinWindup, speed)
--   extra  = max(0, floor - windup)
--   hit(s) = extra + GetScaledHitboxDelay(delay_i, speed)
local function getOwnM2HitOffsets(char, speedHint)
    local CC = getCombatConfig()
    local style = getStyleKey(char)
    local configKey = style
    local awakened = cvhubCritSharedModule(state, ReplicatedStorage, safeRequirePath,
        "modCombatAwakenedUtils", { "Shared", "Utils", "CombatAwakenedUtils" })
    if awakened and type(awakened.ConfigKey) == "function" then
        local ok, key = pcall(awakened.ConfigKey, char, style)
        if ok and type(key) == "string" and key ~= "" then
            configKey = key
        end
    end
    local speed = tonumber(speedHint)
    if not speed or speed <= 0 then
        speed = 1
        local CU = getCombatUtils()
        if CU and type(CU.GetCharacterAttackSpeedMultiplier) == "function" then
            local ok, v = pcall(CU.GetCharacterAttackSpeedMultiplier, char)
            if ok and type(v) == "number" and v > 0 then
                speed = v
            end
        end
        if CC and type(CC.CapStyleM2HeightSpeed) == "function" then
            local ok, v = pcall(CC.CapStyleM2HeightSpeed, configKey, speed)
            if ok and type(v) == "number" and v > 0 then
                speed = v
            end
        end
        if CC and type(CC.GetStyleNumber) == "function" then
            local ok, v = pcall(CC.GetStyleNumber, configKey, "M2SwingSpeed", 1)
            if ok and type(v) == "number" and v > 0 then
                speed = speed * v
            end
        end
    end
    speed = math.max(0.05, speed)
    local delay = nil
    if CC and type(CC.GetStyleM2HitboxDelay) == "function" then
        local variantId = nil
        local step = cvhubCritSharedModule(state, ReplicatedStorage, safeRequirePath,
            "modCombatStepUtils", { "Shared", "Utils", "CombatStepUtils" })
        if step and type(step.ResolveM2VariantId) == "function" then
            local ok, v = pcall(step.ResolveM2VariantId, style, char)
            if ok and type(v) == "string" then
                variantId = v
            end
        end
        local hakariDouble = (style == "hakari" and char:GetAttribute("HakariM2DoubleWindow") == true)
        local ok, v = pcall(CC.GetStyleM2HitboxDelay, configKey, hakariDouble, variantId)
        if ok and type(v) == "number" then
            delay = v
        end
    end
    if not delay then
        delay = (CC and type(CC.M2) == "table" and tonumber(CC.M2.DefaultHitboxDelay)) or 0.3
    end
    local windup = nil
    if CC and type(CC.GetScaledHitboxDelay) == "function" then
        local ok, v = pcall(CC.GetScaledHitboxDelay, delay, speed)
        if ok and type(v) == "number" then
            windup = v
        end
    end
    if not windup then
        windup = (delay + 0.012) / speed
    end
    local floor = 0
    if CC and type(CC.M2) == "table" and type(CC.M2.MinWindup) == "number" then
        floor = CC.M2.MinWindup
    end
    local tuning = cvhubCritSharedModule(state, ReplicatedStorage, safeRequirePath,
        "modBalance1212Tuning", { "Shared", "Config", "Balance1212Tuning" })
    if tuning and type(tuning.CritWindupFloor) == "function" then
        local ok, v = pcall(tuning.CritWindupFloor, style, floor, speed)
        if ok and type(v) == "number" and v > 0 then
            floor = v
        end
    end
    -- startCrit usa WaningMoon.ClientFloor no hikaken quando o configKey difere
    -- do estilo base (mesmo bloco do M2.lua).
    if style == "hikaken" and configKey ~= style then
        local perksMod = cvhubCritSharedModule(state, ReplicatedStorage, safeRequirePath,
            "modV2PerksConfig", { "Shared", "Config", "V2PerksConfig" })
        local perks = nil
        if perksMod and type(perksMod.ForStyle) == "function" then
            local ok, v = pcall(perksMod.ForStyle, style)
            if ok and type(v) == "table" then
                perks = v
            end
        end
        local wm = cvhubCritSharedModule(state, ReplicatedStorage, safeRequirePath,
            "modWaningMoon", { "Shared", "Utils", "WaningMoon" })
        if wm and type(wm.ClientFloor) == "function" then
            local mult = perks and perks.WindupSpeedMultiplier or nil
            local ok, v = pcall(wm.ClientFloor, char, floor, mult, serverNow())
            if ok and type(v) == "number" and v > 0 then
                floor = v
            end
        end
    end
    local extra = math.max(0, floor - windup)
    local offsets = {}
    local multi = nil
    if CC and type(CC.GetStyleM2MultiHitDelays) == "function" then
        local boxingSingle = (style == "boxing" and configKey == style)
        if not boxingSingle then
            local ok, v = pcall(CC.GetStyleM2MultiHitDelays, configKey)
            if ok and type(v) == "table" and #v >= 2 then
                multi = v
            end
        end
    end
    if multi then
        for i = 1, #multi do
            local d = tonumber(multi[i]) or 0
            local s = nil
            if CC and type(CC.GetScaledHitboxDelay) == "function" then
                local ok, v = pcall(CC.GetScaledHitboxDelay, d, speed)
                if ok and type(v) == "number" then
                    s = v
                end
            end
            if not s then
                s = (d + 0.012) / speed
            end
            offsets[#offsets + 1] = extra + s
        end
    else
        offsets[1] = math.max(windup, floor)
    end
    for i = 1, #offsets do
        offsets[i] = math.clamp(offsets[i], 0.02, 3.0)
    end
    table.sort(offsets)
    return offsets, speed
end

local function scheduleSelfHits(sw)
    sw.token = sw.token + 1
    setDriveHits(sw.hitTimes)
    local token = sw.token
    local now = os.clock()
    local last = sw.hitTimes[#sw.hitTimes]
    if last then
        task.delay(math.max(0, (last - now) + 0.3), function()
            if sw.token ~= token then
                return
            end
            sw.active = false
            sw.hitTimes = {}
            sw.char = nil
        end)
    end
end

local function cancelSelfSwing(reason)
    local sw = ownSwing
    local wasActive = sw.active
    sw.active = false
    sw.token = sw.token + 1
    sw.hitTimes = {}
    sw.char = nil
    stopDrive(false)
    if wasActive then
        log(string.format("Auto R: rastreamento cancelado (%s)", tostring(reason or "")))
    end
end

local function beginSelfSwing(char, pressAt, source, speedHint)
    if not CONFIG.AutoFaceR or not char then
        return
    end
    local offsets, speed = getOwnM2HitOffsets(char, speedHint)
    if not offsets or #offsets == 0 then
        return
    end
    local sw = ownSwing
    sw.active = true
    sw.pressAt = pressAt
    sw.char = char
    sw.source = tostring(source or "R")
    sw.speed = speed
    sw.hitTimes = {}
    local parts = {}
    for i = 1, #offsets do
        sw.hitTimes[i] = pressAt + offsets[i]
        parts[i] = string.format("%.3f", offsets[i])
    end
    scheduleSelfHits(sw)
    setStatus(string.format("Auto R (%s): golpe confirmado | hits em %ss",
        sw.source, table.concat(parts, ", ")))
    log(string.format("Auto R: golpe iniciado (%s) | speed=%.2f | hits em %ss",
        sw.source, speed or 1, table.concat(parts, ", ")))
end

local function rescheduleSelfSwingWithSpeed(speed, why)
    local sw = ownSwing
    if not sw.active or not CONFIG.AutoFaceR then
        return
    end
    local char = getLocalChar()
    if not char or char ~= sw.char then
        return
    end
    local spd = tonumber(speed)
    if not spd or spd <= 0 then
        return
    end
    local offsets = getOwnM2HitOffsets(char, spd)
    if not offsets or #offsets == 0 then
        return
    end
    sw.speed = spd
    sw.hitTimes = {}
    local parts = {}
    for i = 1, #offsets do
        sw.hitTimes[i] = sw.pressAt + offsets[i]
        parts[i] = string.format("%.3f", offsets[i])
    end
    scheduleSelfHits(sw)
    setStatus(string.format("Auto R (%s): timing reajustado | hits em %ss",
        tostring(why or "servidor"), table.concat(parts, ", ")))
    log(string.format("Auto R: timing reajustado (%s) | speed=%.2f | hits em %ss",
        tostring(why or "servidor"), spd, table.concat(parts, ", ")))
end

local function onOwnM2CritWindup(preSpeed, postSpeed, remapClip)
    local spd = tonumber(postSpeed)
    if not spd or spd <= 0 then
        spd = tonumber(preSpeed)
    end
    if spd and spd > 0 then
        rescheduleSelfSwingWithSpeed(spd, "StyleCritWindup")
    end
end

local function onOwnM2ServerSwing(speed, isSwing, canceled)
    local sw = ownSwing
    if not sw.active then
        return
    end
    if isSwing == true and canceled ~= true then
        rescheduleSelfSwingWithSpeed(speed, "CombatM2Swing")
    else
        cancelSelfSwing("CombatM2Swing cancelado")
    end
end

local function onOwnM2ServerResponse(code)
    if tonumber(code) == 0 then
        cancelSelfSwing("servidor recusou (Declined)")
    end
end

local function onOwnM2HitEvent(kind, attackerName, victimName)
    local sw = ownSwing
    if not sw.active then
        return
    end
    local myName = LocalPlayer.Name
    local lc = getLocalChar()
    if attackerName == myName or (lc and attackerName == lc.Name) then
        local elapsed = (os.clock() - sw.pressAt) * 1000
        setStatus(string.format("Auto R: %s confirmado em %.0fms (alvo=%s)",
            tostring(kind), elapsed, tostring(victimName)))
        log(string.format("Auto R: %s confirmado em %.0fms (alvo=%s)",
            tostring(kind), elapsed, tostring(victimName)))
    end
end

-- ==================== GATILHO DO R (TECLA + MÓDULO) =================
-- A virada no instante do R precisa acontecer ANTES do jogo ler o
-- HRP.CFrame.LookVector (ApplyM2StepForward) e ANTES do startCrit agendar o
-- hit. Para cobrir todo R (tecla R, gamepad, botão touch e o R do Auto
-- Counter) usamos dois gatilhos que dividem o mesmo contexto de aperto:
--   1) BindActionAtPriority("Heavy") com prioridade acima do bind do jogo
--      (2000): roda primeiro no mesmo evento de input e devolve Pass.
--   2) Hook em M2.OnM2Activated (função que todo input de R chama).
-- O primeiro que chega gira na hora; o segundo só confirma o início do
-- golpe (CritBusyUntil mudou) e agenda o ajuste do hit. Se o R não sair
-- (gate interno, stun, cooldown...), a virada é desfeita.
local AUTO_FACE_ACTION = "GakuranAutoCombat_AutoFaceR_Input"
local PRESS_DEDUPE_SEC = 0.09
local pressCtx = {
    token = 0,
    at = 0,
    char = nil,
    prevRot = nil,
    prevBusy = nil,
    pressAt = 0,
    aimed = false,
    aimedLook = nil,
    resolved = true,
    source = "",
}
local keybindsChangedConn = nil

local function beginPressAim(char, source)
    if not CONFIG.AutoFaceR or not char then
        return nil
    end
    local now = os.clock()
    local d = drive
    if d.active and d.char == char and (now - d.pressAt) <= PRESS_DEDUPE_SEC then
        -- Esse mesmo R já foi tratado pelo outro gatilho (bind + hook).
        return d
    end
    local hrp = getHRP(char)
    if not hrp then
        return nil
    end
    local started = startDrive(char, now, source)
    if not started then
        return nil
    end
    local okAim, aimed = pcall(aimAtNearestNow, char, tostring(source or "R"))
    if okAim and aimed == true then
        local hrp2 = getHRP(char)
        if hrp2 then
            started.pressYaw = lookYaw(hrp2.CFrame.LookVector)
            started.yaw = started.pressYaw
        end
    end
    return started
end

-- Confirma o R: se o startCrit do jogo setou CritBusyUntil (síncrono quando o
-- R sai), agenda os hits. Se não setou, espera `graceSec` antes de declarar
-- que o R não saiu e desfazer a virada (cobre um eventual yield do LoadAnim
-- dentro do OnM2Activated e o caminho só do bind, sem hook).
local function confirmPress(ctx, char, source, graceSec)
    local d = ctx or drive
    if not d or not d.active or d.confirmed then
        return
    end
    local srcLabel = tostring(source or d.source or "R")
    if not char or char ~= getLocalChar() then
        stopDrive(false)
        return
    end
    local busyNow = char:GetAttribute("CritBusyUntil")
    if typeof(busyNow) == "number" and busyNow ~= d.prevBusy then
        d.confirmed = true
        local ok, err = pcall(beginSelfSwing, char, d.pressAt, srcLabel)
        if not ok then
            log("Auto R: erro ao agendar hit:", err)
        end
        return
    end
    local grace = tonumber(graceSec) or 0
    if grace > 0 then
        local token = d.token
        task.delay(grace, function()
            if not d.active or d.token ~= token or d.confirmed then
                return
            end
            local c = getLocalChar()
            if not c or c ~= d.char then
                stopDrive(false)
                return
            end
            local busy2 = c:GetAttribute("CritBusyUntil")
            if typeof(busy2) == "number" and busy2 ~= d.prevBusy then
                d.confirmed = true
                local ok, err = pcall(beginSelfSwing, c, d.pressAt, srcLabel)
                if not ok then
                    log("Auto R: erro ao agendar hit:", err)
                end
            else
                local aimed = d.pressYaw ~= nil
                stopDrive(true)
                if aimed then
                    setStatus(string.format("Auto R (%s): R não saiu, virada desfeita", srcLabel))
                end
                log(string.format("Auto R: R não confirmou (%s), virada desfeita", srcLabel))
            end
        end)
        return
    end
    local aimed = d.pressYaw ~= nil
    stopDrive(true)
    if aimed then
        setStatus(string.format("Auto R (%s): R não saiu, virada desfeita", srcLabel))
    end
    log(string.format("Auto R: R não confirmou (%s), virada desfeita", srcLabel))
end

local installM2AutoFaceHook = nil
local m2OrigOnM2Activated = nil
local m2AutoFaceHooked = false

local function getHeavyInputs()
    local out, seen = {}, {}
    local function add(it)
        if typeof(it) == "EnumItem" and not seen[it] then
            seen[it] = true
            out[#out + 1] = it
        end
    end
    local okKb, kb = pcall(function()
        return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Keybinds"))
    end)
    if okKb and type(kb) == "table" then
        if type(kb.Inputs) == "function" then
            local okI, list = pcall(kb.Inputs, "Heavy")
            if okI and type(list) == "table" then
                for i = 1, #list do
                    add(list[i])
                end
            end
        end
        if type(kb.Key) == "function" then
            local okK, k = pcall(kb.Key, "Heavy", "kb")
            if okK then add(k) end
            local okP, p = pcall(kb.Key, "Heavy", "pad")
            if okP then add(p) end
        end
    end
    if #out == 0 then
        local k = resolveCounterKey()
        if k then add(k) end
        add(Enum.KeyCode.R)
    end
    return out
end

local function onHeavyAction(actionName, inputState, inputObject)
    if inputState ~= Enum.UserInputState.Begin or not CONFIG.AutoFaceR then
        return Enum.ContextActionResult.Pass
    end
    pcall(function()
        local okF, focused = pcall(function()
            return UserInputService:GetFocusedTextBox()
        end)
        if okF and focused then
            return
        end
        local char = getLocalChar()
        if not char then
            return
        end
        -- Garante o hook do M2 antes do handler do jogo rodar (o bind tem
        -- prioridade maior), mesmo que o require do M2 tenha falhado no load.
        if not m2AutoFaceHooked and installM2AutoFaceHook then
            pcall(installM2AutoFaceHook)
        end
        local ctx = beginPressAim(char, "R tecla")
        if ctx then
            task.defer(function()
                pcall(confirmPress, ctx, char, "R tecla", 0.3)
            end)
        end
    end)
    return Enum.ContextActionResult.Pass
end

-- Gatilho extra direto no UserInputService: dispara a virada em qualquer
-- aperto manual da tecla/botão Heavy (padrão R / ButtonR1), mesmo que o bind
-- do ContextActionService não rode no executor ou o jogo consuma a entrada.
local heavyKeyConn = nil
local function onHeavyKeyInput(input, processed)
    if not CONFIG.AutoFaceR then
        return
    end
    local kc = input.KeyCode
    if kc == nil or kc == Enum.KeyCode.Unknown then
        return
    end
    local ut = input.UserInputType
    if ut ~= Enum.UserInputType.Keyboard and ut ~= Enum.UserInputType.Gamepad1
        and ut ~= Enum.UserInputType.Gamepad2 and ut ~= Enum.UserInputType.Gamepad3 then
        return
    end
    local okMatch, matched = pcall(function()
        local inputs = getHeavyInputs()
        for i = 1, #inputs do
            if inputs[i] == kc then
                return true
            end
        end
        return false
    end)
    if not okMatch or not matched then
        return
    end
    pcall(function()
        local okF, focused = pcall(function()
            return UserInputService:GetFocusedTextBox()
        end)
        if okF and focused then
            return
        end
        local char = getLocalChar()
        if not char then
            return
        end
        local ctx = beginPressAim(char, "R tecla")
        if ctx then
            task.defer(function()
                pcall(confirmPress, ctx, char, "R tecla", 0.3)
            end)
        end
    end)
end

local function unbindHeavyAction()
    pcall(function()
        ContextActionService:UnbindAction(AUTO_FACE_ACTION)
    end)
end

local function bindHeavyAction()
    unbindHeavyAction()
    local inputs = getHeavyInputs()
    if #inputs == 0 then
        return false
    end
    local ok = pcall(function()
        ContextActionService:BindActionAtPriority(
            AUTO_FACE_ACTION, onHeavyAction, false,
            Enum.ContextActionPriority.High.Value + 100, unpack(inputs)
        )
    end)
    if ok then
        local names = {}
        for i = 1, #inputs do
            names[i] = tostring(inputs[i].Name)
        end
        log("[Gakuran AC] Bind de tecla do R (virada automática): " .. table.concat(names, ", "))
    else
        log("[Gakuran AC] Falha ao criar bind de tecla do R")
    end
    return ok
end

local function onKeybindsChanged()
    pcall(bindHeavyAction)
end

local function installHeavyBind()
    pcall(bindHeavyAction)
    if not heavyKeyConn then
        local okU, conn = pcall(function()
            return UserInputService.InputBegan:Connect(onHeavyKeyInput)
        end)
        if okU and conn then
            heavyKeyConn = conn
        end
    end
    if not keybindsChangedConn then
        local okKb, kb = pcall(function()
            return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Utils"):WaitForChild("Keybinds"))
        end)
        if okKb and type(kb) == "table" and kb.Changed then
            local okC, conn = pcall(function()
                return kb.Changed:Connect(onKeybindsChanged)
            end)
            if okC and conn then
                keybindsChangedConn = conn
            end
        end
    end
end

local function uninstallHeavyBind()
    unbindHeavyAction()
    if heavyKeyConn then
        pcall(function()
            heavyKeyConn:Disconnect()
        end)
        heavyKeyConn = nil
    end
    if keybindsChangedConn then
        pcall(function()
            keybindsChangedConn:Disconnect()
        end)
        keybindsChangedConn = nil
    end
end

installM2AutoFaceHook = function()
    if m2AutoFaceHooked then
        return true
    end
    if not M2 or type(M2) ~= "table" or type(M2.OnM2Activated) ~= "function" then
        -- Tenta carregar o M2 agora (com identidade de LocalScript) caso o
        -- require no load do script tenha falhado.
        local restore = pushIdentity(2)
        local okR, mod = pcall(function()
            return require(CombatBase:WaitForChild("M2", 2))
        end)
        if restore then
            restore()
        end
        if okR and type(mod) == "table" and type(mod.OnM2Activated) == "function" then
            M2 = mod
        else
            local okR2, mod2 = pcall(require, CombatBase:FindFirstChild("M2"))
            if okR2 and type(mod2) == "table" and type(mod2.OnM2Activated) == "function" then
                okR, mod = okR2, mod2
                M2 = mod2
            else
                setStatus("Auto R: módulo M2 do jogo indisponível (hook não instalado)")
                log("[Gakuran AC] Hook do R: M2 indisponível:", okR and "sem OnM2Activated" or mod)
                return false
            end
        end
    end
    m2OrigOnM2Activated = M2.OnM2Activated
    local okAssign, err = pcall(function()
        M2.OnM2Activated = function(...)
            if not CONFIG.AutoFaceR then
                return m2OrigOnM2Activated(...)
            end
            local char = getLocalChar()
            local ctx = nil
            if char then
                local okB, c = pcall(beginPressAim, char, "R")
                if okB then
                    ctx = c
                end
            end
            local r1, r2, r3 = m2OrigOnM2Activated(...)
            if ctx then
                pcall(confirmPress, ctx, char, "R", 0.2)
            end
            return r1, r2, r3
        end
    end)
    if okAssign then
        m2AutoFaceHooked = true
        log("[Gakuran AC] Hook do R (M2) instalado para virada automática")
        return true
    end
    m2OrigOnM2Activated = nil
    setStatus("Auto R: falha ao instalar hook do M2")
    log("[Gakuran AC] Falha ao instalar hook do R:", err)
    return false
end

local function uninstallM2AutoFaceHook()
    if not m2AutoFaceHooked or not M2 then
        return
    end
    if m2OrigOnM2Activated then
        pcall(function()
            M2.OnM2Activated = m2OrigOnM2Activated
        end)
    end
    m2OrigOnM2Activated = nil
    m2AutoFaceHooked = false
end

-- Terceiro gatilho (rede de segurança): observa o atributo CritBusyUntil do
-- personagem local. Todo R que o jogo aceita seta esse atributo na hora; se
-- nem o bind nem o hook dispararem (ex.: botão touch no mobile), o drive
-- começa por aqui e mantém o personagem virado durante o windup (o hitbox do
-- servidor é avaliado no instante do hit, já com a nossa rotação replicada).
local watchChar = nil
local watchConn = nil
local watchAlive = true

local function stopWatcher()
    watchAlive = false
    if watchConn then
        pcall(function()
            watchConn:Disconnect()
        end)
        watchConn = nil
    end
end

local function ensureCharWatcher()
    if not watchAlive then
        return
    end
    local char = getLocalChar()
    if char == watchChar and watchConn then
        return
    end
    if watchConn then
        pcall(function()
            watchConn:Disconnect()
        end)
        watchConn = nil
    end
    watchChar = char
    if not char then
        return
    end
    local ok, conn = pcall(function()
        return char:GetAttributeChangedSignal("CritBusyUntil"):Connect(function()
            if not CONFIG.AutoFaceR or not watchAlive then
                return
            end
            local v = char:GetAttribute("CritBusyUntil")
            if typeof(v) ~= "number" then
                return
            end
            local now = os.clock()
            local d = drive
            if d.active and d.char == char and (now - d.pressAt) < 1.0 then
                return
            end
            local pressAt = now - 0.02
            local started = startDrive(char, pressAt, "R (atributo)")
            if started then
                pcall(beginSelfSwing, char, pressAt, "R (atributo)")
            end
        end)
    end)
    if ok and conn then
        watchConn = conn
    end
end

ensureCharWatcher()
task.spawn(function()
    while watchAlive do
        task.wait(0.5)
        if watchAlive then
            pcall(ensureCharWatcher)
        end
    end
end)
local hookOk = installM2AutoFaceHook()
installHeavyBind()
if hookOk then
    setStatus("Auto R: pronto (hook do M2 + bind da tecla R)")
else
    setStatus("Auto R: pronto (bind da tecla R; hook do M2 indisponível)")
end

return {
    cancel = cancelSelfSwing,
    onCritWindup = onOwnM2CritWindup,
    onServerSwing = onOwnM2ServerSwing,
    onServerResponse = onOwnM2ServerResponse,
    onHitEvent = onOwnM2HitEvent,
    getStatus = function()
        return statusText
    end,
    uninstall = function()
        pcall(stopWatcher)
        uninstallM2AutoFaceHook()
        uninstallHeavyBind()
    end,
}
end)()

-- ===================== DETECÇÃO DE GOLPES ==========================
local function handleM1Windup(charModel, animId, serverStart, hitTime, windup, speed)
    if not CONFIG.AutoParry or not CONFIG.ParryM1 then
        return
    end
    if typeof(charModel) ~= "Instance" or not charModel:IsA("Model") then
        return
    end
    if type(hitTime) ~= "number" then
        return
    end
    local lc = getLocalChar()
    if not lc or charModel == lc then
        return
    end
    if not isAlive(charModel) then
        return
    end
    state.lastM1Broadcast[charModel] = os.clock()
    local dist = getDistance(charModel, lc)
    -- Look Speed: só gira o personagem quando o cara está FORA do alcance
    -- do Auto Parry (ParryRange) e dentro do alcance de foco/tracking.
    if dist and (tonumber(CONFIG.ParryLookSpeed) or 0) > 0 and CONFIG.AutoParry then
        local lookOut = math.max(CONFIG.ParryRange * 2, 60)
        if dist > CONFIG.ParryRange and dist <= lookOut and state.focusCtl.allows(charModel) then
            pcall(state.parryLook.start, charModel)
        end
    end
    if not dist or dist > CONFIG.ParryRange then
        return
    end
    -- FOV do Auto Parry: M1 fora do campo de visão não ativa o parry
    if not isInFOV(charModel, CONFIG.ParryFOV) then
        if CONFIG.Debug then
            log(string.format("M1 de %s ignorado: fora do FOV (%d graus)", charModel.Name, math.floor(CONFIG.ParryFOV + 0.5)))
        end
        return
    end

    local hold = msToSec(CONFIG.BlockHoldAfterHitMs)
    local combo = getM1ComboFromAnimation(charModel, animId) or 1
    addHit(hitTime, hold, "M1", charModel, false, CONFIG.ParryFOV, combo)

    if CONFIG.Debug then
        log(string.format(
            "M1Windup de %s | dist=%.1f | acerta em %.3fs",
            charModel.Name, dist, hitTime - serverNow()
        ))
    end
end

local function handleCritWindup(name, preSpeed, postSpeed, remapClip)
    if type(name) ~= "string" then
        return
    end
    local model = resolveCharacter(name)
    local lc = getLocalChar()
    if not model or not lc then
        return
    end
    if model == lc then
        autoFace.onCritWindup(preSpeed, postSpeed, remapClip)
        return
    end
    if not isAlive(model) then
        return
    end
    local dist = getDistance(model, lc)
    if not dist then
        return
    end

    -- Look Speed: só gira o personagem quando o cara está FORA do alcance
    -- do Auto Parry (ParryRange).
    if (tonumber(CONFIG.ParryLookSpeed) or 0) > 0 and dist > CONFIG.ParryRange then
        local lookOut = math.max(CONFIG.ParryRange * 2, 60)
        if dist <= lookOut and state.focusCtl.allows(model) then
            pcall(state.parryLook.start, model)
        end
    end

    state.lastCritBroadcast[model] = os.clock()
    cvhubDiag(state, CONFIG.Debug, string.format(
        "EVT StyleCritWindup name=%s pre=%s post=%s clip=%s dist=%.2f autoParry=%s parryCrit=%s",
        tostring(name), tostring(preSpeed), tostring(postSpeed), tostring(remapClip),
        dist, tostring(CONFIG.AutoParry), tostring(CONFIG.ParryCrit)
    ))

    -- AUTO COUNTER (crit inimigo dentro do alcance e do FOV do counter)
    if CONFIG.AutoCounter and dist <= CONFIG.CounterRange then
        if isInFOV(model, CONFIG.CounterFOV) then
            scheduleCounter(model)
        elseif CONFIG.Debug then
            log(string.format("Counter ignorado: crit de %s fora do FOV (%d graus)",
                model.Name, math.floor(CONFIG.CounterFOV + 0.5)))
        end
    end

    -- AUTO PARRY do crit (perfect block na hitbox do crit)
    if CONFIG.AutoParry and CONFIG.ParryCrit and dist <= CONFIG.ParryRange then
        if not isInFOV(model, CONFIG.ParryFOV) then
            if CONFIG.Debug then
                log(string.format("Parry do crit ignorado: %s fora do FOV (%d graus)",
                    model.Name, math.floor(CONFIG.ParryFOV + 0.5)))
            end
            return
        end
        local wind, spd, dur, windSrc = cvhubCritResolveTiming(
            state, model, getStyleKey, getCombatConfig, getCombatUtils,
            safeRequirePath, ReplicatedStorage, preSpeed, postSpeed, remapClip,
            CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
        )
        cvhubDiag(state, CONFIG.Debug, string.format(
            "CRIT timing model=%s wind=%.3f src=%s spd=%.2f dur=%.3f lat=%.3f",
            model.Name, wind, tostring(windSrc), spd, dur, cvhubLatency(state, getPing)
        ))

        local lat = cvhubLatency(state, getPing)
        local hitStart = serverNow() - lat + wind
        addHit(hitStart, dur + msToSec(CONFIG.BlockHoldAfterHitMs), "Crit", model, false, CONFIG.ParryFOV)

        if CONFIG.Debug then
            log(string.format(
                "StyleCritWindup de %s | dist=%.1f | in=%.3f out=%.3f clip=%.3f | wind=%.3f (%s) speed=%.2f | hitbox em %.3fs",
                model.Name, dist, tonumber(preSpeed) or 0, tonumber(postSpeed) or 0, tonumber(remapClip) or 0,
                wind, windSrc, spd, hitStart - serverNow()
            ))
        end
    end
end

-- Fallback: quando o inimigo usa o crit, o servidor marca M2Cooldown = true nele.
local watched = setmetatable({}, { __mode = "k" })

local function onCritAttribute(model)
    if not model or model == getLocalChar() then
        return
    end
    local lc = getLocalChar()
    if not lc or not isAlive(model) then
        return
    end
    local dist = getDistance(model, lc)
    if not dist then
        return
    end

    local lastB = state.lastCritBroadcast[model]
    if lastB and (os.clock() - lastB) < 0.35 then
        return -- o StyleCritWindup já tratou esse crit
    end
    cvhubDiag(state, CONFIG.Debug, string.format(
        "EVT M2Cooldown model=%s dist=%.2f autoParry=%s parryCrit=%s lastB=%s",
        model.Name, dist, tostring(CONFIG.AutoParry), tostring(CONFIG.ParryCrit), tostring(lastB)
    ))

    if CONFIG.AutoCounter and dist <= CONFIG.CounterRange then
        if isInFOV(model, CONFIG.CounterFOV) then
            scheduleCounter(model)
        elseif CONFIG.Debug then
            log(string.format("Counter ignorado: crit de %s fora do FOV (%d graus)",
                model.Name, math.floor(CONFIG.CounterFOV + 0.5)))
        end
    end

    if CONFIG.AutoParry and CONFIG.ParryCrit and dist <= CONFIG.ParryRange then
        if not isInFOV(model, CONFIG.ParryFOV) then
            if CONFIG.Debug then
                log(string.format("Parry do crit ignorado: %s fora do FOV (%d graus)",
                    model.Name, math.floor(CONFIG.ParryFOV + 0.5)))
            end
            return
        end
        local wind, spd, dur = cvhubCritResolveTiming(
            state, model, getStyleKey, getCombatConfig, getCombatUtils,
            safeRequirePath, ReplicatedStorage, nil, nil, nil,
            CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
        )
        cvhubDiag(state, CONFIG.Debug, string.format(
            "FALLBACK attr timing model=%s wind=%.3f spd=%.2f dur=%.3f lat=%.3f",
            model.Name, wind, spd, dur, cvhubLatency(state, getPing)
        ))
        local lat = cvhubLatency(state, getPing)
        local hitStart = serverNow() - lat + wind
        addHit(hitStart, dur + msToSec(CONFIG.BlockHoldAfterHitMs), "Crit", model, true, CONFIG.ParryFOV)
        log(string.format("Crit (fallback atributo) de %s | dist=%.1f | wind=%.3fs", model.Name, dist, wind))
    end
end

-- Fallback por ANIMAÇÃO: detecta quando um inimigo começa uma animação de M1
-- (mesmo sem broadcast M1Windup, ex.: AP Breaker com animações falsas). O
-- timing do golpe é calculado com as mesmas funções de config do jogo.
local function onCharacterAnimation(model, trackObj)
    if not CONFIG.AutoParry or not CONFIG.ParryM1 then
        return
    end
    if not model or not model:IsA("Model") or model == LocalPlayer.Character then
        return
    end
    local anim = trackObj and trackObj.Animation
    local animId = anim and anim.AnimationId
    if type(animId) ~= "string" or animId == "" then
        return
    end
    local lc = getLocalChar()
    if not lc or not isAlive(model) then
        return
    end

    local combo = getM1ComboFromAnimation(model, animId)
    if not combo then
        return
    end

    -- Se o broadcast M1Windup desse personagem chegou agora, ele é mais preciso.
    local lastB = state.lastM1Broadcast[model]
    if lastB and (os.clock() - lastB) < 0.25 then
        return
    end

    local dist = getDistance(model, lc)
    if not dist or dist > CONFIG.ParryRange then
        return
    end
    if not isInFOV(model, CONFIG.ParryFOV) then
        if CONFIG.Debug then
            log(string.format(
                "Animação M1 de %s ignorada: fora do FOV (%d graus)",
                model.Name, math.floor(CONFIG.ParryFOV + 0.5)
            ))
        end
        return
    end

    local wind = getM1HitWindup(model, combo)
    local hitTime = serverNow() + wind
    local hold = msToSec(CONFIG.BlockHoldAfterHitMs)
    -- fallback = true: se chegar o broadcast M1Windup real, ele substitui este hit
    addHit(hitTime, hold, "M1", model, true, CONFIG.ParryFOV, combo)

    if CONFIG.Debug then
        log(string.format(
            "Animação M1 de %s (combo %d) | dist=%.1f | acerta em %.3fs",
            model.Name, combo, dist, wind
        ))
    end
end

local watchedAnimators = setmetatable({}, { __mode = "k" })

local function attachCharacterAnimator(model, animator)
    if not animator or watchedAnimators[animator] then
        return
    end
    watchedAnimators[animator] = true
    track(animator.AnimationPlayed:Connect(function(trackObj)
        pcall(onCharacterAnimation, model, trackObj)
    end))
end

local function hookCharacterAnimations(model)
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum then
        task.delay(0.25, function()
            if model.Parent then
                hookCharacterAnimations(model)
            end
        end)
        return
    end
    local animator = hum:FindFirstChildOfClass("Animator")
    if animator then
        attachCharacterAnimator(model, animator)
    else
        track(hum.ChildAdded:Connect(function(child)
            if child:IsA("Animator") then
                attachCharacterAnimator(model, child)
            end
        end))
        task.delay(0.25, function()
            if model.Parent then
                local a = hum:FindFirstChildOfClass("Animator")
                if a then
                    attachCharacterAnimator(model, a)
                end
            end
        end)
    end
end

local function watchCharacter(model)
    if not model or not model:IsA("Model") or watched[model] then
        return
    end
    if model == LocalPlayer.Character then
        return
    end
    watched[model] = true
    -- Conexão guardada em `conns` via `track` (definido acima)
    track(model:GetAttributeChangedSignal("M2Cooldown"):Connect(function()
        if model:GetAttribute("M2Cooldown") == true then
            onCritAttribute(model)
        end
    end))
    pcall(hookCharacterAnimations, model)
end

-- ====================== EVENTOS DE REDE ============================
local function onPerfectBlocked(attackerName, victimName)
    cvhubDiag(state, CONFIG.Debug, string.format(
        "PERFECT_BLOCK attacker=%s victim=%s local=%s",
        tostring(attackerName), tostring(victimName), tostring(LocalPlayer.Name)
    ))
    local lc = getLocalChar()
    local myName = LocalPlayer.Name
    if victimName == myName or (lc and victimName == lc.Name) then
        state.parries = state.parries + 1
        log(string.format("PERFECT BLOCK / PARRY! (atacante: %s)", tostring(attackerName)))
    end
end

local function onNetEvent(eventName, ...)
    if eventName == "M1Windup" then
        local charModel, animId, serverStart, hitTime, windup, speed = ...
        cvhubRecordLatency(state, serverStart, serverNow())
        state.diagM1Count = (state.diagM1Count or 0) + 1
        if state.diagM1Count <= 3 or (state.diagM1Count % 25) == 0 then
            cvhubDiag(state, CONFIG.Debug, string.format(
                "EVT M1Windup name=%s lag=%.3f measuredLat=%s samples=%s",
                tostring(charModel and charModel.Name), serverNow() - (tonumber(serverStart) or serverNow()),
                tostring(state.measuredLatency), tostring(state.latencySamples and #state.latencySamples or 0)
            ))
        end
        local lcNow = getLocalChar()
        if lcNow and charModel == lcNow then
            -- M1Windup do nosso próprio personagem: serve para confirmar que o
            -- servidor aceitou o swing e anunciou para todos (AP Breaker).
            state.selfM1Windups = (state.selfM1Windups or 0) + 1
            state.lastSelfWindupAt = os.clock()
        else
            handleM1Windup(charModel, animId, serverStart, hitTime, windup, speed)
        end

    elseif eventName == "StyleCritWindup" then
        local name, preSpeed, postSpeed, remapClip = ...
        handleCritWindup(name, preSpeed, postSpeed, remapClip)

    elseif eventName == "CombatM2Swing" then
        local speed, isSwing, canceled = ...
        autoFace.onServerSwing(speed, isSwing, canceled)

    elseif eventName == "CombatM2Response" then
        local code = ...
        autoFace.onServerResponse(code)

    elseif eventName == "StyleCritImpact" then
        local attackerName, targetName = ...
        autoFace.onHitEvent("StyleCritImpact", attackerName, targetName)

    elseif eventName == "M2Hit" or eventName == "M2Blocked" or eventName == "M2GuardBroken" then
        local attackerName, victimName = ...
        autoFace.onHitEvent(eventName, attackerName, victimName)

    elseif eventName == "M1PerfectBlocked" or eventName == "M2PerfectBlocked" then
        local attackerName, victimName = ...
        onPerfectBlocked(attackerName, victimName)

    elseif eventName == "CombatPairCosmetic" then
        local cosmeticName, attackerName, defenderName = ...
        if cosmeticName == "M1PerfectBlocked" or cosmeticName == "M2PerfectBlocked" then
            onPerfectBlocked(attackerName, defenderName)
        end

    end
end

track(BroadcastURE.OnClientEvent:Connect(onNetEvent))
track(ClientRemote.OnClientEvent:Connect(onNetEvent))

-- ====================== LOOP PRINCIPAL =============================
local function onHeartbeat()
    local now = serverNow()

    if CONFIG.Debug then
        local lcDiag = LocalPlayer.Character
        if lcDiag then
            local prev = state.diagLocalAttrs
            if not prev then
                prev = {}
                state.diagLocalAttrs = prev
            end
            for i = 1, #CVHUB_DIAG_ATTRS do
                local k = CVHUB_DIAG_ATTRS[i]
                local v = lcDiag:GetAttribute(k)
                if v ~= prev[k] then
                    prev[k] = v
                    cvhubDiag(state, true, string.format("ATTR %s=%s", k, tostring(v)))
                end
            end
        end
    end

    -- Verifica se a última tentativa de counter realmente iniciou o M2
    if state.counterVerifyAt and os.clock() >= state.counterVerifyAt then
        verifyCounterAttempt()
    end

    -- Counter pendente
    if state.pendingCounterAt and os.clock() >= state.pendingCounterAt then
        tryFireCounter()
    end

    -- AP BREAKER roda independente do Auto Parry/Auto Counter
    pcall(updateAPBreaker)

    if not CONFIG.AutoParry or not Block then
        if state.heldBlock then
            releaseBlock("parry-off")
        end
        return
    end

    local char = getLocalChar()
    if not char then
        state.hits = {}
        state.heldBlock = false
        state.blockReleaseAt = 0
        return
    end

    -- Limpa hits cujo tempo de bloqueio já venceu
    for i = #state.hits, 1, -1 do
        local h = state.hits[i]
        if h.t + h.tail < now then
            table.remove(state.hits, i)
        end
    end
    if #state.hits > 1 then
        table.sort(state.hits, function(a, b)
            return a.t < b.t
        end)
    end

    if #state.hits == 0 then
        if state.heldBlock and now >= state.blockReleaseAt then
            releaseBlock("done")
        end
        return
    end

    local cur = state.hits[1]
    -- O Block.lua envia o timestamp de servidor do cliente junto com o
    -- Activated. Disparar ~cvhubPressLead(CONFIG) antes do golpe mantem o
    -- timestamp dentro da janela de perfect block (0.125s), mesmo com ping.
    local pressLead = cvhubPressLead(CONFIG)
    local pressAt = cur.t - pressLead

    if state.heldBlock then
        -- "Idade" do bloqueio (timestamp de servidor enviado pelo Block.lua)
        -- no momento em que o golpe chega.
        local age = cur.t - state.blockStartedAt
        if age >= -0.03 and age <= 0.118 then
            -- Coberto pela janela de perfect block aberta pelo nosso Block()?
            -- Só estende o tempo de segurar o block.
            if cur.t + cur.tail > state.blockReleaseAt then
                state.blockReleaseAt = cur.t + cur.tail
            end
            table.remove(state.hits, 1)
        elseif (cur.t - now) > (pressLead + 0.05) then
            -- Dá tempo de soltar e apertar de novo na hora certa
            releaseBlock("re-press")
        else
            -- Muito em cima da hora: mantém o block (bloqueio normal) e marca como tratado
            if cur.t + cur.tail > state.blockReleaseAt then
                state.blockReleaseAt = cur.t + cur.tail
            end
            table.remove(state.hits, 1)
        end

        if state.heldBlock and now >= state.blockReleaseAt then
            releaseBlock("done")
        end
    else
        if now >= pressAt then
            -- SISTEMA DE RANGE/FOV: para M1 revalida distância e FOV antes do Block().
            -- Para Crit (M2) só confirma que o agressor ainda existe/está vivo:
            -- o crit tem dash/lunge e um windup longo, então o inimigo pode
            -- terminar longe/atrás de você na hora do block e ainda assim o
            -- golpe acertar. Range e FOV do crit já foram checados no início dele.
            local inRange = true
            local cancelReason = nil
            if CONFIG.RangeCheckAtPress and cur.src then
                local okSrc, dist = pcall(getDistance, cur.src, char)
                local aliveOk, alive = pcall(isAlive, cur.src)
                local valid = okSrc and dist ~= nil and aliveOk and alive and cur.src.Parent ~= nil
                if not valid then
                    inRange = false
                    cancelReason = "não está mais válido"
                elseif cur.kind ~= "Crit" then
                    if dist > CONFIG.ParryRange then
                        inRange = false
                        cancelReason = string.format("fora do alcance (%.1f > %.1f)", dist, CONFIG.ParryRange)
                    else
                        -- FOV do Auto Parry: se o agressor saiu do campo de visão, não prende o block
                        local hitFOV = (type(cur.fov) == "number") and cur.fov or CONFIG.ParryFOV
                        if hitFOV < 359.5 and not isInFOV(cur.src, hitFOV) then
                            inRange = false
                            cancelReason = string.format("fora do FOV (%d graus)", math.floor(hitFOV + 0.5))
                        end
                    end
                end
            end
            if inRange and CONFIG.AntiBugM1 and cur.kind == "M1" and cur.src then
                local willHit, whyHit = cvhubM1WouldHit(
                    cur.src, char, getStyleKey(cur.src), cur.combo,
                    cur.t, now, getCombatConfig, getCombatUtils
                )
                if not willHit then
                    inRange = false
                    cancelReason = "Anti Bug M1: " .. tostring(whyHit)
                    cvhubDiag(state, CONFIG.Debug, string.format(
                        "ANTIBUG M1 cancel src=%s combo=%s style=%s reason=%s hitIn=%.3f",
                        cur.src.Name, tostring(cur.combo), tostring(getStyleKey(cur.src)),
                        tostring(whyHit), cur.t - now
                    ))
                end
            end
            if not inRange then
                if CONFIG.Debug then
                    log(string.format("Block cancelado: agressor %s (%s)", tostring(cancelReason or "fora do alcance"), tostring(cur.kind)))
                end
                table.remove(state.hits, 1)
            else
                local releaseAt = now + 0.05
                if cur.t + cur.tail > releaseAt then
                    releaseAt = cur.t + cur.tail
                end
                if pressBlock(cur.kind, releaseAt, cur.src) and state.heldBlock then
                    if cur.t + cur.tail > state.blockReleaseAt then
                        state.blockReleaseAt = cur.t + cur.tail
                    end
                    cvhubDiag(state, CONFIG.Debug, string.format(
                        "PRESS kind=%s now=%.3f hitAt=%.3f hitIn=%.3f pressLead=%.3f lat=%.3f",
                        tostring(cur.kind), now, cur.t, cur.t - now, pressLead, cvhubLatency(state, getPing)
                    ))
                    if CONFIG.Debug then
                        log(string.format("Block() para %s | hit em %.3fs", cur.kind, cur.t - now))
                    end
                    table.remove(state.hits, 1)
                elseif now > cur.t + 0.04 then
                    -- Não deu para prensar (sem Equip, cooldown, etc.)
                    table.remove(state.hits, 1)
                end
            end
        end
    end
end

track(RunService.Heartbeat:Connect(onHeartbeat))

-- ================== SISTEMA DE RANGE / FOV (VISUAL) =================
-- Criados só no cliente (não replicam pro servidor/outros jogadores):
--   disco/anel vermelho = alcance do Auto Parry
--   disco/anel azul     = alcance do Auto Counter
--   cone vermelho/azul  = FOV do Auto Parry / Auto Counter (ângulo na horizontal,
--                         alinhado com a direção da câmera)
local rangeFolder = nil
local parryDisc = nil
local counterDisc = nil
local parryCone = {}
local counterCone = {}
local CONE_SEGMENTS = 20
local lastParryD = 0
local lastCounterD = 0
local rangeRayParams = nil

local function ensureRangeParts()
    if rangeFolder then
        return
    end
    local folder = Instance.new("Folder")
    folder.Name = "GakuranAutoCombat_Range"
    folder.Parent = Workspace
    rangeFolder = folder

    local function makeDisc(name, color)
        local part = Instance.new("Part")
        part.Name = name
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CastShadow = false
        part.Massless = true
        part.Locked = true
        part.Material = Enum.Material.SmoothPlastic
        part.Color = color
        part.Transparency = 0.88
        part.Shape = Enum.PartType.Cylinder
        part.TopSurface = Enum.SurfaceType.Smooth
        part.BottomSurface = Enum.SurfaceType.Smooth
        part.Size = Vector3.new(0.06, 2, 2)
        part.Parent = folder
        return part
    end

    local function makeCone(name, color)
        local parts = {}
        for i = 1, CONE_SEGMENTS do
            local part = Instance.new("Part")
            part.Name = string.format("%s_%02d", name, i)
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = false
            part.CanTouch = false
            part.CastShadow = false
            part.Massless = true
            part.Locked = true
            part.Material = Enum.Material.SmoothPlastic
            part.Color = color
            part.Transparency = 1
            part.TopSurface = Enum.SurfaceType.Smooth
            part.BottomSurface = Enum.SurfaceType.Smooth
            part.Size = Vector3.new(1, 0.06, 1)
            part.Parent = folder
            parts[i] = part
        end
        return parts
    end

    parryDisc = makeDisc("ParryRange", Color3.fromRGB(255, 86, 86))
    counterDisc = makeDisc("CounterRange", Color3.fromRGB(86, 160, 255))
    parryCone = makeCone("ParryFOV", Color3.fromRGB(255, 86, 86))
    counterCone = makeCone("CounterFOV", Color3.fromRGB(86, 160, 255))
end

local function hideDisc(part)
    if part then
        part.Transparency = 1
    end
end

local function hideCone(parts)
    if not parts then
        return
    end
    for i = 1, #parts do
        parts[i].Transparency = 1
    end
end

-- Desenha o FOV como um leque/cone de segmentos no chão, apontando na direção
-- "fwd". FOV 360 não desenha cone (o disco cheio representa o círculo todo).
local function updateCone(parts, visible, fovDeg, radius, originPos, fwd, right, yOffset)
    if not visible or not parts or #parts == 0 or radius <= 0 then
        hideCone(parts)
        return
    end
    local fov = math.clamp(tonumber(fovDeg) or 360, 1, 360)
    if fov >= 359.5 then
        hideCone(parts)
        return
    end
    local n = #parts
    local slice = math.rad(fov) / n
    local half = math.rad(fov) * 0.5
    local length = math.max(1, radius)
    local width = 2 * length * math.sin(slice * 0.5) + 0.18
    for i = 1, n do
        local ang = -half + (i - 0.5) * slice
        local dir = fwd * math.cos(ang) + right * math.sin(ang)
        local mx = originPos.X + dir.X * length * 0.5
        local mz = originPos.Z + dir.Z * length * 0.5
        -- micro-deslocamento no Y por segmento evita z-fighting entre os feixes
        local y = originPos.Y + yOffset + (i - 1) * 0.002
        local part = parts[i]
        part.Size = Vector3.new(width, 0.06, length)
        part.CFrame = CFrame.lookAt(
            Vector3.new(mx, y, mz),
            Vector3.new(mx + dir.X, y, mz + dir.Z)
        )
        part.Transparency = 0.84
    end
end

local function updateRangeIndicator()
    local showRings = CONFIG.ShowRangeIndicator
    local showFOV = CONFIG.ShowFOVIndicator
    if not showRings and not showFOV then
        hideDisc(parryDisc)
        hideDisc(counterDisc)
        hideCone(parryCone)
        hideCone(counterCone)
        return
    end

    local char = getLocalChar()
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not char or not root or not root:IsA("BasePart") then
        hideDisc(parryDisc)
        hideDisc(counterDisc)
        hideCone(parryCone)
        hideCone(counterCone)
        return
    end

    ensureRangeParts()

    -- Acha o chão abaixo do jogador; fallback = 2.6 studs abaixo do HRP
    local floorY = root.Position.Y - 2.6
    if not rangeRayParams then
        rangeRayParams = RaycastParams.new()
        rangeRayParams.FilterType = Enum.RaycastFilterType.Exclude
        rangeRayParams.IgnoreWater = true
    end
    rangeRayParams.FilterDescendantsInstances = { char, rangeFolder }
    local hit = Workspace:Raycast(root.Position + Vector3.new(0, 1, 0), Vector3.new(0, -14, 0), rangeRayParams)
    if hit then
        floorY = hit.Position.Y
    end

    local parryOn = CONFIG.AutoParry and (CONFIG.ParryM1 or CONFIG.ParryCrit) and CONFIG.ParryRange > 0
    local counterOn = CONFIG.AutoCounter and CONFIG.CounterRange > 0
    local parryFOV = tonumber(CONFIG.ParryFOV) or 360
    local counterFOV = tonumber(CONFIG.CounterFOV) or 360

    local function applyDisc(part, on, radius, lastD)
        if not on or radius <= 0 then
            part.Transparency = 1
            return lastD
        end
        part.Transparency = 0.88
        local d = math.max(1, radius * 2)
        if math.abs(d - lastD) > 0.05 then
            part.Size = Vector3.new(0.06, d, d)
            return d
        end
        return lastD
    end

    -- Disco aparece quando o "mostrar anéis" está ligado, ou quando "mostrar FOV"
    -- está ligado e o FOV é 360 (círculo inteiro).
    local parryDiscOn = parryOn and (showRings or (showFOV and parryFOV >= 359.5))
    local counterDiscOn = counterOn and (showRings or (showFOV and counterFOV >= 359.5))
    lastParryD = applyDisc(parryDisc, parryDiscOn, CONFIG.ParryRange, lastParryD)
    lastCounterD = applyDisc(counterDisc, counterDiscOn, CONFIG.CounterRange, lastCounterD)

    local base = Vector3.new(root.Position.X, floorY + 0.05, root.Position.Z)
    local rot = CFrame.Angles(0, 0, math.rad(90))
    parryDisc.CFrame = CFrame.new(base + Vector3.new(0, 0.04, 0)) * rot
    counterDisc.CFrame = CFrame.new(base + Vector3.new(0, 0.02, 0)) * rot

    -- Direção horizontal do FOV = direção da câmera (fallback: personagem)
    local fwd = nil
    local cam = Workspace.CurrentCamera
    if cam then
        local lv = cam.CFrame.LookVector
        local flat = Vector3.new(lv.X, 0, lv.Z)
        if flat.Magnitude > 0.05 then
            fwd = flat.Unit
        end
    end
    if not fwd then
        local lv = root.CFrame.LookVector
        local flat = Vector3.new(lv.X, 0, lv.Z)
        if flat.Magnitude > 0.05 then
            fwd = flat.Unit
        end
    end
    if not fwd then
        fwd = Vector3.new(0, 0, -1)
    end
    local right = Vector3.new(-fwd.Z, 0, fwd.X)

    local parryConeOn = showFOV and parryOn and parryFOV < 359.5
    local counterConeOn = showFOV and counterOn and counterFOV < 359.5
    updateCone(parryCone, parryConeOn, parryFOV, CONFIG.ParryRange, base, fwd, right, 0.08)
    updateCone(counterCone, counterConeOn, counterFOV, CONFIG.CounterRange, base, fwd, right, 0.10)
end

track(RunService.Heartbeat:Connect(updateRangeIndicator))

-- ==================== WATCH DE PERSONAGENS =========================
local function watchPlayer(plr)
    if plr == LocalPlayer then
        return
    end
    track(plr.CharacterAdded:Connect(function(char)
        watchCharacter(char)
    end))
    if plr.Character then
        watchCharacter(plr.Character)
    end
end

for _, plr in ipairs(Players:GetPlayers()) do
    watchPlayer(plr)
end
track(Players.PlayerAdded:Connect(watchPlayer))

local playersFolder = Workspace:FindFirstChild("Players")
if playersFolder then
    for _, child in ipairs(playersFolder:GetChildren()) do
        if child:IsA("Model") then
            watchCharacter(child)
        end
    end
    track(playersFolder.ChildAdded:Connect(function(child)
        if child:IsA("Model") then
            watchCharacter(child)
        end
    end))
end

track(Workspace.ChildAdded:Connect(function(child)
    if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
        watchCharacter(child)
    end
end))

track(LocalPlayer.CharacterAdded:Connect(function()
    state.hits = {}
    autoFace.cancel("respawn")
    state.heldBlock = false
    state.blockReleaseAt = 0
    state.pendingCounterAt = nil
    state.pendingCounterSrc = nil
    state.pendingCounterFOV = nil
    state.counterPreferModule = false
    state.counterSrc = nil
    state.counterAttempts = 0
    state.counterVerifyAt = nil
    state.counterBaseBusy = nil
    state.apBreakerNextAt = 0
    state.apBreakerHolding = false
    state.apBreakerCurrentTrack = nil
    state.dsyncLoc = nil
    state.dsyncPrevLook = nil
end))

-- ====================== CONTROLES (estado) =========================
local refreshUI = nil   -- atribuída pelo menu (UI) mais abaixo
local toggleMenu = nil  -- atribuída pelo menu (UI) mais abaixo
local unloadScript = nil -- atribuída no CLEANUP (botão de unload do menu)

local function setAutoParry(v)
    v = v and true or false
    CONFIG.AutoParry = v
    if not v then
        state.hits = {}
        state.parryLook.stop()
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
        stopCounterCamSpin()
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

local function setAutoFaceR(v)
    v = v and true or false
    CONFIG.AutoFaceR = v
    if not v then
        autoFace.cancel("off")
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
        stopCounterCamSpin()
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

-- ========================= TECLAS ==================================
local function resolveKey(v)
    return cvhubResolveBind(v)
end

local keys = {
    parry   = resolveKey(CONFIG.ToggleParryKey),
    counter = resolveKey(CONFIG.ToggleCounterKey),
    all     = resolveKey(CONFIG.ToggleAllKey),
    breaker = resolveKey(CONFIG.APBreakerKey),
    dsync   = resolveKey(CONFIG.DSyncKey),
    focus   = resolveKey(CONFIG.FocusKey),
    menu    = resolveKey(CONFIG.MenuKey),
}

-- Captura de tecla no menu (SETTINGS): quando capturingBind ~= nil, a próxima
-- tecla apertada vira a tecla do Auto Parry ou do Auto Counter.
local capturingBind = nil -- "parry" | "counter"
local function startKeyCapture(slot)
    capturingBind = slot
    if refreshUI then
        refreshUI()
    end
end

local function applyCapturedKey(kc)
    local slot = capturingBind
    if not slot then
        return false
    end
    capturingBind = nil
    if kc and kc ~= Enum.KeyCode.Unknown then
        local name = tostring(kc.Name)
        if slot == "parry" then
            CONFIG.ToggleParryKey = name
            keys.parry = kc
        elseif slot == "counter" then
            CONFIG.ToggleCounterKey = name
            keys.counter = kc
        elseif slot == "breaker" then
            CONFIG.APBreakerKey = name
            keys.breaker = kc
        elseif slot == "dsync" then
            CONFIG.DSyncKey = name
            keys.dsync = kc
        elseif slot == "focus" then
            CONFIG.FocusKey = name
            keys.focus = kc
        end
        log(string.format(
            "[Gakuran AC] Tecla do %s definida: %s",
            slot == "parry" and "Auto Parry" or (slot == "counter" and "Auto Counter" or (slot == "breaker" and "AP Breaker" or (slot == "focus" and "Foco" or "Dsync"))),
            tostring(name)
        ))
    end
    if refreshUI then
        refreshUI()
    end
    return true
end

local lastAllToggleAt = -1e9
local function triggerToggleAll()
    local t = os.clock()
    if (t - lastAllToggleAt) < 0.15 then
        return
    end
    lastAllToggleAt = t
    local newVal = not (CONFIG.AutoParry and CONFIG.AutoCounter)
    setAutoAll(newVal)
    log(("[Gakuran AC] Auto Parry + Counter: %s"):format(newVal and "ON" or "OFF"))
end

local function handleParryKeyDown()
    if CONFIG.ParryActivationMode == "hold" then
        if not CONFIG.AutoParry then
            setAutoParry(true)
            log("[Gakuran AC] Auto Parry: ON (hold)")
        end
    else
        setAutoParry(not CONFIG.AutoParry)
        log(("[Gakuran AC] Auto Parry: %s"):format(CONFIG.AutoParry and "ON" or "OFF"))
    end
end

local function handleParryKeyUp()
    if CONFIG.ParryActivationMode == "hold" and CONFIG.AutoParry then
        setAutoParry(false)
        log("[Gakuran AC] Auto Parry: OFF (hold solto)")
    end
end

-- F6 = toggle-all do script (ContextActionService com prioridade + fallback)
if keys.all and keys.all.EnumType == Enum.KeyCode then
    pcall(function()
        ContextActionService:BindActionAtPriority(
            "GakuranAutoCombat_ToggleAll",
            function(_, inputState)
                if inputState == Enum.UserInputState.Begin then
                    hideDevConsole()
                    triggerToggleAll()
                end
                return Enum.ContextActionResult.Sink
            end,
            false,
            Enum.ContextActionPriority.High.Value + 100,
            keys.all
        )
    end)
end

track(UserInputService.InputBegan:Connect(function(input, processed)
    local kc = input.KeyCode
    -- Captura de keybind vem antes do "processed" e de qualquer atalho.
    if capturingBind then
        if kc == Enum.KeyCode.Escape then
            capturingBind = nil
            if refreshUI then refreshUI() end
            return
        end
        local bind = cvhubBindFromInput(input)
        if bind then
            applyCapturedKey(bind)
        end
        return
    end
    if processed then
        -- Mesmo se o CoreGui "consumir" o F6, ainda executa o toggle-all e
        -- garante que o console (se o bloqueio estiver ligado) fique escondido.
        if cvhubMatchesBind(keys.all, input) then
            hideDevConsole()
            triggerToggleAll()
        end
        return
    end
    if cvhubMatchesBind(keys.menu, input) then
        if toggleMenu then
            toggleMenu()
        end
    elseif cvhubMatchesBind(keys.parry, input) then
        handleParryKeyDown()
    elseif cvhubMatchesBind(keys.counter, input) then
        setAutoCounter(not CONFIG.AutoCounter)
        log(("[Gakuran AC] Auto Counter: %s"):format(CONFIG.AutoCounter and "ON" or "OFF"))
    elseif cvhubMatchesBind(keys.breaker, input) then
        setAPBreaker(not CONFIG.APBreaker)
        log(("[Gakuran AC] AP Breaker: %s"):format(CONFIG.APBreaker and "ON" or "OFF"))
    elseif cvhubMatchesBind(keys.dsync, input) then
        setDsync(not CONFIG.DSync)
        log(("[Gakuran AC] Dsync: %s"):format(CONFIG.DSync and "ON" or "OFF"))
    elseif cvhubMatchesBind(keys.focus, input) then
        if CONFIG.FocusLock then
            local fm = state.focusCtl.cycle()
            if not fm then
                log("[Gakuran AC] Foco (1v1): nenhum jogador/NPC na frente dentro do alcance")
            end
        end
    elseif cvhubMatchesBind(keys.all, input) then
        -- fallback caso o bind do CAS não esteja ativo; o debounce evita
        -- toggle duplicado quando o CAS e o InputBegan disparam juntos
        hideDevConsole()
        triggerToggleAll()
    end
end))

track(UserInputService.InputEnded:Connect(function(input)
    if cvhubMatchesBind(keys.parry, input) then
        handleParryKeyUp()
    end
end))

-- ============================ MENU (UI) ============================
-- Nome do menu: CV Hub
local THEME = {
    bg       = Color3.fromRGB(15, 17, 23),
    header   = Color3.fromRGB(22, 25, 34),
    panel    = Color3.fromRGB(26, 30, 41),
    panel2   = Color3.fromRGB(35, 40, 54),
    stroke   = Color3.fromRGB(60, 68, 88),
    text     = Color3.fromRGB(240, 242, 247),
    subtext  = Color3.fromRGB(150, 158, 175),
    accent   = Color3.fromRGB(255, 86, 86),
    off      = Color3.fromRGB(70, 77, 95),
    track    = Color3.fromRGB(52, 58, 76),
    onAccent = Color3.fromRGB(255, 255, 255),
}

local function lerpColor(a, b, t)
    return Color3.new(
        a.R + (b.R - a.R) * t,
        a.G + (b.G - a.G) * t,
        a.B + (b.B - a.B) * t
    )
end

local function luminance(c)
    return c.R * 0.299 + c.G * 0.587 + c.B * 0.114
end

-- Recalcula a paleta do menu a partir das cores configuradas em CUSTOM.
local function computeTheme()
    local accent = CONFIG.CustomAccent or Color3.fromRGB(255, 86, 86)
    local bg = CONFIG.CustomBackground or Color3.fromRGB(15, 17, 23)
    local panel = CONFIG.CustomPanel or Color3.fromRGB(26, 30, 41)
    local dark = luminance(bg) < 0.55
    local base = dark and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(0, 0, 0)
    local textCol = dark and Color3.fromRGB(240, 242, 247) or Color3.fromRGB(22, 24, 30)

    THEME.accent = accent
    THEME.bg = bg
    THEME.panel = panel
    THEME.header = lerpColor(bg, panel, 0.45)
    THEME.panel2 = lerpColor(panel, accent, 0.10)
    THEME.stroke = lerpColor(panel, accent, 0.22)
    THEME.text = textCol
    THEME.subtext = lerpColor(textCol, bg, 0.38)
    THEME.off = lerpColor(panel, base, 0.16)
    THEME.track = lerpColor(panel, base, 0.08)
    THEME.onAccent = (luminance(accent) > 0.62) and Color3.fromRGB(24, 24, 30) or Color3.fromRGB(255, 255, 255)
end

local function findThemeRole(color)
    for role, c in pairs(THEME) do
        if c == color then
            return role
        end
    end
    return nil
end

local themeBindings = {}
local main = nil
local bgGradient = nil
local bgGradientEffect = nil
local refreshTabStyles = nil

-- Aplica as cores customizadas em todos os elementos registrados e no degradê.
local function applyTheme()
    computeTheme()
    for i = 1, #themeBindings do
        local b = themeBindings[i]
        b.obj[b.prop] = THEME[b.role]
    end
    local transparency = math.clamp(tonumber(CONFIG.CustomBackgroundTransparency) or 0, 0, 0.8)
    if main then
        main.BackgroundColor3 = THEME.bg
        main.BackgroundTransparency = transparency
    end
    if bgGradient then
        bgGradient.BackgroundColor3 = CONFIG.CustomBackground
        bgGradient.BackgroundTransparency = transparency
    end
    if bgGradientEffect then
        bgGradientEffect.Enabled = CONFIG.CustomGradient and true or false
        local c1 = CONFIG.CustomBackground or Color3.fromRGB(15, 17, 23)
        local c2 = CONFIG.CustomGradientColor or c1
        bgGradientEffect.Color = ColorSequence.new(c1, c2)
        bgGradientEffect.Rotation = tonumber(CONFIG.CustomGradientAngle) or 0
    end
    if refreshTabStyles then
        refreshTabStyles()
    end
    if refreshUI then
        refreshUI()
    end
end

local function getGuiParent()
    if typeof(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then
            return hui
        end
    end
    local ok, cg = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and cg then
        return cg
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

-- Cria instância e registra automaticamente cores da paleta para o tema ao vivo.
local function new(className, props, skipThemeBind)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
        if not skipThemeBind then
            for k, v in pairs(props) do
                if typeof(v) == "Color3" then
                    local role = findThemeRole(v)
                    if role then
                        themeBindings[#themeBindings + 1] = { obj = inst, prop = k, role = role }
                    end
                end
            end
        end
    end
    return inst
end

computeTheme()

local menuGui = new("ScreenGui", {
    Name = "CVHubMenu",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
    DisplayOrder = 999999,
})
if syn and type(syn) == "table" and type(syn.protect_gui) == "function" then
    pcall(syn.protect_gui, menuGui)
end
do
    local parent = getGuiParent()
    local ok = pcall(function()
        menuGui.Parent = parent
    end)
    if not ok then
        menuGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
end

main = new("Frame", {
    Name = "Main",
    Size = UDim2.new(0, 660, 0, 540),
    Position = UDim2.new(0.5, -330, 0.5, -270),
    BackgroundColor3 = THEME.bg,
    BackgroundTransparency = math.clamp(tonumber(CONFIG.CustomBackgroundTransparency) or 0, 0, 0.8),
    BorderSizePixel = 0,
    Parent = menuGui,
})
new("UICorner", { CornerRadius = UDim.new(0, 14) }).Parent = main
new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.3 }).Parent = main

-- Fundo com degradê (fica atrás dos outros elementos; o UIGradient não tinge os filhos)
bgGradient = new("Frame", {
    Name = "BackgroundGradient",
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundColor3 = CONFIG.CustomBackground,
    BackgroundTransparency = math.clamp(tonumber(CONFIG.CustomBackgroundTransparency) or 0, 0, 0.8),
    BorderSizePixel = 0,
    ZIndex = 0,
    Parent = main,
})
new("UICorner", { CornerRadius = UDim.new(0, 14) }).Parent = bgGradient
new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.3 }).Parent = bgGradient
bgGradientEffect = new("UIGradient", {
    Color = ColorSequence.new(CONFIG.CustomBackground, CONFIG.CustomGradientColor),
    Rotation = tonumber(CONFIG.CustomGradientAngle) or 0,
    Enabled = CONFIG.CustomGradient and true or false,
    Parent = bgGradient,
})

state.ui = {}

-- ------------------------- Cabeçalho (estilo Link Start) ------------
titleBar = new("Frame", {
    Name = "TitleBar",
    Size = UDim2.new(1, 0, 0, 58),
    BackgroundColor3 = THEME.header,
    BorderSizePixel = 0,
    Parent = main,
})
new("UICorner", { CornerRadius = UDim.new(0, 14) }).Parent = titleBar
do
    local logo = new("Frame", {
        Position = UDim2.new(0, 14, 0, 11),
        Size = UDim2.new(0, 36, 0, 36),
        BackgroundColor3 = THEME.accent,
        BorderSizePixel = 0,
        Parent = titleBar,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 10) }).Parent = logo
    new("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBlack,
        TextSize = 14,
        TextColor3 = THEME.onAccent,
        Text = "CV",
        Parent = logo,
    })
end
titleLbl = new("TextLabel", {
    Position = UDim2.new(0, 60, 0, 8),
    Size = UDim2.new(1, -300, 0, 22),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBlack,
    TextSize = 17,
    TextColor3 = THEME.text,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "CV HUB",
    Parent = titleBar,
})
subtitle = new("TextLabel", {
    Position = UDim2.new(0, 60, 0, 30),
    Size = UDim2.new(1, -300, 0, 16),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamMedium,
    TextSize = 10,
    TextColor3 = THEME.subtext,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Parry ON   Counter ON   P:0 C:0",
    Parent = titleBar,
})
do
    local pill = new("Frame", {
        Position = UDim2.new(1, -156, 0, 15),
        Size = UDim2.new(0, 78, 0, 28),
        BackgroundColor3 = THEME.panel2,
        BorderSizePixel = 0,
        Parent = titleBar,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = pill
    local dot = new("Frame", {
        Position = UDim2.new(0, 10, 0.5, -4),
        Size = UDim2.new(0, 8, 0, 8),
        BackgroundColor3 = THEME.subtext,
        BorderSizePixel = 0,
        Parent = pill,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = dot
    local plbl = new("TextLabel", {
        Position = UDim2.new(0, 24, 0, 0),
        Size = UDim2.new(1, -30, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "ON",
        Parent = pill,
    })
    state.ui.pill = pill
    state.ui.pillDot = dot
    state.ui.pillLbl = plbl
end
minBtn = new("TextButton", {
    Position = UDim2.new(1, -68, 0, 16),
    Size = UDim2.new(0, 26, 0, 26),
    BackgroundColor3 = THEME.panel2,
    AutoButtonColor = true,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    TextSize = 16,
    TextColor3 = THEME.text,
    Text = "-",
    Parent = titleBar,
})
new("UICorner", { CornerRadius = UDim.new(0, 7) }).Parent = minBtn
new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.5 }).Parent = minBtn
do
    local closeBtn = new("TextButton", {
        Position = UDim2.new(1, -36, 0, 16),
        Size = UDim2.new(0, 26, 0, 26),
        BackgroundColor3 = THEME.panel2,
        AutoButtonColor = true,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 15,
        TextColor3 = THEME.text,
        Text = "×",
        Parent = titleBar,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 7) }).Parent = closeBtn
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.5 }).Parent = closeBtn
    state.ui.closeBtn = closeBtn
end
new("Frame", {
    Name = "AccentStrip",
    Position = UDim2.new(0, 0, 1, -2),
    Size = UDim2.new(1, 0, 0, 2),
    BackgroundColor3 = THEME.accent,
    BorderSizePixel = 0,
    Parent = titleBar,
})

-- ------------------------- Banner de status (topo do conteúdo) -----
do
    local banner = new("Frame", {
        Name = "StatusBanner",
        Position = UDim2.new(0, 158, 0, 66),
        Size = UDim2.new(0, 494, 0, 34),
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
        Parent = main,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = banner
    local bdot = new("Frame", {
        Position = UDim2.new(0, 12, 0.5, -4),
        Size = UDim2.new(0, 8, 0, 8),
        BackgroundColor3 = THEME.off,
        BorderSizePixel = 0,
        Parent = banner,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = bdot
    local blbl = new("TextLabel", {
        Position = UDim2.new(0, 28, 0, 0),
        Size = UDim2.new(1, -180, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "AUTO PARRY DESLIGADO",
        Parent = banner,
    })
    local bright = new("TextLabel", {
        Position = UDim2.new(1, -170, 0, 0),
        Size = UDim2.new(0, 158, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 10,
        TextColor3 = THEME.subtext,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = "",
        Parent = banner,
    })
    state.ui.banner = banner
    state.ui.bannerDot = bdot
    state.ui.bannerLbl = blbl
    state.ui.bannerR = bright
end

local scroll = new("ScrollingFrame", {
    Name = "Scroll",
    Position = UDim2.new(0, 158, 0, 106),
    Size = UDim2.new(0, 494, 0, 408),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = THEME.track,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    Parent = main,
})

local pages = {}
local pageOrder = {}
local currentPage = nil
local tabButtons = {}
local activePageId = "parry"
local refreshers = {}

local function addRefresh(fn)
    refreshers[#refreshers + 1] = fn
end

local function addPage(id, label)
    local frame = new("Frame", {
        Name = "Page_" .. id,
        Size = UDim2.new(1, 0, 0, 0),
        BackgroundTransparency = 1,
        Visible = false,
        Parent = scroll,
    })
    local page = { id = id, label = label, frame = frame, cursor = 4 }
    pages[id] = page
    pageOrder[#pageOrder + 1] = page
    return page
end

refreshTabStyles = function()
    for tid, it in pairs(tabButtons) do
        local active = (tid == activePageId)
        if it.btn then
            it.btn.BackgroundColor3 = active and THEME.panel2 or THEME.panel
            it.indicator.Visible = active
            it.iconBox.BackgroundColor3 = active and THEME.accent or THEME.panel2
            it.iconTxt.TextColor3 = active and THEME.onAccent or THEME.subtext
            it.lbl.TextColor3 = active and THEME.text or THEME.subtext
        else
            it.BackgroundColor3 = active and THEME.accent or THEME.panel
            it.TextColor3 = active and THEME.onAccent or THEME.subtext
        end
    end
end

local function selectPage(id)
    local page = pages[id]
    if not page then
        return
    end
    currentPage = page
    activePageId = id
    for _, p in ipairs(pageOrder) do
        p.frame.Visible = (p.id == id)
    end
    local h = page.cursor + 8
    page.frame.Size = UDim2.new(1, 0, 0, h)
    scroll.CanvasSize = UDim2.new(0, 0, 0, h)
    scroll.CanvasPosition = Vector2.new(0, 0)
    refreshTabStyles()
end

-- ------------------------- Navegação lateral (sidebar) -------------
tabDefs = {
    { id = "parry",    label = "PARRY",    icon = "◉" },
    { id = "counter",  label = "COUNTER",  icon = "✦" },
    { id = "breaker",  label = "AP BREAK", icon = "◆" },
    { id = "custom",   label = "CUSTOM",   icon = "★" },
    { id = "settings", label = "SETTINGS", icon = "⚙" },
}

tabBar = new("Frame", {
    Name = "Sidebar",
    Position = UDim2.new(0, 0, 0, 58),
    Size = UDim2.new(0, 150, 0, 458),
    BackgroundColor3 = THEME.bg,
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Parent = main,
})

do
    new("TextLabel", {
        Position = UDim2.new(0, 12, 0, 6),
        Size = UDim2.new(1, -20, 0, 14),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextColor3 = THEME.subtext,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "NAVEGAÇÃO",
        Parent = tabBar,
    })
    local itemH = 34
    local gap = 4
    local startY = 26
    for i, def in ipairs(tabDefs) do
        local btn = new("TextButton", {
            Position = UDim2.new(0, 8, 0, startY + (i - 1) * (itemH + gap)),
            Size = UDim2.new(0, 134, 0, itemH),
            BackgroundColor3 = THEME.panel,
            AutoButtonColor = false,
            BorderSizePixel = 0,
            Text = "",
            Parent = tabBar,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = btn
        local indicator = new("Frame", {
            Position = UDim2.new(0, 0, 0.5, -10),
            Size = UDim2.new(0, 3, 0, 20),
            BackgroundColor3 = THEME.accent,
            BorderSizePixel = 0,
            Visible = false,
            Parent = btn,
        })
        new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = indicator
        local iconBox = new("Frame", {
            Position = UDim2.new(0, 10, 0.5, -10),
            Size = UDim2.new(0, 20, 0, 20),
            BackgroundColor3 = THEME.panel2,
            BorderSizePixel = 0,
            Parent = btn,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 6) }).Parent = iconBox
        local iconTxt = new("TextLabel", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextColor3 = THEME.subtext,
            Text = def.icon,
            Parent = iconBox,
        })
        local lbl = new("TextLabel", {
            Position = UDim2.new(0, 38, 0, 0),
            Size = UDim2.new(1, -44, 1, 0),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextColor3 = THEME.subtext,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = def.label,
            Parent = btn,
        })
        btn.MouseButton1Click:Connect(function()
            selectPage(def.id)
        end)
        tabButtons[def.id] = {
            btn = btn,
            indicator = indicator,
            iconBox = iconBox,
            iconTxt = iconTxt,
            lbl = lbl,
        }
    end
    refreshTabStyles()
end

-- ------------------------- Card RESUMO (rodapé da sidebar) ---------
do
    local card = new("Frame", {
        Name = "Resumo",
        Position = UDim2.new(0, 8, 0, 340),
        Size = UDim2.new(0, 134, 0, 108),
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
        Parent = tabBar,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = card
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.5 }).Parent = card
    new("TextLabel", {
        Position = UDim2.new(0, 10, 0, 6),
        Size = UDim2.new(1, -16, 0, 14),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextColor3 = THEME.accent,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "RESUMO",
        Parent = card,
    })
    local rowsDef = {
        { key = "ping", label = "ping" },
        { key = "parry", label = "parry" },
        { key = "counter", label = "counter" },
        { key = "r", label = "virada R" },
    }
    state.ui.resumo = {}
    for i, rd in ipairs(rowsDef) do
        local y = 24 + (i - 1) * 19
        new("TextLabel", {
            Position = UDim2.new(0, 10, 0, y),
            Size = UDim2.new(0, 70, 0, 16),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            TextSize = 10,
            TextColor3 = THEME.subtext,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = rd.label,
            Parent = card,
        })
        local val = new("TextLabel", {
            Position = UDim2.new(1, -74, 0, y),
            Size = UDim2.new(0, 64, 0, 16),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextColor3 = THEME.text,
            TextXAlignment = Enum.TextXAlignment.Right,
            Text = "-",
            Parent = card,
        })
        state.ui.resumo[rd.key] = val
    end
end

-- ------------------------- Rodapé (status bar) ---------------------
do
    local footer = new("Frame", {
        Name = "Footer",
        Position = UDim2.new(0, 0, 0, 516),
        Size = UDim2.new(1, 0, 0, 24),
        BackgroundColor3 = THEME.header,
        BorderSizePixel = 0,
        Parent = main,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 10) }).Parent = footer
    new("Frame", {
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(1, 0, 0, 1),
        BackgroundColor3 = THEME.stroke,
        BorderSizePixel = 0,
        Parent = footer,
    })
    new("TextLabel", {
        Position = UDim2.new(0, 12, 0, 0),
        Size = UDim2.new(1, -260, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 9,
        TextColor3 = THEME.subtext,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "RShift: mostrar/ocultar  ·  F6: tudo  ·  F7: parry  ·  F8: counter  ·  -: minimizar",
        Parent = footer,
    })
    local fr = new("TextLabel", {
        Position = UDim2.new(1, -248, 0, 0),
        Size = UDim2.new(0, 236, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 9,
        TextColor3 = THEME.accent,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = "Auto R: aguardando R",
        Parent = footer,
    })
    state.ui.footR = fr
end
local function place(row, h)
    row.Size = UDim2.new(1, -20, 0, h)
    row.Position = UDim2.new(0, 10, 0, currentPage.cursor)
    currentPage.cursor = currentPage.cursor + h + 8
    return row
end

local function addSection(text)
    local row = new("Frame", {
        BackgroundTransparency = 1,
        Parent = currentPage.frame,
    })
    place(row, 26)
    local ico = new("Frame", {
        Position = UDim2.new(0, 0, 0.5, -10),
        Size = UDim2.new(0, 20, 0, 20),
        BackgroundColor3 = THEME.accent,
        BorderSizePixel = 0,
        Parent = row,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6) }).Parent = ico
    new("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBlack,
        TextSize = 11,
        TextColor3 = THEME.onAccent,
        Text = "◆",
        Parent = ico,
    })
    new("TextLabel", {
        Position = UDim2.new(0, 28, 0, 0),
        Size = UDim2.new(1, -28, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })
    currentPage.cursor = currentPage.cursor + 2
end

local function addInfo(text, h)
    local lbl = new("TextLabel", {
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextColor3 = THEME.subtext,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = currentPage.frame,
    })
    place(lbl, h or 30)
    return lbl
end

local function addToggle(text, getter, setter)
    local row = new("TextButton", {
        BackgroundColor3 = THEME.panel,
        AutoButtonColor = false,
        BorderSizePixel = 0,
        Text = "",
        Parent = currentPage.frame,
    })
    place(row, 44)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = row
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.45 }).Parent = row

    local lbl = new("TextLabel", {
        Position = UDim2.new(0, 14, 0, 0),
        Size = UDim2.new(1, -76, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })
    local pill = new("Frame", {
        Position = UDim2.new(1, -56, 0.5, -12),
        Size = UDim2.new(0, 42, 0, 24),
        BackgroundColor3 = THEME.off,
        BorderSizePixel = 0,
        Parent = row,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = pill
    local knob = new("Frame", {
        Position = UDim2.new(0, 3, 0.5, -9),
        Size = UDim2.new(0, 18, 0, 18),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        Parent = pill,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = knob

    local function refresh()
        local on = getter() and true or false
        pill.BackgroundColor3 = on and THEME.accent or THEME.off
        knob.Position = on and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
        lbl.TextColor3 = on and THEME.text or THEME.subtext
    end

    row.MouseButton1Click:Connect(function()
        setter(not getter())
        refresh()
    end)

    addRefresh(refresh)
    refresh()
    return row
end

local activeSlider = nil

local function addSlider(text, minV, maxV, stepV, decimals, suffix, getter, setter)
    local row = new("Frame", {
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
        Parent = currentPage.frame,
    })
    place(row, 48)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = row
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.45 }).Parent = row

    new("TextLabel", {
        Position = UDim2.new(0, 14, 0, 4),
        Size = UDim2.new(1, -112, 0, 20),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })
    local valueLbl = new("TextLabel", {
        Position = UDim2.new(1, -100, 0, 4),
        Size = UDim2.new(0, 86, 0, 20),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = THEME.accent,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = "",
        Parent = row,
    })

    local track = new("TextButton", {
        Position = UDim2.new(0, 14, 0, 25),
        Size = UDim2.new(1, -28, 0, 18),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        Parent = row,
    })
    local bar = new("Frame", {
        Position = UDim2.new(0, 0, 0.5, -3),
        Size = UDim2.new(1, 0, 0, 6),
        BackgroundColor3 = THEME.track,
        BorderSizePixel = 0,
        Parent = track,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = bar
    local fill = new("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = THEME.accent,
        BorderSizePixel = 0,
        Parent = bar,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = fill
    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(0, 14, 0, 14),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
        ZIndex = 2,
        Parent = track,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = knob
    new("UIStroke", { Color = THEME.accent, Thickness = 2 }).Parent = knob

    local function refresh()
        local v = getter()
        local pct = 0
        if maxV > minV then
            pct = math.clamp((v - minV) / (maxV - minV), 0, 1)
        end
        fill.Size = UDim2.new(pct, 0, 1, 0)
        knob.Position = UDim2.new(pct, 0, 0.5, 0)
        valueLbl.Text = string.format("%." .. tostring(decimals) .. "f%s", v, suffix)
    end

    local function applyAt(x)
        local ax = track.AbsolutePosition.X
        local aw = math.max(1, track.AbsoluteSize.X)
        local pct = math.clamp((x - ax) / aw, 0, 1)
        local raw = minV + pct * (maxV - minV)
        local steps = math.floor((raw - minV) / stepV + 0.5)
        local v = minV + steps * stepV
        v = math.clamp(v, minV, maxV)
        local mult = 1 / stepV
        v = math.floor(v * mult + 0.5) / mult
        setter(v)
        refresh()
    end

    track.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            activeSlider = applyAt
            applyAt(input.Position.X)
        end
    end)

    addRefresh(refresh)
    refresh()
    return row
end

local function addKeybindRow(text, slot)
    local row = new("Frame", {
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
        Parent = currentPage.frame,
    })
    place(row, 46)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = row
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.45 }).Parent = row
    new("TextLabel", {
        Position = UDim2.new(0, 14, 0, 0),
        Size = UDim2.new(1, -156, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })
    local btn = new("TextButton", {
        Position = UDim2.new(1, -140, 0.5, -13),
        Size = UDim2.new(0, 126, 0, 26),
        BackgroundColor3 = THEME.panel2,
        AutoButtonColor = true,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = THEME.text,
        Text = "",
        Parent = row,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 7) }).Parent = btn
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.5 }).Parent = btn

    btn.MouseButton1Click:Connect(function()
        if capturingBind == slot then
            capturingBind = nil
            if refreshUI then refreshUI() end
        else
            startKeyCapture(slot)
        end
    end)

    local function refresh()
        if capturingBind == slot then
            btn.Text = "Aperte tecla/mouse"
            btn.TextSize = 10
            btn.BackgroundColor3 = THEME.accent
            btn.TextColor3 = THEME.onAccent
        else
            local key
            if slot == "parry" then
                key = CONFIG.ToggleParryKey
            elseif slot == "counter" then
                key = CONFIG.ToggleCounterKey
            elseif slot == "breaker" then
                key = CONFIG.APBreakerKey
            elseif slot == "focus" then
                key = CONFIG.FocusKey
            else
                key = CONFIG.DSyncKey
            end
            btn.Text = tostring(key or "-")
            btn.TextSize = 12
            btn.BackgroundColor3 = THEME.panel2
            btn.TextColor3 = THEME.text
        end
    end
    addRefresh(refresh)
    refresh()
    return row
end

local function addSegmented(text, options, getter, setter)
    local row = new("Frame", {
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
        Parent = currentPage.frame,
    })
    place(row, 46)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = row
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.45 }).Parent = row
    new("TextLabel", {
        Position = UDim2.new(0, 14, 0, 0),
        Size = UDim2.new(1, -180, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium,
        TextSize = 13,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = text,
        Parent = row,
    })
    local btnW = 66
    local gap = 6
    local totalW = #options * btnW + (#options - 1) * gap
    local buttons = {}
    for i, opt in ipairs(options) do
        local offsetFromRight = 14 + totalW - (i - 1) * (btnW + gap)
        local btn = new("TextButton", {
            Position = UDim2.new(1, -offsetFromRight, 0.5, -13),
            Size = UDim2.new(0, btnW, 0, 26),
            BackgroundColor3 = THEME.panel2,
            AutoButtonColor = true,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextColor3 = THEME.text,
            Text = opt.label,
            Parent = row,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 7) }).Parent = btn
        new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.55 }).Parent = btn
        btn.MouseButton1Click:Connect(function()
            setter(opt.value)
            if refreshUI then refreshUI() end
        end)
        buttons[#buttons + 1] = { btn = btn, value = opt.value }
    end
    local function refresh()
        local cur = getter()
        for _, b in ipairs(buttons) do
            local active = (b.value == cur)
            b.btn.BackgroundColor3 = active and THEME.accent or THEME.panel2
            b.btn.TextColor3 = active and THEME.onAccent or THEME.subtext
        end
    end
    addRefresh(refresh)
    refresh()
    return row
end

-- ================= HELPERS DE CUSTOMIZAÇÃO (CUSTOM) ================
local COLOR_PRESETS = {
    { name = "Vermelho", accent = Color3.fromRGB(255, 86, 86), bg = Color3.fromRGB(15, 17, 23), panel = Color3.fromRGB(26, 30, 41), grad = Color3.fromRGB(45, 15, 38) },
    { name = "Roxo", accent = Color3.fromRGB(176, 108, 255), bg = Color3.fromRGB(14, 11, 26), panel = Color3.fromRGB(29, 24, 48), grad = Color3.fromRGB(46, 20, 86) },
    { name = "Azul", accent = Color3.fromRGB(76, 156, 255), bg = Color3.fromRGB(10, 15, 26), panel = Color3.fromRGB(21, 31, 50), grad = Color3.fromRGB(16, 40, 92) },
    { name = "Verde", accent = Color3.fromRGB(75, 220, 130), bg = Color3.fromRGB(10, 20, 15), panel = Color3.fromRGB(21, 38, 29), grad = Color3.fromRGB(12, 56, 36) },
    { name = "Dourado", accent = Color3.fromRGB(255, 196, 70), bg = Color3.fromRGB(21, 18, 12), panel = Color3.fromRGB(38, 32, 21), grad = Color3.fromRGB(70, 45, 12) },
    { name = "Rosa", accent = Color3.fromRGB(255, 95, 180), bg = Color3.fromRGB(20, 12, 20), panel = Color3.fromRGB(38, 22, 38), grad = Color3.fromRGB(78, 18, 62) },
}

local function colorChannelValue(c, channel)
    if channel == "R" then
        return math.floor(c.R * 255 + 0.5)
    elseif channel == "G" then
        return math.floor(c.G * 255 + 0.5)
    end
    return math.floor(c.B * 255 + 0.5)
end

local function makeColorSetter(field, channel)
    return function(v)
        local c = CONFIG[field] or Color3.fromRGB(255, 255, 255)
        local val = math.clamp(math.floor(v + 0.5), 0, 255) / 255
        local r, g, b = c.R, c.G, c.B
        if channel == "R" then
            r = val
        elseif channel == "G" then
            g = val
        else
            b = val
        end
        CONFIG[field] = Color3.new(r, g, b)
        applyTheme()
    end
end

local function addColorSliders(field, labelPrefix)
    for _, ch in ipairs({ "R", "G", "B" }) do
        addSlider(labelPrefix .. " " .. ch, 0, 255, 1, 0, "",
            function() return colorChannelValue(CONFIG[field], ch) end,
            makeColorSetter(field, ch))
    end
end

local function addPresetGrid(presets)
    local cols = 3
    local gap = 5
    local rowGap = 6
    local rows = math.ceil(#presets / cols)
    local cellW = (316 - gap * (cols - 1)) / cols
    local cellH = 30
    local row = new("Frame", {
        BackgroundTransparency = 1,
        Parent = currentPage.frame,
    })
    place(row, rows * cellH + (rows - 1) * rowGap)
    for i, p in ipairs(presets) do
        local col = (i - 1) % cols
        local r = math.floor((i - 1) / cols)
        local btn = new("TextButton", {
            Position = UDim2.new(0, col * (cellW + gap), 0, r * (cellH + rowGap)),
            Size = UDim2.new(0, cellW, 0, cellH),
            BackgroundColor3 = p.accent,
            AutoButtonColor = true,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextColor3 = (luminance(p.accent) > 0.62) and Color3.fromRGB(24, 24, 30) or Color3.fromRGB(255, 255, 255),
            Text = p.name,
            Parent = row,
        }, true)
        new("UICorner", { CornerRadius = UDim.new(0, 8) }).Parent = btn
        new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.5 }).Parent = btn
        btn.MouseButton1Click:Connect(function()
            CONFIG.CustomAccent = p.accent
            CONFIG.CustomBackground = p.bg
            CONFIG.CustomPanel = p.panel
            CONFIG.CustomGradientColor = p.grad
            CONFIG.CustomGradient = true
            applyTheme()
        end)
    end
    return row
end

local function addThemePreview()
    local row = new("Frame", {
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
        Parent = currentPage.frame,
    })
    place(row, 56)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = row
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.45 }).Parent = row
    local defs = {
        { "Destaque", "accent" },
        { "Fundo", "bg" },
        { "Painel", "panel" },
        { "Degradê", "grad" },
    }
    local sw = 68
    local items = {}
    for i, item in ipairs(defs) do
        local box = new("Frame", {
            Position = UDim2.new(0, 10 + (i - 1) * (sw + 6), 0, 7),
            Size = UDim2.new(0, sw, 0, 24),
            BackgroundColor3 = THEME.panel,
            BorderSizePixel = 0,
            Parent = row,
        }, true)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }).Parent = box
        new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.4 }).Parent = box
        local lbl = new("TextLabel", {
            Position = UDim2.new(0, 10 + (i - 1) * (sw + 6), 0, 34),
            Size = UDim2.new(0, sw, 0, 14),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            TextSize = 9,
            TextColor3 = THEME.subtext,
            TextXAlignment = Enum.TextXAlignment.Center,
            Text = item[1],
            Parent = row,
        })
        items[i] = { box = box, lbl = lbl, role = item[2] }
    end
    local function refresh()
        for _, it in ipairs(items) do
            if it.role == "grad" then
                it.box.BackgroundColor3 = CONFIG.CustomGradientColor
            else
                it.box.BackgroundColor3 = THEME[it.role]
            end
            it.lbl.TextColor3 = THEME.subtext
        end
    end
    addRefresh(refresh)
    refresh()
    return row
end

-- ================= PÁGINA: AUTO PARRY ==============================
currentPage = addPage("parry", "PARRY")
addSection("AUTO PARRY")
addToggle("Auto Parry", function()
    return CONFIG.AutoParry
end, setAutoParry)
addToggle("Parar M1 dos inimigos", function()
    return CONFIG.ParryM1
end, function(v)
    CONFIG.ParryM1 = v
end)
addToggle("Parar Crit (M2) dos inimigos", function()
    return CONFIG.ParryCrit
end, function(v)
    CONFIG.ParryCrit = v
end)
addToggle("Anti Bug M1", function()
    return CONFIG.AntiBugM1
end, function(v)
    CONFIG.AntiBugM1 = v
end)
addSlider("Antecedência do Block (lead)", 0, 120, 1, 0, " ms",
    function() return CONFIG.ParryLeadMs end,
    function(v) CONFIG.ParryLeadMs = math.floor(v + 0.5) end)
addSlider("Tempo segurando após o golpe", 0, 400, 1, 0, " ms",
    function() return CONFIG.BlockHoldAfterHitMs end,
    function(v) CONFIG.BlockHoldAfterHitMs = math.floor(v + 0.5) end)
addSlider("Alcance do parry", 5, 80, 1, 0, " studs",
    function() return CONFIG.ParryRange end,
    function(v) CONFIG.ParryRange = math.floor(v + 0.5) end)
addSlider("FOV do Auto Parry (graus)", 30, 360, 5, 0, "°",
    function() return CONFIG.ParryFOV end,
    function(v) CONFIG.ParryFOV = math.clamp(math.floor(v + 0.5), 30, 360) end)
addSlider("Look Speed no parry (0-100)", 0, 100, 1, 0, "",
    function() return CONFIG.ParryLookSpeed end,
    function(v) CONFIG.ParryLookSpeed = math.clamp(math.floor(v + 0.5), 0, 100) end)

addSection("FOCO EM UM ALVO (1V1)")
addToggle("Focar em um alvo (1v1)", function()
    return CONFIG.FocusLock
end, function(v)
    state.focusCtl.setLock(v)
    if refreshUI then refreshUI() end
end)
addSlider("Alcance do foco (studs)", 5, 80, 1, 0, " studs",
    function() return CONFIG.FocusRange end,
    function(v) CONFIG.FocusRange = math.clamp(math.floor(v + 0.5), 5, 80) end)
addSlider("FOV do foco (graus)", 30, 360, 5, 0, "°",
    function() return CONFIG.FocusFOV end,
    function(v) CONFIG.FocusFOV = math.clamp(math.floor(v + 0.5), 30, 360) end)
state.focusLabel = addInfo("", 30)
addRefresh(function()
    if state.focusLabel then
        state.focusLabel.Text = state.focusCtl.status()
    end
end)
addInfo("Com o foco ligado, o script escolhe automaticamente a pessoa na frente (dentro do FOV e do alcance) e só reage a ela: Auto Parry, Auto Counter e a virada/puxão do R ignoram quem atacar por trás ou de fora do foco. A tecla do foco (SETTINGS, padrão T) alterna manualmente entre os jogadores/NPCs próximos; se o alvo morrer ou sair do alcance, o foco volta a escolher sozinho.", 60)
addInfo("Anti Bug M1: não ativa o Block quando o M1 vai errar (desvio lateral/evasiva com iframes).\nTecla/modo do parry ficam em SETTINGS. Ative \"Mostrar FOV em cone no chão\" para ver o ângulo do FOV enquanto ajusta.", 42)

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

addSection("CÂMERA NO COUNTER (R)")
addToggle("Girar câmera ao usar o R", function()
    return CONFIG.CounterCamSpin
end, function(v)
    CONFIG.CounterCamSpin = v
    if not v then
        stopCounterCamSpin()
    end
end)
addSlider("Graus do giro", 30, 360, 5, 0, "°",
    function() return CONFIG.CounterCamSpinDegrees end,
    function(v) CONFIG.CounterCamSpinDegrees = math.clamp(math.floor(v + 0.5), 30, 360) end)
addSlider("Velocidade de ida (graus/s)", 60, 3600, 30, 0, " °/s",
    function() return CONFIG.CounterCamSpinOutSpeed end,
    function(v) CONFIG.CounterCamSpinOutSpeed = math.floor(v + 0.5) end)
addSlider("Velocidade de volta (graus/s)", 60, 3600, 30, 0, " °/s",
    function() return CONFIG.CounterCamSpinBackSpeed end,
    function(v) CONFIG.CounterCamSpinBackSpeed = math.floor(v + 0.5) end)
addToggle("Girar para a esquerda", function()
    return CONFIG.CounterCamSpinLeft
end, function(v)
    CONFIG.CounterCamSpinLeft = v
end)
addInfo("O giro acontece no instante em que o Auto Counter aperta o R: a câmera vai até o ângulo configurado (30° a 360°) e volta uma única vez, terminando no ponto exato de antes do R quando o golpe acerta. As velocidades são o máximo permitido: se o tempo até o hit for curto, o ângulo diminui em vez de acelerar.", 48)

addSection("VIRADA NO R / M2 / HEAVY (MANUAL)")
addToggle("Virada automática no R/M2/Heavy", function()
    return CONFIG.AutoFaceR
end, setAutoFaceR)
addSlider("Alcance do alvo (virada no R)", 4, 40, 1, 0, " studs",
    function() return CONFIG.AutoFaceRange end,
    function(v) CONFIG.AutoFaceRange = math.clamp(math.floor(v + 0.5), 4, 40) end)
addSlider("Graus da virada no aperto do R", 0, 720, 5, 0, "°",
    function() return CONFIG.HeavyTurnDeg end,
    function(v) CONFIG.HeavyTurnDeg = math.clamp(math.floor(v + 0.5), 0, 720) end)
addSlider("Velocidade da virada (ms a cada 90°; 0 = na hora)", 0, 2000, 25, 0, " ms",
    function() return CONFIG.AutoFaceSmoothMs end,
    function(v) CONFIG.AutoFaceSmoothMs = math.clamp(math.floor(v + 0.5), 0, 2000) end)
addSegmented("Lado da virada", {
    { label = "Esq", value = "esq" },
    { label = "Dir", value = "dir" },
}, function()
    return CONFIG.HeavyTurnSide or "dir"
end, function(v)
    CONFIG.HeavyTurnSide = v
end)
addSlider("Atraso para puxar de volta (ms)", 0, 500, 5, 0, " ms",
    function() return CONFIG.HeavyPullDelayMs end,
    function(v) CONFIG.HeavyPullDelayMs = math.clamp(math.floor(v + 0.5), 0, 500) end)
addSlider("Tempo do puxão de volta (ms)", 30, 3000, 10, 0, " ms",
    function() return CONFIG.HeavyPullMs end,
    function(v) CONFIG.HeavyPullMs = math.clamp(math.floor(v + 0.5), 30, 3000) end)
addSlider("Tempo virado de lado (% do windup)", 40, 90, 1, 0, "%",
    function() return CONFIG.HeavySidePct end,
    function(v) CONFIG.HeavySidePct = math.clamp(math.floor(v + 0.5), 40, 90) end)
addSlider("Força do puxão (studs)", 0, 12, 1, 0, " studs",
    function() return CONFIG.HeavyPullStuds end,
    function(v) CONFIG.HeavyPullStuds = math.clamp(math.floor(v + 0.5), 0, 12) end)
autoFace.uiStatus = addInfo("", 30)
if addRefresh then
    addRefresh(function()
        autoFace.uiStatus.Text = autoFace.getStatus()
    end)
end
addInfo("Funciona em TODO R/M2/Heavy enquanto ligada: manual (tecla, gamepad ou botão touch) e o R do Auto Counter. No aperto, o personagem vira pelos graus configurados (0 = encara o inimigo, 90 = de lado, 180 = de costas) para o lado escolhido. Depois do atraso configurado, ele puxa de volta para o oponente: gira até encarar o inimigo e avança na direção dele (força em studs) durante o tempo do puxão, terminando antes do hit. Só considera alvos vivos dentro do alcance (jogadores e NPCs/bonecos); não mexe na câmera nem em outras teclas.", 84)
addInfo("Todos os tempos são em ms (passo de 1 ms). O delay é aplicado sempre que um novo crit inimigo é detectado.", 26)

-- ================= PÁGINA: AP BREAKER ==============================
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

-- ================= PÁGINA: CUSTOM (TEMA DO MENU) ====================
currentPage = addPage("custom", "CUSTOM")
addSection("CUSTOM • PRESETS")
addPresetGrid(COLOR_PRESETS)
addSection("CUSTOM • PRÉVIA")
addThemePreview()
addSection("CUSTOM • CORES (RGB 0–255)")
addInfo("As cores mudam na hora em todo o menu CV Hub. Ajuste R, G e B de cada parte:", 26)
addColorSliders("CustomAccent", "Destaque")
addColorSliders("CustomBackground", "Fundo")
addColorSliders("CustomPanel", "Painel")
addSection("CUSTOM • DEGRADÊ")
addToggle("Degradê no fundo do menu", function()
    return CONFIG.CustomGradient
end, function(v)
    CONFIG.CustomGradient = v and true or false
    applyTheme()
end)
addSlider("Ângulo do degradê", 0, 360, 1, 0, "°",
    function() return CONFIG.CustomGradientAngle end,
    function(v)
        CONFIG.CustomGradientAngle = math.floor(v + 0.5)
        applyTheme()
    end)
addColorSliders("CustomGradientColor", "Degradê")
addSlider("Transparência do fundo", 0.00, 0.60, 0.01, 2, "",
    function() return CONFIG.CustomBackgroundTransparency end,
    function(v)
        CONFIG.CustomBackgroundTransparency = v
        applyTheme()
    end)

-- ================= PÁGINA: SETTINGS ================================
currentPage = addPage("settings", "SETTINGS")
addSection("KEYBINDS")
addKeybindRow("Tecla do Auto Parry", "parry")
addSegmented("Modo do Auto Parry", {
    { label = "Toggle", value = "toggle" },
    { label = "Hold", value = "hold" },
}, function()
    return CONFIG.ParryActivationMode
end, setParryActivationMode)
addKeybindRow("Tecla do Auto Counter", "counter")
addKeybindRow("Tecla do AP Breaker", "breaker")
addKeybindRow("Tecla do Dsync", "dsync")
addKeybindRow("Tecla do Foco (1v1)", "focus")
addInfo("Clique no botão da tecla e aperte a nova tecla ou botão do mouse (Esc cancela).\nToggle = aperta e alterna ON/OFF; Hold = só fica ON enquanto segura.\nRightShift mostra/oculta a UI • F6 liga/desliga tudo • F9 abre o console do Roblox.\nMobile: use a barra touch (TUDO / PARRY / COUNTER / APB / DSYNC) ou os toggles do menu.", 65)

addSection("DSYNC")
addToggle("Dsync (oponentes veem você parado/lagado)", function()
    return CONFIG.DSync
end, setDsync)
addSlider("Offset do Dsync (studs)", 0.5, 5.0, 0.1, 1, " studs",
    function() return CONFIG.DSyncOffsetStuds end,
    function(v) CONFIG.DSyncOffsetStuds = v end)
local dsyncStatus = addInfo("", 26)
addRefresh(function()
    if CONFIG.DSync and state.dsyncActive then
        dsyncStatus.Text = "Estado: ATIVO — oponentes veem você parado/lagado"
    elseif not (dsyncHookMetamethod and dsyncCheckCaller) then
        dsyncStatus.Text = "Estado: desligado (executor sem hookmetamethod/checkcaller)"
    else
        dsyncStatus.Text = "Estado: desligado"
    end
end)
addInfo("Dsync: na tela dos oponentes você fica parado/lagado na posição antiga, mas no seu cliente continua andando e batendo. Usa hook de CFrame (hookmetamethod) do executor. Tecla padrão: F11 (configure em Tecla do Dsync).", 44)

addSection("VISUAL")
addToggle("Mostrar anéis de alcance no chão", function()
    return CONFIG.ShowRangeIndicator
end, function(v)
    CONFIG.ShowRangeIndicator = v
end)
addToggle("Mostrar FOV em cone no chão", function()
    return CONFIG.ShowFOVIndicator
end, function(v)
    CONFIG.ShowFOVIndicator = v
end)
addToggle("Minha vida + cooldown do R (canto inferior esquerdo)", function()
    return CONFIG.ShowOwnHealth ~= false
end, function(v)
    CONFIG.ShowOwnHealth = v and true or false
end)
addToggle("ESP dos jogadores (vida, estilo e cooldown do M2)", function()
    return CONFIG.ShowPlayerESP ~= false
end, function(v)
    CONFIG.ShowPlayerESP = v and true or false
end)
if UserInputService.TouchEnabled == true then
    addToggle("Mostrar barra touch (mobile)", function()
        return CONFIG.MobileControls ~= false
    end, function(v)
        CONFIG.MobileControls = v and true or false
        if state.mobile and state.mobile.refresh then
            state.mobile.refresh()
        end
    end)
end

addSection("AJUSTES")
addToggle("Revalidar alcance ao executar", function()
    return CONFIG.RangeCheckAtPress
end, function(v)
    CONFIG.RangeCheckAtPress = v
end)
addToggle("Debug interno (sem console)", function()
    return CONFIG.Debug
end, function(v)
    CONFIG.Debug = v
end)
addToggle("Auto salvar configurações", function()
    return CONFIG.AutoSave
end, function(v)
    CONFIG.AutoSave = v and true or false
    if CONFIG.AutoSave then
        cfgSaveNow(true)
    end
end)
addToggle("Esconder console do Roblox (travar F9)", function()
    return CONFIG.HideDevConsole
end, function(v)
    CONFIG.HideDevConsole = v and true or false
    if CONFIG.HideDevConsole then
        hideDevConsole()
    end
end)
addSlider("Compensação de ping", 0.0, 2.0, 0.1, 1, "x",
    function() return CONFIG.PingCompensation end,
    function(v) CONFIG.PingCompensation = v end)
addInfo("Config é salva automaticamente em CVHub_config.lua (writefile/readfile) e recarregada na próxima injeção.", 26)

addSection("SCRIPT")
local unloadBtn = new("TextButton", {
    BackgroundColor3 = Color3.fromRGB(92, 32, 38),
    AutoButtonColor = true,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextColor3 = Color3.fromRGB(255, 230, 230),
    Text = "Descarregar script (Unload)",
    Parent = currentPage.frame,
})
place(unloadBtn, 46)
new("UICorner", { CornerRadius = UDim.new(0, 9) }).Parent = unloadBtn
new("UIStroke", { Color = THEME.accent, Thickness = 1, Transparency = 0.25 }).Parent = unloadBtn
unloadBtn.MouseButton1Click:Connect(function()
    if unloadScript then
        unloadScript()
    end
end)
addInfo("RightShift mostra/oculta toda a UI do CV Hub (inclusive o ícone).\nBotão \"–\" minimiza no ícone flutuante; arraste pela barra de título para mover.\nMobile: o menu se ajusta à tela; use a barra touch flutuante para ligar/desligar sem teclado.", 46)

selectPage("parry")

-- ------------------------- Janela: arrastar -----------------------
local dragStart = nil

titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        if state.mobile then
            state.mobile.moved = true
        end
        dragStart = {
            x = main.AbsolutePosition.X,
            y = main.AbsolutePosition.Y,
            px = input.Position.X,
            py = input.Position.Y,
        }
    end
end)

track(UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
        if activeSlider then
            activeSlider(input.Position.X)
        end
        if dragStart then
            local dx = input.Position.X - dragStart.px
            local dy = input.Position.Y - dragStart.py
            main.Position = UDim2.new(0, dragStart.x + dx, 0, dragStart.y + dy)
        end
    end
end))

track(UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        activeSlider = nil
        dragStart = nil
    end
end))

-- ------------------------- Minimizar / ocultar ---------------------
local floatBtn = new("TextButton", {
    Name = "OpenButton",
    Position = UDim2.new(0, 16, 0, 120),
    Size = UDim2.new(0, 44, 0, 44),
    BackgroundColor3 = THEME.accent,
    AutoButtonColor = true,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextColor3 = Color3.fromRGB(255, 255, 255),
    Text = "CV",
    Parent = menuGui,
})
new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = floatBtn
new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.2 }).Parent = floatBtn

-- RightShift: mostra ou oculta TODA a UI (inclusive o ícone CV).
-- Botão "–": minimiza deixando só o ícone CV; clicar no CV reabre o menu.
local function setMenuVisible(v)
    v = v and true or false
    main.Visible = v
    floatBtn.Visible = false
end

local function minimizeToIcon()
    main.Visible = false
    floatBtn.Visible = true
end

toggleMenu = function()
    if main.Visible or floatBtn.Visible then
        setMenuVisible(false)
    else
        setMenuVisible(true)
    end
end

minBtn.MouseButton1Click:Connect(function()
    minimizeToIcon()
end)

if state.ui and state.ui.closeBtn then
    state.ui.closeBtn.MouseButton1Click:Connect(function()
        setMenuVisible(false)
    end)
end

floatBtn.MouseButton1Click:Connect(function()
    setMenuVisible(true)
end)

do
    local start = nil
    floatBtn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            start = {
                x = floatBtn.AbsolutePosition.X,
                y = floatBtn.AbsolutePosition.Y,
                px = input.Position.X,
                py = input.Position.Y,
            }
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if start and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local dx = input.Position.X - start.px
            local dy = input.Position.Y - start.py
            floatBtn.Position = UDim2.new(0, start.x + dx, 0, start.y + dy)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            start = nil
        end
    end))
end

setMenuVisible(CONFIG.ShowMenuOnStart ~= false)

-- ESP / HUD de vida, estilo e cooldown do M2/R (ScreenGui separada do menu)
state.esp = cvhubSafeInitESP({
    config = CONFIG,
    theme = THEME,
    players = Players,
    localPlayer = LocalPlayer,
    workspace = Workspace,
    runService = RunService,
    menuGui = menuGui,
    track = track,
})

-- ===================== MOBILE / RESPONSIVO =========================
cvhubInitMenuLayout({
    state = state,
    main = main,
    new = new,
    workspace = Workspace,
    uis = UserInputService,
})
if UserInputService.TouchEnabled == true then
    cvhubSetupMobile({
        state = state,
        config = CONFIG,
        theme = THEME,
        menuGui = menuGui,
        new = new,
        addRefresh = addRefresh,
        track = track,
        log = log,
        uis = UserInputService,
        triggerToggleAll = triggerToggleAll,
        setAutoParry = setAutoParry,
        setAutoCounter = setAutoCounter,
        setAPBreaker = setAPBreaker,
        setDsync = setDsync,
    })
end
-- ------------------------- Refresh & estatísticas ------------------
refreshUI = function()
    for _, fn in ipairs(refreshers) do
        pcall(fn)
    end
    if refreshTabStyles then
        refreshTabStyles()
    end
end

task.spawn(function()
    while menuGui and menuGui.Parent do
        pcall(function()
            if state.mobile and state.mobile.updateLayout then
                state.mobile.updateLayout(false)
            end
            subtitle.Text = string.format(
                "Parry %s  •  Counter %s  •  APB %s  •  P:%d C:%d",
                CONFIG.AutoParry and "ON" or "OFF",
                CONFIG.AutoCounter and "ON" or "OFF",
                CONFIG.APBreaker and "ON" or "OFF",
                state.parries or 0,
                state.counters or 0
            )
            if state.ui then
                local anyOn = CONFIG.AutoParry or CONFIG.AutoCounter or CONFIG.AutoFaceR or CONFIG.APBreaker
                if state.ui.pill then
                    state.ui.pill.BackgroundColor3 = anyOn and Color3.fromRGB(32, 132, 82) or THEME.panel2
                    state.ui.pillDot.BackgroundColor3 = anyOn and Color3.fromRGB(110, 240, 165) or THEME.off
                    state.ui.pillLbl.Text = anyOn and "ON" or "OFF"
                end
                if state.ui.banner then
                    local on = CONFIG.AutoParry
                    state.ui.banner.BackgroundColor3 = on and Color3.fromRGB(24, 92, 58) or THEME.panel
                    state.ui.bannerDot.BackgroundColor3 = on and Color3.fromRGB(110, 240, 165) or THEME.off
                    state.ui.bannerLbl.Text = on and "AUTO PARRY LIGADO" or "AUTO PARRY DESLIGADO"
                    state.ui.bannerR.Text = string.format("Parry %s • Counter %s • APB %s",
                        CONFIG.AutoParry and "ON" or "OFF",
                        CONFIG.AutoCounter and "ON" or "OFF",
                        CONFIG.APBreaker and "ON" or "OFF")
                end
                if state.ui.resumo then
                    local r = state.ui.resumo
                    local okP, pv = pcall(getPing)
                    local ms = (okP and type(pv) == "number") and math.floor(pv * 1000 + 0.5) or 0
                    if r.ping then r.ping.Text = tostring(ms) .. " ms" end
                    if r.parry then r.parry.Text = tostring(state.parries or 0) end
                    if r.counter then r.counter.Text = tostring(state.counters or 0) end
                    if r.r then r.r.Text = CONFIG.AutoFaceR and "ON" or "OFF" end
                end
                if state.ui.footR and autoFace and autoFace.getStatus then
                    local okS, st = pcall(autoFace.getStatus)
                    if okS and type(st) == "string" then
                        state.ui.footR.Text = st
                    end
                end
            end
            if refreshAPBStatus then
                refreshAPBStatus()
            end
            if refreshUI then
                refreshUI()
            end
        end)
        task.wait(0.25)
    end
end)

-- ========================== CLEANUP ================================
local api = {}
function api.Destroy()
    devConsoleGuardAlive = false
    dsyncLoopAlive = false
    state.dsyncActive = false
    state.dsyncLoc = nil
    configSaverAlive = false
    if CONFIG.AutoSave then
        cfgSaveNow(true)
    end
    stopAPBreaker()
    stopCounterCamSpin()
    state.parryLook.stop()
    autoFace.cancel("unload")
    autoFace.uninstall()
    for _, c in ipairs(conns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    table.clear(conns)
    pcall(function()
        ContextActionService:UnbindAction("GakuranAutoCombat_ToggleAll")
    end)
    if rangeFolder then
        pcall(function()
            rangeFolder:Destroy()
        end)
        rangeFolder = nil
    end
    if menuGui then
        pcall(function()
            menuGui:Destroy()
        end)
        menuGui = nil
    end
    if state.esp then
        pcall(function()
            state.esp.Destroy()
        end)
        state.esp = nil
    end
    pcall(cvhubClearLoadErrorUi)
    table.clear(themeBindings)
    if state.heldBlock then
        state.heldBlock = false
        if Block then
            pcall(Block.Unblock)
        end
    end
    if ENV.GakuranAutoCombat == api then
        ENV.GakuranAutoCombat = nil
    end
    log("[Gakuran AC] Script descarregado (unload).")
end
unloadScript = api.Destroy
ENV.GakuranAutoCombat = api

log(string.format(
    "Carregado | Parry=%s Counter=%s APB=%s | RightShift=menu | F7=parry F8=counter F6=tudo",
    tostring(CONFIG.AutoParry), tostring(CONFIG.AutoCounter), tostring(CONFIG.APBreaker)
))
end

local cvHubOk, cvHubErr = pcall(CVHubMain)
if not cvHubOk then
    -- Fallback visual (nunca imprime no console): mostra o erro na tela para
    -- ajudar a diagnosticar caso algo impeça o CV Hub de carregar.
    pcall(function()
        pcall(cvhubClearLoadErrorUi)
        local Players = game:GetService("Players")
        local parent = nil
        local okCg, cg = pcall(function()
            return game:GetService("CoreGui")
        end)
        if okCg and cg then
            parent = cg
        else
            parent = Players.LocalPlayer:WaitForChild("PlayerGui")
        end
        local gui = Instance.new("ScreenGui")
        gui.Name = "CVHubLoadError"
        gui.ResetOnSpawn = false
        gui.DisplayOrder = 2147483647
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0, 460, 0, 110)
        lbl.Position = UDim2.new(0, 20, 0, 20)
        lbl.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
        lbl.TextColor3 = Color3.fromRGB(255, 130, 130)
        lbl.Font = Enum.Font.GothamMedium
        lbl.TextSize = 13
        lbl.TextWrapped = true
        lbl.Text = "CV Hub erro ao carregar: " .. tostring(cvHubErr)
        lbl.Parent = gui
        gui.Parent = parent
    end)
end
