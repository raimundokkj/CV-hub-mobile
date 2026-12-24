-- Medidas lógicas da janela (a escala do celular é aplicada por cima, ver mobile_layout).
UI.SIDE_W = 150      -- coluna da esquerda
UI.HEAD_H = 44       -- faixa do título/busca
UI.CONTENT_Y = 76    -- começo da área que rola
UI.W, UI.H = 620, 430

state.ui = {}

main = new("Frame", {
    Name = "Main",
    Size = UDim2.new(0, UI.W, 0, UI.H),
    Position = UDim2.new(0, 0, 0, 0),
    BackgroundColor3 = THEME.bg,
    BackgroundTransparency = math.clamp(tonumber(CONFIG.CustomBackgroundTransparency) or 0, 0, 0.8),
    BorderSizePixel = 0,
    Active = true,   -- toque no menu não gira a câmera do jogo
    Parent = menuGui,
})
new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = main })
new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.3, Parent = main })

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
new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = bgGradient })
bgGradientEffect = new("UIGradient", {
    Color = ColorSequence.new(CONFIG.CustomBackground, CONFIG.CustomGradientColor),
    Rotation = tonumber(CONFIG.CustomGradientAngle) or 0,
    Enabled = CONFIG.CustomGradient and true or false,
    Parent = bgGradient,
})

-- ------------------------- Coluna da esquerda ----------------------
do
    local side = new("Frame", {
        Name = "Sidebar",
        Size = UDim2.new(0, UI.SIDE_W, 1, 0),
        BackgroundTransparency = 1,
        Parent = main,
    })
    new("Frame", {
        Position = UDim2.new(1, 0, 0, 10),
        Size = UDim2.new(0, 1, 1, -20),
        BackgroundColor3 = THEME.stroke,
        BackgroundTransparency = 0.65,
        BorderSizePixel = 0,
        Parent = side,
    })

    local logo = new("Frame", {
        Position = UDim2.new(0, 10, 0, 9),
        Size = UDim2.new(0, 28, 0, 28),
        BackgroundColor3 = THEME.accent,
        BorderSizePixel = 0,
        Parent = side,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = logo })
    state.ui.logoText = new("TextLabel", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBlack,
        TextSize = 12,
        TextColor3 = THEME.onAccent,
        Text = "CV",
        Parent = logo,
    })
    state.ui.logoPhoto = new("ImageLabel", {
        Name = "LogoPhoto",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScaleType = Enum.ScaleType.Crop,
        Visible = false,
        Parent = logo,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 6), Parent = state.ui.logoPhoto })
    new("TextLabel", {
        Position = UDim2.new(0, 46, 0, 9),
        Size = UDim2.new(1, -50, 0, 15),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 12,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "CV Hub",
        Parent = side,
    })
    new("TextLabel", {
        Position = UDim2.new(0, 46, 0, 23),
        Size = UDim2.new(1, -50, 0, 13),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 10,
        TextColor3 = THEME.subtext,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "Gakuran",
        Parent = side,
    })
    UI.side = side

    -- Cartão do jogador (rodapé): foto, nome, ping e placar.
    local card = new("Frame", {
        Name = "UserCard",
        Position = UDim2.new(0, 8, 1, -46),
        Size = UDim2.new(1, -16, 0, 38),
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
        Parent = side,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = card })
    local avatar = new("ImageLabel", {
        Position = UDim2.new(0, 7, 0.5, -12),
        Size = UDim2.new(0, 24, 0, 24),
        BackgroundColor3 = THEME.panel2,
        BorderSizePixel = 0,
        Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=48&h=48",
        Parent = card,
    })
    new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = avatar })
    new("TextLabel", {
        Position = UDim2.new(0, 38, 0, 5),
        Size = UDim2.new(1, -42, 0, 14),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 11,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = LocalPlayer.DisplayName,
        Parent = card,
    })
    state.ui.userStats = new("TextLabel", {
        Position = UDim2.new(0, 38, 0, 19),
        Size = UDim2.new(1, -42, 0, 13),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 9,
        TextColor3 = THEME.subtext,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = "",
        Parent = card,
    })
end

-- ------------------------- Topo: título, busca e botões -------------
do
    local head = new("Frame", {
        Name = "Header",
        Position = UDim2.new(0, UI.SIDE_W, 0, 0),
        Size = UDim2.new(1, -UI.SIDE_W, 0, UI.HEAD_H),
        BackgroundTransparency = 1,
        Parent = main,
    })
    UI.head = head
    UI.pageTitle = new("TextLabel", {
        Position = UDim2.new(0, 34, 0, 0),
        Size = UDim2.new(1, -240, 1, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 13,
        TextColor3 = THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = "",
        Parent = head,
    })

    local box = new("Frame", {
        Position = UDim2.new(1, -204, 0.5, -13),
        Size = UDim2.new(0, 132, 0, 26),
        BackgroundColor3 = THEME.panel,
        BorderSizePixel = 0,
        Parent = head,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = box })
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.5, Parent = box })
    UI.icon("search", 13, THEME.subtext, { Position = UDim2.new(0, 8, 0.5, -6), Parent = box })
    UI.searchBox = new("TextBox", {
        Position = UDim2.new(0, 27, 0, 0),
        Size = UDim2.new(1, -32, 1, 0),
        BackgroundTransparency = 1,
        ClearTextOnFocus = false,
        Font = Enum.Font.Gotham,
        TextSize = 11,
        TextColor3 = THEME.text,
        PlaceholderColor3 = THEME.subtext,
        PlaceholderText = "Buscar...",
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "",
        Parent = box,
    })

    local function headButton(icon, x)
        local b = new("TextButton", {
            Position = UDim2.new(1, x, 0.5, -13),
            Size = UDim2.new(0, 26, 0, 26),
            BackgroundColor3 = THEME.panel,
            AutoButtonColor = true,
            BorderSizePixel = 0,
            Text = "",
            Parent = head,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = b })
        new("UIStroke", {
            Color = THEME.stroke, Thickness = 1, Transparency = 0.5,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = b,
        })
        UI.icon(icon, 12, THEME.text, { Position = UDim2.new(0.5, -6, 0.5, -6), Parent = b })
        return b
    end
    state.ui.minBtn = headButton("minus", -66)
    state.ui.closeBtn = headButton("close", -34)

    UI.scroll = new("ScrollingFrame", {
        Name = "Scroll",
        Position = UDim2.new(0, UI.SIDE_W + 10, 0, UI.CONTENT_Y),
        Size = UDim2.new(1, -(UI.SIDE_W + 14), 1, -(UI.CONTENT_Y + 10)),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = THEME.off,
        ScrollingDirection = Enum.ScrollingDirection.Y,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        Parent = main,
    })
    UI.noResult = new("TextLabel", {
        Size = UDim2.new(1, -8, 0, 40),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 12,
        TextColor3 = THEME.subtext,
        Text = "Nada encontrado",
        Visible = false,
        Parent = UI.scroll,
    })

    UI.grip = new("TextButton", {
        Name = "ResizeGrip",
        Position = UDim2.new(1, -24, 1, -24),
        Size = UDim2.new(0, 24, 0, 24),
        BackgroundTransparency = 1,
        AutoButtonColor = false,
        Text = "",
        ZIndex = 5,
        Parent = main,
    })
    UI.icon("resize", 11, THEME.subtext, { Position = UDim2.new(1, -13, 1, -13), Parent = UI.grip })
end

-- ------------------------- Páginas, abas e colunas ------------------
do
    local TAB_Y, TAB_H = 50, 32
    local GAP, PAD, GROUP_HEAD, ROW_GAP = 8, 10, 26, 5
    local TWO_COLS_FROM = 370   -- largura útil mínima pra caber duas colunas

    -- "Mínimo" e "minimo" acham a mesma coisa na busca.
    local PLAIN = {}
    for plain, list in pairs({ a = "áàâãÁÀÂÃ", e = "éêÉÊ", i = "íÍ", o = "óôõÓÔÕ", u = "úÚ", c = "çÇ" }) do
        for ch in string.gmatch(list, "\195[\128-\191]") do
            PLAIN[ch] = plain
        end
    end
    local function normalize(s)
        return string.lower((string.gsub(s, "\195[\128-\191]", PLAIN)))
    end

    local function rowMatches(group, row)
        if UI.query == "" or string.find(group.search, UI.query, 1, true) then
            return true
        end
        return row.search ~= nil and string.find(row.search, UI.query, 1, true) ~= nil
    end

    local function subMatches(sub)
        for _, group in ipairs(sub.groups) do
            for _, row in ipairs(group.rows) do
                if rowMatches(group, row) then
                    return true
                end
            end
        end
        return false
    end

    -- Linhas giradas não respeitam o corte do ScrollingFrame no Roblox: ícone que
    -- sai da área visível é escondido na mão.
    local function hideCutIcons()
        local page = UI.pages[UI.activePage]
        if not page then
            return
        end
        local top = UI.scroll.CanvasPosition.Y / UI.scale
        local bottom = top + UI.H - UI.CONTENT_Y - 10
        for _, group in ipairs(page.subs[page.active].groups) do
            local gy = group.y or 0
            group.icon.holder.Visible = gy + 6 >= top and gy + 20 <= bottom
            for _, row in ipairs(group.rows) do
                if row.icon then
                    local y = gy + (row.y or 0) + row.iconY
                    row.icon.Visible = y >= top and y + 12 <= bottom
                end
            end
        end
    end

    local function layoutGroup(group, width)
        local y = GROUP_HEAD + 7
        local any = false
        for _, row in ipairs(group.rows) do
            local show = rowMatches(group, row)
            row.frame.Visible = show
            if show then
                any = true
                local h = row.measure and row.measure(width - 2 * PAD) or row.h
                row.y = y
                row.frame.Position = UDim2.new(0, PAD, 0, y)
                row.frame.Size = UDim2.new(1, -2 * PAD, 0, h)
                y = y + h + ROW_GAP
            end
        end
        return any and (y + 4) or 0
    end

    -- Sub-abas: a margem do texto encolhe na janela estreita pra caberem todas.
    local function layoutChips(page)
        local CHIP_GAP, PAD_MIN, PAD_MAX = 4, 6, 20
        local texts = 0
        for _, sub in ipairs(page.subs) do
            texts = texts + sub.textW
        end
        local count = #page.subs
        local free = UI.W - (UI.SIDE_W + 20) - texts - CHIP_GAP * (count - 1)
        local pad = math.clamp(math.floor(free / count), PAD_MIN, PAD_MAX)
        local x = 0
        for _, sub in ipairs(page.subs) do
            sub.chip.Position = UDim2.new(0, x, 0, 0)
            sub.chip.Size = UDim2.new(0, sub.textW + pad, 1, 0)
            x = x + sub.textW + pad + CHIP_GAP
        end
        page.chips.CanvasSize = UDim2.new(0, x - CHIP_GAP, 0, 0)
    end

    function UI.layout()
        local page = UI.pages[UI.activePage]
        if not page then
            return
        end
        layoutChips(page)
        local inner = UI.W - UI.SIDE_W - 22
        local two = inner >= TWO_COLS_FROM
        UI.pageTitle.Visible = two   -- na janela estreita a busca não deixa espaço pro título
        local colW = two and math.floor((inner - GAP) / 2) or inner
        local y = { 0, 0 }
        for _, group in ipairs(page.subs[page.active].groups) do
            local col = (two and group.side == "R") and 2 or 1
            local full = group.side == "F"
            local w = full and inner or colW
            local h = layoutGroup(group, w)
            group.frame.Visible = h > 0
            if h > 0 then
                if full then
                    y[1] = math.max(y[1], y[2])   -- começa embaixo das duas colunas
                end
                group.y = y[col]
                group.frame.Position = UDim2.new(0, (col - 1) * (colW + GAP), 0, y[col])
                group.frame.Size = UDim2.new(0, w, 0, h)
                y[col] = y[col] + h + GAP
                if full then
                    y[2] = y[1]
                end
            end
        end
        local total = math.max(y[1], y[2])
        UI.noResult.Visible = total == 0
        UI.scroll.CanvasSize = UDim2.new(0, 0, 0, total)
        hideCutIcons()
    end

    function UI.setSize(w, h, scale)
        UI.W, UI.H, UI.scale = w, h, scale
        -- Janela baixa: as abas encolhem pra caber todas acima do cartão.
        local tabH = math.clamp(math.floor((h - TAB_Y - 50) / #UI.pageOrder), 22, TAB_H)
        for i, page in ipairs(UI.pageOrder) do
            local tab, y = UI.tabs[page.id], TAB_Y + (i - 1) * tabH
            tab.btn.Position = UDim2.new(0, 8, 0, y)
            tab.btn.Size = UDim2.new(1, -16, 0, tabH - 4)
            if tab.line then
                tab.line.Position = UDim2.new(0, 12, 0, y - 2)
            end
        end
        UI.capText(main, scale)
        main.Size = UDim2.new(0, w, 0, h)
        UI.layout()
    end

    refreshTabStyles = function()
        local restoreHome = pushIdentity(state.homeIdentity or 8)
        pcall(function()
            for id, tab in pairs(UI.tabs) do
                local active = id == UI.activePage
                tab.btn.BackgroundTransparency = active and 0 or 1
                tab.mark.Visible = active
                tab.icon.paint(active and THEME.accent or THEME.subtext)
                tab.lbl.TextColor3 = active and THEME.text or THEME.subtext
                if tab.dot then
                    tab.dot.BackgroundColor3 = UI.pages[id].isOn() and THEME.accent or THEME.off
                end
                for i, sub in ipairs(UI.pages[id].subs) do
                    local on = i == UI.pages[id].active
                    sub.chip.BackgroundTransparency = on and 0 or 1
                    sub.chip.TextColor3 = on and THEME.text or THEME.subtext
                end
            end
        end)
        if restoreHome then restoreHome() end
    end

    function UI.select(id, subIndex)
        local page = UI.pages[id]
        if not page then
            return
        end
        UI.activePage = id
        page.active = subIndex or page.active
        for _, p in ipairs(UI.pageOrder) do
            local on = p == page
            p.chips.Visible = on
            p.headIcon.holder.Visible = on
            for i, sub in ipairs(p.subs) do
                sub.frame.Visible = on and i == p.active
            end
        end
        UI.pageTitle.Text = page.label
        UI.scroll.CanvasPosition = Vector2.new(0, 0)
        UI.layout()
        refreshTabStyles()
    end

    function UI.isSubOpen(id, label)
        local page = UI.pages[id]
        return UI.activePage == id and page.subs[page.active].label == label
    end

    function UI.page(id, label, icon, isOn)
        local page = { id = id, label = label, isOn = isOn, subs = {}, active = 1 }
        local index = #UI.pageOrder
        UI.pages[id] = page
        UI.pageOrder[index + 1] = page
        UI.building = page

        page.headIcon = UI.icon(icon, 15, THEME.accent, {
            Position = UDim2.new(0, 12, 0.5, -8), Visible = false, Parent = UI.head,
        })
        page.chips = new("ScrollingFrame", {
            Position = UDim2.new(0, UI.SIDE_W + 10, 0, UI.HEAD_H),
            Size = UDim2.new(1, -(UI.SIDE_W + 20), 0, 24),
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            ScrollBarThickness = 0,
            ScrollingDirection = Enum.ScrollingDirection.X,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            Visible = false,
            Parent = main,
        })

        -- Posição e altura das abas: UI.setSize.
        local btn = new("TextButton", {
            BackgroundColor3 = THEME.panel,
            BackgroundTransparency = 1,
            AutoButtonColor = false,
            BorderSizePixel = 0,
            Text = "",
            Parent = UI.side,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = btn })
        local line = nil
        if index > 0 then
            line = new("Frame", {
                Size = UDim2.new(1, -24, 0, 1),
                BackgroundColor3 = THEME.stroke,
                BackgroundTransparency = 0.75,
                BorderSizePixel = 0,
                Parent = UI.side,
            })
        end
        local tab = {
            btn = btn,
            line = line,
            mark = new("Frame", {
                Position = UDim2.new(0, 0, 0.5, -8),
                Size = UDim2.new(0, 2, 0, 16),
                BackgroundColor3 = THEME.accent,
                BorderSizePixel = 0,
                Visible = false,
                Parent = btn,
            }),
            icon = UI.icon(icon, 14, THEME.subtext, { Position = UDim2.new(0, 10, 0.5, -7), Parent = btn }),
            lbl = new("TextLabel", {
                Position = UDim2.new(0, 32, 0, 0),
                Size = UDim2.new(1, isOn and -48 or -34, 1, 0),
                BackgroundTransparency = 1,
                Font = Enum.Font.GothamMedium,
                TextSize = 12,
                TextColor3 = THEME.subtext,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = label,
                Parent = btn,
            }),
        }
        if isOn then   -- bolinha: acesa = função ligada
            tab.dot = new("Frame", {
                Position = UDim2.new(1, -14, 0.5, -3),
                Size = UDim2.new(0, 6, 0, 6),
                BackgroundColor3 = THEME.off,
                BorderSizePixel = 0,
                Parent = btn,
            })
            new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = tab.dot })
        end
        UI.tabs[id] = tab
        btn.MouseButton1Click:Connect(function()
            state.runHome(function()
                if UI.searchBox.Text ~= "" then
                    UI.searchBox.Text = ""
                end
                UI.select(id)
            end)
        end)
    end

    function UI.sub(label)
        local page = UI.building
        local sub = {
            label = label,
            groups = {},
            frame = new("Frame", {
                Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Visible = false, Parent = UI.scroll,
            }),
        }
        sub.textW = math.ceil(UI.textSize(label, 11, Enum.Font.GothamBold))
        sub.chip = new("TextButton", {
            BackgroundColor3 = THEME.panel,
            AutoButtonColor = false,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamBold,
            TextSize = 11,
            TextColor3 = THEME.subtext,
            Text = label,
            Parent = page.chips,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = sub.chip })
        local index = #page.subs + 1
        page.subs[index] = sub
        sub.chip.MouseButton1Click:Connect(function()
            state.runHome(function()
                UI.select(page.id, index)
            end)
        end)
    end

    -- Caixa com título. side: "L", "R" (vira uma coluna só na tela estreita) ou "F" (largura toda).
    function UI.group(title, icon, side)
        local page = UI.building
        local sub = page.subs[#page.subs]
        local frame = new("Frame", {
            BackgroundColor3 = THEME.header,
            BackgroundTransparency = 0.25,
            BorderSizePixel = 0,
            Parent = sub.frame,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = frame })
        local head = new("Frame", {
            Size = UDim2.new(1, 0, 0, GROUP_HEAD),
            BackgroundColor3 = THEME.panel,
            BorderSizePixel = 0,
            Parent = frame,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = head })
        new("TextLabel", {
            Position = UDim2.new(0, 30, 0, 0),
            Size = UDim2.new(1, -36, 1, 0),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamBold,
            TextSize = 12,
            TextColor3 = THEME.text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = title,
            Parent = head,
        })
        local group = {
            frame = frame,
            side = side,
            rows = {},
            search = normalize(title),
            icon = UI.icon(icon, 13, THEME.accent, { Position = UDim2.new(0, 10, 0.5, -6), Parent = head }),
        }
        sub.groups[#sub.groups + 1] = group
        UI.buildingGroup = group
        return group
    end

    -- Põe uma linha na caixa atual. row: { frame, h | measure(largura), icon?, iconY? }
    function UI.addRow(row, text)
        row.search = text and normalize(text)
        row.frame.Parent = UI.buildingGroup.frame
        local rows = UI.buildingGroup.rows
        rows[#rows + 1] = row
        return row
    end

    UI.scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
        state.runHome(hideCutIcons)
    end)

    -- Busca: filtra a página atual; se nela não tem, pula pra primeira que tem.
    UI.searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        state.runHome(function()
            UI.query = normalize(string.match(UI.searchBox.Text, "^%s*(.-)%s*$"))
            local page = UI.pages[UI.activePage]
            local id, index = page.id, page.active
            if not subMatches(page.subs[index]) then
                local order = { page, table.unpack(UI.pageOrder) }
                for _, p in ipairs(order) do
                    for i, sub in ipairs(p.subs) do
                        if subMatches(sub) then
                            UI.select(p.id, i)
                            return
                        end
                    end
                end
            end
            UI.select(id, index)
        end)
    end)
end
