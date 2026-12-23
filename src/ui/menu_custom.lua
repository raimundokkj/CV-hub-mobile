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

