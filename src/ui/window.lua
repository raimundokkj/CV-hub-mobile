-- ------------------------- Janela: arrastar e redimensionar -------
do
    local MOVE_FROM = 4      -- px até valer como arrasto (toque num botão treme um pouco)
    local SWIPE_FROM = 8     -- px até saber se o dedo quer o slider ou rolar a página
    local drag = nil   -- { input, px, py, x, y } ou, no canto, { input, px, py, w, h }

    local function isPress(input)
        return input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch
    end
    -- No celular cada dedo é um InputObject: só vale o que começou o arrasto
    -- (o dedo do analógico não pode puxar a janela).
    local function isSame(input, started)
        return input == started
            or (started.UserInputType == Enum.UserInputType.MouseButton1
                and input.UserInputType == Enum.UserInputType.MouseMovement)
    end

    -- Selecionar texto na busca não pode arrastar a janela.
    local function isOnSearch(input)
        local box = UI.searchBox.Parent
        local pos, size = box.AbsolutePosition, box.AbsoluteSize
        local x, y = input.Position.X - pos.X, input.Position.Y - pos.Y
        return x >= 0 and y >= 0 and x <= size.X and y <= size.Y
    end

    local function moveSlider(input)
        local s = UI.dragging
        if s.waiting then
            local dx, dy = math.abs(input.Position.X - s.px), math.abs(input.Position.Y - s.py)
            if math.max(dx, dy) < SWIPE_FROM then
                return
            end
            if dy >= dx then
                UI.dragging = nil   -- era rolagem
                return
            end
            s.waiting = false
            UI.scroll.ScrollingEnabled = false
        end
        s.apply(input.Position.X)
    end

    local function startMove(input)
        state.runHome(function()
            if isPress(input) and not isOnSearch(input) then
                drag = {
                    input = input, px = input.Position.X, py = input.Position.Y,
                    x = main.Position.X.Offset, y = main.Position.Y.Offset,
                }
            end
        end)
    end
    UI.head.InputBegan:Connect(startMove)
    UI.side.InputBegan:Connect(startMove)

    UI.grip.InputBegan:Connect(function(input)
        state.runHome(function()
            if isPress(input) then
                drag = { input = input, px = input.Position.X, py = input.Position.Y, w = UI.W, h = UI.H }
            end
        end)
    end)

    track(UserInputService.InputChanged:Connect(function(input)
        state.runHome(function()
            if UI.dragging and isSame(input, UI.dragging.input) then
                moveSlider(input)
            end
            if not drag or not isSame(input, drag.input) then
                return
            end
            local dx, dy = input.Position.X - drag.px, input.Position.Y - drag.py
            if not drag.moving then
                if math.max(math.abs(dx), math.abs(dy)) < MOVE_FROM then
                    return
                end
                drag.moving = true
                state.mobile.moved = true
            end
            if drag.w then
                CONFIG.MenuWidth = math.floor(math.clamp(drag.w + dx / UI.scale, state.mobile.minW, 1000))
                CONFIG.MenuHeight = math.floor(math.clamp(drag.h + dy / UI.scale, state.mobile.minH, 800))
                state.mobile.updateLayout(true)
            else
                main.Position = UDim2.new(0, drag.x + dx, 0, drag.y + dy)
            end
        end)
    end))

    track(UserInputService.InputEnded:Connect(function(input)
        state.runHome(function()
            if UI.dragging and (input == UI.dragging.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
                if UI.dragging.waiting then   -- toque sem arrastar: vai direto pro ponto
                    UI.dragging.apply(input.Position.X)
                end
                UI.dragging = nil
                UI.scroll.ScrollingEnabled = true
            end
            if drag and (input == drag.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
                drag = nil
            end
        end)
    end))
end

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
    if refreshUI then refreshUI() end
end

local function minimizeToIcon()
    main.Visible = false
    floatBtn.Visible = true
    if refreshUI then refreshUI() end
end

toggleMenu = function()
    if main.Visible or floatBtn.Visible then
        setMenuVisible(false)
    else
        setMenuVisible(true)
    end
end

state.ui.minBtn.MouseButton1Click:Connect(function()
    state.runHome(function()
        minimizeToIcon()
    end)
end)

state.ui.closeBtn.MouseButton1Click:Connect(function()
    state.runHome(function()
        setMenuVisible(false)
    end)
end)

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
    getMark = state.white.mark,
})

