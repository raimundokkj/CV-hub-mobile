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
        -- Com o menu aberto a barra some: ela ficava por cima do topo dele.
        bar.Visible = (config.MobileControls ~= false) and (uis.TouchEnabled == true) and not deps.main.Visible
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

