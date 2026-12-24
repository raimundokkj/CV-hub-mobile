-- ================= HELPERS DE CUSTOMIZAÇÃO (CUSTOM) ================
do
    local COLOR_PRESETS = {
        { name = "Vermelho", accent = Color3.fromRGB(255, 86, 86), bg = Color3.fromRGB(10, 10, 12), panel = Color3.fromRGB(24, 24, 28), grad = Color3.fromRGB(45, 15, 38) },
        { name = "Roxo", accent = Color3.fromRGB(176, 108, 255), bg = Color3.fromRGB(11, 10, 15), panel = Color3.fromRGB(25, 23, 32), grad = Color3.fromRGB(46, 20, 86) },
        { name = "Azul", accent = Color3.fromRGB(76, 156, 255), bg = Color3.fromRGB(9, 11, 15), panel = Color3.fromRGB(21, 25, 32), grad = Color3.fromRGB(16, 40, 92) },
        { name = "Verde", accent = Color3.fromRGB(75, 220, 130), bg = Color3.fromRGB(9, 12, 11), panel = Color3.fromRGB(21, 27, 24), grad = Color3.fromRGB(12, 56, 36) },
        { name = "Dourado", accent = Color3.fromRGB(255, 196, 70), bg = Color3.fromRGB(13, 12, 10), panel = Color3.fromRGB(29, 27, 23), grad = Color3.fromRGB(70, 45, 12) },
        { name = "Rosa", accent = Color3.fromRGB(255, 95, 180), bg = Color3.fromRGB(13, 10, 13), panel = Color3.fromRGB(29, 23, 28), grad = Color3.fromRGB(78, 18, 62) },
    }

    function UI.presets()
        local COLS, H, GAP = 3, 26, 5
        local lines = math.ceil(#COLOR_PRESETS / COLS)
        local row = new("Frame", { BackgroundTransparency = 1 })
        for i, p in ipairs(COLOR_PRESETS) do
            local col, line = (i - 1) % COLS, math.floor((i - 1) / COLS)
            local btn = new("TextButton", {
                Position = UDim2.new(col / COLS, col > 0 and 2 or 0, 0, line * (H + GAP)),
                Size = UDim2.new(1 / COLS, -3, 0, H),
                BackgroundColor3 = p.accent,
                AutoButtonColor = true,
                BorderSizePixel = 0,
                Font = Enum.Font.GothamBold,
                TextSize = 10,
                TextColor3 = (luminance(p.accent) > 0.62) and Color3.fromRGB(24, 24, 30) or Color3.fromRGB(255, 255, 255),
                Text = p.name,
                Parent = row,
            }, true)
            new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = btn })
            btn.MouseButton1Click:Connect(function()
                state.runHome(function()
                    CONFIG.CustomAccent = p.accent
                    CONFIG.CustomBackground = p.bg
                    CONFIG.CustomPanel = p.panel
                    CONFIG.CustomGradientColor = p.grad
                    CONFIG.CustomGradient = false   -- quem quiser liga no "Degradê"
                    applyTheme()
                end)
            end)
        end
        UI.addRow({ frame = row, h = lines * H + (lines - 1) * GAP }, "presets temas prontos cores")
    end

    -- Amostra da cor + os três sliders (R, G e B) de uma parte do menu.
    function UI.colorSliders(field)
        local swatch = new("Frame", { BackgroundColor3 = CONFIG[field], BorderSizePixel = 0 }, true)
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = swatch })
        new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.4, Parent = swatch })
        UI.addRow({ frame = swatch, h = 14 })
        UI.addRefresh(function()
            swatch.BackgroundColor3 = CONFIG[field]
        end)
        for _, ch in ipairs({ { "R", "Vermelho" }, { "G", "Verde" }, { "B", "Azul" } }) do
            local channel = ch[1]
            UI.slider(ch[2], 0, 255, 1, 0, "",
                function() return math.floor(CONFIG[field][channel] * 255 + 0.5) end,
                function(v)
                    local c = { R = CONFIG[field].R, G = CONFIG[field].G, B = CONFIG[field].B }
                    c[channel] = math.clamp(math.floor(v + 0.5), 0, 255) / 255
                    CONFIG[field] = Color3.new(c.R, c.G, c.B)
                    applyTheme()
                end)
        end
    end
end
