-- ============================================================================
-- CV Hub — arquivo gerado automaticamente por build.py
-- NÃO EDITE ESTE ARQUIVO DIRETAMENTE: altere os módulos em src/ e rode:
--     python build.py
-- ============================================================================

-- ============================================================================
-- [01/52] src/00_header.lua
-- Cabeçalho de documentação do script (visão geral, FOV, detecção e teclas).
-- ============================================================================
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
   * VIRADA DO R (tuneis no topo do arquivo): ao apertar R, desliga o
                     Humanoid.AutoRotate e gira o HumanoidRootPart no eixo Y
                     com velocidade máxima TURN_SPEED (graus/s, por frame com
                     dt no RenderStepped, nunca instantâneo): vira SIDE_ANGLE
                     graus para o lado do inimigo mais próximo, espera
                     HIT_DELAY - RETURN_EARLY segundos e volta a encarar o
                     inimigo recalculando o ângulo todo frame até o hit; no
                     fim religa o AutoRotate. Tuneis: TURN_SPEED,
                     SIDE_ANGLE, HIT_DELAY, RETURN_EARLY.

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

-- ============================================================================
-- [02/52] src/core/rturn_settings.lua
-- Tuneis globais da virada do R (TURN_SPEED, SIDE_ANGLE, HIT_DELAY, RETURN_EARLY).
-- ============================================================================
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

-- ============================================================================
-- [03/52] src/ui/mobile_layout.lua
-- Layout responsivo/touch do menu (escala, posição e tamanho da janela).
-- ============================================================================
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

-- ============================================================================
-- [04/52] src/ui/mobile_bar.lua
-- Barra rápida de controles mobile (TUDO / PARRY / COUNTER / APB / DSYNC).
-- ============================================================================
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

    local function run(fn)
        if deps.runHome then
            deps.runHome(fn)
        else
            pcall(fn)
        end
    end
    local bar = new("Frame", {
        Name = "MobileQuickBar",
        Position = UDim2.new(1, -364, 0, 52),
        Size = UDim2.new(0, 356, 0, 50),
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
    local btnRTurn   = makeBtn("rturn",   "VIRADA",  297)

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
        setStyle(btnRTurn, config.RTurnEnabled ~= false)
    end
    mobile.refresh = refresh

    btnAll.MouseButton1Click:Connect(function()
        run(function()
            deps.triggerToggleAll()
            refresh()
        end)
    end)
    btnCounter.MouseButton1Click:Connect(function()
        run(function()
            deps.setAutoCounter(not config.AutoCounter)
            log(("[Gakuran AC] Auto Counter: %s"):format(config.AutoCounter and "ON" or "OFF"))
            refresh()
        end)
    end)
    btnAPB.MouseButton1Click:Connect(function()
        run(function()
            deps.setAPBreaker(not config.APBreaker)
            log(("[Gakuran AC] AP Breaker: %s"):format(config.APBreaker and "ON" or "OFF"))
            refresh()
        end)
    end)
    btnDsync.MouseButton1Click:Connect(function()
        run(function()
            deps.setDsync(not config.DSync)
            log(("[Gakuran AC] Dsync: %s"):format(config.DSync and "ON" or "OFF"))
            refresh()
        end)
    end)
    btnRTurn.MouseButton1Click:Connect(function()
        run(function()
            if deps.setRTurn then
                deps.setRTurn(not (config.RTurnEnabled ~= false))
            end
            log(("[Gakuran AC] Virada do R: %s"):format((config.RTurnEnabled ~= false) and "ON" or "OFF"))
            refresh()
        end)
    end)

    -- PARRY: Toggle = toque liga/desliga; Hold = segure o botao enquanto mira.
    local parryHeld = false
    btnParry.InputBegan:Connect(function(input)
        run(function()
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
    end)
    btnParry.InputEnded:Connect(function(input)
        run(function()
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
    end)
    btnParry.MouseButton1Click:Connect(function()
        run(function()
            if config.ParryActivationMode ~= "hold" then
                deps.setAutoParry(not config.AutoParry)
                log(("[Gakuran AC] Auto Parry: %s"):format(config.AutoParry and "ON" or "OFF"))
                refresh()
            end
        end)
    end)
    track(uis.InputEnded:Connect(function(input)
        run(function()
            if parryHeld and (input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1) then
                parryHeld = false
                mobile.parryHeld = false
                if config.AutoParry then
                    deps.setAutoParry(false)
                    refresh()
                end
            end
        end)
    end))

    -- Arrastar a barra pela alca "=".
    local mobileDrag = nil
    handle.InputBegan:Connect(function(input)
        run(function()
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
    end)
    track(uis.InputChanged:Connect(function(input)
        run(function()
            if mobileDrag and (input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseMovement) then
                local dx = input.Position.X - mobileDrag.px
                local dy = input.Position.Y - mobileDrag.py
                bar.Position = UDim2.new(0, math.floor(mobileDrag.x + dx + 0.5), 0, math.floor(mobileDrag.y + dy + 0.5))
            end
        end)
    end))
    track(uis.InputEnded:Connect(function(input)
        run(function()
            if mobileDrag and (input.UserInputType == Enum.UserInputType.Touch
                or input.UserInputType == Enum.UserInputType.MouseButton1) then
                mobileDrag = nil
            end
        end)
    end))

    addRefresh(refresh)
    refresh()
end

-- ============================================================================
-- [05/52] src/combat/crit_timing.lua
-- Timing do crit (M2): CombatConfig, StyleCritWindup e resolução do windup.
-- ============================================================================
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
    if (not speed or speed <= 0) and state and state.lastCritSpeed then
        local lastSp = state.lastCritSpeed[model]
        if type(lastSp) == "number" and lastSp > 0 then
            speed = lastSp
        end
    end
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
    -- Dragon (base): R correndo (sprint + M2) usa o dropkick, com delay/hitbox
    -- proprios (M2SprintHitboxDelay), bem mais rapido que o M2 parado.
    local sprintDelay = nil
    local sprintDur = nil
    local wasSprinting = false
    if model and type(model.GetAttribute) == "function" then
        wasSprinting = model:GetAttribute("Sprinting") == true
        if not wasSprinting and state and state.lastSprintAt then
            local ts = state.lastSprintAt[model]
            if type(ts) == "number" and (os.clock() - ts) <= 0.35 then
                wasSprinting = true
            end
        end
    end
    if wasSprinting and CC and type(CC.GetStyleNumber) == "function" then
        local launchMul = 0
        local okL, vL = pcall(CC.GetStyleNumber, configKey, "M2SprintLaunchSpeedMultiplier", 0)
        if okL and type(vL) == "number" then
            launchMul = vL
        end
        if launchMul > 0 then
            local okD, vD = pcall(CC.GetStyleNumber, configKey, "M2SprintHitboxDelay", 0)
            if okD and type(vD) == "number" and vD > 0 then
                sprintDelay = vD
                local okDur, vDur = pcall(CC.GetStyleNumber, configKey, "M2SprintHitboxDuration", 0)
                if okDur and type(vDur) == "number" and vDur > 0 then
                    sprintDur = vDur
                end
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
    if sprintDelay then
        delay = sprintDelay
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
    if sprintDur then
        hitDur = sprintDur / math.max(0.05, speed)
    end
    -- Multi-hit (ex.: Jin V1/V2, Hakari, etc.): mesma lógica do startCrit
    -- (extra do piso + delay escalado de cada toque).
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
    local extraFloor = math.max(0, (floor or 0) - (windup or 0))
    local windList = {}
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
                local ex = 0.012
                if CC and type(CC.Shared) == "table" and type(CC.Shared.HitboxWindupExtra) == "number" then
                    ex = CC.Shared.HitboxWindupExtra
                end
                s = (d + ex) / math.max(0.05, speed)
            end
            windList[#windList + 1] = math.clamp(extraFloor + s, 0.03, 3.0)
        end
    else
        windList[1] = math.clamp(hitWindup, 0.03, 3.0)
    end
    -- Jin V2 (awakened): o crit tem 2 toques (primeiro + golpe final) mesmo
    -- sem M2MultiHitDelays no config; usa o espaçamento do Jin base.
    local lstyle = string.lower(tostring(style or ""))
    if lstyle == "jin" and configKey ~= style and #windList == 1 then
        local spacing = 0.491
        if CC and type(CC.GetStyleM2MultiHitDelays) == "function" then
            local ok, baseDelays = pcall(CC.GetStyleM2MultiHitDelays, style)
            if ok and type(baseDelays) == "table" and #baseDelays >= 2 then
                local first = tonumber(baseDelays[1]) or 0
                local last = tonumber(baseDelays[#baseDelays]) or 0
                local sp = last - first
                if sp > 0.1 then
                    spacing = sp
                end
            end
        end
        windList[2] = math.clamp(windList[1] + (spacing / math.max(0.05, speed)), 0.03, 3.0)
    end
    table.sort(windList)
    return hitWindup, speed, hitDur, windList
end

-- Traduz os argumentos do StyleCritWindup (preSpeed, postSpeed, remapClip)
-- para o instante real do contato/hitbox. O config do jogo (mesmas funcoes do
-- startCrit) da o windup e a lista de multi-hits; postSpeed e' a velocidade
-- real do ataque (preSpeed pode ser so a velocidade "paced" do windup quando
-- o piso CritWindupFloor esta ativo, ex.: 0.75 = 0.30/0.40). O primeiro
-- contato do evento (clip/pre) ancora o primeiro hit.
local function cvhubCritResolveTiming(state, model, getStyleKey, getCombatConfig, getCombatUtils, safeRequirePath, rs, preSpeed, postSpeed, remapClip, defaultDurMs, fallbackWindupMs)
    local pre = tonumber(preSpeed)
    local post = tonumber(postSpeed)
    local clip = tonumber(remapClip)
    local durMs = tonumber(defaultDurMs) or 150
    local spd = (post and post > 0) and post or ((pre and pre > 0) and pre or 1)
    local speedHint = nil
    if post and post > 0 then
        speedHint = post
    elseif pre and pre > 0 then
        speedHint = pre
    end
    local wCfg, sCfg, dCfg, listCfg = cvhubCritTimingFromConfig(
        state, model, getStyleKey, getCombatConfig, getCombatUtils,
        safeRequirePath, rs, speedHint
    )
    if wCfg and wCfg > 0 then
        local outSpd = (sCfg and sCfg > 0) and sCfg or spd
        local outDur = dCfg or (durMs / 1000 / math.max(outSpd, 0.05))
        local list = {}
        if type(listCfg) == "table" then
            for i = 1, #listCfg do
                local v = tonumber(listCfg[i])
                if v and v > 0 then
                    list[#list + 1] = math.clamp(v, 0.03, 3.0)
                end
            end
        end
        if #list == 0 then
            list[1] = math.clamp(wCfg, 0.03, 3.0)
        end
        local src = "config"
        if clip and clip > 0 and pre and pre > 0 then
            local eventWind = clip / pre
            if eventWind > 0 then
                local ew = math.clamp(eventWind, 0.03, 3.0)
                local shift = ew - list[1]
                if math.abs(shift) > 0.0005 then
                    for i = 1, #list do
                        list[i] = math.clamp(list[i] + shift, 0.03, 3.0)
                    end
                end
                src = "event+config"
            end
        end
        return math.clamp(list[1], 0.03, 3.0), outSpd, math.clamp(outDur, 0.05, 0.85), src, list
    end
    if clip and clip > 0 and pre and pre > 0 then
        local wind = math.clamp(clip / pre, 0.03, 1.5)
        local dur = durMs / 1000 / math.max(spd, 0.05)
        return wind, spd, math.clamp(dur, 0.05, 0.65), "event", { wind }
    end
    local w = math.clamp((tonumber(fallbackWindupMs) or 450) / 1000, 0.03, 1.5)
    local dur = durMs / 1000 / math.max(spd, 0.05)
    return w, spd, math.clamp(dur, 0.05, 0.65), "fallback", { w }
end

-- ============================================================================
-- [06/52] src/combat/crit_latency.lua
-- Calibração de latência, lead de input e diagnóstico interno.
-- ============================================================================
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

-- ============================================================================
-- [07/52] src/combat/input_binds.lua
-- Resolução e comparação de binds (teclas e botões do mouse).
-- ============================================================================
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

-- ============================================================================
-- [08/52] src/combat/m1_prediction.lua
-- Previsão se o M1 do inimigo vai acertar (range, FOV, facing etc.).
-- ============================================================================
local function cvhubM1WouldHit(attacker, localChar, style, combo, hitTime, nowServer, getCombatConfig, getCombatUtils, facingDot)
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
    -- Fallback generoso: se o atacante está virado para mim (cone frontal
    -- do jogo, dot >= 0.2) e dentro do alcance do golpe, considera que o
    -- hit vai pegar em mim (evita falso negativo em M1 com passo/dash).
    local lFlat = Vector3.new(lPos.X - aPos.X, 0, lPos.Z - aPos.Z)
    local distFlat = lFlat.Magnitude
    local aLook = aRoot.CFrame.LookVector
    local lookFlat = Vector3.new(aLook.X, 0, aLook.Z)
    if distFlat > 1e-3 and lookFlat.Magnitude > 1e-3 then
        local dot = lookFlat.Unit:Dot(lFlat.Unit)
        local reach = forwardOffset + (boxSize.Z * 0.5) + math.min(stepStuds, 8) + 4.5
        local coneDot = (type(facingDot) == "number" and facingDot >= 0) and facingDot or 0.2
        if dot >= coneDot and distFlat <= reach then
            return true, "cone"
        end
    end
    return false, string.format("fora dx=%.2f dy=%.2f dz=%.2f", p.X, p.Y, p.Z)
end

-- ============================================================================
-- [09/52] src/features/esp.lua
-- ESP/HUD: vida, estilo e cooldown do M2/R dos jogadores + HUD próprio.
-- ============================================================================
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

-- ============================================================================
-- [10/52] src/ui/load_error.lua
-- Limpeza de avisos antigos de erro de carregamento na tela.
-- ============================================================================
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

-- ============================================================================
-- [11/52] src/ui/photo_icon.lua
-- Ícone/foto embutida em base64 e aplicação via EditableImage.
-- ============================================================================
-- Icone do CV Hub: foto embutida em base64 (RGBA 96x96) desenhada com
-- EditableImage (API nativa do Roblox, funciona sem upload/host externo).
-- Se o jogo/executor nao suportar, mantem o texto "CV" de fallback.
local function cvhubApplyPhotoIcon(logoImg, logoText, floatImg, floatButton)
    if not logoImg or not floatImg then
        return false
    end
    local B64 = [==[
6Ojo/+np6f/q6ur/6urq/+np6f/q6ur/7Ozs/+zs7P/s7Oz/7e3t/+3t7f/u7u7/7u7u/+/v7//x8fH/8vLy//Pz8//09PT/9PT0//T09P/19fX/9fX1//X1
9f/09PT/8/Pz//Ly8v/v7+//7Ozs/+zs7P/q6ur/6enp/+fn5//l5eX/4uLi/+Li4v/g4OD/39/f/9zc3P/b29v/3t7e/9zc3P/Z2dn/29vb/93d3f/a2tr/
2dnZ/9nZ2f/a2tr/2dnZ/9nZ2f/Z2dn/2tra/9jY2P/W1tb/1tbW/9bW1v/Y2Nj/2dnZ/9nZ2f/Z2dn/2dnZ/9nZ2f/Z2dn/2dnZ/9nZ2f/a2tr/2tra/9ra
2v/d3d3/4ODg/+Tk5P/l5eX/5OTk/+Tk5P/q6ur/a2tr/y0tLf8+Pj7/SkpK/5iYmP/n5+f/2tra/9zc3P/c3Nz/3t7e/9/f3//e3t7/3t7e/9/f3//d3d3/
29vb/9vb2//a2tr/29vb/9zc3P/e3t7/5eXl/+bm5v/n5+f/5+fn/+bm5v/o6Oj/6enp/+np6f/q6ur/6urq/+vr6//r6+v/6+vr/+zs7P/t7e3/7u7u//Hx
8f/y8vL/8vLy//T09P/09PT/9PT0//T09P/29vb/9fX1//b29v/09PT/8vLy//Hx8f/w8PD/7+/v/+7u7v/r6+v/6enp/+jo6P/k5OT/4+Pj/+Li4v/j4+P/
4+Pj/9/f3//c3Nz/29vb/9vb2//a2tr/2dnZ/9nZ2f/Z2dn/2dnZ/9nZ2f/a2tr/2tra/9nZ2f/Y2Nj/2dnZ/9fX1//X19f/19fX/9jY2P/Z2dn/2dnZ/9jY
2P/Z2dn/2dnZ/9nZ2f/Z2dn/2dnZ/9vb2//e3t7/4eHh/+Tk5P/l5eX/4uLi/+zs7P/CwsL/RUVF/zU1Nf9GRkb/OTk5/6+vr//w8PD/5OTk/+Tk5P/i4uL/
4+Pj/+Pj4//i4uL/4+Pj/+Li4v/g4OD/39/f/97e3v/c3Nz/3d3d/93d3f/d3d3/5OTk/+Tk5P/k5OT/5OTk/+Xl5f/l5eX/5ubm/+bm5v/m5ub/5+fn/+fn
5//o6Oj/6enp/+rq6v/q6ur/7e3t/+3t7f/u7u7/7+/v//Dw8P/w8PD/8fHx//Hx8f/09PT/9PT0//X19f/29vb/9vb2//b29v/29vb/9vb2//b29v/19fX/
9fX1//Ly8v/w8PD/7e3t/+rq6v/p6en/4+Pj/+Li4v/h4eH/4eHh/+Dg4P/d3d3/3Nzc/9vb2//b29v/2tra/9ra2v/Z2dn/2dnZ/9ra2v/a2tr/2dnZ/9jY
2P/X19f/19fX/9nZ2f/b29v/4ODg/+Hh4f/b29v/2NjY/9nZ2f/Y2Nj/2NjY/9nZ2f/Z2dn/29vb/93d3f/g4OD/4eHh/+rq6v+AgID/Ly8v/ysrK/9ISEj/
NTU1/7u7u//u7u7/5+fn/+rq6v/r6+v/6+vr/+3t7f/u7u7/7u7u/+zs7P/o6Oj/5OTk/9zc3P/a2tr/29vb/9zc3P/c3Nz/5OTk/+Tk5P/j4+P/4+Pj/+Li
4v/i4uL/4+Pj/+Pj4//j4+P/4+Pj/+Tk5P/l5eX/5eXl/+fn5//o6Oj/6urq/+vr6//s7Oz/7Ozs/+zs7P/t7e3/7u7u/+/v7//w8PD/8fHx//Ly8v/z8/P/
9PT0//X19f/09PT/9fX1//X19f/39/f/+Pj4//f39//29vb/9PT0//Ly8v/s7Oz/6Ojo/+bm5v/l5eX/5eXl/+Pj4//j4+P/4ODg/9/f3//h4eH/4uLi/+Li
4v/h4eH/39/f/93d3f/b29v/3Nzc/9zc3P/e3t7/3t7e/97e3v/i4uL/7u7u/+vr6//g4OD/29vb/9ra2v/a2tr/29vb/9ra2v/b29v/3d3d/9zc3P/c3Nz/
4uLi/87Ozv9KSkr/MTEx/y8vL/9+fn7/UFBQ/8rKyv/o6Oj/4+Pj/+fn5//n5+f/5ubm/+jo6P/r6+v/7e3t/+3t7f/v7+//7Ozs/+jo6P/l5eX/4+Pj/+Li
4v/h4eH/5ubm/+Xl5f/l5eX/5eXl/+Xl5f/k5OT/4+Pj/+Pj4//j4+P/4+Pj/+Tk5P/j4+P/5OTk/+Xl5f/n5+f/6Ojo/+np6f/q6ur/6+vr/+vr6//q6ur/
6+vr/+zs7P/t7e3/7Ozs/+7u7v/v7+//7u7u//Dw8P/x8fH/8vLy//Pz8//19fX/9vb2//f39//29vb/9/f3//X19f/09PT/8/Pz//Dw8P/u7u7/7Ozs/+vr
6//s7Oz/7e3t/+zs7P/o6Oj/5ubm/+Xl5f/l5eX/5eXl/+Xl5f/m5ub/4+Pj/+Pj4//l5eX/5OTk/+Xl5f/s7Oz/8/Pz//T09P/x8fH/7Ozs/+jo6P/l5eX/
5OTk/+Pj4//i4uL/4eHh/93d3f/b29v/5+fn/5SUlP81NTX/PT09/0RERP+8vLz/R0dH/8/Pz//i4uL/3d3d/97e3v/e3t7/3t7e/+Dg4P/i4uL/5ubm/+jo
6P/q6ur/6enp/+jo6P/p6en/5eXl/+Hh4f/f39//5eXl/+Tk5P/l5eX/5ubm/+bm5v/l5eX/5eXl/+bm5v/l5eX/5eXl/+Xl5f/l5eX/5eXl/+Xl5f/m5ub/
5ubm/+fn5//o6Oj/6Ojo/+np6f/o6Oj/6urq/+rq6v/r6+v/6+vr/+vr6//r6+v/7e3t/+7u7v/v7+//7+/v//Dw8P/x8fH/8vLy//Pz8//09PT/9PT0//T0
9P/19fX/9fX1//X19f/z8/P/8fHx//Ly8v/09PT/9PT0//Ly8v/w8PD/7u7u/+3t7f/r6+v/7u7u//Hx8f/x8fH/7Ozs/+vr6//s7Oz/7+/v/+/v7//s7Oz/
8PDw//b29v/39/f/+Pj4//X19f/w8PD/7Ozs/+vr6//s7Oz/6enp/+jo6P/o6Oj/39/f/2FhYf8sLCz/Kysr/3h4eP/W1tb/Q0ND/9jY2P/d3d3/2dnZ/9ra
2v/a2tr/2tra/97e3v/h4eH/5ubm/+jo6P/m5ub/5OTk/+Tk5P/l5eX/5OTk/+Hh4f/i4uL/4+Pj/+Pj4//k5OT/4+Pj/+Pj4//k5OT/5OTk/+bm5v/m5ub/
5ubm/+bm5v/m5ub/5ubm/+bm5v/m5ub/5ubm/+fn5//o6Oj/6Ojo/+jo6P/o6Oj/6urq/+rq6v/q6ur/6urq/+rq6v/q6ur/6urq/+zs7P/s7Oz/7Ozs/+7u
7v/v7+//8PDw//Dw8P/w8PD/8PDw//Dw8P/w8PD/8PDw//Ly8v/z8/P/8/Pz//T09P/19fX/9fX1//T09P/09PT/8vLy//Hx8f/5+fn/+Pj4//Pz8//19fX/
8/Pz//Ly8v/z8/P/9PT0//Hx8f/v7+//7+/v//T09P/39/f/9/f3//b29v/19fX/8/Pz/+/v7//s7Oz/6enp/+fn5//x8fH/ra2t/zs7O/8+Pj7/MTEx/7+/
v//Nzc3/YmJi/+vr6//b29v/29vb/9vb2//b29v/3t7e/+Hh4f/j4+P/5+fn/+bm5v/h4eH/4eHh/+Hh4f/g4OD/4uLi/+Pj4//p6en/4+Pj/+Pj4//j4+P/
4+Pj/+Pj4//j4+P/5OTk/+Pj4//j4+P/4+Pj/+Xl5f/l5eX/5eXl/+Xl5f/m5ub/5ubm/+bm5v/n5+f/6Ojo/+jo6P/p6en/6enp/+np6f/p6en/6enp/+np
6f/q6ur/6enp/+vr6//s7Oz/7Ozs/+zs7P/u7u7/7+/v/+/v7//u7u7/7u7u/+7u7v/v7+//7+/v/+/v7//w8PD/8fHx//Hx8f/x8fH/8fHx//T09P/4+Pj/
///////////a2tr/5ubm//r6+v/x8fH/8vLy//Pz8//z8/P/8PDw/+/v7//w8PD/8vLy//X19f/29vb/9fX1//Ly8v/v7+//6+vr/+fn5//k5OT/4uLi/9/f
3//j4+P/cXFx/yYmJv8tLS3/W1tb//b29v+pqan/ampq//T09P/e3t7/4ODg/+Dg4P/g4OD/4uLi/+Tk5P/l5eX/5+fn/+Tk5P/i4uL/39/f/9/f3//f39//
4ODg/+Li4v/k5OT/4+Pj/+Pj4//j4+P/5OTk/+Tk5P/k5OT/5OTk/+Tk5P/k5OT/5OTk/+Tk5P/k5OT/5OTk/+bm5v/m5ub/5eXl/+Xl5f/n5+f/6Ojo/+jo
6P/o6Oj/6enp/+np6f/p6en/6enp/+np6f/p6en/6urq/+vr6//s7Oz/7Ozs/+3t7f/u7u7/7u7u/+/v7//v7+//7+/v//Dw8P/w8PD/8PDw//Dw8P/x8fH/
8PDw//Hx8f/7+/v/+Pj4/+zs7P/c3Nz/np6e/2tra/8xMTH/RERE/+Xl5f/y8vL/7u7u/+/v7//v7+//7+/v//Hx8f/z8/P/8/Pz//Pz8//z8/P/8fHx/+/v
7//v7+//7u7u/+zs7P/o6Oj/4ODg/+jo6P+9vb3/RUVF/zY2Nv8sLCz/m5ub//7+/v+Hh4f/aGho//Hx8f/e3t7/4eHh/+Hh4f/j4+P/4+Pj/+Tk5P/m5ub/
5ubm/+Xl5f/j4+P/4eHh/+Dg4P/c3Nz/2dnZ/9jY2P/b29v/5OTk/+Tk5P/j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//k5OT/5OTk/+Tk5P/k5OT/5OTk/+Tk
5P/k5OT/5OTk/+Xl5f/m5ub/5ubm/+fn5//n5+f/5+fn/+jo6P/p6en/6enp/+np6f/q6ur/6urq/+vr6//s7Oz/7Ozs/+3t7f/u7u7/7u7u/+7u7v/v7+//
7+/v//Dw8P/x8fH/8/Pz//Pz8//y8vL/+fn5/+vr6/+5ubn/m5ub/39/f/97e3v/Li4u/x0dHf8sLCz/ERER/3x8fP/+/v7/6+vr/+7u7v/u7u7/7u7u//Dw
8P/y8vL/8/Pz//T09P/09PT/8vLy//Ly8v/09PT/9vb2//Dw8P/q6ur/5eXl//Ly8v98fHz/NjY2/z4+Pv9ERET/1tbW//f39/9tbW3/ampq//X19f/k5OT/
5eXl/+Xl5f/j4+P/4uLi/+Pj4//l5eX/5ubm/+Xl5f/j4+P/4eHh/93d3f/a2tr/19fX/9bW1v/W1tb/4uLi/+Li4v/j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj
4//k5OT/5OTk/+Tk5P/k5OT/5OTk/+Tk5P/k5OT/5OTk/+Xl5f/l5eX/5ubm/+Xl5f/m5ub/5ubm/+bm5v/n5+f/6Ojo/+np6f/p6en/6enp/+np6f/q6ur/
6urq/+zs7P/t7e3/7e3t/+3t7f/t7e3/7+/v//Dw8P/x8fH/8/Pz//Hx8f//////39/f/2ZmZv9AQED/VlZW/01NTf9FRUX/NTU1/yYmJv8mJib/Jycn/0BA
QP/x8fH/9PT0//Ly8v/y8vL/8vLy//Ly8v/y8vL/9PT0//f39//39/f/9/f3//f39//4+Pj/9vb2//Ly8v/v7+//9fX1/9vb2/9LS0v/V1dX/yQkJP+BgYH/
/Pz8//f39/9AQED/h4eH///////y8vL/8vLy/+/v7//q6ur/5+fn/+bm5v/n5+f/5ubm/+Xl5f/i4uL/3t7e/9ra2v/Y2Nj/19fX/9fX1//W1tb/4uLi/+Li
4v/i4uL/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//k5OT/5eXl/+Xl5f/l5eX/5OTk/+Tk5P/l5eX/5eXl/+Xl5f/m5ub/5ubm/+bm5v/n5+f/
5+fn/+jo6P/o6Oj/6Ojo/+jo6P/q6ur/6urq/+vr6//s7Oz/7Ozs/+zs7P/s7Oz/7Ozs/+3t7f/u7u7/7e3t//j4+P/Gxsb/UVFR/0tLS/9ERET/S0tL/1RU
VP9DQ0P/KCgo/yUlJf8gICD/Kysr/y0tLf/b29v/+Pj4//Pz8//09PT/8/Pz//Pz8//z8/P/9PT0//f39//39/f/9/f3//f39//39/f/9vb2//b29v/09PT/
/////5WVlf9MTEz/n5+f/1paWv/Jycn//////8vLy/8hISH/pqam///////19fX/+Pj4//X19f/y8vL/7+/v/+3t7f/t7e3/7Ozs/+rq6v/m5ub/39/f/9ra
2v/W1tb/09PT/9LS0v/S0tL/4+Pj/+Pj4//i4uL/4uLi/+Li4v/i4uL/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/5OTk/+Tk5P/k5OT/5OTk/+Tk5P/l5eX/
5eXl/+Xl5f/l5eX/5eXl/+Xl5f/m5ub/5ubm/+jo6P/o6Oj/6enp/+np6f/o6Oj/6enp/+rq6v/q6ur/7Ozs/+3t7f/s7Oz/7Ozs/+7u7v/t7e3/7e3t//X1
9f9PT0//IiIi/ykpKf87Ozv/TExM/2NjY/8tLS3/Gxsb/yYmJv8mJib/JSUl/zAwMP/Y2Nj/8/Pz/+7u7v/v7+//8PDw//Hx8f/x8fH/8/Pz//X19f/29vb/
9vb2//b29v/29vb/9/f3//f39//6+vr/8fHx/1JSUv90dHT/nZ2d/4+Pj//09PT//////6mpqf8LCwv/d3d3///////19fX/+Pj4//f39//39/f/9/f3//X1
9f/y8vL/9PT0//X19f/w8PD/7u7u/+zs7P/m5ub/4uLi/97e3v/X19f/5eXl/+Xl5f/k5OT/4+Pj/+Li4v/i4uL/4+Pj/+Li4v/i4uL/4uLi/+Li4v/j4+P/
4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/5OTk/+Tk5P/j4+P/5OTk/+Xl5f/l5eX/5eXl/+bm5v/l5eX/5ubm/+jo6P/o6Oj/6enp/+np
6f/q6ur/6urq/+vr6//q6ur/+Pj4/6Kiov82Njb/Jycn/yMjI/8qKir/JSUl/xgYGP8ZGRn/IiIi/ywsLP8wMDD/Gxsb/zIyMv/h4eH/7u7u/+rq6v/q6ur/
6+vr/+zs7P/t7e3/7e3t/+/v7//w8PD/8PDw//Dw8P/x8fH/8PDw/+7u7v//////r6+v/zk5Of+UlJT/ioqK/7Kysv//////9/f3/2VlZf8FBQX/mZmZ////
///y8vL/9fX1//b29v/4+Pj/+Pj4//Pz8//w8PD/8vLy//T09P/y8vL/9PT0//b29v/39/f/9/f3//X19f/w8PD/4+Pj/+Tk5P/k5OT/5eXl/+Xl5f/l5eX/
5OTk/+Tk5P/j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/4uLi/+Hh4f/h4eH/4eHh/+Li4v/j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Tk5P/k5OT/5OTk/+Tk
5P/k5OT/5OTk/+Xl5f/m5ub/5ubm/+fn5//o6Oj/5+fn/+bm5v/u7u7/zMzM/zg4OP8nJyf/JCQk/xoaGv8gICD/ICAg/ygoKP8iIiL/KCgo/y4uLv8yMjL/
HR0d/y8vL//g4OD/5ubm/+Li4v/k5OT/4+Pj/+Pj4//k5OT/4+Pj/+Tk5P/k5OT/5eXl/+Xl5f/l5eX/5OTk/+Xl5f/q6ur/ZWVl/zs7O/9fX1//cXFx/+Hh
4f/4+Pj/4ODg/yUlJf9ERET/7+/v//T09P/y8vL/8vLy//Pz8//19fX/8vLy/+/v7//v7+//8PDw//Ly8v/z8/P/8fHx//Hx8f/19fX/9/f3//j4+P/4+Pj/
4ODg/+Dg4P/h4eH/4uLi/+Pj4//j4+P/5OTk/+Xl5f/m5ub/5ubm/+bm5v/m5ub/5ubm/+Xl5f/l5eX/4+Pj/+Pj4//i4uL/4eHh/+Hh4f/h4eH/4eHh/+Hh
4f/i4uL/4uLi/+Pj4//j4+P/4uLi/+Pj4//k5OT/5eXl/+Tk5P/m5ub/5+fn/+fn5//n5+f/6Ojo/+Xl5f/x8fH/j4+P/zc3N/8jIyP/ICAg/xkZGf8bGxv/
HBwc/yYmJv8jIyP/KCgo/y0tLf8zMzP/KCgo/xUVFf/BwcH/8PDw/+Li4v/k5OT/5OTk/+Tk5P/l5eX/5OTk/+Hh4f/h4eH/3t7e/9zc3P/b29v/2tra/+vr
6/+srKz/HR0d/zIyMv8qKir/f39///z8/P/x8fH/19fX/x4eHv+EhIT//f39/+bm5v/r6+v/6enp/+jo6P/o6Oj/6Ojo/+jo6P/o6Oj/6urq/+/v7//09PT/
9fX1//Dw8P/v7+//7+/v//Ly8v/w8PD/4eHh/+Hh4f/h4eH/4ODg/+Dg4P/g4OD/4eHh/+Hh4f/i4uL/4+Pj/+Pj4//k5OT/4+Pj/+Tk5P/l5eX/5+fn/+fn
5//m5ub/5OTk/+Pj4//i4uL/4+Pj/+Pj4//i4uL/4uLi/+Hh4f/h4eH/4eHh/+Li4v/h4eH/4uLi/+Li4v/i4uL/4+Pj/+Tk5P/k5OT/4+Pj/+vr6//R0dH/
TExM/zo6Ov8dHR3/GBgY/xgYGP8ZGRn/Hh4e/y0tLf8mJib/ICAg/xcXF/82Njb/SUlJ/xkZGf9ycnL/8/Pz/+Pj4//g4OD/4ODg/+Dg4P/j4+P/5eXl/+jo
6P/q6ur/6Ojo/+np6f/p6en/4eHh//Ly8v+Kior/FBQU/x4eHv8YGBj/xMTE//Dw8P/y8vL/vb29/xUVFf+goKD//Pz8/+fn5//l5eX/4+Pj/+Pj4//i4uL/
4eHh/9/f3//g4OD/4eHh/+Pj4//m5ub/6enp/+np6f/m5ub/6enp/+rq6v/p6en/4uLi/+Pj4//j4+P/4eHh/+Hh4f/h4eH/4eHh/+Hh4f/h4eH/4ODg/+Dg
4P/g4OD/4ODg/+Dg4P/h4eH/4uLi/+Li4v/i4uL/5OTk/+Pj4//i4uL/5eXl/+bm5v/l5eX/5OTk/+Pj4//i4uL/4eHh/+Hh4f/h4eH/4eHh/+Hh4f/h4eH/
4uLi/+Hh4f/h4eH/4ODg//Dw8P+Tk5P/ISEh/y8vL/8dHR3/FxcX/xgYGP8cHBz/Gxsb/zExMf9BQUH/MTEx/y4uLv8eHh7/Nzc3/y8vL/8rKyv/aWlp/9fX
1//d3d3/2tra/9jY2P/Y2Nj/2dnZ/9vb2//d3d3/4eHh/+Pj4//l5eX/8fHx/+Hh4f9CQkL/KCgo/x4eHv9fX1//6+vr/+Tk5P/u7u7/mZmZ/xMTE/+zs7P/
7+/v/+Xl5f/k5OT/5eXl/+Tk5P/i4uL/4ODg/9/f3//f39//3d3d/9/f3//i4uL/4ODg/+Pj4//k5OT/5ubm/+jo6P/n5+f/4eHh/+Hh4f/h4eH/4eHh/+Li
4v/i4uL/4uLi/+Li4v/i4uL/4uLi/+Li4v/i4uL/4uLi/+Li4v/i4uL/4eHh/+Hh4f/h4eH/4uLi/+Hh4f/i4uL/4uLi/+Li4v/j4+P/5OTk/+Tk5P/k5OT/
5OTk/+Tk5P/k5OT/5OTk/+Li4v/i4uL/4uLi/+Li4v/h4eH/39/f//Hx8f97e3v/FxcX/ykpKf8lJSX/Ghoa/xYWFv8ZGRn/Li4u/zIyMv9WVlb/Pj4+/yUl
Jf8qKir/NTU1/zMzM/8xMTH/QUFB/9bW1v/l5eX/4ODg/9/f3//d3d3/29vb/9ra2v/a2tr/29vb/9/f3//o6Oj/o6Oj/0lJSf8nJyf/KCgo/0lJSf/c3Nz/
5eXl/+Dg4P/v7+//dHR0/xgYGP/ExMT/4+Pj/9fX1//a2tr/2tra/9ra2v/Z2dn/2NjY/9jY2P/X19f/19fX/9nZ2f/a2tr/2dnZ/9ra2v/a2tr/3d3d/+Dg
4P/i4uL/4uLi/+Pj4//k5OT/5OTk/+Tk5P/j4+P/5OTk/+Tk5P/i4uL/4eHh/+Li4v/i4uL/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//j4+P/4+Pj/+Pj4//i4uL/
4uLi/+Li4v/j4+P/4+Pj/+Pj4//k5OT/5eXl/+Xl5f/k5OT/5OTk/+Tk5P/j4+P/4+Pj/+Pj4//k5OT/5+fn//Pz8/+Pj4//EBAQ/yEhIf8hISH/HR0d/xkZ
Gf8VFRX/JiYm/zExMf8rKyv/S0tL/yEhIf8hISH/LS0t/zQ0NP8oKCj/mZmZ//Dw8P/g4OD/4uLi/+Tk5P/k5OT/4uLi/+Hh4f/f39//3d3d/9zc3P/h4eH/
x8fH/0RERP8kJCT/HR0d/19fX//FxcX/6urq/+Pj4//s7Oz/TU1N/yQkJP/Pz8//3t7e/9fX1//W1tb/19fX/9jY2P/X19f/1dXV/9TU1P/W1tb/1tbW/9fX
1//X19f/19fX/9fX1//X19f/2NjY/9ra2v/c3Nz/39/f/+Dg4P/h4eH/4+Pj/+Tk5P/l5eX/5ubm/+fn5//o6Oj/6Ojo/+jo6P/n5+f/5ubm/+bm5v/l5eX/
5eXl/+Xl5f/m5ub/5eXl/+Pj4//k5OT/5OTk/+Tk5P/k5OT/5OTk/+Pj4//k5OT/5OTk/+Tk5P/l5eX/5OTk/+Xl5f/k5OT/5eXl/+Pj4//u7u7/oKCg/8/P
z/+bm5v/ICAg/xwcHP8eHh7/ISEh/xUVFf8YGBj/GBgY/xoaGv8TExP/ICAg/zMzM/8hISH/NjY2/zw8PP89PT3/0tLS/+Xl5f/e3t7/3t7e/9/f3//f39//
3d3d/93d3f/c3Nz/29vb/9nZ2f/h4eH/xcXF/zk5Of8nJyf/Hx8f/yIiIv+2trb/6urq/+np6f/c3Nz/KCgo/zo6Ov/T09P/1NTU/9fX1//a2tr/3Nzc/9zc
3P/Z2dn/19fX/9fX1//X19f/2NjY/9fX1//V1dX/2dnZ/9vb2//Z2dn/2tra/9zc3P/b29v/3d3d/97e3v/e3t7/3t7e/97e3v/f39//4eHh/+Li4v/k5OT/
5ubm/+fn5//o6Oj/6enp/+vr6//r6+v/6urq/+rq6v/r6+v/6enp/+np6f/o6Oj/5+fn/+fn5//n5+f/6Ojo/+fn5//m5ub/5+fn/+np6f/p6en/6enp/+jo
6P/o6Oj/5OTk//f39/+0tLT/UlJS//Dw8P/Dw8P/NDQ0/yIiIv8aGhr/GRkZ/xcXF/8VFRX/GBgY/x0dHf8XFxf/Hx8f/1NTU/9ERET/Jycn/y4uLv89PT3/
2dnZ/+Xl5f/h4eH/4uLi/+Hh4f/h4eH/3t7e/9vb2//c3Nz/2dnZ/9XV1f/j4+P/dXV1/yUlJf8mJib/Gxsb/y0tLf/Dw8P/5+fn/+np6f+9vb3/ERER/1JS
Uv/j4+P/29vb/+Dg4P/d3d3/3Nzc/9bW1v/U1NT/1dXV/9fX1//X19f/2dnZ/93d3f/Y2Nj/1NTU/9TU1P/V1dX/1tbW/9fX1//X19f/3d3d/93d3f/d3d3/
3Nzc/93d3f/e3t7/3t7e/93d3f/d3d3/3t7e/9/f3//g4OD/4ODg/+Li4v/k5OT/5ubm/+jo6P/p6en/6+vr/+rq6v/r6+v/7Ozs/+zs7P/t7e3/7e3t/+3t
7f/s7Oz/7Ozs/+3t7f/t7e3/7+/v//Dw8P/x8fH/+fn5/9PT0/9SUlL/UFBQ//Pz8//Ly8v/JiYm/ycnJ/8bGxv/FBQU/xYWFv8WFhb/FxcX/xQUFP8ZGRn/
JCQk/ykpKf8wMDD/IiIi/xcXF/8/Pz//2dnZ/97e3v/d3d3/4ODg/+Hh4f/e3t7/39/f/93d3f/a2tr/2NjY/+Dg4P/Ly8v/MzMz/yUlJf8cHBz/IiIi/yEh
If8yMjL/ubm5//T09P+QkJD/BQUF/2xsbP/p6en/2NjY/9nZ2f/U1NT/0dHR/9PT0//T09P/0tLS/9HR0f/R0dH/0tLS/9jY2P/Y2Nj/1tbW/9LS0v/R0dH/
0dHR/9TU1P/W1tb/3d3d/97e3v/c3Nz/3Nzc/9zc3P/c3Nz/3d3d/93d3f/e3t7/3t7e/97e3v/e3t7/3d3d/93d3f/f39//39/f/9/f3//f39//4ODg/+Pj
4//j4+P/5eXl/+fn5//p6en/6urq/+zs7P/t7e3/7u7u/+/v7//v7+//8PDw//Hx8f/w8PD//////7i4uP8jIyP/MTEx/5SUlP+0tLT/Gxsb/yAgIP8XFxf/
FhYW/xUVFf8UFBT/FRUV/xYWFv8VFRX/FRUV/xISEv8TExP/Gxsb/xEREf9eXl7/4uLi/9bW1v/Y2Nj/3d3d/9/f3//a2tr/29vb/9/f3//d3d3/2tra/+3t
7f+Li4v/Gxsb/yIiIv8bGxv/JSUl/ygoKP8iIiL/JiYm/8DAwP9xcXH/AQEB/4GBgf/g4OD/0dHR/9fX1//X19f/1dXV/9XV1f/X19f/1dXV/9PT0//T09P/
09PT/9PT0//Q0ND/0dHR/9PT0//R0dH/0dHR/9PT0//T09P/3Nzc/93d3f/d3d3/3d3d/93d3f/d3d3/3d3d/97e3v/d3d3/3d3d/93d3f/e3t7/39/f/97e
3v/e3t7/39/f/97e3v/e3t7/3d3d/93d3f/c3Nz/3d3d/97e3v/f39//4ODg/+Li4v/l5eX/5ubm/+np6f/r6+v/7Ozs/+7u7v/t7e3/+/v7/7y8vP8XFxf/
MjIy/21tbf+kpKT/MDAw/yAgIP8bGxv/FxcX/xYWFv8VFRX/FBQU/xcXF/8XFxf/FBQU/xYWFv8aGhr/Hh4e/xISEv+enp7/8/Pz/+Hh4f/l5eX/5eXl/+Li
4v/h4eH/2tra/9bW1v/i4uL/7Ozs/9/f3/89PT3/JSUl/x0dHf8cHBz/ISEh/yEhIf8pKSn/HR0d/y0tLf8zMzP/Dg4O/5SUlP/e3t7/1tbW/9nZ2f/Y2Nj/
1dXV/9PT0//S0tL/09PT/9bW1v/Z2dn/2dnZ/9fX1//U1NT/1dXV/9PT0//S0tL/0dHR/9HR0f/Q0ND/3d3d/97e3v/d3d3/3t7e/93d3f/e3t7/39/f/97e
3v/d3d3/3t7e/93d3f/e3t7/39/f/9/f3//g4OD/4eHh/+Hh4f/i4uL/4uLi/+Dg4P/h4eH/4eHh/+Hh4f/g4OD/39/f/9/f3//g4OD/4eHh/+Li4v/k5OT/
5ubm/+np6f/p6en/8/Pz/39/f/8gICD/FxcX/6CgoP/19fX/SUlJ/xoaGv8eHh7/Ghoa/xoaGv8YGBj/FRUV/xQUFP8VFRX/FBQU/xQUFP8QEBD/BgYG/y8v
L//j4+P/8fHx/+zs7P/u7u7/7u7u/+zs7P/r6+v/5ubm/+Li4v/o6Oj/+fn5/6Ghof8hISH/JSUl/y4uLv8oKCj/ICAg/yAgIP8iIiL/JiYm/x8fH/8WFhb/
GBgY/7Kysv/h4eH/2tra/9vb2//a2tr/2dnZ/9jY2P/X19f/2NjY/9ra2v/a2tr/2tra/9nZ2f/X19f/19fX/9fX1//X19f/19fX/9bW1v/V1dX/4ODg/+Dg
4P/f39//4ODg/9/f3//f39//39/f/9/f3//f39//39/f/9/f3//e3t7/39/f/9/f3//g4OD/4eHh/+Li4v/i4uL/4uLi/+Pj4//l5eX/6Ojo/+vr6//t7e3/
6+vr/+vr6//r6+v/7Ozs/+vr6//r6+v/6+vr/+rq6v/z8/P/zs7O/0hISP8pKSn/GBgY/ygoKP/a2tr/V1dX/xISEv8cHBz/Gxsb/x0dHf8bGxv/GBgY/xYW
Fv8VFRX/FhYW/w8PD/9qamr/sbGx/8PDw//u7u7/6Ojo/+np6f/q6ur/6urq/+rq6v/p6en/6enp/+np6f/o6Oj/6urq/1BQUP8lJSX/ICAg/0ZGRv8eHh7/
ERER/yAgIP8nJyf/ISEh/xkZGf8XFxf/Kysr/9fX1//n5+f/4eHh/+Hh4f/g4OD/39/f/9/f3//h4eH/4+Pj/+Pj4//i4uL/4ODg/9/f3//c3Nz/29vb/9ra
2v/Y2Nj/2NjY/9jY2P/W1tb/4ODg/+Dg4P/g4OD/4eHh/+Li4v/h4eH/4ODg/+Hh4f/h4eH/4eHh/+Hh4f/g4OD/4eHh/+Hh4f/g4OD/4eHh/+Li4v/i4uL/
4uLi/+Pj4//k5OT/5OTk/+Tk5P/m5ub/6Ojo/+vr6//t7e3/7u7u/+7u7v/u7u7/7u7u/+np6f/4+Pj/iYmJ/yQkJP8sLCz/ICAg/xAQEP9gYGD/SUlJ/xAQ
EP8XFxf/Ghoa/yAgIP8fHx//Gxsb/xgYGP8YGBj/Ghoa/xUVFf+JiYn//////+zs7P/m5ub/6Ojo/+jo6P/n5+f/5+fn/+fn5//n5+f/5ubm/+Xl5f/09PT/
rKys/xsbG/8oKCj/HBwc/yQkJP9iYmL/V1dX/xwcHP8bGxv/IyMj/xkZGf8PDw//RkZG/+bm5v/h4eH/4uLi/+Li4v/j4+P/5OTk/+Tk5P/l5eX/6Ojo/+jo
6P/m5ub/5eXl/+Tk5P/i4uL/4ODg/97e3v/b29v/2tra/9jY2P/Y2Nj/3t7e/9/f3//f39//4ODg/+Hh4f/h4eH/4uLi/+Li4v/i4uL/4uLi/+Li4v/h4eH/
4uLi/+Li4v/h4eH/4eHh/+Li4v/i4uL/4uLi/+Li4v/j4+P/4+Pj/+Tk5P/k5OT/4+Pj/+Pj4//l5eX/5+fn/+jo6P/p6en/6enp/+Xl5f/19fX/mpqa/yEh
If8oKCj/ICAg/xkZGf8UFBT/Hh4e/xcXF/8YGBj/Gxsb/yMjI/8iIiL/Hx8f/xwcHP8bGxv/ICAg/yIiIv9mZmb/5+fn/+Hh4f/k5OT/5OTk/+Xl5f/l5eX/
5eXl/+Xl5f/l5eX/5+fn/+jo6P/z8/P/W1tb/x0dHf8mJib/Gxsb/yUlJf/CwsL//////6+vr/8hISH/ERER/xYWFv8ODg7/Y2Nj//Dw8P/g4OD/4+Pj/+Tk
5P/k5OT/5OTk/+Xl5f/l5eX/5ubm/+fn5//n5+f/5+fn/+jo6P/n5+f/5ubm/+Xl5f/j4+P/4eHh/+Hh4f/g4OD/3d3d/93d3f/d3d3/3d3d/9/f3//f39//
4ODg/+Dg4P/h4eH/4uLi/+Li4v/i4uL/4eHh/+Hh4f/i4uL/4eHh/+Hh4f/i4uL/4+Pj/+Tk5P/j4+P/5eXl/+bm5v/l5eX/5+fn/+jo6P/p6en/6+vr/+vr
6//s7Oz/7Ozs/+rq6v/5+fn/lZWV/yYmJv8rKyv/ICAg/xsbG/8cHBz/ERER/xISEv8GBgb/CgoK/yAgIP8mJib/JiYm/yQkJP8jIyP/KCgo/zAwMP9LS0v/
1NTU/+3t7f/o6Oj/6urq/+vr6//s7Oz/7e3t/+zs7P/s7Oz/6urq//X19f/FxcX/IiIi/yQkJP8dHR3/FRUV/zAwMP9qamr/6+vr//z8/P/Hx8f/UFBQ/zY2
Nv8LCwv/i4uL//r6+v/o6Oj/6+vr/+vr6//q6ur/6enp/+jo6P/m5ub/5eXl/+Tk5P/k5OT/5OTk/+bm5v/m5ub/5ubm/+bm5v/l5eX/5eXl/+Xl5f/m5ub/
3d3d/93d3f/d3d3/3t7e/97e3v/e3t7/3t7e/9/f3//f39//4ODg/+Dg4P/f39//39/f/9/f3//g4OD/4ODg/+Hh4f/h4eH/4uLi/+Pj4//k5OT/5ubm/+fn
5//l5eX/5ubm/+bm5v/p6en/6+vr/+zs7P/u7u7/7+/v//Dw8P/4+Pj/gICA/ykpKf8qKir/IiIi/yAgIP8SEhL/lZWV/66urv9bW1v/aGho/y8vL/8xMTH/
NTU1/zExMf8uLi7/Ly8v/zg4OP8/Pz//qamp//v7+//w8PD/8/Pz//Pz8//09PT/9fX1//T09P/09PT/8PDw//////94eHj/Ghoa/ycnJ/8dHR3/FhYW/zIy
Mv9/f3//8vLy/+vr6//19fX//////3h4eP8EBAT/t7e3//X19f/o6Oj/6+vr/+rq6v/r6+v/6+vr/+vr6//q6ur/6urq/+np6f/n5+f/5+fn/+fn5//m5ub/
6Ojo/+fn5//l5eX/5+fn/+bm5v/j4+P/2tra/9nZ2f/Z2dn/3Nzc/93d3f/d3d3/39/f/+Dg4P/g4OD/4ODg/9/f3//e3t7/39/f/9/f3//f39//4ODg/+Hh
4f/h4eH/4eHh/+Li4v/i4uL/4uLi/+Li4v/j4+P/5eXl/+bm5v/l5eX/5+fn/+np6f/q6ur/6+vr/+np6f/7+/v/ioqK/yYmJv8qKir/JiYm/xMTE/91dXX/
///////////t7e3/w8PD/z4+Pv8oKCj/JCQk/yoqKv8zMzP/Ojo6/0ZGRv9GRkb/dHR0/+/v7//x8fH/7e3t//Ly8v/y8vL/9PT0//Hx8f/u7u7//f39/97e
3v8tLS3/JSUl/yIiIv8aGhr/GRkZ/zs7O//FxcX//////+/v7//u7u7//f39/2BgYP8SEhL/1dXV//X19f/q6ur/5+fn/+rq6v/q6ur/6urq/+rq6v/r6+v/
7e3t/+vr6//r6+v/5ubm/+bm5v/q6ur/6urq/+np6f/p6en/5OTk/9ra2v/V1dX/2dnZ/9nZ2f/Y2Nj/2tra/9nZ2f/W1tb/2tra/97e3v/b29v/3t7e/+Hh
4f/j4+P/4uLi/+Dg4P/h4eH/4uLi/+Li4v/h4eH/4uLi/+Dg4P/i4uL/4uLi/+Pj4//k5OT/4+Pj/+Xl5f/l5eX/5+fn/+jo6P/p6en/6Ojo//Hx8f/Ly8v/
UVFR/zExMf8kJCT/KSkp/yIiIv9GRkb/YGBg/1lZWf9CQkL/JiYm/x0dHf8YGBj/FhYW/xcXF/8aGhr/JSUl/zExMf80NDT/Q0ND/5+fn///////+/v7/+7u
7v/x8fH/8PDw//r6+v//////6+vr/1JSUv8YGBj/IiIi/xsbG/8bGxv/Hh4e/0BAQP+Dg4P/29vb//b29v/u7u7/+vr6/1NTU/8kJCT/6Ojo//f39//w8PD/
6urq//j4+P/19fX/8vLy//Ly8v/v7+//6+vr/+zs7P/s7Oz/6Ojo/+rq6v/m5ub/7e3t/+zs7P/u7u7/6Ojo/+np6f/l5eX/oaGh/5mZmf+ioqL/paWl/7q6
uv/ExMT/ycnJ/83Nzf/Q0ND/yMjI/8zMzP/IyMj/0dHR/9vb2//a2tr/29vb/93d3f/h4eH/5OTk/+Tk5P/i4uL/4+Pj/+Tk5P/k5OT/5eXl/+fn5//n5+f/
5+fn/+fn5//p6en/7Ozs/+/v7/9SUlL/LS0t/1lZWf8ZGRn/Gxsb/xoaGv8SEhL/JSUl/y8vL/8qKir/Ghoa/xkZGf8bGxv/HBwc/xkZGf8XFxf/FRUV/xAQ
EP8RERH/FxcX/x8fH/9eXl7/vb29///////x8fH/9vb2/8LCwv+EhIT/QkJC/xQUFP8XFxf/Ghoa/xsbG/8eHh7/Kioq/zAwMP8+Pj7/fHx8//b29v/y8vL/
/Pz8/zs7O/9fX1///////+3t7f/Y2Nj/vb29/8jIyP/X19f/5OTk/+Hh4f/X19f/5ubm/+3t7f/29vb/8/Pz/9DQ0P+enp7/qqqq/87Ozv/Ly8v/yMjI/8DA
wP+mpqb/jo6O/3Z2dv9mZmb/Y2Nj/2xsbP+AgID/e3t7/4SEhP+AgID/ioqK/5aWlv+pqan/uLi4/8nJyf/Hx8f/ycnJ/8jIyP/Hx8f/ycnJ/7y8vP+srKz/
ycnJ/9nZ2f/W1tb/19fX/9vb2//d3d3/5OTk/+rq6v/g4OD/5eXl/6Wlpf83Nzf/ZmZm/z4+Pv8UFBT/GRkZ/xoaGv8kJCT/KCgo/ykpKf8aGhr/Gxsb/xwc
HP8bGxv/JSUl/y8vL/8nJyf/Ghoa/xYWFv8TExP/FxcX/xkZGf8RERH/HBwc/46Ojv/u7u7//////0hISP8AAAD/EBAQ/x0dHf8aGhr/FBQU/xcXF/8cHBz/
Ly8v/zIyMv9CQkL/QUFB/8rKyv/4+Pj/y8vL/yYmJv9tbW3/sLCw/5eXl/+Li4v/hoaG/4eHh/+IiIj/i4uL/4WFhf+CgoL/iYmJ/5KSkv+lpaX/lZWV/3Nz
c/9tbW3/ampq/25ubv91dXX/ampq/2JiYv9hYWH/u7u7/5qamv+EhIT/i4uL/4+Pj/9zc3P/b29v/3R0dP+NjY3/nJyc/4SEhP+Xl5f/np6e/3Z2dv+VlZX/
p6en/8DAwP/Dw8P/q6ur/6ampv+oqKj/s7Oz/8LCwv/ExMT/xMTE/7+/v//CwsL/vr6+/7i4uP+wsLD/p6en/1paWv9mZmb/RUVF/yMjI/8XFxf/FBQU/x0d
Hf8iIiL/HBwc/xQUFP8cHBz/IiIi/yEhIf8cHBz/Gxsb/zY2Nv8+Pj7/KCgo/xwcHP8YGBj/FxcX/xoaGv8jIyP/HBwc/w8PD/9DQ0P/mpqa/0JCQv8gICD/
Ghoa/yQkJP9DQ0P/ISEh/xYWFv8cHBz/KCgo/zU1Nf9ERET/RUVF/46Ojv+pqan/gICA/x8fH/98fHz/kZGR/4aGhv95eXn/dHR0/319ff9ycnL/dHR0/3V1
df91dXX/cnJy/21tbf9vb2//aGho/2lpaf9lZWX/ZmZm/3Nzc/9xcXH/a2tr/2hoaP9qamr/dXV1/19fX/+Dg4P/lJSU/3p6ev9/f3//hYWF/3Z2dv+AgID/
jY2N/4CAgP+EhIT/mJiY/4WFhf9gYGD/fn5+/5qamv+wsLD/m5ub/6ioqP/CwsL/oKCg/7a2tv+srKz/srKy/8DAwP/CwsL/uLi4/7W1tf/CwsL/a2tr/1tb
W/9HR0f/ISEh/yAgIP8VFRX/ExMT/xYWFv8eHh7/FhYW/xQUFP8YGBj/Gxsb/x4eHv8fHx//GBgY/yUlJf89PT3/JSUl/x0dHf8aGhr/GBgY/xoaGv8wMDD/
Kysr/yIiIv8UFBT/FhYW/0FBQf9UVFT/Nzc3/yIiIv8hISH/LS0t/yEhIf8eHh7/Kioq/zg4OP8+Pj7/UlJS/42Njf+Tk5P/bW1t/yoqKv98fHz/cXFx/1hY
WP9KSkr/QkJC/z4+Pv9OTk7/V1dX/1xcXP9bW1v/Wlpa/1lZWf9cXFz/XV1d/2BgYP9fX1//X19f/2BgYP9gYGD/Y2Nj/2NjY/9aWlr/i4uL/1RUVP99fX3/
n5+f/6Ghof9+fn7/nJyc/3p6ev88PDz/QkJC/3x8fP+MjIz/gYGB/1lZWf9JSUn/Tk5O/zs7O/9nZ2f/fX19/42Njf+1tbX/tLS0/8LCwv+xsbH/tbW1/7q6
uv+fn5//nJyc/52dnf+Hh4f/SEhI/0dHR/8fHx//HBwc/xkZGf8UFBT/FBQU/xUVFf8dHR3/FxcX/xQUFP8VFRX/FhYW/xYWFv8fHx//KSkp/yAgIP8sLCz/
NjY2/xoaGv8dHR3/FxcX/xQUFP8dHR3/Li4u/y0tLf8tLS3/HBwc/yEhIf8vLy//Ly8v/zExMf8RERH/FBQU/yMjI/8dHR3/LS0t/zU1Nf85OTn/Tk5O/3Jy
cv9xcXH/SkpK/zExMf9TU1P/PT09/05OTv9RUVH/SEhI/0lJSf9NTU3/Tk5O/01NTf9KSkr/SEhI/0VFRf9HR0f/R0dH/0lJSf9KSkr/T09P/1dXV/9TU1P/
TExM/0RERP9CQkL/pKSk/4qKiv9mZmb/a2tr/2pqav9ZWVn/XV1d/0JCQv9MTEz/b29v/29vb/+ampr/pKSk/3d3d/9YWFj/UlJS/6Wlpf+qqqr/iYmJ/5eX
l/+FhYX/np6e/5WVlf98fHz/jIyM/5mZmf+EhIT/dHR0/3t7e/84ODj/Pj4+/yMjI/8YGBj/GBgY/xcXF/8VFRX/FBQU/xYWFv8ZGRn/FhYW/xUVFf8WFhb/
FxcX/w4ODv8VFRX/JiYm/x4eHv8aGhr/LCws/yYmJv8YGBj/Hx8f/xkZGf8TExP/ICAg/yQkJP8yMjL/KCgo/yEhIf8jIyP/KCgo/yoqKv8SEhL/W1tb/25u
bv8gICD/NTU1/zc3N/82Njb/W1tb/1paWv9MTEz/NDQ0/zs7O/9BQUH/ODg4/0pKSv9GRkb/PDw8/z4+Pv9ISEj/TU1N/01NTf9RUVH/SkpK/0ZGRv9JSUn/
SkpK/0pKSv9PT0//U1NT/0pKSv8+Pj7/QUFB/0VFRf9LS0v/k5OT/319ff9jY2P/a2tr/2ZmZv9TU1P/VlZW/1VVVf9kZGT/SkpK/1hYWP+Kior/ioqK/15e
Xv9UVFT/ZGRk/4yMjP9zc3P/hoaG/7e3t/+NjY3/cXFx/3x8fP9DQ0P/JiYm/zQ0NP9OTk7/WVlZ/0VFRf8wMDD/NDQ0/xgYGP8YGBj/FxcX/xUVFf8UFBT/
FRUV/xQUFP8VFRX/GRkZ/xgYGP8KCgr/Tk5O/05OTv9dXV3/jY2N/4aGhv8vLy//JSUl/zc3N/8WFhb/DAwM/xYWFv8XFxf/FBQU/xsbG/8sLCz/LS0t/yMj
I/8cHBz/KSkp/x0dHf8mJib/YmJi/1lZWf8lJSX/MzMz/zo6Ov9RUVH/RkZG/0ZGRv9ZWVn/Ojo6/0BAQP9GRkb/QUFB/zs7O/83Nzf/NDQ0/zg4OP9FRUX/
SkpK/0ZGRv9NTU3/UFBQ/0pKSv9MTEz/UlJS/1RUVP9JSUn/Pz8//zc3N/8+Pj7/RUVF/0tLS/9QUFD/OTk5/3BwcP+BgYH/XV1d/4eHh/92dnb/gYGB/2dn
Z/9XV1f/QkJC/z4+Pv9MTEz/Q0ND/0BAQP9sbGz/W1tb/zU1Nf9ubm7/dHR0/1JSUv9ubm7/SUlJ/2BgYP+EhIT/QEBA/zg4OP9sbGz/Tk5O/y4uLv9GRkb/
Jycn/xgYGP8XFxf/FhYW/xQUFP8UFBT/FRUV/xQUFP8UFBT/FhYW/xsbG/8NDQ3/YWFh/7S0tP+urq7/jY2N/0BAQP+QkJD/enp6/4qKiv91dXX/U1NT/0BA
QP8ZGRn/Hh4e/xUVFf8gICD/MDAw/yUlJf8jIyP/IyMj/xcXF/8mJib/bW1t/4mJif8mJib/Kioq/y0tLf84ODj/VFRU/3Nzc/9ycnL/SUlJ/1lZWf9NTU3/
RkZG/0lJSf9CQkL/NjY2/zo6Ov9JSUn/SUlJ/0RERP9FRUX/TExM/1NTU/9PT0//SUlJ/0BAQP9AQED/OTk5/zY2Nv9AQED/RERE/0xMTP9MTEz/YWFh/2xs
bP+ampr/mJiY/4iIiP+IiIj/fHx8/0FBQf9ERET/NDQ0/zIyMv9YWFj/cHBw/0pKSv9HR0f/RkZG/1NTU/9hYWH/Z2dn/2xsbP+2trb/xcXF/29vb/9ra2v/
bW1t/3h4eP9YWFj/Ojo6/2FhYf9FRUX/HBwc/xoaGv8ZGRn/FxcX/xQUFP8UFBT/FhYW/xQUFP8UFBT/FBQU/xgYGP8PDw//eXl5/zo6Ov+RkZH/hoaG/yUl
Jf+ampr/pKSk/1RUVP+Pj4//k5OT/3Jycv8iIiL/aWlp/2NjY/8yMjL/Hh4e/ygoKP8hISH/HR0d/xUVFf8rKyv/RkZG/0JCQv8jIyP/MDAw/y8vL/8sLCz/
aWlp/1JSUv9paWn/Q0ND/3Fxcf9sbGz/VVVV/1JSUv9ISEj/SEhI/0VFRf9ISEj/SUlJ/0pKSv9CQkL/TU1N/05OTv9GRkb/RUVF/z09Pf9AQED/SUlJ/zc3
N/87Ozv/RERE/0xMTP9FRUX/e3t7/1BQUP9gYGD/ODg4/0FBQf9DQ0P/VVVV/1VVVf9nZ2f/UVFR/y8vL/+Li4v/o6Oj/1RUVP9YWFj/SUlJ/1ZWVv9cXFz/
XFxc/2ZmZv9eXl7/RERE/3V1df9dXV3/Ojo6/2dnZ/9DQ0P/WFhY/z4+Pv8fHx//HBwc/xoaGv8ZGRn/FhYW/xQUFP8UFBT/GBgY/xUVFf8UFBT/FxcX/xYW
Fv8ODg7/aWlp/zIyMv+AgID/hYWF/1RUVP9oaGj/kJCQ/01NTf+Kior/vb29/2BgYP8FBQX/mZmZ/6Ghof8VFRX/GBgY/yYmJv8dHR3/FhYW/xcXF/8nJyf/
Ojo6/z8/P/8iIiL/KCgo/zQ0NP84ODj/U1NT/zo6Ov9BQUH/MDAw/01NTf9QUFD/RkZG/0lJSf9AQED/TExM/05OTv9ISEj/SkpK/01NTf9LS0v/SUlJ/0xM
TP9MTEz/S0tL/0FBQf9ISEj/T09P/zg4OP84ODj/QUFB/0NDQ/9DQ0P/dnZ2/0VFRf81NTX/MDAw/0JCQv9lZWX/fX19/4SEhP9ERET/XFxc/zo6Ov9fX1//
bW1t/0xMTP9CQkL/Q0ND/0xMTP+dnZ3/oKCg/4mJif+QkJD/Pz8//0BAQP82Njb/RkZG/01NTf9QUFD/MDAw/xsbG/8dHR3/GRkZ/xgYGP8WFhb/FBQU/xQU
FP8UFBT/FRUV/xMTE/8WFhb/Gxsb/xkZGf8WFhb/FhYW/xkZGf8ZGRn/Ojo6/0VFRf88PDz/YWFh/2lpaf+SkpL/dnZ2/3d3d/8bGxv/d3d3/319ff8jIyP/
Dw8P/xwcHP8bGxv/FBQU/xkZGf8gICD/NDQ0/1VVVf8oKCj/ICAg/zU1Nf9AQED/T09P/2RkZP9NTU3/Jycn/z8/P/9NTU3/Tk5O/0lJSf9PT0//RkZG/0ZG
Rv9RUVH/UFBQ/0pKSv9OTk7/T09P/1NTU/87Ozv/RUVF/z8/P/9BQUH/TU1N/zw8PP83Nzf/PDw8/zk5Of9CQkL/TExM/15eXv8yMjL/MTEx/1lZWf+JiYn/
fX19/2BgYP8/Pz//eHh4/35+fv9ycnL/dnZ2/4mJif9QUFD/NTU1/z8/P/9QUFD/hoaG/2hoaP93d3f/hISE/ywsLP82Njb/Tk5O/0xMTP8yMjL/GRkZ/xoa
Gv8XFxf/GBgY/xQUFP8MDAz/KCgo/xsbG/8SEhL/FBQU/xQUFP8YGBj/Gxsb/xsbG/8ZGRn/GRkZ/xcXF/8WFhb/FxcX/w0NDf8SEhL/Dw8P/xwcHP8jIyP/
Kysr/zc3N/8lJSX/SUlJ/1ZWVv8gICD/ERER/xYWFv8ZGRn/FRUV/xgYGP8aGhr/LS0t/11dXf8mJib/Hh4e/zU1Nf83Nzf/T09P/2JiYv9HR0f/Ly8v/0RE
RP89PT3/Y2Nj/0dHR/9ISEj/SEhI/1ZWVv9nZ2f/bm5u/1dXV/9BQUH/Ozs7/0JCQv9GRkb/VlZW/z4+Pv9LS0v/QUFB/0BAQP82Njb/Nzc3/zk5Of85OTn/
eHh4/19fX/8tLS3/ISEh/zY2Nv+pqan/oKCg/7e3t/+kpKT/m5ub/29vb/9bW1v/g4OD/9fX1/+Kior/Kysr/y8vL/8rKyv/mZmZ/1VVVf8WFhb/JiYm/zY2
Nv9DQ0P/MzMz/yYmJv8WFhb/FhYW/xUVFf8XFxf/FBQU/xgYGP9GRkb/UFBQ/xkZGf8TExP/FBQU/xUVFf8UFBT/DAwM/wsLC/8MDAz/DAwM/wsLC/8ODg7/
FhYW/xcXF/8VFRX/Ghoa/xISEv8TExP/ERER/w8PD/8TExP/ERER/xcXF/8TExP/FhYW/xUVFf8VFRX/FBQU/xcXF/8bGxv/IiIi/3p6ev80NDT/Ghoa/ygo
KP9TU1P/qKio/46Ojv83Nzf/ZGRk/3Nzc/9dXV3/XFxc/1NTU/9UVFT/Xl5e/2dnZ/9mZmb/a2tr/1JSUv9AQED/Ojo6/zIyMv8+Pj7/Pj4+/zg4OP8+Pj7/
QEBA/z09Pf8/Pz//QkJC/0JCQv8/Pz//VFRU/zo6Ov87Ozv/Li4u/zw8PP9vb2//lJSU/56env+UlJT/c3Nz/2dnZ/9xcXH/eHh4/2hoaP9cXFz/Ozs7/0hI
SP8lJSX/ampq/5SUlP9kZGT/NDQ0/4GBgf84ODj/ExMT/xYWFv8VFRX/FRUV/xcXF/8PDw//ExMT/1FRUf9WVlb/MzMz/xUVFf8UFBT/FRUV/xQUFP8fHx//
ZWVl/2FhYf9UVFT/Tk5O/z8/P/82Njb/ODg4/ykpKf8QEBD/FRUV/xMTE/8MDAz/EBAQ/xMTE/8UFBT/FhYW/xYWFv8XFxf/FhYW/xYWFv8UFBT/FRUV/xkZ
Gf8aGhr/LCws/2pqav8kJCT/IiIi/yYmJv9lZWX/wsLC/6ampv85OTn/c3Nz/2VlZf9oaGj/e3t7/46Ojv9ra2v/fHx8/2ZmZv9/f3//UFBQ/0ZGRv9OTk7/
TExM/zk5Of8mJib/PT09/2RkZP9GRkb/SUlJ/0VFRf9NTU3/T09P/0xMTP9NTU3/KSkp/y4uLv8uLi7/KSkp/0FBQf8/Pz//PT09/01NTf9mZmb/i4uL/4WF
hf99fX3/o6Oj/3Z2dv9aWlr/UFBQ/01NTf8yMjL/Ojo6/2RkZP+AgID/qKio/3R0dP8QEBD/FhYW/xUVFf8VFRX/GBgY/w0NDf8rKyv/nJyc/5OTk/+Kior/
MjIy/w0NDf8WFhb/GBgY/wsLC/9RUVH/2NjY/8DAwP++vr7/xcXF/7Kysv++vr7/2dnZ/8bGxv+Ojo7/Kysr/yEhIf9BQUH/LCws/x4eHv8TExP/DQ0N/wsL
C/8JCQn/DQ0N/xEREf8TExP/FRUV/xoaGv8eHh7/MDAw/0xMTP8eHh7/JCQk/ygoKP9TU1P/rKys/3BwcP9CQkL/dHR0/zIyMv84ODj/YWFh/4mJif9ubm7/
XV1d/2JiYv+FhYX/TU1N/zg4OP9BQUH/SkpK/0RERP9KSkr/SUlJ/0lJSf9DQ0P/RUVF/0FBQf8+Pj7/MjIy/zw8PP9DQ0P/XFxc/zc3N/8+Pj7/b29v/2Ji
Yv9DQ0P/b29v/319ff9/f3//pqam/3t7e/9paWn/dnZ2/6Wlpf+cnJz/c3Nz/5WVlf+dnZ3/iYmJ/1VVVf+IiIj/vLy8/zk5Of8VFRX/FhYW/xUVFf8YGBj/
DQ0N/ysrK/+8vLz/gICA/3BwcP9dXV3/QEBA/w4ODv8WFhb/GBgY/woKCv9iYmL/09PT/7CwsP+zs7P/yMjI/7S0tP/BwcH/4eHh/93d3f/Hx8f/NDQ0/3Jy
cv/Dw8P/paWl/6SkpP+Tk5P/g4OD/3d3d/9sbGz/RUVF/zY2Nv8hISH/ExMT/xsbG/8gICD/ODg4/0pKSv8dHR3/Jycn/y8vL/9FRUX/VVVV/yYmJv9cXFz/
Q0ND/zk5Of85OTn/Ozs7/1BQUP9MTEz/Nzc3/zExMf9VVVX/X19f/yMjI/80NDT/QUFB/0BAQP9zc3P/fX19/1dXV/9KSkr/TExM/0ZGRv8/Pz//RkZG/z09
Pf8zMzP/wMDA/66urv90dHT/dHR0/4eHh/+Dg4P/cnJy/4GBgf+Tk5P/jo6O/2tra/9XV1f/QEBA/zIyMv9UVFT/ZWVl/5eXl/+hoaH/mpqa/21tbf8zMzP/
enp6/yMjI/8JCQn/GRkZ/xgYGP8MDAz/ICAg/5OTk/+RkZH/Gxsb/yIiIv81NTX/JiYm/xEREf8VFRX/GBgY/w4ODv9AQED/zMzM/8XFxf+Li4v/aWlp/29v
b/+Dg4P/q6ur/8zMzP+np6f/HBwc/5aWlv+9vb3/pqam/7q6uv+4uLj/vLy8/7i4uP/AwMD/ZWVl/z8/P/8lJSX/EhIS/xkZGf8fHx//MDAw/0ZGRv8hISH/
KSkp/y8vL/87Ozv/SkpK/yAgIP80NDT/Li4u/z09Pf8+Pj7/NTU1/zExMf9ERET/OTk5/ygoKP9TU1P/X19f/1tbW/89PT3/NjY2/zMzM/9zc3P/m5ub/1pa
Wv85OTn/OTk5/0VFRf9PT0//Xl5e/0xMTP9ISEj/tLS0/3t7e/9CQkL/Kysr/05OTv9WVlb/bGxs/09PT/84ODj/SEhI/y4uLv8oKCj/Ozs7/0JCQv9oaGj/
fn5+/5ycnP+pqan/sbGx/5qamv9DQ0P/TU1N/19fX/82Njb/CQkJ/wkJCf80NDT/lZWV/5aWlv+cnJz/Xl5e/3h4eP+pqan/SkpK/woKCv8WFhb/FBQU/xYW
Fv8JCQn/RkZG/9PT0/9iYmL/AAAA/xAQEP8EBAT/NTU1/7q6uv8nJyf/BwcH/4mJif/MzMz/mpqa/5KSkv+enp7/rKys/6Ojo/+np6f/Pj4+/yIiIv8oKCj/
EhIS/xcXF/8cHBz/IiIi/zg4OP8uLi7/Kysr/zMzM/89PT3/KSkp/zAwMP9DQ0P/Nzc3/zw8PP82Njb/Ly8v/zU1Nf87Ozv/T09P/zk5Of9BQUH/QkJC/2xs
bP9eXl7/Nzc3/0VFRf9ERET/SUlJ/3l5ef9qamr/T09P/zc3N/8+Pj7/QUFB/0NDQ/87Ozv/iIiI/2NjY/8uLi7/JiYm/x8fH/8lJSX/Kioq/zU1Nf9UVFT/
W1tb/11dXf+JiYn/mZmZ/6+vr//ExMT/u7u7/6Ojo/+ZmZn/qamp/6mpqf97e3v/eHh4/7CwsP/Jycn/n5+f/3Jycv+lpaX/l5eX/3x8fP+ioqL/jIyM/5+f
n/+8vLz/NTU1/w0NDf8WFhb/FBQU/xQUFP8XFxf/BAQE/1ZWVv9eXl7/DQ0N/x0dHf8MDAz/Q0ND//Dw8P90dHT/BQUF/ycnJ/+wsLD/k5OT/wsLC/8aGhr/
FxcX/2hoaP9zc3P/EhIS/yAgIP8fHx//ExMT/xUVFf8XFxf/Hh4e/y8vL/83Nzf/MjIy/zY2Nv8zMzP/ICAg/09PT/89PT3/MjIy/y4uLv8xMTH/Kysr/ycn
J/9NTU3/T09P/zMzM/8cHBz/FhYW/yMjI/8wMDD/Kioq/1JSUv9JSUn/MjIy/1JSUv9mZmb/XV1d/0ZGRv8yMjL/MTEx/zAwMP85OTn/QEBA/zExMf8qKir/
PT09/zw8PP9WVlb/bm5u/4mJif+xsbH/tbW1/7Gxsf+3t7f/zMzM/6CgoP+VlZX/wsLC/6Wlpf+QkJD/jY2N/46Ojv+QkJD/j4+P/5mZmf+zs7P/wcHB/7Gx
sf+VlZX/iIiI/6Ojo/+wsLD/iYmJ/5qamv+8vLz/Jycn/xAQEP8VFRX/FBQU/xQUFP8UFBT/FxcX/xAQEP8XFxf/FhYW/xUVFf8QEBD/np6e//T09P+Kior/
BwcH/xQUFP9CQkL/cXFx/wwMDP8XFxf/BAQE/4+Pj/+ZmZn/CgoK/xcXF/8XFxf/FBQU/xUVFf8VFRX/Ghoa/ygoKP85OTn/MjIy/zQ0NP8kJCT/KSkp/1BQ
UP8vLy//Kioq/yAgIP8lJSX/KSkp/ywsLP9wcHD/pqam/4eHh/9VVVX/X19f/2BgYP8uLi7/LCws/yEhIf8nJyf/JSUl/0ZGRv96enr/fn5+/2VlZf9LS0v/
NDQ0/0VFRf9WVlb/W1tb/2FhYf+MjIz/urq6/7Kysv+1tbX/r6+v/6ampv+QkJD/p6en/6ioqP+hoaH/z8/P/4SEhP+Ghob/rq6u/7Gxsf+kpKT/np6e/6Oj
o/+ampr/gICA/52dnf+pqan/n5+f/6ysrP+4uLj/kJCQ/3V1df+wsLD/kJCQ/6CgoP+Dg4P/FhYW/xMTE/8UFBT/FBQU/xQUFP8UFBT/FhYW/xcXF/8WFhb/
FxcX/woKCv9xcXH/0tLS/+Hh4f9KSkr/CgoK/xkZGf8YGBj/GBgY/xcXF/8MDAz/Nzc3/8jIyP+BgYH/QEBA/yUlJf8eHh7/Gxsb/xUVFf8VFRX/FRUV/xsb
G/8nJyf/Kysr/ygoKP8qKir/RUVF/01NTf87Ozv/NjY2/zw8PP82Njb/NTU1/zExMf9KSkr/n5+f/4WFhf9sbGz/gYGB/76+vv9wcHD/NjY2/0RERP8yMjL/
NDQ0/0JCQv9CQkL/VVVV/5CQkP+RkZH/hISE/52dnf+Li4v/rKys/6enp/+ioqL/ioqK/52dnf+fn5//hoaG/6SkpP+cnJz/kpKS/7Gxsf+rq6v/np6e/yws
LP87Ozv/Z2dn/6Ojo/+hoaH/q6ur/6Wlpf+Wlpb/gYGB/5OTk/+2trb/mZmZ/8fHx/+5ubn/XFxc/yMjI/9iYmL/d3d3/2BgYP8rKyv/FBQU/xQUFP8UFBT/
FBQU/xQUFP8UFBT/FRUV/xYWFv8ZGRn/CQkJ/1dXV/+vr6//xsbG/7+/v/8UFBT/FBQU/xQUFP8XFxf/FBQU/w8PD/8lJSX/rKys/7Kysv8+Pj7/RERE/zs7
O/8oKCj/Gxsb/xYWFv8UFBT/FRUV/xgYGP8bGxv/IiIi/yYmJv8yMjL/SEhI/0ZGRv9FRUX/RUVF/zw8PP85OTn/NjY2/ycnJ/8jIyP/NDQ0/1FRUf98fHz/
Wlpa/2lpaf9iYmL/JiYm/z8/P/9AQED/HR0d/1paWv+UlJT/j4+P/4CAgP9UVFT/YWFh/7Ozs/+8vLz/1NTU/7q6uv90dHT/UlJS/zU1Nf85OTn/i4uL/7i4
uP+NjY3/l5eX/6Ojo/+Kior/lJSU/y0tLf8mJib/JSUl/8DAwP/Ozs7/qqqq/319ff9paWn/cHBw/6Kiov/BwcH/l5eX/8/Pz/+Tk5P/Hx8f/zAwMP9FRUX/
X19f/3Fxcf80NDT/ExMT/xUVFf8UFBT/FBQU/xQUFP8UFBT/FBQU/xkZGf8ICAj/TExM/6+vr/+bm5v/zMzM/2JiYv8JCQn/FhYW/xQUFP8WFhb/Ghoa/wsL
C/+CgoL/5OTk/1NTU/8zMzP/Ozs7/zAwMP9xcXH/bm5u/ysrK/8SEhL/FhYW/xYWFv8YGBj/HBwc/ygoKP8+Pj7/RkZG/z4+Pv9AQED/Ozs7/zQ0NP81NTX/
MzMz/y0tLf8kJCT/Kioq/zk5Of9hYWH/h4eH/2lpaf8xMTH/IiIi/zY2Nv9bW1v/Ojo6/0BAQP85OTn/Q0ND/zQ0NP8YGBj/HR0d/0dHR/9dXV3/jIyM/5ub
m/9TU1P/Ozs7/zk5Of89PT3/kJCQ/3Fxcf9WVlb/d3d3/3Z2dv9WVlb/R0dH/0NDQ/82Njb/Q0ND/62trf+tra3/T09P/yQkJP8zMzP/RUVF/5eXl/+bm5v/
iIiI/9bW1v9/f3//FxcX/0RERP9QUFD/RUVF/1hYWP8zMzP/EhIS/xUVFf8UFBT/FBQU/xQUFP8UFBT/FxcX/wsLC/82Njb/wMDA/6urq/+jo6P/dHR0/xMT
E/8aGhr/FBQU/xQUFP8ZGRn/CwsL/3V1df/Hx8f/ra2t/xQUFP8/Pz//LS0t/zAwMP82Njb/SEhI/0JCQv8TExP/FhYW/xUVFf8WFhb/FxcX/ykpKf9BQUH/
Pz8//0JCQv9JSUn/Q0ND/zU1Nf87Ozv/QEBA/yUlJf8wMDD/Pj4+/zMzM/9FRUX/Xl5e/zw8PP85OTn/Kysr/yYmJv8bGxv/RkZG/2lpaf8hISH/Jycn/yAg
IP8fHx//KCgo/ycnJ/8hISH/QUFB/0FBQf9GRkb/RkZG/0NDQ/9LS0v/ZmZm/z09Pf88PDz/PT09/0ZGRv9OTk7/S0tL/0NDQ/84ODj/JiYm/z09Pf9cXFz/
RUVF/ysrK/8iIiL/ISEh/4qKiv9iYmL/TU1N/4eHh/+Ojo7/cnJy/05OTv9LS0v/NTU1/zQ0NP8sLCz/ERER/xQUFP8UFBT/FBQU/xQUFP8WFhb/Dw8P/yIi
Iv+tra3/xcXF/7y8vP97e3v/DQ0N/xcXF/8cHBz/FRUV/xcXF/8ICAj/SEhI/9zc3P/Pz8//RUVF/w8PD/8xMTH/RUVF/0xMTP88PDz/Ly8v/zs7O/8hISH/
FBQU/xcXF/8WFhb/FhYW/y0tLf9AQED/Pz8//0FBQf8/Pz//Q0ND/zg4OP8xMTH/ODg4/09PT/+RkZH/c3Nz/2hoaP9jY2P/VFRU/zU1Nf83Nzf/RkZG/4GB
gf+Kior/m5ub/3h4eP9VVVX/QUFB/zU1Nf8jIyP/Kioq/yoqKv8pKSn/PDw8/zU1Nf9WVlb/WFhY/0xMTP9OTk7/RkZG/zw8PP80NDT/Nzc3/zw8PP80NDT/
Ojo6/zY2Nv88PDz/Nzc3/2xsbP+EhIT/V1dX/yEhIf8gICD/Jycn/zQ0NP9NTU3/Y2Nj/1NTU/9MTEz/SEhI/0BAQP82Njb/Ojo6/z4+Pv8rKyv/ERER/xUV
Ff8UFBT/FBQU/xUVFf8SEhL/FRUV/5qamv+9vb3/w8PD/56env8ZGRn/EhIS/xgYGP8eHh7/FxcX/wgICP9ISEj/sLCw/9/f3/+ZmZn/CAgI/xgYGP9hYWH/
oqKi/5+fn/+zs7P/tLS0/5mZmf9ubm7/AwMD/xAQEP8UFBT/FRUV/0JCQv9HR0f/PDw8/0BAQP87Ozv/RUVF/0pKSv87Ozv/Pj4+/0lJSf9iYmL/Q0ND/zMz
M/8qKir/Pj4+/1JSUv83Nzf/g4OD/7S0tP9nZ2f/S0tL/1lZWf+YmJj/i4uL/2VlZf88PDz/Jycn/y8vL/8vLy//PDw8/zk5Of88PDz/Ojo6/0BAQP9BQUH/
RkZG/zY2Nv8pKSn/MTEx/y0tLf8jIyP/JSUl/zExMf85OTn/Y2Nj/4qKiv+FhYX/g4OD/zExMf8sLCz/Nzc3/zAwMP8/Pz//SEhI/zIyMv8tLS3/RkZG/1ZW
Vv9UVFT/VFRU/1paWv8tLS3/EhIS/xcXF/8UFBT/FRUV/xMTE/8NDQ3/hISE/7+/v/+5ubn/srKy/yQkJP8ODg7/FhYW/xQUFP8fHx//Dw8P/2BgYP+enp7/
sLCw/8vLy/86Ojr/EhIS/xkZGf9eXl7/ZmZm/2JiYv+pqan/oaGh/1paWv+xsbH/dHR0/y0tLf8nJyf/LCws/0dHR/9hYWH/PT09/zAwMP8nJyf/IiIi/zY2
Nv85OTn/TU1N/01NTf9cXFz/Nzc3/xcXF/8SEhL/VFRU/6ampv9zc3P/c3Nz/39/f/+Li4v/fHx8/2NjY/+CgoL/kJCQ/4eHh/90dHT/Nzc3/y8vL/9SUlL/
NTU1/zY2Nv9AQED/Nzc3/zg4OP8+Pj7/RUVF/zo6Ov8kJCT/Jycn/yQkJP8gICD/HR0d/y8vL/8mJib/aWlp/15eXv81NTX/QkJC/0ZGRv9ERET/Ozs7/zg4
OP9FRUX/WFhY/2dnZ/9YWFj/SkpK/1tbW/9MTEz/V1dX/2ZmZv8nJyf/EBAQ/xUVFf8VFRX/FxcX/w4ODv9qamr/wsLC/7q6uv+9vb3/PDw8/w0NDf8aGhr/
FhYW/xcXF/8UFBT/YmJi/87Ozv+pqan/tra2/1hYWP8VFRX/Gxsb/xsbG/87Ozv/RERE/4eHh/+fn5//paWl/5eXl/+urq7/v7+//6SkpP+dnZ3/oqKi/5SU
lP+bm5v/pKSk/0dHR/8pKSn/Nzc3/z8/P/88PDz/LCws/z4+Pv+Ghob/j4+P/2FhYf9ERET/QEBA/11dXf+IiIj/ioqK/5mZmf9mZmb/gICA/5iYmP9sbGz/
hYWF/5GRkf9vb2//NTU1/0JCQv9HR0f/MjIy/ysrK/8rKyv/MjIy/zU1Nf87Ozv/QkJC/zIyMv8kJCT/KCgo/y4uLv8qKir/LCws/zY2Nv8xMTH/Kioq/yoq
Kv8yMjL/NDQ0/zExMf9AQED/Pj4+/0ZGRv9QUFD/T09P/05OTv9QUFD/Q0ND/0FBQf9MTEz/ZGRk/2JiYv8lJSX/ERER/xUVFf8WFhb/Dw8P/zAwMP+srKz/
sbGx/76+vv9FRUX/AAAA/wsLC/8GBgb/CwsL/w0NDf8PDw//urq6/9PT0/+1tbX/RUVF/wkJCf8cHBz/FxcX/x4eHv+QkJD/qKio/6CgoP+jo6P/rq6u/6io
qP+/v7//lJSU/4aGhv+AgID/fHx8/3x8fP+EhIT/pKSk/05OTv8SEhL/MzMz/0JCQv9UVFT/dnZ2/2FhYf+FhYX/n5+f/5ycnP9UVFT/WVlZ/3p6ev9WVlb/
LS0t/zMzM/86Ojr/dHR0/7W1tf/MzMz/urq6/6mpqf91dXX/QkJC/z4+Pv9ERET/Jycn/zQ0NP8wMDD/ODg4/z4+Pv9ISEj/SUlJ/0JCQv9WVlb/UFBQ/1lZ
Wf9CQkL/Ozs7/zs7O/8lJSX/JSUl/ykpKf8zMzP/Ojo6/zo6Ov84ODj/NTU1/ysrK/9FRUX/UFBQ/0VFRf80NDT/KSkp/0ZGRv9hYWH/W1tb/0tLS/8eHh7/
ExMT/xYWFv8VFRX/DAwM/zw8PP+zs7P/ubm5/7u7u/+QkJD/mZmZ/4aGhv+CgoL/XV1d/zo6Ov82Njb/xMTE/9vb2/9nZ2f/Ghoa/xwcHP9bW1v/Ozs7/xER
Ef+6urr/2dnZ/6mpqf/Gxsb/ycnJ/7m5uf90dHT/Tk5O/11dXf+IiIj/f39//1VVVf+BgYH/hYWF/4mJif9eXl7/W1tb/1dXV/9XV1f/oKCg/5WVlf+RkZH/
oKCg/5SUlP9PT0//U1NT/0hISP8+Pj7/QUFB/zs7O/9ISEj/ZmZm/2NjY/9kZGT/lJSU/7e3t//Kysr/zc3N/8PDw/+kpKT/Kioq/zU1Nf83Nzf/Pj4+/z4+
Pv9HR0f/R0dH/0pKSv9MTEz/RERE/0JCQv85OTn/LCws/yoqKv80NDT/Li4u/zMzM/8pKSn/MjIy/z09Pf89PT3/LS0t/ysrK/8zMzP/QkJC/0JCQv84ODj/
SUlJ/0hISP9RUVH/PDw8/y0tLf8XFxf/FBQU/xgYGP8WFhb/DAwM/0BAQP/BwcH/wcHB/9TU1P+2trb/ioqK/5mZmf+enp7/mJiY/5OTk/+lpaX/uLi4/97e
3v/Dw8P/urq6/6ysrP/X19f/WVlZ/xEREf97e3v/rq6u/5+fn/+3t7f/xcXF/6Wlpf9PT0//ODg4/zk5Of9tbW3/Pj4+/x4eHv95eXn/ioqK/25ubv9lZWX/
mJiY/+Li4v+wsLD/NjY2/3d3d/96enr/ZGRk/zw8PP9paWn/cnJy/19fX/9jY2P/d3d3/3BwcP9eXl7/SkpK/0NDQ/8/Pz//ODg4/0VFRf+Tk5P/pqam/8DA
wP+/v7//KSkp/yEhIf86Ojr/RERE/zo6Ov9CQkL/ODg4/0FBQf8yMjL/ODg4/0FBQf86Ojr/PT09/zk5Of8+Pj7/Nzc3/yUlJf8lJSX/Hx8f/yYmJv9ERET/
XV1d/0VFRf82Njb/Pz8//0hISP8+Pj7/MDAw/ycnJ/8uLi7/Nzc3/x4eHv8VFRX/FRUV/xkZGf8XFxf/Dg4O/zExMf+ZmZn/q6ur/8HBwf+qqqr/ZmZm/5WV
lf/ExMT/t7e3/5ubm/+Tk5P/b29v//z8/P+vr6//XV1d/5GRkf/b29v/XFxc/yMjI/9UVFT/n5+f/5eXl/+Tk5P/m5ub/3BwcP9OTk7/XFxc/25ubv98fHz/
OTk5/y8vL/9AQED/c3Nz/zo6Ov9VVVX/NjY2/1paWv+VlZX/mpqa/2hoaP9zc3P/VVVV/yIiIv9tbW3/XFxc/y8vL/81NTX/QkJC/4ODg/+hoaH/p6en/5ub
m/+Xl5f/fn5+/4ODg/+MjIz/dXV1/62trf+tra3/KCgo/yoqKv8wMDD/MzMz/zIyMv85OTn/QEBA/zMzM/8xMTH/OTk5/0JCQv9dXV3/T09P/zY2Nv88PDz/
QEBA/yYmJv8cHBz/UFBQ/5ubm/+qqqr/q6ur/42Njf+AgID/iYmJ/42Njf+IiIj/bW1t/zU1Nf8xMTH/JiYm/x0dHf8XFxf/FRUV/xYWFv8WFhb/FhYW/xQU
FP8WFhb/ISEh/ycnJ/8xMTH/Ojo6/z4+Pv9CQkL/Pj4+/0dHR/9XV1f/Li4u/4SEhP91dXX/Z2dn/5KSkv9mZmb/JiYm/y0tLf9AQED/ycnJ/7q6uv+vr6//
pqam/0RERP8tLS3/RkZG/0xMTP9BQUH/RUVF/zY2Nv81NTX/Q0ND/0hISP9ISEj/OTk5/zw8PP9eXl7/mZmZ/3Nzc/9iYmL/fn5+/1RUVP+FhYX/xMTE/5KS
kv+Kior/c3Nz/19fX/9wcHD/iIiI/3V1df+ioqL/np6e/5ubm/+np6f/m5ub/6mpqf+Hh4f/Ozs7/zg4OP80NDT/MzMz/zk5Of85OTn/NDQ0/zc3N/8eHh7/
QkJC/z4+Pv9ISEj/WFhY/1xcXP9HR0f/Pj4+/2xsbP+fn5//zc3N/87Ozv+0tLT/oqKi/5SUlP+VlZX/l5eX/5GRkf9eXl7/Q0ND/y4uLv8yMjL/ISEh/yAg
IP8XFxf/FBQU/xUVFf8UFBT/FBQU/xYWFv8UFBT/BgYG/wgICP8LCwv/EBAQ/w4ODv8ICAj/BwcH/wwMDP8NDQ3/EhIS/xEREf8KCgr/EBAQ/wgICP8NDQ3/
HR0d/ysrK/8jIyP/pKSk/8TExP/S0tL/0dHR/4ODg/9mZmb/ioqK/39/f/+FhYX/SUlJ/ywsLP9CQkL/SUlJ/1NTU/9QUFD/UFBQ/1JSUv8lJSX/hISE/319
ff+Kior/v7+//4SEhP+EhIT/yMjI/7+/v/+9vb3/vr6+/76+vv9iYmL/TU1N/2xsbP9hYWH/YGBg/1xcXP+ampr/nJyc/8rKyv+np6f/U1NT/1BQUP9OTk7/
TU1N/1JSUv9PT0//TExM/0RERP87Ozv/UFBQ/1paWv9RUVH/XFxc/6ysrP/BwcH/vr6+/87Ozv/T09P/u7u7/5mZmf+Dg4P/g4OD/4KCgv+EhIT/e3t7/7Gx
sf9wcHD/VFRU/2NjY/9eXl7/WVlZ/0lJSf8UFBT/FRUV/xQUFP8VFRX/FBQU/xISEv8ZGRn/Wlpa/0NDQ/9MTEz/W1tb/w8PD/8uLi7/JiYm/w4ODv8QEBD/
ERER/xgYGP8dHR3/EBAQ/ysrK/8mJib/GBgY/yIiIv8ZGRn/QEBA/2FhYf9sbGz/mJiY/5mZmf9aWlr/Z2dn/1hYWP+CgoL/vLy8/6ioqP+fn5//mpqa/6en
p//Kysr/wsLC/7q6uv+kpKT/pqam/6ysrP+xsbH/n5+f/3Nzc/+Li4v/np6e/42Njf+Hh4f/mZmZ/3Jycv9jY2P/Pj4+/4KCgv9lZWX/S0tL/1BQUP98fHz/
t7e3/7Kysv9sbGz/Ojo6/05OTv9CQkL/LCws/zc3N/85OTn/Ly8v/zg4OP9HR0f/YGBg/1ZWVv9FRUX/YGBg/5SUlP+np6f/r6+v/66urv+enp7/gYGB/4KC
gv+Ghob/gYGB/3t7e/9gYGD/dXV1/9LS0v9kZGT/TExM/11dXf9WVlb/YmJi/0hISP8PDw//FRUV/xQUFP8VFRX/FRUV/wwMDP83Nzf/eXl5/1lZWf+Ghob/
RkZG/zw8PP+CgoL/aWlp/0BAQP81NTX/ICAg/3V1df+Li4v/bm5u/5iYmP8yMjL/Dw8P/x8fH/8eHh7/RkZG/7m5uf+dnZ3/R0dH/1JSUv9BQUH/QUFB/1JS
Uv9XV1f/xMTE/8zMzP/m5ub/yMjI/1dXV/9LS0v/eHh4/5mZmf9paWn/g4OD/7m5uf9TU1P/RkZG/0NDQ/+6urr/4eHh/7i4uP+ysrL/lJSU/29vb/9/f3//
PDw8/15eXv9sbGz/jo6O/3Z2dv90dHT/oqKi/8TExP+IiIj/Pj4+/0NDQ/8xMTH/JiYm/yUlJf8dHR3/FRUV/x4eHv9UVFT/XFxc/1ZWVv9lZWX/cXFx/3Bw
cP92dnb/goKC/4KCgv+Dg4P/jIyM/5ubm/+QkJD/bW1t/2NjY/9lZWX/kZGR/8PDw/+IiIj/c3Nz/09PT/9KSkr/W1tb/z4+Pv8ODg7/FRUV/xQUFP8UFBT/
FhYW/wsLC/9FRUX/bW1t/zMzM/92dnb/AAAA/1RUVP9eXl7/Ozs7/5ubm/96enr/Kysr/3BwcP+zs7P/paWl/4SEhP82Njb/HR0d/x0dHf8hISH/HR0d/6qq
qv+hoaH/YGBg/2BgYP9WVlb/Pz8//zIyMv8vLy//ODg4/2tra/+IiIj/iIiI/5qamv+VlZX/ioqK/5ycnP9ubm7/aWlp/5CQkP99fX3/pqam/4CAgP+jo6P/
19fX/4eHh/9sbGz/cHBw/1FRUf9ISEj/Ojo6/zk5Of9ISEj/ampq/2JiYv+Kior/aGho/4mJif99fX3/cXFx/4WFhf8VFRX/EBAQ/xISEv8nJyf/YWFh/7a2
tv/MzMz/ubm5/4eHh/9gYGD/V1dX/1ZWVv9NTU3/S0tL/0tLS/9OTk7/UlJS/1lZWf9gYGD/VFRU/2xsbP9vb2//dXV1/4aGhv+cnJz/Y2Nj/1paWv98fHz/
kJCQ/zw8PP8PDw//FhYW/xYWFv8TExP/FhYW/wsLC/9QUFD/Li4u/0RERP96enr/Gxsb/2pqav9XV1f/Z2dn/0tLS/9YWFj/Ojo6/0JCQv+hoaH/p6en/5OT
k/+RkZH/ICAg/yIiIv80NDT/GBgY/39/f/+Hh4f/Pz8//0lJSf9/f3//np6e/3x8fP9gYGD/OTk5/zc3N/9ra2v/V1dX/3p6ev/ExMT/0dHR/+Pj4//IyMj/
pqam/9fX1/+/v7//g4OD/5eXl/+/v7//rq6u/5OTk/+2trb/enp6/ygoKP8kJCT/KSkp/ywsLP8nJyf/Kioq/1VVVf9JSUn/MjIy/zc3N/9nZ2f/paWl/6ys
rP98fHz/a2tr/2RkZP+pqan/2NjY/8nJyf93d3f/Pj4+/0tLS/9xcXH/b29v/2ZmZv9mZmb/Xl5e/1tbW/9bW1v/Wlpa/0xMTP9dXV3/b29v/4WFhf+Ghob/
d3d3/2tra/9lZWX/a2tr/1lZWf9bW1v/aGho/y0tLf8SEhL/FxcX/xYWFv8ZGRn/ExMT/xQUFP8YGBj/FRUV/xsbG/9eXl7/QEBA/zAwMP9wcHD/ampq/y4u
Lv9DQ0P/LS0t/2dnZ/9+fn7/qqqq/5CQkP9XV1f/GRkZ/xEREf8qKir/LCws/1FRUf9nZ2f/PDw8/0NDQ/9hYWH/n5+f/3V1df9SUlL/iYmJ/0BAQP88PDz/
U1NT/2BgYP9GRkb/Xl5e/3d3d/9XV1f/QkJC/6mpqf/FxcX/l5eX/3t7e//CwsL/tra2/35+fv+6urr/Tk5O/yEhIf8nJyf/Ghoa/yIiIv8iIiL/HBwc/1VV
Vf9lZWX/MTEx/2hoaP98fHz/s7Oz/6mpqf+wsLD/uLi4/7m5uf+zs7P/qamp/6enp/+wsLD/r6+v/7CwsP+rq6v/oqKi/6Ojo/+cnJz/mpqa/5aWlv+RkZH/
kpKS/4mJif+Hh4f/jY2N/4+Pj/+MjIz/b29v/1FRUf+Dg4P/aWlp/3h4eP9ubm7/dnZ2/yIiIv8UFBT/GBgY/w8PD/9TU1P/QUFB/w8PD/8SEhL/EhIS/wwM
DP8AAAD/AwMD/woKCv8LCwv/AQEB/wkJCf8EBAT/DAwM/xMTE/8NDQ3/HR0d/z4+Pv8yMjL/Nzc3/1tbW/9KSkr/MjIy/ysrK/89PT3/Wlpa/0BAQP85OTn/
KCgo/1FRUf9HR0f/T09P/3h4eP9xcXH/iIiI/1xcXP8eHh7/T09P/0pKSv81NTX/OTk5/2JiYv+dnZ3/pqam/6CgoP+zs7P/vb29/5eXl/+srKz/e3t7/0hI
SP8tLS3/ICAg/xkZGf8aGhr/JCQk/ysrK/9tbW3/cHBw/25ubv+FhYX/r6+v/7e3t/+6urr/u7u7/7m5uf+6urr/vLy8/7y8vP+7u7v/ubm5/7q6uv+8vLz/
u7u7/8HBwf/CwsL/xsbG/7+/v//BwcH/wsLC/8PDw//AwMD/wMDA/76+vv+6urr/tLS0/7e3t/+9vb3/srKy/7m5uf+6urr/h4eH/xISEv8YGBj/FhYW/xIS
Ev9MTEz/Hh4e/zw8PP9paWn/cnJy/3p6ev9QUFD/ZGRk/zs7O/8bGxv/ZWVl/0ZGRv9RUVH/MzMz/zQ0NP8mJib/ICAg/zAwMP+Hh4f/oKCg/8DAwP9vb2//
MTEx/ysrK/+FhYX/lJSU/5GRkf9aWlr/QEBA/0RERP9ISEj/XFxc/6ioqP+Li4v/XFxc/1ZWVv88PDz/SUlJ/3Z2dv9cXFz/OTk5/1BQUP+mpqb/sLCw/5WV
lf/Ly8v/vb29/7e3t/+1tbX/paWl/2JiYv8eHh7/ExMT/xcXF/8UFBT/FBQU/yQkJP96enr/tbW1/5ubm/9ra2v/x8fH/8jIyP/FxcX/xsbG/8TExP/Dw8P/
xMTE/8TExP/ExMT/xMTE/8TExP/Gxsb/x8fH/8fHx//ExMT/wMDA/8XFxf/FxcX/xMTE/8fHx//Hx8f/xMTE/8bGxv/FxcX/xsbG/8nJyf/MzMz/yMjI/8bG
xv/Y2Nj/kJCQ/w0NDf8bGxv/Ghoa/xISEv8/Pz//GBgY/1FRUf+kpKT/mpqa/1RUVP+dnZ3/eHh4/yYmJv9VVVX/f39//3l5ef+bm5v/cHBw/3BwcP9fX1//
ZGRk/39/f/+1tbX/hISE/5WVlf+Kior/ODg4/z09Pf9kZGT/bW1t/3t7e/9ZWVn/ZGRk/2RkZP8xMTH/MDAw/05OTv98fHz/mpqa/66urv/AwMD/2NjY/5WV
lf9RUVH/QUFB/zQ0NP9AQED/Ozs7/1tbW/++vr7/vLy8/56env+Hh4f/mJiY/5qamv9UVFT/PDw8/zc3N/81NTX/Kysr/01NTf9kZGT/XFxc/3Z2dv9jY2P/
0NDQ/8/Pz//Nzc3/zs7O/87Ozv/Pz8//zs7O/8zMzP/Kysr/zMzM/8/Pz//Pz8//z8/P/9DQ0P/Nzc3/zs7O/8vLy//MzMz/zc3N/8rKyv/Kysr/zMzM/8jI
yP/ExMT/yMjI/8jIyP/Hx8f/xcXF/8XFxf/T09P/i4uL/wwMDP8cHBz/Gxsb/xYWFv8gICD/JSUl/0hISP9lZWX/lpaW/5GRkf9aWlr/cXFx/y4uLv9lZWX/
Hx8f/0hISP+srKz/SkpK/2BgYP9TU1P/a2tr/39/f/+oqKj/hISE/7e3t/+wsLD/QUFB/5eXl//Dw8P/np6e/7Gxsf+oqKj/pKSk/6Ojo/+Ojo7/hoaG/4iI
iP94eHj/gYGB/4WFhf92dnb/jY2N/3Nzc/9JSUn/XV1d/1xcXP9RUVH/Xl5e/0JCQv9iYmL/lpaW/56env+ZmZn/iIiI/6Wlpf96enr/jY2N/2FhYf+Pj4//
qamp/4aGhv9eXl7/UlJS/0FBQf9cXFz/ubm5/7u7u/+9vb3/vLy8/7+/v//AwMD/wMDA/8TExP/Gxsb/w8PD/8bGxv/IyMj/xMTE/8fHx//R0dH/0NDQ/8/P
z//Nzc3/z8/P/9HR0f/Q0ND/0NDQ/83Nzf/Nzc3/y8vL/87Ozv/Ozs7/z8/P/8nJyf/X19f/jIyM/wkJCf8aGhr/GBgY/xoaGv8UFBT/EBAQ/x8fH/87Ozv/
Y2Nj/1BQUP9xcXH/iIiI/0pKSv9VVVX/gICA/39/f/9fX1//jo6O/4SEhP9cXFz/gICA/1hYWP9fX1//q6ur/29vb/87Ozv/Jycn/6Kiov/V1dX/ra2t/9DQ
0P/R0dH/0NDQ/8zMzP/Ozs7/zc3N/8jIyP/FxcX/v7+//7q6uv+5ubn/srKy/8DAwP/Jycn/s7Oz/66urv+oqKj/tbW1/5iYmP9FRUX/TU1N/6Ghof+0tLT/
kJCQ/5CQkP+CgoL/fX19/5CQkP+Tk5P/paWl/5WVlf+NjY3/ZGRk/3d3d/+cnJz/uLi4/7W1tf+2trb/uLi4/7i4uP+5ubn/urq6/76+vv+/v7//vb29/8LC
wv+9vb3/vb29/7u7u/+/v7//w8PD/8PDw//Dw8P/xcXF/8bGxv/Gxsb/yMjI/8jIyP/IyMj/ysrK/8zMzP/Pz8//0dHR/8vLy//b29v/i4uL/wcHB/8XFxf/
FRUV/xYWFv8WFhb/FRUV/xISEv8QEBD/DQ0N/xMTE/8ZGRn/Jycn/xEREf8cHBz/Ozs7/yoqKv8gICD/Kysr/y0tLf8ZGRn/Hx8f/yIiIv8YGBj/NTU1/xkZ
Gf8ZGRn/GRkZ/56env/Ozs7/q6ur/8fHx//FxcX/ycnJ/8XFxf/FxcX/x8fH/8LCwv/AwMD/wMDA/7y8vP+7u7v/u7u7/8DAwP/Ly8v/ycnJ/7i4uP+1tbX/
rKys/7Kysv+ampr/X19f/56env/FxcX/l5eX/09PT/9ra2v/Xl5e/5ubm/+vr6//p6en/5OTk/+ioqL/oaGh/6CgoP+/v7//vr6+/7+/v//Dw8P/xcXF/8TE
xP/Hx8f/y8vL/83Nzf/Q0ND/0tLS/8vLy//ExMT/xsbG/8TExP/FxcX/xMTE/8TExP/ExMT/xMTE/8XFxf/BwcH/wcHB/8XFxf/Dw8P/w8PD/8PDw//ExMT/
w8PD/8HBwf/Z2dn/aGho/wgICP8YGBj/FBQU/xQUFP8UFBT/FBQU/xQUFP8WFhb/GBgY/xYWFv8WFhb/EhIS/xcXF/8SEhL/CwsL/xEREf8WFhb/ExMT/xAQ
EP8VFRX/ExMT/xEREf8TExP/ExMT/xQUFP8aGhr/ERER/5SUlP/MzMz/qamp/8nJyf+9vb3/v7+//7m5uf+3t7f/t7e3/7a2tv+5ubn/v7+//76+vv+9vb3/
vb29/7u7u/+9vb3/y8vL/8fHx/+3t7f/vLy8/7Kysv+xsbH/lpaW/62trf/MzMz/ysrK/1xcXP9UVFT/YGBg/3R0dP+Hh4f/e3t7/42Njf+QkJD/iIiI/3Nz
c/9eXl7/urq6/7q6uv+7u7v/u7u7/7q6uv+8vLz/vb29/76+vv/Hx8f/x8fH/8HBwf/IyMj/xsbG/8vLy//MzMz/ysrK/8zMzP/Nzc3/zs7O/83Nzf/Jycn/
ycnJ/8vLy//Ly8v/zMzM/8/Pz//Ozs7/0NDQ/9DQ0P/Nzc3/MDAw/w0NDf8ZGRn/FRUV/xQUFP8UFBT/FBQU/xQUFP8VFRX/FBQU/xQUFP8VFRX/FRUV/xUV
Ff8UFBT/FRUV/xUVFf8VFRX/FxcX/xYWFv8VFRX/FRUV/xUVFf8UFBT/FBQU/xQUFP8aGhr/EhIS/4ODg//Jycn/q6ur/83Nzf/Gxsb/ycnJ/8bGxv/FxcX/
w8PD/8bGxv/ExMT/wMDA/7u7u/+3t7f/s7Oz/7Gxsf+xsbH/vr6+/7+/v/+oqKj/p6en/6SkpP+ZmZn/lJSU/6urq//Hx8f/0tLS/6SkpP9CQkL/QUFB/1ZW
Vv+np6f/YGBg/3p6ev+/v7//ZWVl/1JSUv9RUVH/wcHB/8HBwf/AwMD/wMDA/7+/v/++vr7/wMDA/8PDw//CwsL/wcHB/8bGxv/ExMT/x8fH/8fHx//Hx8f/
xcXF/8fHx//Jycn/yMjI/8nJyf/Ly8v/zc3N/8vLy//Ly8v/zMzM/9LS0v/T09P/0dHR/87Ozv/T09P/R0dH/wsLC/8XFxf/FBQU/xQUFP8UFBT/FhYW/xUV
Ff8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8bGxv/FxcX/4KCgv/Hx8f/
q6ur/8XFxf/CwsL/ysrK/87Ozv/Nzc3/xcXF/8LCwv/Dw8P/wcHB/7+/v/++vr7/vb29/729vf+5ubn/urq6/7q6uv+2trb/qamp/6enp/+lpaX/np6e/6Ki
ov/Gxsb/y8vL/8fHx/9sbGz/ODg4/3h4eP+2trb/bm5u/3p6ev+UlJT/jo6O/1VVVf9ZWVn/xsbG/8jIyP/Jycn/yMjI/8jIyP/IyMj/x8fH/8bGxv/Kysr/
zMzM/83Nzf/Kysr/yMjI/8rKyv/MzMz/zMzM/8vLy//Ozs7/zs7O/8/Pz//Nzc3/zc3N/83Nzf/Kysr/y8vL/8zMzP/Pz8//w8PD/7m5uf/j4+P/oqKi/w8P
D/8WFhb/FBQU/xQUFP8VFRX/FhYW/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/
FBQU/xQUFP8YGBj/EBAQ/5GRkf/FxcX/qqqq/9fX1//Nzc3/0tLS/9LS0v/Ozs7/zc3N/8jIyP/ExMT/wsLC/76+vv+8vLz/ubm5/7m5uf+3t7f/tra2/7Ky
sv+ysrL/sLCw/6+vr/+rq6v/qamp/6Kiov+tra3/0dHR/8fHx//Jycn/cXFx/09PT/9zc3P/dHR0/0BAQP9RUVH/cnJy/15eXv9MTEz/wMDA/8HBwf/AwMD/
wcHB/8PDw//FxcX/xMTE/8PDw//IyMj/wcHB/8LCwv/IyMj/wsLC/8nJyf/Nzc3/zs7O/9DQ0P/S0tL/1dXV/9LS0v/U1NT/1NTU/9TU1P/V1dX/09PT/9LS
0v/R0dH/x8fH/9DQ0P/o6Oj/b29v/wgICP8XFxf/FBQU/xUVFf8YGBj/FRUV/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8VFRX/FRUV/xUVFf8UFBT/
FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8aGhr/FhYW/4+Pj//FxcX/sbGx/9nZ2f/MzMz/yMjI/87Ozv/Pz8//z8/P/8/Pz//Ozs7/zs7O/8zM
zP/Kysr/xcXF/8DAwP+8vLz/u7u7/7i4uP+1tbX/sbGx/6qqqv+urq7/qqqq/5+fn/+ampr/qKio/5iYmP+Xl5f/vb29/5+fn/+Tk5P/hISE/zo6Ov9ERET/
R0dH/0lJSf9ISEj/urq6/7m5uf+6urr/vb29/7+/v/+5ubn/w8PD/8jIyP/Kysr/ubm5/729vf/S0tL/y8vL/8rKyv/Ly8v/ysrK/8vLy//MzMz/y8vL/8zM
zP/Nzc3/zs7O/9LS0v/T09P/0NDQ/87Ozv/S0tL/0tLS/+Li4v+0tLT/ExMT/xISEv8UFBT/FBQU/xUVFf8VFRX/FhYW/xUVFf8UFBT/FBQU/xQUFP8UFBT/
FBQU/xQUFP8WFhb/FxcX/xgYGP8WFhb/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/ExMT/xQUFP8dHR3/Gxsb/4+Pj//ExMT/uLi4/83Nzf/CwsL/vb29/8PD
w//CwsL/wsLC/8HBwf/BwcH/w8PD/8TExP/Dw8P/xMTE/8PDw//Dw8P/vb29/8LCwv/AwMD/wMDA/729vf+2trb/urq6/7W1tf+urq7/rKys/2JiYv8hISH/
gYGB/7S0tP+Ojo7/srKy/2RkZP9BQUH/ODg4/1VVVf9KSkr/vr6+/8LCwv/Dw8P/vr6+/7+/v//Hx8f/wcHB/7CwsP/Dw8P/rKys/6ampv+zs7P/vr6+/8rK
yv/S0tL/09PT/9PT0//X19f/2tra/9vb2//b29v/3Nzc/9jY2P/U1NT/1NTU/9TU1P/Q0ND/1NTU/97e3v9MTEz/BgYG/x8fH/8hISH/Hh4e/xcXF/8UFBT/
FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8VFRX/FxcX/xcXF/8XFxf/FhYW/xQUFP8UFBT/FBQU/xQUFP8WFhb/FhYW/xYWFv8kJCT/HR0d/5GR
kf/CwsL/ubm5/8zMzP/ExMT/vr6+/8bGxv/FxcX/wsLC/8DAwP+8vLz/u7u7/7y8vP+6urr/urq6/7m5uf+8vLz/u7u7/7i4uP+2trb/tLS0/7S0tP+wsLD/
tLS0/7Gxsf+rq6v/srKy/6Ojo/8qKir/ioqK/9nZ2f+BgYH/k5OT/5WVlf+IiIj/hoaG/6+vr/+2trb/vLy8/7+/v/+7u7v/vb29/8TExP/Nzc3/kpKS/zY2
Nv8+Pj7/RERE/ysrK/8rKyv/QkJC/0VFRf9fX1//V1dX/1RUVP9wcHD/dnZ2/46Ojv+ioqL/nZ2d/7Ozs//Gxsb/u7u7/8PDw//Ozs7/2tra/+bm5v9VVVX/
FRUV/ysrK/8fHx//FRUV/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8TExP/FBQU/xQUFP8UFBT/FBQU/xYW
Fv8aGhr/Ghoa/xgYGP8kJCT/Gxsb/5GRkf+1tbX/ubm5/9PT0//Ly8v/x8fH/8XFxf/Hx8f/x8fH/8TExP/Dw8P/wsLC/8DAwP/AwMD/vLy8/7i4uP+3t7f/
tbW1/7W1tf+1tbX/tLS0/7S0tP+1tbX/rq6u/6ysrP+rq6v/qamp/6ysrP+Hh4f/YWFh/4ODg/+QkJD/oqKi/6Wlpf+ampr/y8vL/5aWlv+Wlpb/sbGx/7Gx
sf+6urr/zc3N/7+/v//Jycn/d3d3/xMTE/8ZGRn/HBwc/xwcHP8dHR3/IyMj/ygoKP8UFBT/Gxsb/yQkJP8rKyv/Ojo6/y8vL/85OTn/NTU1/y0tLf8zMzP/
KCgo/zAwMP9CQkL/X19f/2lpaf9QUFD/KSkp/xcXF/8RERH/FBQU/xUVFf8UFBT/FRUV/xYWFv8WFhb/FhYW/xUVFf8UFBT/FBQU/xQUFP8UFBT/FBQU/xQU
FP8UFBT/FBQU/xQUFP8UFBT/FBQU/xcXF/8bGxv/Ghoa/xgYGP8lJSX/HBwc/4qKiv+jo6P/rq6u/87Ozv/Gxsb/wsLC/8jIyP/Jycn/x8fH/8DAwP++vr7/
x8fH/8bGxv/Gxsb/wsLC/7+/v//AwMD/vb29/7u7u/+7u7v/vLy8/76+vv+5ubn/t7e3/7a2tv+3t7f/tLS0/7Gxsf+1tbX/a2tr/zQ0NP9xcXH/iYmJ/4iI
iP99fX3/0dHR/8TExP+/v7//a2tr/2tra/+BgYH/m5ub/4CAgP98fHz/YWFh/zExMf8sLCz/JCQk/xAQEP8XFxf/HR0d/x0dHf8jIyP/Jycn/yYmJv8rKyv/
OTk5/zExMf8yMjL/PT09/zMzM/8eHh7/JiYm/yQkJP8hISH/JiYm/yUlJf8iIiL/FBQU/xUVFf8YGBj/FxcX/xYWFv8WFhb/FxcX/xgYGP8XFxf/FRUV/xQU
FP8UFBT/FBQU/xUVFf8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FhYW/xcXF/8bGxv/GRkZ/xkZGf8lJSX/Ghoa/42Njf9tbW3/lpaW/9LS0v/ExMT/
wMDA/8PDw//Hx8f/xMTE/8PDw//CwsL/w8PD/8LCwv/CwsL/wcHB/7+/v/+/v7//vr6+/729vf+9vb3/vb29/7u7u/+4uLj/wMDA/7m5uf+/v7//v7+//7y8
vP+2trb/s7Oz/2dnZ/+IiIj/cnJy/2RkZP+JiYn/nZ2d/5qamv/j4+P/UlJS/0pKSv9NTU3/WFhY/05OTv9UVFT/cnJy/2xsbP94eHj/dXV1/2NjY/8zMzP/
Ghoa/yEhIf8rKyv/LS0t/yAgIP8hISH/ISEh/x0dHf8iIiL/ISEh/yUlJf8iIiL/IiIi/yMjI/8oKCj/JiYm/yUlJf8WFhb/Ghoa/xsbG/8ZGRn/FxcX/xkZ
Gf8aGhr/GRkZ/xYWFv8UFBT/FBQU/xUVFf8VFRX/FRUV/xQUFP8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8VFRX/FxcX/xgYGP8cHBz/GRkZ/xkZGf8kJCT/
Hh4e/3p6ev8nJyf/d3d3/9ra2v/Jycn/yMjI/8XFxf/Gxsb/xMTE/8TExP/FxcX/xcXF/8PDw//CwsL/v7+//729vf+7u7v/vLy8/729vf+4uLj/uLi4/7a2
tv+1tbX/t7e3/7Gxsf+urq7/rq6u/6ysrP+tra3/r6+v/5WVlf+JiYn/YGBg/zIyMv+Li4v/bGxs/2NjY/+IiIj/Ozs7/zk5Of9AQED/R0dH/z4+Pv8/Pz//
PT09/0tLS/9lZWX/ZWVl/1hYWP+JiYn/Jycn/y4uLv89PT3/MTEx/yQkJP8uLi7/Kioq/xkZGf8gICD/Kysr/yMjI/8nJyf/JiYm/yIiIv8jIyP/Hh4e/xsb
G/8aGhr/HBwc/xgYGP8WFhb/FxcX/xkZGf8YGBj/FBQU/xQUFP8UFBT/FRUV/xUVFf8VFRX/FRUV/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8VFRX/
FxcX/xkZGf8bGxv/GBgY/xoaGv8hISH/IyMj/yUlJf8XFxf/j4+P/93d3f/Jycn/tLS0/8bGxv/MzMz/ysrK/8rKyv/Kysr/ycnJ/8jIyP/ExMT/xMTE/8LC
wv/AwMD/v7+//729vf+7u7v/ubm5/7e3t/+3t7f/tra2/7S0tP+oqKj/paWl/6Wlpf+ioqL/np6e/5ycnP+fn5//TU1N/yIiIv9tbW3/fHx8/2tra/93d3f/
QUFB/0NDQ/9KSkr/RUVF/0JCQv86Ojr/MTEx/0VFRf9ISEj/SUlJ/11dXf+FhYX/Jycn/zMzM/8zMzP/KCgo/yIiIv8jIyP/JSUl/yUlJf8pKSn/MDAw/yYm
Jv8qKir/KSkp/yoqKv8pKSn/KCgo/yEhIf8ZGRn/GRkZ/xgYGP8WFhb/FxcX/xQUFP8UFBT/FBQU/xMTE/8UFBT/FRUV/xUVFf8VFRX/FRUV/xUVFf8UFBT/
FBQU/xQUFP8UFBT/FBQU/xUVFf8XFxf/FxcX/xsbG/8aGhr/FxcX/xwcHP8hISH/Hh4e/x0dHf8bGxv/oKCg/9TU1P/CwsL/p6en/8bGxv/Dw8P/xcXF/8zM
zP/Nzc3/x8fH/8LCwv/FxcX/w8PD/8LCwv/BwcH/wMDA/8LCwv/BwcH/wcHB/7+/v/+/v7//vb29/7y8vP+5ubn/rq6u/6enp/+kpKT/oaGh/5+fn/+ioqL/
WFhY/yoqKv9CQkL/goKC/3l5ef+AgID/fHx8/3t7e/92dnb/c3Nz/3Fxcf9iYmL/TExM/29vb/9gYGD/U1NT/5KSkv9qamr/KCgo/y4uLv8nJyf/LCws/y0t
Lf8tLS3/JSUl/yUlJf8oKCj/Kioq/yoqKv8iIiL/JSUl/ysrK/8oKCj/JiYm/yIiIv8cHBz/Ghoa/xUVFf8WFhb/FhYW/xYWFv8UFBT/FBQU/xQUFP8UFBT/
FRUV/xUVFf8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xYWFv8XFxf/GBgY/xsbG/8ZGRn/FxcX/xwcHP8jIyP/Hh4e/xoaGv8iIiL/srKy/9PT
0//Kysr/zs7O/8PDw/+6urr/ubm5/8TExP/ExMT/xMTE/8HBwf/CwsL/wMDA/76+vv++vr7/ubm5/729vf++vr7/v7+//8LCwv/BwcH/vLy8/7y8vP+7u7v/
tLS0/6ioqP+rq6v/qqqq/6mpqf+mpqb/m5ub/0xMTP8wMDD/ZmZm/4KCgv+AgID/e3t7/3t7e/94eHj/hYWF/42Njf98fHz/dnZ2/39/f/+CgoL/qqqq/4aG
hv9hYWH/Jycn/zU1Nf8wMDD/NjY2/y4uLv8zMzP/Jycn/yQkJP8kJCT/LCws/zY2Nv82Njb/MDAw/zAwMP80NDT/MTEx/yUlJf8aGhr/FxcX/xYWFv8WFhb/
FhYW/xYWFv8UFBT/FBQU/xQUFP8UFBT/FRUV/xUVFf8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FRUV/xcXF/8XFxf/GRkZ/xsbG/8ZGRn/FxcX/x4e
Hv8jIyP/Hh4e/xkZGf80NDT/w8PD/9LS0v/Nzc3/y8vL/76+vv/Dw8P/ycnJ/8vLy//FxcX/w8PD/8PDw//CwsL/w8PD/8LCwv/BwcH/v7+//729vf++vr7/
vLy8/7q6uv+4uLj/tra2/7W1tf+zs7P/r6+v/6mpqf+lpaX/o6Oj/6CgoP+dnZ3/oqKi/4+Pj/89PT3/QEBA/3h4eP9xcXH/cHBw/3R0dP9sbGz/cHBw/3t7
e/9xcXH/bW1t/2tra/+ampr/q6ur/4eHh/9OTk7/Hx8f/ygoKP8pKSn/MTEx/zQ0NP8sLCz/IiIi/ysrK/8sLCz/KSkp/y0tLf81NTX/Ojo6/zMzM/8tLS3/
Jycn/yAgIP8aGhr/FhYW/xcXF/8VFRX/FBQU/xQUFP8UFBT/FBQU/xQUFP8WFhb/FhYW/xUVFf8UFBT/FBQU/xQUFP8UFBT/FBQU/xQUFP8UFBT/FhYW/xgY
GP8XFxf/GRkZ/xwcHP8ZGRn/GBgY/x8fH/8iIiL/ICAg/xQUFP8+Pj7/1tbW/9PT0//Q0ND/09PT/8bGxv/Gxsb/0NDQ/8/Pz//Jycn/ysrK/8rKyv/IyMj/
x8fH/8XFxf/FxcX/w8PD/7+/v/+/v7//vb29/7q6uv+2trb/t7e3/7a2tv+0tLT/s7Oz/7Kysv+fn5//oqKi/6Kiov+enp7/l5eX/6Ghof92dnb/JiYm/1BQ
UP9jY2P/cXFx/3V1df9ra2v/aWlp/21tbf9iYmL/WVlZ/4KCgv+pqan/oaGh/1tbW/8TExP/ICAg/x0dHf8fHx//ICAg/yMjI/8jIyP/IiIi/yIiIv8mJib/
Jycn/yYmJv8nJyf/IyMj/yIiIv8gICD/ICAg/x8fH/8aGhr/FxcX/xUVFf8UFBT/FBQU/xQUFP8UFBT/FBQU/xYWFv8YGBj/FhYW/xQUFP8UFBT/FBQU/xQU
FP8UFBT/FBQU/xMTE/8VFRX/GRkZ/xcXF/8XFxf/Ghoa/x0dHf8ZGRn/GRkZ/yEhIf8jIyP/ICAg/w8PD/9WVlb/3d3d/83Nzf/Pz8//z8/P/8vLy//IyMj/
z8/P/8/Pz//Ozs7/zs7O/9LS0v/R0dH/z8/P/9DQ0P/R0dH/0dHR/9DQ0P/Nzc3/ycnJ/8bGxv/ExMT/wsLC/76+vv++vr7/vb29/7y8vP+/v7//vLy8/6+v
r/+wsLD/ra2t/6Kiov+mpqb/Y2Nj/y8vL/9gYGD/XV1d/19fX/9hYWH/YWFh/2RkZP9aWlr/e3t7/4+Pj/+Xl5f/lpaW/05OTv8TExP/Gxsb/xwcHP8eHh7/
ISEh/yAgIP8dHR3/JCQk/ycnJ/8fHx//IyMj/yMjI/8hISH/ISEh/yEhIf8fHx//KCgo/x8fH/8XFxf/FhYW/xQUFP8UFBT/FBQU/xQUFP8UFBT/FxcX/xoa
Gv8XFxf/FRUV/xQUFP8UFBT/FBQU/xQUFP8UFBT/FBQU/xYWFv8aGhr/GBgY/xcXF/8XFxf/Ghoa/xwcHP8ZGRn/GRkZ/yAgIP8jIyP/JSUl/w4ODv9vb2//
4+Pj/9HR0f/T09P/09PT/8vLy//ExMT/zc3N/8rKyv/Ly8v/ycnJ/8vLy//Nzc3/zs7O/83Nzf/Ly8v/zMzM/8zMzP/Jycn/y8vL/8vLy//Nzc3/zs7O/87O
zv/Pz8//zMzM/8vLy//R0dH/xsbG/729vf/Hx8f/ysrK/8HBwf+1tbX/srKy/0VFRf9GRkb/
]==]
    local W, H = 96, 96
    local function b64val(c)
        local b = string.byte(c)
        if not b then return nil end
        if b >= 65 and b <= 90 then return b - 65 end
        if b >= 97 and b <= 122 then return b - 97 + 26 end
        if b >= 48 and b <= 57 then return b - 48 + 52 end
        if b == 43 then return 62 end
        if b == 47 then return 63 end
        return nil
    end
    local function decode(s)
        local out = {}
        local count = 0
        local acc, bits = 0, 0
        for i = 1, #s do
            local v = b64val(string.sub(s, i, i))
            if v then
                acc = acc * 64 + v
                bits = bits + 6
                if bits >= 8 then
                    bits = bits - 8
                    local pow = 2 ^ bits
                    count = count + 1
                    out[count] = string.char(math.floor(acc / pow) % 256)
                    acc = acc % pow
                end
            end
        end
        return table.concat(out)
    end
    local okAll, content = pcall(function()
        if not buffer or type(buffer.fromstring) ~= "function" then
            return nil
        end
        local AssetService = game:GetService("AssetService")
        if not AssetService or type(AssetService.CreateEditableImage) ~= "function" then
            return nil
        end
        local raw = decode(B64)
        if #raw < W * H * 4 then
            return nil
        end
        local img = AssetService:CreateEditableImage({ Size = Vector2.new(W, H) })
        if not img then
            return nil
        end
        local buf = buffer.fromstring(string.sub(raw, 1, W * H * 4))
        local wrote = pcall(function()
            img:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), buf)
        end)
        if not wrote then
            return nil
        end
        if Content and type(Content.fromObject) == "function" then
            return Content.fromObject(img)
        end
        if ImageContent and type(ImageContent.fromObject) == "function" then
            return ImageContent.fromObject(img)
        end
        return nil
    end)
    if not okAll or not content then
        return false
    end
    local okApply = pcall(function()
        logoImg.ImageContent = content
        logoImg.Visible = true
        floatImg.ImageContent = content
        floatImg.Visible = true
    end)
    if not okApply then
        return false
    end
    if logoText then pcall(function() logoText.Visible = false end) end
    if floatButton then pcall(function() floatButton.Text = "" end) end
    return true
end

-- ============================================================================
-- [12/52] src/main/entry.lua
-- Abertura de CVHubMain e limpeza de uma instância anterior.
-- ============================================================================
local function CVHubMain()
local ENV = (getgenv and getgenv()) or _G
if ENV.GakuranAutoCombat and typeof(ENV.GakuranAutoCombat.Destroy) == "function" then
    pcall(ENV.GakuranAutoCombat.Destroy)
end
pcall(cvhubClearLoadErrorUi)

-- ============================================================================
-- [13/52] src/core/config.lua
-- Tabela CONFIG com todas as opções padrão do script.
-- ============================================================================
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
    ToggleRTurnKey    = "F5",   -- liga/desliga a virada do R (opção própria)
    MenuKey          = "RightShift", -- abre/fecha o menu
    ShowMenuOnStart  = true,

    -- ----- AUTO PARRY -----
    OnlyFacingMe = false,      -- só levanta o parry quando o hit do M1 for realmente pegar em mim (atacante virado pra mim / dentro do hitbox)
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
    CfgSaveV = 2,              -- versão do auto save (migração)

    -- ----- MOBILE / TOUCH -----
    MobileControls = true,     -- mostra a barra touch (TUDO / PARRY / COUNTER / APB / DSYNC) em dispositivos touch

    Debug = true,              -- logs internos (memória) - NUNCA imprime no console do Roblox
}

-- ============================================================================
-- [14/52] src/core/config_io.lua
-- Auto-save/auto-load do CONFIG em CVHub_config.lua.
-- ============================================================================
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
        if string.sub(k, 1, 1) == "_" then
            -- chaves internas de status (não vão pro arquivo)
        else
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
    CONFIG._cfgLoaded = true
    return true
end

cfgLoad()

-- Sincroniza os tuneis do topo com o config salvo (UI/persistencia).
do
    RTURN_ENABLED = CONFIG.RTurnEnabled ~= false

    -- Config antiga da virada (RTurnCfgV < 5): zera para o modelo novo de
    -- 3 sliders (Back Turn Speed / Turn Back Time / Back Turn Lead).
    if tonumber(CONFIG.RTurnCfgV or 0) ~= 5 then
        CONFIG.RTurnSpeed = 780
        CONFIG.RTurnBackTimeMs = 130
        CONFIG.RTurnLeadMs = 100
        CONFIG.RTurnSideAngle = 180
        CONFIG.RTurnHitDelay = 0.45
        CONFIG.RTurnReturnEarly = 0.10
        CONFIG.RTurnSmooth = 0
        CONFIG.RTurnPreset = "custom"
        CONFIG.RTurnCfgV = 5
    end

    CONFIG.RTurnSpeed = math.clamp(tonumber(CONFIG.RTurnSpeed) or 780, 0, 2880)
    CONFIG.RTurnBackTimeMs = math.clamp(tonumber(CONFIG.RTurnBackTimeMs) or 130, 20, 1000)
    CONFIG.RTurnLeadMs = math.clamp(tonumber(CONFIG.RTurnLeadMs) or 100, 0, 1000)
    CONFIG.RTurnHitDelay = math.clamp(tonumber(CONFIG.RTurnHitDelay) or 0.45, 0.02, 5)
    CONFIG.RTurnSide = (CONFIG.RTurnSide == "esq") and "esq" or "dir"

    TURN_SPEED = CONFIG.RTurnSpeed
    SIDE_ANGLE = 180
    HIT_DELAY = CONFIG.RTurnHitDelay
    RETURN_EARLY = CONFIG.RTurnLeadMs / 1000
    RTURN_SMOOTH = 0
end

-- Migracao do parry (v3): garante o modo rage (OnlyFacingMe off, miss 0%).
if tonumber(CONFIG.ParryCfgV or 0) ~= 3 then
    CONFIG.OnlyFacingMe = false
    CONFIG.ParryMissChance = 0
    CONFIG.ParryCfgV = 3
end

-- Console do Roblox (F9): liga uma vez para o script nao aparecer no F9.
if tonumber(CONFIG.HideConsoleV or 0) ~= 1 then
    CONFIG.HideDevConsole = true
    CONFIG.HideConsoleV = 1
end

-- AutoSave: se o config antigo estava com AutoSave=false (ou nunca salvou),
-- religa uma vez para o auto save voltar a funcionar.
if tonumber(CONFIG.CfgSaveV or 0) ~= 2 then
    CONFIG.AutoSave = true
    CONFIG.CfgSaveV = 2
end

-- Space/ButtonA sao o pulo padrao do jogo: nunca deixe o toggle do parry
-- preso neles (senao pular desliga o Auto Parry). Migra sempre para F7 e
-- religa o Auto Parry se estava desligado por causa disso.
if CONFIG.ToggleParryKey == "Space" or CONFIG.ToggleParryKey == "ButtonA" then
    CONFIG.ToggleParryKey = "F7"
    CONFIG.AutoParry = true
end

local configSaverAlive = true
local lastSavedConfigText = nil

local function cfgWriteFile(path, text)
    local fn = nil
    if type(writefile) == "function" then
        fn = writefile
    elseif type(syn) == "table" and type(syn.writefile) == "function" then
        fn = syn.writefile
    elseif type(fluxus) == "table" and type(fluxus.writefile) == "function" then
        fn = fluxus.writefile
    end
    if not fn then
        return false, "executor sem writefile"
    end
    local ok, err = pcall(fn, path, text)
    return ok, err
end

local function cfgSaveNow(force)
    local okSer, text = pcall(cfgSerialize)
    if not okSer or type(text) ~= "string" then
        CONFIG._cfgErr = "serialize: " .. tostring(text)
        return false
    end
    if not force and text == lastSavedConfigText then
        return true
    end
    local okWrite, err = cfgWriteFile(CONFIG_FILE, text)
    if okWrite then
        lastSavedConfigText = text
        CONFIG._cfgSavedAt = os.date("%H:%M:%S")
        CONFIG._cfgErr = nil
    else
        CONFIG._cfgErr = tostring(err)
    end
    return okWrite
end

task.spawn(function()
    task.wait(0.2)
    if CONFIG.AutoSave then
        cfgSaveNow(true)
    end
    while configSaverAlive do
        task.wait(0.3)
        if CONFIG.AutoSave then
            local okSer, text = pcall(cfgSerialize)
            if okSer and type(text) == "string" and text ~= lastSavedConfigText then
                cfgSaveNow(false)
            end
        end
    end
end)

-- ============================================================================
-- [15/52] src/core/services.lua
-- Serviços do Roblox, identidade de thread e buffer de logs.
-- ============================================================================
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

-- ============================================================================
-- [16/52] src/core/dev_console.lua
-- Bloqueio do console do Roblox (F9) e função log().
-- ============================================================================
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

-- ============================================================================
-- [17/52] src/core/game_modules.lua
-- Require seguro dos módulos do jogo (Block, M2, CombatConfig etc.).
-- ============================================================================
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
        local mod = safeRequirePath(ReplicatedStorage, { "Packages", "CombatUtils" })
        if not mod then
            local ok, m = pcall(function()
                local pk = ReplicatedStorage:FindFirstChild("Packages")
                local cu = pk and pk:FindFirstChild("CombatUtils") or ReplicatedStorage:FindFirstChild("CombatUtils")
                if cu then
                    return require(cu)
                end
            end)
            if ok and type(m) == "table" then
                mod = m
            end
        end
        CombatUtilsCache = mod or false
    end
    return CombatUtilsCache or nil
end

-- ============================================================================
-- [18/52] src/core/network.lua
-- Canais de rede/broadcast do jogo (CombatBroadcastURE etc.).
-- ============================================================================
-- ===================== CANAIS DE BROADCAST =========================
local Network = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Network")
local BroadcastURE = Network:WaitForChild("CombatBroadcastURE")       -- UnreliableRemoteEvent
local ClientRemote = Network:WaitForChild("CombatClientRemoteEvent") -- RemoteEvent

-- ============================================================================
-- [19/52] src/core/state.lua
-- Estado compartilhado, lista de conexões e utilitário track().
-- ============================================================================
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

-- ============================================================================
-- [20/52] src/core/helpers.lua
-- Helpers gerais: serverNow, ping, personagem, HRP, distância e msToSec.
-- ============================================================================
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

-- ============================================================================
-- [21/52] src/combat/anim_timing.lua
-- Helpers de animação/timing do M1 (estilo, attack speed, windup, combo).
-- ============================================================================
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

-- ============================================================================
-- [22/52] src/features/fov.lua
-- Cálculo de FOV/câmera (getFovFrame, isInFOV) e validação de personagens.
-- ============================================================================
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

-- ============================================================================
-- [23/52] src/features/lok_speed.lua
-- Lok Speed: puxa a câmera para o atacante fora do FOV do Parry.
-- ============================================================================
-- ===================== LOK SPEED (CÂMERA NO FOV DO PARRY) ============
-- Só puxa a câmera quando um inimigo está PRESTES A BATER (telegrafo de
-- M1Windup / StyleCritWindup / fallback do crit) e ele está FORA do FOV do
-- Auto Parry (mesma referência do isInFOV: direção horizontal da câmera).
-- Puxa suave no eixo Y (mantém pitch/roll/posição) até ele entrar no FOV;
-- dentro do FOV não interfere. Prioriza o atacante válido mais próximo.
-- Slider 0..20 (CONFIG.LokSpeed): 0 = desligado; 20 = velocidade máxima.
-- Humanize (CONFIG.LokSpeedHumanize): rampa de aceleração/frenagem suave.
state.lokSpeed = (function()
    local BIND = "GakuranAutoCombat_LokSpeed"
    local attacks = {}
    local cur = { target = nil, vel = 0, lastStep = nil, speedVar = 1 }

    local function wrap(a)
        return (a + math.pi) % (2 * math.pi) - math.pi
    end
    local function isValidEnemy(m, localChar)
        if not m or m == localChar or not m:IsA("Model") then
            return false
        end
        if not m.Parent or not m:IsDescendantOf(Workspace) then
            return false
        end
        local hum = m:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then
            return false
        end
        if m:GetAttribute("Ragdoll") == true or m:GetAttribute("Downed") == true then
            return false
        end
        return m:FindFirstChild("HumanoidRootPart") ~= nil
    end

    -- Chamado nos telegrafos de golpe: o inimigo "vai bater".
    local function onAttack(model)
        local speed = math.clamp(tonumber(CONFIG.LokSpeed) or 0, 0, 100)
        if speed <= 0 or not model then
            return
        end
        local lc = getLocalChar()
        if not isValidEnemy(model, lc) then
            return
        end
        local hrp = lc and lc:FindFirstChild("HumanoidRootPart")
        local ehrp = model:FindFirstChild("HumanoidRootPart")
        if not hrp or not ehrp then
            return
        end
        -- Só se o atacante estiver dentro do alcance configurado do Lok
        -- Speed (evita puxar a câmera pra luta de outros jogadores longe).
        local maxDist = math.clamp(tonumber(CONFIG.LokSpeedRange) or 45, 5, 200)
        if (ehrp.Position - hrp.Position).Magnitude > maxDist then
            return
        end
        local now = os.clock()
        attacks[model] = now + 1.0
        cur.speedVar = 0.9 + math.random() * 0.2
    end

    local function pickTarget(char, myPos, now)
        local best, bestD = nil, math.huge
        local maxDist = math.clamp(tonumber(CONFIG.LokSpeedRange) or 45, 5, 200)
        for m, exp in pairs(attacks) do
            if exp < now or not isValidEnemy(m, char) then
                attacks[m] = nil
            else
                local hrp = m:FindFirstChild("HumanoidRootPart")
                local d = (hrp.Position - myPos).Magnitude
                if d > maxDist then
                    attacks[m] = nil
                elseif d < bestD then
                    best, bestD = m, d
                end
            end
        end
        return best
    end

    local function step()
        local speed = math.clamp(tonumber(CONFIG.LokSpeed) or 0, 0, 100)
        if speed <= 0 then
            if next(attacks) ~= nil then
                attacks = {}
            end
            cur.vel = 0
            cur.target = nil
            return
        end

        local char = getLocalChar()
        if not char then
            return
        end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local cam = Workspace.CurrentCamera
        if not hrp or not cam then
            return
        end
        local now = os.clock()
        local enemy = pickTarget(char, hrp.Position, now)
        cur.target = enemy
        if not enemy then
            cur.vel = 0
            return
        end
        -- Mesma checagem do Auto Parry (isInFOV -> getFovFrame usa a direção
        -- horizontal da câmera). Já dentro do FOV: não interfere.
        if isInFOV(enemy, CONFIG.ParryFOV) then
            attacks[enemy] = nil
            cur.vel = 0
            return
        end
        local ehrp = enemy:FindFirstChild("HumanoidRootPart")
        if not ehrp then
            return
        end
        local camPos = cam.CFrame.Position
        local to = Vector3.new(ehrp.Position.X - camPos.X, 0, ehrp.Position.Z - camPos.Z)
        if to.Magnitude < 0.05 then
            return
        end
        local look = cam.CFrame.LookVector
        local flat = Vector3.new(look.X, 0, look.Z)
        if flat.Magnitude < 1e-3 then
            return
        end
        local curYaw = math.atan2(-flat.X, -flat.Z)
        local toYaw = math.atan2(-to.X, -to.Z)
        local diff = wrap(toYaw - curYaw)
        if math.abs(diff) < 0.002 then
            cur.vel = 0
            return
        end
        local dt = math.clamp(now - (cur.lastStep or (now - 0.016)), 0.001, 0.05)
        cur.lastStep = now
        -- 1..100: ~0.6 rad/s (~35°/s) no 1, ~5.4 rad/s (~310°/s) no 20
        -- (mesma sensação de antes) e até ~25 rad/s (~1430°/s) no 100.
        local rate = (0.35 + (speed / 100) * 24.65) * cur.speedVar
        local maxStep
        if CONFIG.LokSpeedHumanize ~= false then
            -- Humanize: acelera suave (rampa tau), freia ao chegar perto do
            -- FOV e varia levemente a velocidade por telegrafo.
            local targetVel = rate * math.clamp(math.abs(diff) / 0.35, 0.25, 1)
            local tau = 0.10
            cur.vel = cur.vel + (targetVel - cur.vel) * math.clamp(dt / tau, 0, 1)
            maxStep = cur.vel * dt
        else
            cur.vel = 0
            maxStep = rate * dt
        end
        local stepA = math.clamp(diff, -maxStep, maxStep)
        cam.CFrame = CFrame.new(camPos) * CFrame.Angles(0, stepA, 0) * (cam.CFrame - camPos)
    end

    pcall(function()
        RunService:UnbindFromRenderStep(BIND)
    end)
    RunService:BindToRenderStep(BIND, Enum.RenderPriority.Camera.Value + 1, function(dt)
        pcall(step, dt)
    end)
    return {
        onAttack = onAttack,
        stop = function()
            pcall(function()
                RunService:UnbindFromRenderStep(BIND)
            end)
        end,
    }
end)()

-- ============================================================================
-- [24/52] src/features/lok_speed_blatant.lua
-- Lok Speed Blatante: gira o personagem para o atacante fora do FOV.
-- ============================================================================
-- ===================== LOK SPEED BLATANTE (GIRA O PERSONAGEM) ========
-- Na hora do hit (quando o Auto Parry prensa o Block), se o agressor
-- estiver FORA do FOV do Auto Parry, gira o PERSONAGEM (HRP) na direção
-- dele com velocidade máxima configurável (CONFIG.LokSpeedBlatantSpeed em
-- graus/s, aplicada por frame com dt, nunca instantânea). Não mexe na câmera.
state.blatantTurn = (function()
    local BIND = "GakuranAutoCombat_LokBlatant"
    local active = nil

    local function wrap(a)
        return (a + math.pi) % (2 * math.pi) - math.pi
    end
    local function stop()
        local s = active
        if not s then
            return
        end
        active = nil
        pcall(function()
            RunService:UnbindFromRenderStep(BIND)
        end)
        if s.hum and s.hum.Parent and s.prevAutoRotate ~= nil then
            pcall(function()
                if s.hum.AutoRotate == false then
                    s.hum.AutoRotate = s.prevAutoRotate
                end
            end)
        end
    end

    local function start(attacker)
        if CONFIG.LokSpeedBlatant ~= true then
            return
        end
        local speed = math.clamp(tonumber(CONFIG.LokSpeedBlatantSpeed) or 540, 0, 2880)
        if speed <= 0 or not attacker then
            return
        end
        local char = getLocalChar()
        if not char or char == attacker then
            return
        end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then
            return
        end
        -- Só vira se o agressor estiver FORA do FOV do Auto Parry.
        if isInFOV(attacker, CONFIG.ParryFOV) then
            return
        end
        stop()
        local hum = char:FindFirstChildOfClass("Humanoid")
        local s = {
            char = char,
            hum = hum,
            target = attacker,
            untilAt = os.clock() + 0.7,
            yaw = math.atan2(-hrp.CFrame.LookVector.X, -hrp.CFrame.LookVector.Z),
            prevAutoRotate = nil,
        }
        if hum then
            s.prevAutoRotate = hum.AutoRotate
            pcall(function()
                hum.AutoRotate = false
            end)
        end
        active = s
        local function step(dt)
            local cur = active
            if not cur then
                return
            end
            local c = getLocalChar()
            local hrp2 = c and c:FindFirstChild("HumanoidRootPart")
            local t = cur.target
            local thum = t and t:FindFirstChildOfClass("Humanoid")
            if not hrp2 or c ~= cur.char or not t or not t.Parent or not thum
                or thum.Health <= 0 or os.clock() >= cur.untilAt then
                stop()
                return
            end
            local thrp = t:FindFirstChild("HumanoidRootPart")
            if not thrp then
                stop()
                return
            end
            local to = Vector3.new(thrp.Position.X - hrp2.Position.X, 0, thrp.Position.Z - hrp2.Position.Z)
            if to.Magnitude < 1e-3 then
                stop()
                return
            end
            local targetYaw = math.atan2(-to.X, -to.Z)
            local diff = wrap(targetYaw - cur.yaw)
            if math.abs(diff) < 0.015 then
                stop()
                return
            end
            local maxStep = math.rad(speed) * math.clamp(dt or 0.016, 0.001, 0.05)
            cur.yaw = cur.yaw + math.clamp(diff, -maxStep, maxStep)
            hrp2.CFrame = CFrame.new(hrp2.Position) * CFrame.Angles(0, cur.yaw, 0)
            pcall(function()
                hrp2.AssemblyAngularVelocity = Vector3.zero
            end)
            if cur.hum and cur.hum.AutoRotate == true then
                pcall(function()
                    cur.hum.AutoRotate = false
                end)
            end
        end
        pcall(function()
            RunService:UnbindFromRenderStep(BIND)
        end)
        RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, function(dt)
            pcall(step, dt)
        end)
    end

    return { start = start, stop = stop }
end)()

-- ============================================================================
-- [25/52] src/combat/parry.lua
-- Block/Auto Parry: releaseBlock, pressBlock e fila de hits (addHit).
-- ============================================================================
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

    local char = getLocalChar()
    if not char or not canUseCombat(char) then
        return false
    end
    if not state.heldBlock and char:GetAttribute("Blocking") == true then
        -- Já existe um bloqueio ativo (provavelmente o jogador segurando F).
        -- Não mexemos nele para não atrapalhar o input manual.
        return false
    end

    if attacker and state.blatantTurn then
        pcall(state.blatantTurn.start, attacker)
    end
    local ok, err = pcall(Block.Block)
    if not ok then
        log("[Gakuran AC] Block.Block erro:", err)
        return false
    end
    -- Block.Block() retorna sem erro quando BlockCooldown esta ativo. Nesse
    -- caso devolvemos false para o heartbeat tentar de novo no proximo frame
    -- (importante em multi-hits: o 2o hit pode cair ~0.4s depois do 1o).
    if char:GetAttribute("BlockCooldown") == true then
        cvhubDiag(state, CONFIG.Debug, string.format(
            "BLOCK_REFUSED kind=%s cooldown=%s blocking=%s stunned=%s parryBuf=%s guardBroken=%s",
            tostring(kind), tostring(char:GetAttribute("BlockCooldown")),
            tostring(char:GetAttribute("Blocking")), tostring(char:GetAttribute("Stunned")),
            tostring(char:GetAttribute("ParryBuffered")), tostring(char:GetAttribute("GuardBroken"))
        ))
        return false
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

    local missChance = math.clamp(tonumber(CONFIG.ParryMissChance) or 0, 0, 100)
    state.hits[#state.hits + 1] = {
        t = hitTime,
        tail = math.max(0.02, tail or msToSec(CONFIG.BlockHoldAfterHitMs)),
        kind = kind or "?",
        src = src,
        fallback = fallback and true or false,
        fov = (type(fov) == "number") and fov or CONFIG.ParryFOV,
        combo = combo,
        miss = (missChance > 0) and (math.random() * 100 < missChance) or false,
    }
end

-- ============================================================================
-- [26/52] src/combat/counter.lua
-- Auto Counter: agenda o M2 e envia input real/módulo do jogo.
-- ============================================================================
-- ========================= AUTO COUNTER ============================
local function getCounterDelaySeconds()
    return math.max(0, (tonumber(CONFIG.CounterDelayMs) or 0) / 1000)
end

local function scheduleCounter(src)
    if not CONFIG.AutoCounter or not M2 then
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

-- ============================================================================
-- [27/52] src/combat/ap_breaker.lua
-- AP Breaker: animações falsas de M1 para enganar o parry inimigo.
-- ============================================================================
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

-- ============================================================================
-- [28/52] src/features/dsync.lua
-- DSync: hook de CFrame/HumanoidRootPart para dessincronizar a posição.
-- ============================================================================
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

-- ============================================================================
-- [29/52] src/combat/counter_exec.lua
-- Execução/verificação da tentativa de counter (estimar, disparar, verificar).
-- ============================================================================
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
    local how = fireCounterInput()
    if not how then
        log("Counter falhou: não conseguiu enviar a tecla nem chamar o módulo M2")
        state.pendingCounterSrc = nil
        state.pendingCounterFOV = nil
        state.counterAttempts = 0
        return
    end
    state.counterVerifyAt = os.clock() + 0.07
    log(string.format("AUTO COUNTER tentativa %d via %s", state.counterAttempts, how))
end

-- ============================================================================
-- [30/52] src/features/rturn.lua
-- Virada do R: controla a rotação do personagem e o timing por estilo.
-- ============================================================================
-- ===================== VIRADA DO R (SÓ O PERSONAGEM) ================
-- Estilo LocalScript: ao apertar R, desliga Humanoid.AutoRotate e gira o
-- HumanoidRootPart no eixo Y com velocidade máxima TURN_SPEED (graus/s,
-- aplicada por frame com dt no RenderStepped, nunca instantâneo):
--   - vira SIDE_ANGLE graus para o lado do inimigo mais próximo;
--   - espera HIT_DELAY - RETURN_EARLY segundos;
--   - volta a encarar o inimigo recalculando o ângulo todo frame até o hit;
--   - no fim religa o AutoRotate.
-- Tuneis no topo do arquivo: TURN_SPEED, SIDE_ANGLE, HIT_DELAY, RETURN_EARLY.
state.rTurn = (function()
    local active = nil
    local conn = nil
    local statusText = "Virada R: aguardando R"

    local function wrap(a)
        return (a + math.pi) % (2 * math.pi) - math.pi
    end
    local function flatUnit(v)
        local f = Vector3.new(v.X, 0, v.Z)
        if f.Magnitude < 1e-4 then
            return nil
        end
        return f.Unit
    end
    local function nearestEnemy(char, myPos)
        local best, bestD = nil, math.huge
        local function consider(m)
            if not m or m == char or not m:IsA("Model") then
                return
            end
            local hum = m:FindFirstChildOfClass("Humanoid")
            if not hum or hum.Health <= 0 then
                return
            end
            local hrp = m:FindFirstChild("HumanoidRootPart")
            if not hrp then
                return
            end
            local d = (hrp.Position - myPos).Magnitude
            if d < bestD then
                best, bestD = m, d
            end
        end
        local plist = Players:GetPlayers()
        for i = 1, #plist do
            local plr = plist[i]
            if plr ~= LocalPlayer then
                consider(plr.Character)
            end
        end
        local ok, kids = pcall(function()
            return Workspace:GetChildren()
        end)
        if ok and type(kids) == "table" then
            for i = 1, #kids do
                local c = kids[i]
                if c:IsA("Model") then
                    consider(c)
                elseif c:IsA("Folder") and c.Name ~= "Camera" then
                    local ok2, subs = pcall(function()
                        return c:GetChildren()
                    end)
                    if ok2 and type(subs) == "table" then
                        for j = 1, #subs do
                            if subs[j]:IsA("Model") then
                                consider(subs[j])
                            end
                        end
                    end
                end
            end
        end
        return best, bestD
    end

    local function finish()
        local s = active
        if not s then
            return
        end
        active = nil
        if conn then
            pcall(function()
                RunService:UnbindFromRenderStep("GakuranAutoCombat_RTurn")
            end)
            conn = nil
        end
        if s.hum and s.hum.Parent then
            pcall(function()
                s.hum.AutoRotate = true
            end)
        end
    end

    local function start(char)
        if not RTURN_ENABLED then
            return
        end
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hrp or not hum then
            return
        end
        finish()
        local styleKey = "basic"
        local okStyle, sk = pcall(getStyleKey, char)
        if okStyle and type(sk) == "string" then
            styleKey = sk
        end
        local hitDelayR = nil
        local firstHitR = nil
        local nextGapR = nil
        if type(cvhubCritTimingFromConfig) == "function" then
            local okW, w, spdW, durW, listW = pcall(cvhubCritTimingFromConfig, state, char, getStyleKey, getCombatConfig, getCombatUtils, safeRequirePath, ReplicatedStorage)
            if okW and type(w) == "number" and w > 0 then
                hitDelayR = w
                if string.lower(tostring(styleKey or "")) == "boxing" then
                    -- Boxe: o M2 tem mais de um toque. O retorno so comeca
                    -- depois do primeiro hit real (evento M2Hit); aqui so
                    -- estimamos o intervalo ate o proximo toque.
                    local firstHit = w
                    local gap = nil
                    if type(listW) == "table" and #listW >= 2 then
                        local second = tonumber(listW[2])
                        if second and second > firstHit then
                            gap = second - firstHit
                        end
                    end
                    if not gap then
                        -- Boxing V1 nao traz M2MultiHitDelays no config: o 2o
                        -- toque cai ~1 hitbox delay escalado depois do 1o.
                        local rawD = nil
                        local CC = getCombatConfig and getCombatConfig() or nil
                        if CC and type(CC.GetStyleM2HitboxDelay) == "function" then
                            local okD, d = pcall(CC.GetStyleM2HitboxDelay, "boxing")
                            if okD and type(d) == "number" and d > 0 then
                                rawD = d
                            end
                        end
                        gap = 0.442
                        local spd = math.max(0.05, tonumber(spdW) or 1)
                        if CC and type(CC.GetScaledHitboxDelay) == "function" then
                            local okG, g = pcall(CC.GetScaledHitboxDelay, rawD or 0.43, spd)
                            if okG and type(g) == "number" and g > 0 then
                                gap = g
                            elseif rawD then
                                gap = rawD / spd
                            end
                        elseif rawD then
                            gap = rawD / spd
                        end
                    end
                    if type(gap) == "number" and gap > 0 then
                        firstHitR = firstHit
                        nextGapR = gap
                        hitDelayR = firstHit + gap
                    end
                end
            end
        end
        if not hitDelayR then
            local styleDelays = { boxing = 0.442, karate = 0.500, ali = 0.542, taijutsu = 0.550, basic = 0.617, kyokushin = 0.650 }
            hitDelayR = styleDelays[styleKey] or math.max(0.02, tonumber(HIT_DELAY) or 0.45)
        end
        local clampedHit = math.clamp(hitDelayR, 0.08, 3.0)
        local clampedFirst = firstHitR and math.clamp(firstHitR, 0, clampedHit) or 0
        local boxGap = firstHitR and (tonumber(nextGapR) or math.max(0, clampedHit - clampedFirst)) or 0
        local s = {
            char = char,
            hum = hum,
            pressAt = os.clock(),
            yaw = math.atan2(-hrp.CFrame.LookVector.X, -hrp.CFrame.LookVector.Z),
            hitDelay = clampedHit,
            notBefore = clampedFirst,
            firstEst = clampedFirst,
            boxing = firstHitR ~= nil,
            boxGap = boxGap,
            hitSeen = false,
            enemy = nearestEnemy(char, hrp.Position),
        }
        hum.AutoRotate = false
        active = s
        statusText = string.format("Virada R: %.0f graus/s | volta %.0fms | lead %.0fms",
            tonumber(CONFIG.RTurnSpeed) or TURN_SPEED or 780,
            tonumber(CONFIG.RTurnBackTimeMs) or 130,
            tonumber(CONFIG.RTurnLeadMs) or 100)
        -- RenderStep na prioridade Last: roda DEPOIS do personagem/camera do
        -- jogo, entao a rotacao nao briga com o facing/anim do M2 (sem tremer).
        local stepFn = (function(dt)
            local cur = active
            if not cur then
                return
            end
            local c = getLocalChar()
            local hrp2 = c and c:FindFirstChild("HumanoidRootPart")
            if not hrp2 or c ~= cur.char or not cur.hum.Parent then
                finish()
                return
            end
            local myPos = hrp2.Position
            -- Mantem o inimigo travado no do aperto do R (evita trocar de
            -- alvo e tremer quando dois estao quase na mesma distancia);
            -- so reescolhe se ele morrer/sumir.
            local enemy = cur.enemy
            local ehum = enemy and enemy:FindFirstChildOfClass("Humanoid")
            if not enemy or not ehum or ehum.Health <= 0 or not enemy.Parent then
                enemy = nearestEnemy(c, myPos)
                cur.enemy = enemy
            end
            local ehrp = enemy and enemy:FindFirstChild("HumanoidRootPart")
            if not ehrp then
                finish()
                return
            end
            local to = flatUnit(ehrp.Position - myPos)
            if not to then
                finish()
                return
            end
            local enemyYaw = math.atan2(-to.X, -to.Z)
            local elapsed = os.clock() - cur.pressAt
            local dirSign = (CONFIG.RTurnSide == "esq") and -1 or 1
            local goal = enemyYaw + math.pi * dirSign
            local turnSpeed = math.max(0, tonumber(CONFIG.RTurnSpeed) or TURN_SPEED or 780)
            local waitingBoxHit = cur.boxing and not cur.hitSeen
            if waitingBoxHit then
                -- Boxe: fica virado de costas ate o primeiro hit real do M2
                -- (evento M2Hit). Se o M2 nao acertar (whiff), solta depois.
                local timeout = math.max(0.3, (tonumber(cur.firstEst) or 0.45) + 0.6)
                if elapsed > timeout then
                    finish()
                    return
                end
            end
            local hitDelay = math.max(0.08, tonumber(cur.hitDelay) or tonumber(HIT_DELAY) or 0.45)
            local backTime = math.clamp((tonumber(CONFIG.RTurnBackTimeMs) or 130) / 1000, 0.02, 1.0)
            local lead = math.clamp((tonumber(CONFIG.RTurnLeadMs) or 100) / 1000, 0, math.max(0, hitDelay - 0.02))
            local notBefore = math.clamp(tonumber(cur.notBefore) or 0, 0, hitDelay)
            local returnEnd, returnStart
            if waitingBoxHit then
                returnEnd = hitDelay
                returnStart = hitDelay
            else
                returnEnd = math.max(notBefore, hitDelay - lead)
                returnStart = math.max(notBefore, returnEnd - backTime)
                if returnStart > returnEnd then
                    returnStart = returnEnd
                end
            end
            if waitingBoxHit or elapsed < returnStart then
                -- Fase 1: vira de costas (180 graus do inimigo) na velocidade Back Turn Speed.
                local diff = wrap(goal - cur.yaw)
                local maxStep = math.rad(turnSpeed) * dt
                if maxStep > 0 then
                    cur.yaw = cur.yaw + math.clamp(diff, -maxStep, maxStep)
                end
            elseif elapsed < returnEnd then
                -- Fase 2: volta a encarar o inimigo em Turn Back Time.
                local remaining = math.max(0.001, returnEnd - elapsed)
                local diff = wrap(enemyYaw - cur.yaw)
                cur.yaw = cur.yaw + diff * math.clamp(dt / remaining, 0, 1)
            else
                -- Fase 3: encarando o inimigo durante o Back Turn Lead ate o hit.
                cur.yaw = enemyYaw
            end
            hrp2.CFrame = CFrame.new(myPos) * CFrame.Angles(0, cur.yaw, 0)
            pcall(function()
                hrp2.AssemblyAngularVelocity = Vector3.zero
            end)
            if cur.hum.AutoRotate == true then
                cur.hum.AutoRotate = false
            end
            if (not waitingBoxHit) and elapsed >= hitDelay then
                finish()
            end
        end)
        conn = true
        pcall(function()
            RunService:UnbindFromRenderStep("GakuranAutoCombat_RTurn")
        end)
        RunService:BindToRenderStep("GakuranAutoCombat_RTurn", Enum.RenderPriority.Last.Value, function(dt)
            pcall(stepFn, dt)
        end)
    end

    local bindConn = UserInputService.InputBegan:Connect(function(input, processed)
        state.runHome(function()
            if not RTURN_ENABLED then
                return
            end
            local kc = input.KeyCode
            if kc ~= Enum.KeyCode.R and kc ~= Enum.KeyCode.ButtonR1 then
                return
            end
            local okF, focused = pcall(function()
                return UserInputService:GetFocusedTextBox()
            end)
            if okF and focused then
                return
            end
            local char = getLocalChar()
            if char then
                start(char)
            end
        end)
    end)

    return {
        finish = finish,
        start = start,
        isActive = function()
            return active ~= nil
        end,
        -- Alinha o timing do boxe ao primeiro hit real do M2 local (evento M2Hit).
        noteSelfHit = function(attackerName, victimName)
            local s = active
            if not s or not s.boxing then
                return
            end
            local myName = LocalPlayer.Name
            if attackerName ~= myName and attackerName ~= (s.char and s.char.Name) then
                return
            end
            local nowAt = os.clock() - s.pressAt
            if not s.hitSeen then
                if nowAt < 0.03 then
                    return
                end
                local gap = tonumber(s.boxGap) or 0.442
                if gap <= 0 then
                    gap = 0.442
                end
                s.hitSeen = true
                s.firstHitAt = nowAt
                s.notBefore = nowAt
                s.hitDelay = nowAt + gap
                s.boxGap = gap
            else
                -- Segundo toque real: encerra a virada junto com o fim do golpe.
                local first = tonumber(s.firstHitAt) or nowAt
                if nowAt > first + 0.02 and nowAt < (tonumber(s.hitDelay) or nowAt) then
                    s.hitDelay = nowAt
                end
            end
        end,
        getStatus = function()
            return statusText
        end,
        destroy = function()
            finish()
            if bindConn then
                pcall(function()
                    bindConn:Disconnect()
                end)
                bindConn = nil
            end
        end,
    }
end)()

-- ============================================================================
-- [31/52] src/combat/detection.lua
-- Detecção de golpes (M1Windup, StyleCritWindup, animações e atributos).
-- ============================================================================
-- ===================== DETECÇÃO DE GOLPES ==========================
-- Facing Strictness (0..100%): 0 = desligado. Acima de 0, o Auto Parry so
-- levanta o Block se o atacante estiver virado pra voce no momento do golpe.
-- Mapeamento: strictness 50 => dot >= 0.50 (~60 graus), 100 => ~2.5 graus.
local function cvhubFacingStrictCheck(attacker, localChar)
    local strict = tonumber(CONFIG.FacingStrictness) or 0
    if strict <= 0 then
        return true, "off"
    end
    if not attacker or not localChar then
        return true, "sem alvo"
    end
    local ok, dot = pcall(function()
        local aRoot = attacker:FindFirstChild("HumanoidRootPart")
        local lRoot = localChar:FindFirstChild("HumanoidRootPart")
        if not aRoot or not lRoot then
            return nil
        end
        local dx = lRoot.Position.X - aRoot.Position.X
        local dz = lRoot.Position.Z - aRoot.Position.Z
        local flatDist = math.sqrt(dx * dx + dz * dz)
        if flatDist < 1e-3 then
            return 1
        end
        local look = aRoot.CFrame.LookVector
        local lx = look.X
        local lz = look.Z
        local lookFlat = math.sqrt(lx * lx + lz * lz)
        if lookFlat < 1e-3 then
            return 1
        end
        return ((lx / lookFlat) * (dx / flatDist)) + ((lz / lookFlat) * (dz / flatDist))
    end)
    if not ok or type(dot) ~= "number" then
        return true, "sem geometria"
    end
    local need = math.clamp(strict / 100, 0, 0.999)
    if dot >= need then
        return true, string.format("dot=%.2f", dot)
    end
    return false, string.format("dot=%.2f < %.2f", dot, need)
end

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

    if not dist or dist > CONFIG.ParryRange then
        return
    end
    -- Lok Speed: o cara vai bater; se estiver fora do FOV do Parry, puxa a câmera.
    if (tonumber(CONFIG.LokSpeed) or 0) > 0 and state.lokSpeed then
        pcall(state.lokSpeed.onAttack, charModel)
    end
    -- FOV do Auto Parry: M1 fora do campo de visão não ativa o parry
    -- (com Lok Speed ativo, agenda mesmo assim e revalida o FOV no press).
    if not isInFOV(charModel, CONFIG.ParryFOV) then
        if (tonumber(CONFIG.LokSpeed) or 0) <= 0 and CONFIG.LokSpeedBlatant ~= true then
            if CONFIG.Debug then
                log(string.format("M1 de %s ignorado: fora do FOV (%d graus)", charModel.Name, math.floor(CONFIG.ParryFOV + 0.5)))
            end
            return
        end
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
        return
    end
    if not isAlive(model) then
        return
    end
    local dist = getDistance(model, lc)
    if not dist then
        return
    end


    if (tonumber(CONFIG.LokSpeed) or 0) > 0 and state.lokSpeed then
        pcall(state.lokSpeed.onAttack, model)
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
    -- Crits (M2) costumam ter dash/lunge: aceita um alcance maior no telem (ex.: boxing).
    local critRange = math.max((tonumber(CONFIG.ParryRange) or 26) + 14, 70)
    if CONFIG.AutoParry and CONFIG.ParryCrit and dist <= critRange then
        if not isInFOV(model, CONFIG.ParryFOV) and (tonumber(CONFIG.LokSpeed) or 0) <= 0 and CONFIG.LokSpeedBlatant ~= true then
            if CONFIG.Debug then
                log(string.format("Parry do crit ignorado: %s fora do FOV (%d graus)",
                    model.Name, math.floor(CONFIG.ParryFOV + 0.5)))
            end
            return
        end
        local wind, spd, dur, windSrc, windList = cvhubCritResolveTiming(
            state, model, getStyleKey, getCombatConfig, getCombatUtils,
            safeRequirePath, ReplicatedStorage, preSpeed, postSpeed, remapClip,
            CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
        )
        do
            local spdEvt = tonumber(postSpeed)
            if spdEvt and spdEvt > 0 and state.lastCritSpeed then
                state.lastCritSpeed[model] = spdEvt
            end
            local hitTxt = {}
            for i = 1, #(windList or {}) do
                hitTxt[i] = string.format("%.3f", windList[i])
            end
            cvhubDiag(state, CONFIG.Debug, string.format(
                "CRIT timing model=%s style=%s wind=%.3f src=%s spd=%.2f dur=%.3f pre=%s post=%s clip=%s hits=[%s] lat=%.3f",
                model.Name, tostring(getStyleKey(model)), wind, tostring(windSrc), spd, dur,
                tostring(preSpeed), tostring(postSpeed), tostring(remapClip),
                table.concat(hitTxt, ","), cvhubLatency(state, getPing)
            ))
        end

        local lat = cvhubLatency(state, getPing)
        local baseNow = serverNow() - lat
        local hitStart = baseNow + wind
        if type(windList) ~= "table" or #windList == 0 then
            windList = { wind }
        end
        for i = 1, #windList do
            addHit(baseNow + windList[i], dur + msToSec(CONFIG.BlockHoldAfterHitMs), "Crit", model, false, CONFIG.ParryFOV)
        end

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
    if (tonumber(CONFIG.LokSpeed) or 0) > 0 and state.lokSpeed then
        pcall(state.lokSpeed.onAttack, model)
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

    -- Crits (M2) costumam ter dash/lunge: aceita um alcance maior no telem (ex.: boxing).
    local critRange = math.max((tonumber(CONFIG.ParryRange) or 26) + 14, 70)
    if CONFIG.AutoParry and CONFIG.ParryCrit and dist <= critRange then
        if not isInFOV(model, CONFIG.ParryFOV) and (tonumber(CONFIG.LokSpeed) or 0) <= 0 and CONFIG.LokSpeedBlatant ~= true then
            if CONFIG.Debug then
                log(string.format("Parry do crit ignorado: %s fora do FOV (%d graus)",
                    model.Name, math.floor(CONFIG.ParryFOV + 0.5)))
            end
            return
        end
        local wind, spd, dur, _, windList = cvhubCritResolveTiming(
            state, model, getStyleKey, getCombatConfig, getCombatUtils,
            safeRequirePath, ReplicatedStorage, nil, nil, nil,
            CONFIG.CritDefaultHitboxDurationMs, CONFIG.CritFallbackWindupMs
        )
        do
            local hitTxt = {}
            for i = 1, #(windList or {}) do
                hitTxt[i] = string.format("%.3f", windList[i])
            end
            cvhubDiag(state, CONFIG.Debug, string.format(
                "FALLBACK attr timing model=%s style=%s wind=%.3f spd=%.2f dur=%.3f hits=[%s] lat=%.3f",
                model.Name, tostring(getStyleKey(model)), wind, spd, dur,
                table.concat(hitTxt, ","), cvhubLatency(state, getPing)
            ))
        end
        local lat = cvhubLatency(state, getPing)
        local baseNow = serverNow() - lat
        if type(windList) ~= "table" or #windList == 0 then
            windList = { wind }
        end
        for i = 1, #windList do
            addHit(baseNow + windList[i], dur + msToSec(CONFIG.BlockHoldAfterHitMs), "Crit", model, true, CONFIG.ParryFOV)
        end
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
        pcall(function()
            if model:GetAttribute("M2Cooldown") == true then
                onCritAttribute(model)
            end
        end)
    end))
    if model:GetAttribute("Sprinting") == true then
        state.lastSprintAt[model] = os.clock()
    end
    track(model:GetAttributeChangedSignal("Sprinting"):Connect(function()
        pcall(function()
            if model:GetAttribute("Sprinting") == true then
                state.lastSprintAt[model] = os.clock()
            end
        end)
    end))
    pcall(hookCharacterAnimations, model)
end

-- ============================================================================
-- [32/52] src/combat/network_events.lua
-- Handlers de eventos de rede (perfect block, broadcasts).
-- ============================================================================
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

    elseif eventName == "M2Hit" or eventName == "M2Blocked" or eventName == "M2GuardBroken" then
        local attackerName, victimName = ...
        if state.rTurn and type(state.rTurn.noteSelfHit) == "function" then
            state.rTurn.noteSelfHit(attackerName, victimName)
        end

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

track(BroadcastURE.OnClientEvent:Connect(function(...)
    pcall(onNetEvent, ...)
end))
track(ClientRemote.OnClientEvent:Connect(function(...)
    pcall(onNetEvent, ...)
end))

-- ============================================================================
-- [33/52] src/combat/main_loop.lua
-- Loop principal (Heartbeat): expira hits, solta block, agenda counter etc.
-- ============================================================================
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
    if cur.miss then
        -- Miss chance: esse golpe foi sorteado para NÃO levar parry.
        if CONFIG.Debug then
            log(string.format("Parry ignorado (Miss chance) | %s de %s", tostring(cur.kind), tostring(cur.src and cur.src.Name)))
        end
        table.remove(state.hits, 1)
        if state.heldBlock and now >= state.blockReleaseAt then
            releaseBlock("done")
        end
        return
    end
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
                        if hitFOV < 359.5 and not isInFOV(cur.src, hitFOV) and CONFIG.LokSpeedBlatant ~= true then
                            inRange = false
                            cancelReason = string.format("fora do FOV (%d graus)", math.floor(hitFOV + 0.5))
                        end
                    end
                else
                    -- Crit com Lok Speed: revalida o FOV no press (a câmera foi
                    -- puxada durante o windup pra colocar o atacante no FOV).
                    if (tonumber(CONFIG.LokSpeed) or 0) > 0 then
                        local hitFOV = (type(cur.fov) == "number") and cur.fov or CONFIG.ParryFOV
                        if hitFOV < 359.5 and not isInFOV(cur.src, hitFOV) and CONFIG.LokSpeedBlatant ~= true then
                            inRange = false
                            cancelReason = string.format("fora do FOV (%d graus)", math.floor(hitFOV + 0.5))
                        end
                    end
                end
            end
            local facingStrictDot = nil
            if (tonumber(CONFIG.FacingStrictness) or 0) > 0 then
                facingStrictDot = math.clamp(CONFIG.FacingStrictness / 100, 0, 0.999)
            end
            if inRange and CONFIG.OnlyFacingMe and cur.kind == "M1" and cur.src then
                local willHit, whyHit = cvhubM1WouldHit(
                    cur.src, char, getStyleKey(cur.src), cur.combo,
                    cur.t, now, getCombatConfig, getCombatUtils, facingStrictDot
                )
                if not willHit then
                    inRange = false
                    cancelReason = "Only Facing Me: " .. tostring(whyHit)
                    cvhubDiag(state, CONFIG.Debug, string.format(
                        "ONLYFACINGME M1 cancel src=%s combo=%s style=%s reason=%s hitIn=%.3f",
                        cur.src.Name, tostring(cur.combo), tostring(getStyleKey(cur.src)),
                        tostring(whyHit), cur.t - now
                    ))
                end
            end
            if inRange and cur.src then
                local facingOk, facingWhy = cvhubFacingStrictCheck(cur.src, char)
                if not facingOk then
                    inRange = false
                    cancelReason = "Facing Strictness: " .. tostring(facingWhy)
                    cvhubDiag(state, CONFIG.Debug, string.format(
                        "FACINGSTRICT cancel src=%s kind=%s style=%s %s hitIn=%.3f",
                        cur.src.Name, tostring(cur.kind), tostring(getStyleKey(cur.src)),
                        tostring(facingWhy), cur.t - now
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

track(RunService.Heartbeat:Connect(function()
    pcall(onHeartbeat)
end))

-- ============================================================================
-- [34/52] src/features/range_indicator.lua
-- Indicadores visuais de range e FOV no chão (discos e cones).
-- ============================================================================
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

track(RunService.Heartbeat:Connect(function()
    pcall(updateRangeIndicator)
end))

-- ============================================================================
-- [35/52] src/features/character_watch.lua
-- Observação de personagens/jogadores (hooks de animação, atributos e reset).
-- ============================================================================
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

-- ============================================================================
-- [36/52] src/core/controls.lua
-- Setters de estado dos toggles (AutoParry, AutoCounter, DSync etc.).
-- ============================================================================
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

-- ============================================================================
-- [37/52] src/core/keys.lua
-- Teclas globais (F6/F7/F8/F10/F11, RightShift, captura de teclas).
-- ============================================================================
-- ========================= TECLAS ==================================
local function resolveKey(v)
    return cvhubResolveBind(v)
end

local keys = {
    parry   = resolveKey(CONFIG.ToggleParryKey),
    counter = resolveKey(CONFIG.ToggleCounterKey),
    all     = resolveKey(CONFIG.ToggleAllKey),
    breaker = resolveKey(CONFIG.APBreakerKey),
    rturn   = resolveKey(CONFIG.ToggleRTurnKey),
    dsync   = resolveKey(CONFIG.DSyncKey),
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
        elseif slot == "rturn" then
            CONFIG.ToggleRTurnKey = name
            keys.rturn = kc

        end
        log(string.format(
            "[Gakuran AC] Tecla do %s definida: %s",
            slot == "parry" and "Auto Parry" or (slot == "counter" and "Auto Counter" or (slot == "breaker" and "AP Breaker" or (slot == "rturn" and "Virada do R" or "Dsync"))),
            tostring(name)
        ))
    end
    if refreshUI then
        refreshUI()
    end
    -- Salva na hora no CVHub_config.lua (não depende do loop de auto-save).
    pcall(cfgSaveNow, true)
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
                    if state.runHome then
                        state.runHome(function()
                            hideDevConsole()
                            triggerToggleAll()
                        end)
                    end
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
    state.runHome(function()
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
        elseif cvhubMatchesBind(keys.rturn, input) then
            state.setRTurn(not RTURN_ENABLED)
            log(("[Gakuran AC] Virada do R: %s"):format(RTURN_ENABLED and "ON" or "OFF"))
        elseif cvhubMatchesBind(keys.all, input) then
            hideDevConsole()
            triggerToggleAll()
        end
    end)
end))

track(UserInputService.InputEnded:Connect(function(input)
    state.runHome(function()
        if cvhubMatchesBind(keys.parry, input) then
            handleParryKeyUp()
        end
    end)
end))

-- ============================================================================
-- [38/52] src/ui/menu_theme.lua
-- Tema do menu: THEME, applyTheme, getGuiParent e construtor new().
-- ============================================================================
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

-- ============================================================================
-- [39/52] src/ui/menu_layout.lua
-- Estrutura visual: janela, fundo, cabeçalho, banner, páginas, sidebar, resumo e rodapé.
-- ============================================================================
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
    local logoText = new("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBlack,
        TextSize = 14,
        TextColor3 = THEME.onAccent,
        Text = "CV",
        Parent = logo,
    })
    local logoPhoto = new("ImageLabel", {
        Name = "LogoPhoto",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScaleType = Enum.ScaleType.Crop,
        Visible = false,
        Parent = logo,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 10) }).Parent = logoPhoto
    state.ui.logoText = logoText
    state.ui.logoPhoto = logoPhoto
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
    local restoreHome = pushIdentity(state.homeIdentity or 8)
    pcall(function()
        for tid, it in pairs(tabButtons) do
            local active = (tid == activePageId)
            pcall(function()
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
            end)
        end
    end)
    if restoreHome then restoreHome() end
end

local function selectPage(id)
    state.runHome(function()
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
    end)
end

-- ------------------------- Navegação lateral (sidebar) -------------
tabDefs = {
    { id = "parry",    label = "PARRY",    icon = "◉" },
    { id = "counter",  label = "COUNTER",  icon = "✦" },
    { id = "breaker",  label = "AP BREAK", icon = "◆" },
    { id = "rturn",    label = "VIRADA R", icon = "↻" },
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
            state.runHome(function()
                selectPage(def.id)
            end)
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

-- ============================================================================
-- [40/52] src/ui/menu_widgets.lua
-- Componentes reutilizáveis: section, info, toggle, slider, keybind e segmented.
-- ============================================================================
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
        state.runHome(function()
            setter(not getter())
            refresh()
        end)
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
        state.runHome(function()
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                activeSlider = applyAt
                applyAt(input.Position.X)
            end
        end)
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
        state.runHome(function()
            if capturingBind == slot then
                capturingBind = nil
                if refreshUI then refreshUI() end
            else
                startKeyCapture(slot)
            end
        end)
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
            elseif slot == "rturn" then
                key = CONFIG.ToggleRTurnKey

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
            state.runHome(function()
                setter(opt.value)
                if refreshUI then refreshUI() end
            end)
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

-- ============================================================================
-- [41/52] src/ui/menu_custom.lua
-- Helpers de customização do tema (cores RGB, presets e prévia).
-- ============================================================================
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
            state.runHome(function()
                CONFIG.CustomAccent = p.accent
                CONFIG.CustomBackground = p.bg
                CONFIG.CustomPanel = p.panel
                CONFIG.CustomGradientColor = p.grad
                CONFIG.CustomGradient = true
                applyTheme()
            end)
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

-- ============================================================================
-- [42/52] src/ui/pages_parry.lua
-- Página PARRY (Auto Parry, FOV, range, miss chance, facing, Lok Speed).
-- ============================================================================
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
addToggle("Only Facing Me (só dá parry se o hit for pegar em mim)", function()
    return CONFIG.OnlyFacingMe ~= false
end, function(v)
    CONFIG.OnlyFacingMe = v and true or false
end)
addSlider("Facing Strictness", 0, 100, 1, 0, "%",
    function() return CONFIG.FacingStrictness or 0 end,
    function(v) CONFIG.FacingStrictness = math.clamp(math.floor(v + 0.5), 0, 100) end)
addInfo("Facing Strictness: 0% = desligado (da parry em qualquer direcao, padrao). Acima de 0%, o Auto Parry (M1 e Crit/M2) so levanta o Block se o atacante estiver virado pra voce na hora do golpe: 50% = ate ~60 graus de desvio, 75% = ate ~41 graus, 100% = quase reto em voce (~2,5 graus). Vale junto com o Only Facing Me.", 34)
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

addSlider("Lok Speed — puxa a câmera no ataque fora do FOV (0-100)", 0, 100, 1, 0, "",
    function() return CONFIG.LokSpeed or 0 end,
    function(v) CONFIG.LokSpeed = math.clamp(math.floor(v + 0.5), 0, 100) end)
addSlider("Alcance do Lok Speed (studs)", 5, 100, 1, 0, " studs",
    function() return CONFIG.LokSpeedRange or 45 end,
    function(v) CONFIG.LokSpeedRange = math.clamp(math.floor(v + 0.5), 5, 100) end)
addToggle("Humanizar Lok Speed (câmera mais suave)", function()
    return CONFIG.LokSpeedHumanize ~= false
end, function(v)
    CONFIG.LokSpeedHumanize = v and true or false
end)
addToggle("Lok Speed Blatante (vira o personagem no hit fora do FOV)", function()
    return CONFIG.LokSpeedBlatant == true
end, function(v)
    CONFIG.LokSpeedBlatant = v and true or false
    if not CONFIG.LokSpeedBlatant and state.blatantTurn then
        pcall(state.blatantTurn.stop)
    end
end)
addSlider("Velocidade do Lok Speed Blatante (graus/s)", 60, 1440, 10, 0, " °/s",
    function() return CONFIG.LokSpeedBlatantSpeed or 540 end,
    function(v) CONFIG.LokSpeedBlatantSpeed = math.clamp(math.floor(v + 0.5), 60, 1440) end)
addSlider("Miss chance do Auto Parry (%)", 0, 100, 1, 0, "%",
    function() return CONFIG.ParryMissChance or 0 end,
    function(v) CONFIG.ParryMissChance = math.clamp(math.floor(v + 0.5), 0, 100) end)

addInfo("Only Facing Me (opcional, padrão OFF): só levanta o Block quando o M1 vai realmente acertar em você (atacante virado pra você / dentro do hitbox). Desligado = dá parry em tudo. Miss chance: 0% = rage (dá parry em todo golpe, padrão); valores maiores = chance de ignorar um golpe para parecer mais legit (100% = nunca dá parry).\nTecla/modo do parry ficam em SETTINGS. Ative \"Mostrar FOV em cone no chão\" para ver o ângulo do FOV enquanto ajusta.", 42)

-- ============================================================================
-- [43/52] src/ui/pages_counter.lua
-- Página COUNTER (Auto Counter, delay, FOV, range e teclas).
-- ============================================================================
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

-- ============================================================================
-- [44/52] src/ui/pages_rturn.lua
-- Página VIRADA R (velocidade, tempo de volta e lead).
-- ============================================================================
-- ================= PÁGINA: VIRADA DO R ============================
currentPage = addPage("rturn", "VIRADA R")

addSection("VIRADA DO R / M2 / HEAVY")
addToggle("Ativar virada no R (op\195\167\195\163o pr\195\179pria)", function()
    return RTURN_ENABLED
end, state.setRTurn)
addSlider("Back Turn Speed", 100, 1440, 10, 0, " \194\176/s",
    function() return math.floor((tonumber(CONFIG.RTurnSpeed) or TURN_SPEED or 780) + 0.5) end,
    function(v)
        TURN_SPEED = math.clamp(math.floor(v + 0.5), 0, 1440)
        CONFIG.RTurnSpeed = TURN_SPEED
    end)
addSlider("Turn Back Time", 20, 500, 5, 0, " ms",
    function() return math.floor((tonumber(CONFIG.RTurnBackTimeMs) or 130) + 0.5) end,
    function(v)
        CONFIG.RTurnBackTimeMs = math.clamp(math.floor(v + 0.5), 20, 500)
    end)
addSlider("Back Turn Lead", 0, 500, 5, 0, " ms",
    function() return math.floor((tonumber(CONFIG.RTurnLeadMs) or 100) + 0.5) end,
    function(v)
        local lead = math.clamp(math.floor(v + 0.5), 0, 500)
        CONFIG.RTurnLeadMs = lead
        RETURN_EARLY = lead / 1000
    end)
state.ui.rTurnStatus = addInfo("", 24)
addRefresh(function()
    if state.ui.rTurnStatus and state.rTurn and state.rTurn.getStatus then
        state.ui.rTurnStatus.Text = tostring(RTURN_ENABLED and "" or "(desligada) ") .. tostring(state.rTurn.getStatus())
    end
end)
addInfo("Ao apertar R, o personagem vira de costas na velocidade Back Turn Speed, volta a encarar o inimigo em Turn Back Time e fica virado pra ele durante o Back Turn Lead antes do hit. No boxe, ele fica de costas ate o primeiro hit real do M2; so depois disso volta a encarar o inimigo (Turn Back Time) e termina antes do proximo toque. O tempo do R e detectado pelo estilo equipado automaticamente.", 46)

-- ============================================================================
-- [45/52] src/ui/pages_breaker.lua
-- Página AP BREAKER (toggle, intervalo e status).
-- ============================================================================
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

-- ============================================================================
-- [46/52] src/ui/pages_custom.lua
-- Página CUSTOM (presets, prévia e cores RGB do tema).
-- ============================================================================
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

-- ============================================================================
-- [47/52] src/ui/pages_settings.lua
-- Página SETTINGS (keybinds, auto save, mobile, debug e unload).
-- ============================================================================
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

addKeybindRow("Tecla da Virada do R", "rturn")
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
state.cfgStatusLbl = addInfo("", 24)
addRefresh(function()
    if not state.cfgStatusLbl then return end
    local base = "AutoSave: " .. (CONFIG.AutoSave and "ON" or "OFF")
    if CONFIG._cfgSavedAt then
        base = base .. " | último save: " .. tostring(CONFIG._cfgSavedAt)
    end
    base = base .. " | carregado no load: " .. (CONFIG._cfgLoaded and "sim" or "não")
    if CONFIG._cfgErr then
        base = base .. " | ERRO: " .. tostring(CONFIG._cfgErr)
    end
    state.cfgStatusLbl.Text = base
end)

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
    state.runHome(function()
        if unloadScript then
            unloadScript()
        end
    end)
end)
addInfo("RightShift mostra/oculta toda a UI do CV Hub (inclusive o ícone).\nBotão \"–\" minimiza no ícone flutuante; arraste pela barra de título para mover.\nMobile: o menu se ajusta à tela; use a barra touch flutuante para ligar/desligar sem teclado.", 46)

selectPage("parry")

-- ============================================================================
-- [48/52] src/ui/window.lua
-- Interação da janela: arrastar, minimizar/ocultar e botão flutuante.
-- ============================================================================
-- ------------------------- Janela: arrastar -----------------------
local dragStart = nil

titleBar.InputBegan:Connect(function(input)
    state.runHome(function()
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
end)

track(UserInputService.InputChanged:Connect(function(input)
    state.runHome(function()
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
    end)
end))

track(UserInputService.InputEnded:Connect(function(input)
    state.runHome(function()
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            activeSlider = nil
            dragStart = nil
        end
    end)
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
do
    local floatPhoto = new("ImageLabel", {
        Name = "OpenButtonPhoto",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScaleType = Enum.ScaleType.Crop,
        Visible = false,
        Parent = floatBtn,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0) }).Parent = floatPhoto
    state.ui.floatPhoto = floatPhoto
    pcall(cvhubApplyPhotoIcon, state.ui.logoPhoto, state.ui.logoText, floatPhoto, floatBtn)
end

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
    state.runHome(function()
        minimizeToIcon()
    end)
end)

if state.ui and state.ui.closeBtn then
    state.ui.closeBtn.MouseButton1Click:Connect(function()
        state.runHome(function()
            setMenuVisible(false)
        end)
    end)
end

floatBtn.MouseButton1Click:Connect(function()
    state.runHome(function()
        setMenuVisible(true)
    end)
end)

do
    local start = nil
    floatBtn.InputBegan:Connect(function(input)
        state.runHome(function()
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
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        state.runHome(function()
            if start and (input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch) then
                local dx = input.Position.X - start.px
                local dy = input.Position.Y - start.py
                floatBtn.Position = UDim2.new(0, start.x + dx, 0, start.y + dy)
            end
        end)
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        state.runHome(function()
            if start and (input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch) then
                start = nil
            end
        end)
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

-- ============================================================================
-- [49/52] src/ui/mobile_responsive.lua
-- Inicialização do layout mobile e da barra de controles touch.
-- ============================================================================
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
        setRTurn = state.setRTurn,
        runHome = state.runHome,
    })
end

-- ============================================================================
-- [50/52] src/ui/refresh_stats.lua
-- Refresh global da UI e estatísticas periódicas.
-- ============================================================================
-- ------------------------- Refresh & estatísticas ------------------
refreshUI = function()
    local restoreHome = pushIdentity(state.homeIdentity or 8)
    for _, fn in ipairs(refreshers) do
        pcall(fn)
    end
    if refreshTabStyles then
        pcall(refreshTabStyles)
    end
    if restoreHome then restoreHome() end
end

task.spawn(function()
    while menuGui and menuGui.Parent do
        pcall(function()
            if state.mobile and state.mobile.updateLayout then
                state.mobile.updateLayout(false)
            end
            subtitle.Text = string.format(
                "Parry %s • Counter %s • APB %s • R %s • P:%d C:%d",
                CONFIG.AutoParry and "ON" or "OFF",
                CONFIG.AutoCounter and "ON" or "OFF",
                CONFIG.APBreaker and "ON" or "OFF",
                RTURN_ENABLED and "ON" or "OFF",
                state.parries or 0,
                state.counters or 0
            )
            if state.ui then
                local anyOn = CONFIG.AutoParry or CONFIG.AutoCounter or CONFIG.APBreaker or RTURN_ENABLED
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
                    if r.r then r.r.Text = (state.rTurn and state.rTurn.isActive and state.rTurn.isActive()) and "ON" or "OFF" end
                end
                if state.ui.footR and state.rTurn and state.rTurn.getStatus then
                    local okS, st = pcall(state.rTurn.getStatus)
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

-- ============================================================================
-- [51/52] src/core/cleanup.lua
-- API pública e limpeza/unload (api.Destroy e liberação de recursos).
-- ============================================================================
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
    state.lokSpeed.stop()
    if state.blatantTurn then pcall(state.blatantTurn.stop) end
    state.rTurn.destroy()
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

-- ============================================================================
-- [52/52] src/main/exit.lua
-- Fechamento de CVHubMain e bootstrap com fallback visual de erro.
-- ============================================================================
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
