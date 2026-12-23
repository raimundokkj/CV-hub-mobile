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

