-- ------------------------- Janelinha do console ---------------------
-- Últimos golpes por cima do jogo, mesmo com o menu fechado. Arrasta pelo título.
do
    local W, HEAD, ROW, ROWS = 290, 22, 30, 5
    local MARGIN = 8
    local box = new("Frame", {
        Name = "ParryLog",
        Size = UDim2.new(0, W, 0, HEAD + ROW * ROWS + 4),
        BackgroundColor3 = THEME.bg,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Visible = false,
        Parent = menuGui,
    })
    new("UICorner", { CornerRadius = UDim.new(0, 5), Parent = box })
    new("UIStroke", { Color = THEME.stroke, Thickness = 1, Transparency = 0.4, Parent = box })
    local scale = new("UIScale", { Parent = box })
    local function text(y, size, font, color)
        return new("TextLabel", {
            Position = UDim2.new(0, 8, 0, y), Size = UDim2.new(1, -16, 0, 14), BackgroundTransparency = 1,
            Font = font, TextSize = size, TextColor3 = color, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Text = "", Parent = box,
        })
    end
    text(4, 11, Enum.Font.GothamBold, THEME.text).Text = "Console do parry"
    local grab = new("TextButton", {
        Size = UDim2.new(1, 0, 0, HEAD), BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = box,
    })
    local lines = {}
    for i = 1, ROWS do
        local y = HEAD + (i - 1) * ROW
        lines[i] = {
            title = text(y, 11, Enum.Font.GothamMedium, THEME.text),
            why = text(y + 13, 10, Enum.Font.Gotham, THEME.subtext),
        }
    end

    local function place()
        local view = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
        local w, h = W * UI.scale, (HEAD + ROW * ROWS + 4) * UI.scale
        local x, y = CONFIG.LogOverlayX, CONFIG.LogOverlayY
        if x == 0 and y == 0 then
            x, y = view.X - w - MARGIN, 90
        end
        box.Position = UDim2.new(0, math.clamp(x, 0, math.max(0, view.X - w)), 0, math.clamp(y, 0, math.max(0, view.Y - h)))
    end

    local drag = nil
    grab.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            drag = { input = input, dx = input.Position.X - box.Position.X.Offset, dy = input.Position.Y - box.Position.Y.Offset }
        end
    end)
    track(UserInputService.InputChanged:Connect(function(input)
        if drag and (input == drag.input or input.UserInputType == Enum.UserInputType.MouseMovement) then
            state.runHome(function()
                CONFIG.LogOverlayX = math.max(1, input.Position.X - drag.dx)
                CONFIG.LogOverlayY = math.max(1, input.Position.Y - drag.dy)
                place()
            end)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if drag and (input == drag.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
            drag = nil
        end
    end))

    local shown = nil
    UI.addRefresh(function()
        box.Visible = CONFIG.LogOverlay
        if not CONFIG.LogOverlay then
            return
        end
        scale.Scale = UI.scale
        UI.capText(box, UI.scale)
        place()
        local version = state.plog.version .. CONFIG.LogFilter
        if version == shown then
            return
        end
        shown = version
        local list = UI.logEntries()
        for i, line in ipairs(lines) do
            local e = list[#list - i + 1]
            line.title.Text = e and (e.title .. (e.times > 1 and ("  x" .. e.times) or "")) or ""
            line.title.TextColor3 = e and UI.LOG_COLORS[e.kind] or THEME.text
            line.why.Text = e and e.why or ""
        end
    end)
end
