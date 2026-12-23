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
