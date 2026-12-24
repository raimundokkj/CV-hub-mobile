-- Peças das caixas do menu. Todas entram na caixa aberta pelo último UI.group.
do
    local TweenService = game:GetService("TweenService")
    local BIND_CONFIG = {
        parry = "ToggleParryKey", counter = "ToggleCounterKey", breaker = "APBreakerKey",
        rturn = "ToggleRTurnKey", dsync = "DSyncKey", whitelist = "WhitelistKey",
    }

    local function label(parent, text, props)
        local all = {
            Size = UDim2.new(1, 0, 0, 16),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            TextSize = 12,
            TextColor3 = THEME.text,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = text,
            Parent = parent,
        }
        for k, v in pairs(props or {}) do
            all[k] = v   -- antes do new(): é ele que liga a cor ao tema
        end
        return new("TextLabel", all)
    end

    local function onClick(btn, fn)
        btn.MouseButton1Click:Connect(function()
            state.runHome(fn)
        end)
    end

    function UI.toggle(text, getter, setter)
        local row = new("TextButton", { BackgroundTransparency = 1, AutoButtonColor = false, Text = "" })
        local lbl = label(row, text, { Size = UDim2.new(1, -36, 1, 0) })
        local pill = new("Frame", {
            Position = UDim2.new(1, -28, 0.5, -8),
            Size = UDim2.new(0, 28, 0, 16),
            BackgroundColor3 = THEME.off,
            BorderSizePixel = 0,
            Parent = row,
        })
        new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = pill })
        local knob = new("Frame", {
            Position = UDim2.new(0, 2, 0.5, -6),
            Size = UDim2.new(0, 12, 0, 12),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            Parent = pill,
        }, true)
        new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })

        local last = nil
        local function refresh()
            local on = getter() and true or false
            pill.BackgroundColor3 = on and THEME.accent or THEME.off
            lbl.TextColor3 = on and THEME.text or THEME.subtext
            if on ~= last then
                local goal = on and UDim2.new(1, -14, 0.5, -6) or UDim2.new(0, 2, 0.5, -6)
                if last == nil then
                    knob.Position = goal
                else
                    TweenService:Create(knob, TweenInfo.new(0.12), { Position = goal }):Play()
                end
                last = on
            end
        end
        onClick(row, function()
            setter(not getter())
            refresh()
        end)
        UI.addRefresh(refresh)
        refresh()
        UI.addRow({ frame = row, h = 26 }, text)
    end

    function UI.slider(text, minV, maxV, stepV, decimals, suffix, getter, setter)
        local row = new("Frame", { BackgroundTransparency = 1 })
        label(row, text, { Size = UDim2.new(1, -66, 0, 16) })
        local valueLbl = label(row, "", {
            Position = UDim2.new(1, -64, 0, 0),
            Size = UDim2.new(0, 64, 0, 16),
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Right,
        })
        -- A área de toque é bem mais alta que a barra, pra dar pra pegar com o dedo.
        local hit = new("TextButton", {
            Position = UDim2.new(0, 0, 0, 14),
            Size = UDim2.new(1, 0, 0, 20),
            BackgroundTransparency = 1,
            AutoButtonColor = false,
            Text = "",
            Parent = row,
        })
        local bar = new("Frame", {
            Position = UDim2.new(0, 0, 0.5, -2),
            Size = UDim2.new(1, 0, 0, 4),
            BackgroundColor3 = THEME.track,
            BorderSizePixel = 0,
            Parent = hit,
        })
        new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })
        local fill = new("Frame", {
            Size = UDim2.new(0, 0, 1, 0),
            BackgroundColor3 = THEME.accent,
            BorderSizePixel = 0,
            Parent = bar,
        })
        new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = fill })
        local knob = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.new(0, 12, 0, 10),
            BackgroundColor3 = Color3.fromRGB(255, 255, 255),
            BorderSizePixel = 0,
            ZIndex = 2,
            Parent = hit,
        }, true)
        new("UICorner", { CornerRadius = UDim.new(0, 3), Parent = knob })

        local function refresh()
            local v = getter()
            local pct = maxV > minV and math.clamp((v - minV) / (maxV - minV), 0, 1) or 0
            fill.Size = UDim2.new(pct, 0, 1, 0)
            knob.Position = UDim2.new(pct, math.floor(6 - 12 * pct + 0.5), 0.5, 0)
            valueLbl.Text = string.format("%." .. tostring(decimals) .. "f%s", v, suffix)
        end

        local function applyAt(x)
            local pct = math.clamp((x - hit.AbsolutePosition.X) / math.max(1, hit.AbsoluteSize.X), 0, 1)
            local steps = math.floor(pct * (maxV - minV) / stepV + 0.5)
            local mult = 1 / stepV
            setter(math.floor(math.clamp(minV + steps * stepV, minV, maxV) * mult + 0.5) / mult)
            refresh()
        end

        hit.InputBegan:Connect(function(input)
            state.runHome(function()
                if input.UserInputType == Enum.UserInputType.MouseButton1 then
                    UI.dragging = { apply = applyAt, input = input }
                    UI.scroll.ScrollingEnabled = false   -- arrastar o slider não rola a página
                    applyAt(input.Position.X)
                elseif input.UserInputType == Enum.UserInputType.Touch then
                    -- O dedo pode estar só rolando a página: quem decide é o window.lua.
                    UI.dragging = {
                        apply = applyAt, input = input,
                        waiting = true, px = input.Position.X, py = input.Position.Y,
                    }
                end
            end)
        end)
        UI.addRefresh(refresh)
        refresh()
        UI.addRow({ frame = row, h = 34 }, text)
    end

    -- options: { { label = "Toggle", value = "toggle" }, ... }
    function UI.dropdown(text, options, getter, setter)
        local OPTION_H = 24
        local row = new("Frame", { BackgroundTransparency = 1 })
        label(row, text)
        local box = new("TextButton", {
            Position = UDim2.new(0, 0, 0, 19),
            Size = UDim2.new(1, 0, 0, 26),
            BackgroundColor3 = THEME.panel,
            AutoButtonColor = false,
            BorderSizePixel = 0,
            Text = "",
            Parent = row,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = box })
        local border = new("UIStroke", {
            Color = THEME.stroke, Thickness = 1, Transparency = 0.4,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = box,
        })
        local current = label(box, "", {
            Position = UDim2.new(0, 9, 0, 0), Size = UDim2.new(1, -30, 1, 0), TextSize = 11,
        })
        local chev = new("Frame", {
            Position = UDim2.new(1, -20, 0.5, -6), Size = UDim2.new(0, 12, 0, 12),
            BackgroundTransparency = 1, Parent = box,
        })
        local down = UI.icon("down", 12, THEME.subtext, { Parent = chev })
        local up = UI.icon("up", 12, THEME.accent, { Visible = false, Parent = chev })
        local list = new("Frame", {
            Position = UDim2.new(0, 0, 0, 48),
            Size = UDim2.new(1, 0, 0, #options * OPTION_H + 4),
            BackgroundColor3 = THEME.panel,
            BorderSizePixel = 0,
            Visible = false,
            Parent = row,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = list })

        local entry = UI.addRow({ frame = row, h = 46, icon = chev, iconY = 26 }, text)
        local function setOpen(open)
            list.Visible = open
            down.holder.Visible = not open
            up.holder.Visible = open
            entry.h = open and (50 + #options * OPTION_H + 4) or 46
            UI.layout()
        end

        local buttons = {}
        for i, opt in ipairs(options) do
            local b = new("TextButton", {
                Position = UDim2.new(0, 9, 0, 2 + (i - 1) * OPTION_H),
                Size = UDim2.new(1, -18, 0, OPTION_H),
                BackgroundTransparency = 1,
                AutoButtonColor = false,
                Font = Enum.Font.GothamMedium,
                TextSize = 11,
                TextColor3 = THEME.subtext,
                TextXAlignment = Enum.TextXAlignment.Left,
                Text = opt.label,
                Parent = list,
            })
            buttons[i] = b
        end
        local function refresh()
            local value = getter()
            border.Color = list.Visible and THEME.accent or THEME.stroke
            for i, opt in ipairs(options) do
                local on = opt.value == value
                buttons[i].TextColor3 = on and THEME.accent or THEME.subtext
                if on then
                    current.Text = opt.label
                end
            end
        end
        for i, opt in ipairs(options) do
            onClick(buttons[i], function()
                setter(opt.value)
                setOpen(false)
                refresh()
            end)
        end
        onClick(box, function()
            setOpen(not list.Visible)
            refresh()
        end)
        UI.addRefresh(refresh)
        refresh()
    end

    function UI.keybind(text, slot)
        local row = new("Frame", { BackgroundTransparency = 1 })
        label(row, text, { Size = UDim2.new(1, -92, 1, 0) })
        local btn = new("TextButton", {
            Position = UDim2.new(1, -86, 0.5, -11),
            Size = UDim2.new(0, 86, 0, 22),
            BackgroundColor3 = THEME.panel,
            AutoButtonColor = true,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamBold,
            TextSize = 10,
            TextColor3 = THEME.text,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Text = "",
            Parent = row,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = btn })
        new("UIStroke", {
            Color = THEME.stroke, Thickness = 1, Transparency = 0.4,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = btn,
        })
        onClick(btn, function()
            if capturingBind == slot then
                capturingBind = nil
                if refreshUI then refreshUI() end
            else
                startKeyCapture(slot)
            end
        end)
        local function refresh()
            local waiting = capturingBind == slot
            btn.Text = waiting and "Aperte..." or tostring(CONFIG[BIND_CONFIG[slot]] or "-")
            btn.BackgroundColor3 = waiting and THEME.accent or THEME.panel
            btn.TextColor3 = waiting and THEME.onAccent or THEME.text
        end
        UI.addRefresh(refresh)
        refresh()
        UI.addRow({ frame = row, h = 26 }, text)
    end

    local LINE_HEIGHT = 1.25   -- no 1.0 do Roblox as linhas ficam coladas
    local function paragraph(parent, text)
        return label(parent, text, {
            Font = Enum.Font.Gotham,
            TextSize = 10,
            TextColor3 = THEME.subtext,
            TextWrapped = true,
            LineHeight = LINE_HEIGHT,
            TextTruncate = Enum.TextTruncate.None,
            TextYAlignment = Enum.TextYAlignment.Top,
        })
    end
    local function paragraphHeight(text, width)
        local _, h = UI.textSize(text, 10, Enum.Font.Gotham, width)
        return math.ceil(h * LINE_HEIGHT) + 2
    end

    -- Texto que muda sozinho. getText devolve "" pra sumir.
    function UI.status(getText)
        local lbl = paragraph(nil, "")
        local width, height = nil, nil
        UI.addRow({
            frame = lbl,
            measure = function(w)
                width, height = w, paragraphHeight(lbl.Text, w)
                return height
            end,
        })
        UI.addRefresh(function()
            local text = getText()
            if text ~= lbl.Text then
                lbl.Text = text
                if width and paragraphHeight(text, width) ~= height then
                    UI.layout()
                end
            end
        end)
    end

    -- Explicação longa: fica fechada em "Como funciona" e abre no toque.
    function UI.help(text)
        local row = new("TextButton", { BackgroundTransparency = 1, AutoButtonColor = false, Text = "" })
        local title = label(row, "Como funciona", {
            Size = UDim2.new(1, -20, 0, 20), TextSize = 11, TextColor3 = THEME.subtext,
        })
        local chev = new("Frame", {
            Position = UDim2.new(1, -14, 0, 4), Size = UDim2.new(0, 12, 0, 12),
            BackgroundTransparency = 1, Parent = row,
        })
        local down = UI.icon("down", 12, THEME.subtext, { Parent = chev })
        local up = UI.icon("up", 12, THEME.accent, { Visible = false, Parent = chev })
        local body = paragraph(row, text)
        body.Position = UDim2.new(0, 0, 0, 22)
        body.Visible = false
        UI.addRow({
            frame = row, icon = chev, iconY = 4,
            measure = function(w)
                if not body.Visible then
                    return 20
                end
                local h = paragraphHeight(text, w)
                body.Size = UDim2.new(1, 0, 0, h)
                return 22 + h
            end,
        }, text)
        local function refresh()
            down.holder.Visible = not body.Visible
            up.holder.Visible = body.Visible
            title.TextColor3 = body.Visible and THEME.text or THEME.subtext
        end
        UI.addRefresh(refresh)
        onClick(row, function()
            body.Visible = not body.Visible
            refresh()
            UI.layout()
        end)
    end

    function UI.button(text, fn)
        local row = new("Frame", { BackgroundTransparency = 1 })
        local btn = new("TextButton", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundColor3 = THEME.panel,
            AutoButtonColor = true,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamMedium,
            TextSize = 11,
            TextColor3 = THEME.text,
            Text = text,
            Parent = row,
        })
        new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = btn })
        new("UIStroke", {
            Color = THEME.accent, Thickness = 1, Transparency = 0.4,
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = btn,
        })
        onClick(btn, fn)
        UI.addRow({ frame = row, h = 28 }, text)
    end

    UI.LOG_COLORS = {
        parry = Color3.fromRGB(110, 220, 140), block = Color3.fromRGB(245, 190, 90),
        hit = Color3.fromRGB(255, 95, 95),
    }

    -- Linhas do console, a mais nova em cima. getEntries devolve a lista (velha -> nova).
    function UI.logRows(maxRows, getEntries)
        local TIME_W = 52
        local row = new("Frame", { BackgroundTransparency = 1 })
        local items, shown = {}, nil
        local function item(i)
            local it = items[i]
            if not it then
                it = {
                    title = label(row, "", { TextSize = 11, TextWrapped = true, TextTruncate = Enum.TextTruncate.None,
                        TextYAlignment = Enum.TextYAlignment.Top, LineHeight = LINE_HEIGHT }),
                    at = label(row, "", { TextSize = 10, TextColor3 = THEME.subtext, Size = UDim2.new(0, TIME_W, 0, 14),
                        TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.None }),
                    why = paragraph(row, ""),
                }
                for _, l in pairs(it) do
                    UI.capNew(main, l)
                end
                items[i] = it
            end
            return it
        end
        UI.addRow({
            frame = row,
            measure = function(w)
                local list = getEntries()
                if #list == 0 then
                    list = { { kind = "skip", title = "Nenhum golpe ainda.", at = "", times = 1 } }
                end
                local y, n = 0, 0
                for i = #list, math.max(1, #list - maxRows + 1), -1 do
                    local e = list[i]
                    n = n + 1
                    local it = item(n)
                    it.title.Text = e.title .. (e.times > 1 and ("  x" .. e.times) or "")
                    it.title.TextColor3 = UI.LOG_COLORS[e.kind] or (e.kind == "skip" and THEME.subtext or THEME.text)
                    it.at.Text = e.at
                    it.why.Text = e.why or ""
                    local _, th = UI.textSize(it.title.Text, 11, Enum.Font.GothamMedium, w - TIME_W - 6)
                    th = math.ceil(th * LINE_HEIGHT) + 2
                    local wh = e.why and paragraphHeight(e.why, w) or 0
                    it.title.Position, it.title.Size = UDim2.new(0, 0, 0, y), UDim2.new(1, -(TIME_W + 6), 0, th)
                    it.at.Position = UDim2.new(1, -TIME_W, 0, y)
                    it.why.Position, it.why.Size = UDim2.new(0, 0, 0, y + th), UDim2.new(1, 0, 0, wh)
                    y = y + th + wh + 7
                end
                for i, it in ipairs(items) do
                    for _, l in pairs(it) do
                        l.Visible = i <= n
                    end
                end
                return math.max(y, 1)
            end,
        })
        UI.addRefresh(function()
            local version = state.plog.version .. CONFIG.LogFilter
            if version ~= shown and UI.activePage == "console" and main.Visible then
                shown = version
                UI.layout()
            end
        end)
    end

    -- Jogadores do servidor; tocar no nome marca/desmarca. Marcados primeiro, depois os mais perto.
    function UI.playerRows()
        local ITEM_H, REORDER_EVERY = 28, 3   -- não troca a ordem debaixo do dedo
        local row = new("Frame", { BackgroundTransparency = 1 })
        local items, order, orderedAt = {}, {}, -1e9
        local function distanceTo(plr)
            local lc = LocalPlayer.Character
            return lc and plr.Character and getDistance(lc, plr.Character)
        end
        local function item(i)
            local it = items[i]
            if it then
                return it
            end
            it = { btn = new("TextButton", {
                Position = UDim2.new(0, 0, 0, (i - 1) * ITEM_H),
                Size = UDim2.new(1, 0, 0, ITEM_H - 4),
                BackgroundColor3 = THEME.panel, AutoButtonColor = true, BorderSizePixel = 0, Text = "", Parent = row,
            }) }
            new("UICorner", { CornerRadius = UDim.new(0, 4), Parent = it.btn })
            it.dot = new("Frame", {
                Position = UDim2.new(0, 9, 0.5, -4), Size = UDim2.new(0, 8, 0, 8),
                BackgroundColor3 = THEME.off, BorderSizePixel = 0, Parent = it.btn,
            })
            new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = it.dot })
            it.name = label(it.btn, "", { Position = UDim2.new(0, 26, 0, 0), Size = UDim2.new(1, -100, 1, 0) })
            it.dist = label(it.btn, "", {
                Position = UDim2.new(1, -74, 0, 0), Size = UDim2.new(0, 66, 1, 0), TextSize = 10,
                TextColor3 = THEME.subtext, TextXAlignment = Enum.TextXAlignment.Right,
            })
            UI.capNew(main, it.name)
            UI.capNew(main, it.dist)
            onClick(it.btn, function()
                if order[i] then
                    state.white.toggle(order[i])
                    refreshUI()
                end
            end)
            items[i] = it
            return it
        end
        UI.addRow({ frame = row, measure = function() return math.max(#order * ITEM_H, 1) end }, "jogadores")
        UI.addRefresh(function()
            if not row.Visible or UI.activePage ~= "parry" or not main.Visible or not UI.isSubOpen("parry", "Whitelist") then
                return
            end
            if os.clock() - orderedAt >= REORDER_EVERY then
                orderedAt = os.clock()
                local before = #order
                order = {}
                local rank = {}
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= LocalPlayer then
                        order[#order + 1] = plr
                        rank[plr] = (state.white.isMarked(plr) and 0 or 1e6) + (distanceTo(plr) or 1e5)
                    end
                end
                table.sort(order, function(a, b)
                    if rank[a] ~= rank[b] then
                        return rank[a] < rank[b]
                    end
                    return a.Name < b.Name
                end)
                if #order ~= before then
                    UI.layout()
                end
            end
            for i = 1, math.max(#order, #items) do
                local plr, it = order[i], item(i)
                it.btn.Visible = plr ~= nil
                if plr then
                    local on, dist = state.white.isMarked(plr), distanceTo(plr)
                    it.name.Text = plr.Name
                    it.name.TextColor3 = on and THEME.accent or THEME.text
                    it.dot.BackgroundColor3 = on and THEME.accent or THEME.off
                    it.dist.Text = dist and string.format("%d studs", dist) or "-"
                end
            end
        end)
    end
end
