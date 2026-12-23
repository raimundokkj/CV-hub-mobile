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

