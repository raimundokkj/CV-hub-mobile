-- ============================ MENU (UI) ============================
-- Nome do menu: CV Hub
local THEME = {
    bg       = Color3.fromRGB(15, 17, 23),
    header   = Color3.fromRGB(22, 25, 34),
    panel    = Color3.fromRGB(26, 30, 41),
    panel2   = Color3.fromRGB(35, 40, 54),
    stroke   = Color3.fromRGB(60, 68, 88),
    text     = Color3.fromRGB(240, 242, 247),
    subtext  = Color3.fromRGB(150, 158, 175),
    accent   = Color3.fromRGB(255, 86, 86),
    off      = Color3.fromRGB(70, 77, 95),
    track    = Color3.fromRGB(52, 58, 76),
    onAccent = Color3.fromRGB(255, 255, 255),
}

local function lerpColor(a, b, t)
    return Color3.new(
        a.R + (b.R - a.R) * t,
        a.G + (b.G - a.G) * t,
        a.B + (b.B - a.B) * t
    )
end

local function luminance(c)
    return c.R * 0.299 + c.G * 0.587 + c.B * 0.114
end

-- Recalcula a paleta do menu a partir das cores configuradas em CUSTOM.
local function computeTheme()
    local accent = CONFIG.CustomAccent or Color3.fromRGB(255, 86, 86)
    local bg = CONFIG.CustomBackground or Color3.fromRGB(15, 17, 23)
    local panel = CONFIG.CustomPanel or Color3.fromRGB(26, 30, 41)
    local dark = luminance(bg) < 0.55
    local base = dark and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(0, 0, 0)
    local textCol = dark and Color3.fromRGB(240, 242, 247) or Color3.fromRGB(22, 24, 30)

    THEME.accent = accent
    THEME.bg = bg
    THEME.panel = panel
    THEME.header = lerpColor(bg, panel, 0.45)
    THEME.panel2 = lerpColor(panel, accent, 0.10)
    THEME.stroke = lerpColor(panel, accent, 0.22)
    THEME.text = textCol
    THEME.subtext = lerpColor(textCol, bg, 0.38)
    THEME.off = lerpColor(panel, base, 0.16)
    THEME.track = lerpColor(panel, base, 0.08)
    THEME.onAccent = (luminance(accent) > 0.62) and Color3.fromRGB(24, 24, 30) or Color3.fromRGB(255, 255, 255)
end

local function findThemeRole(color)
    for role, c in pairs(THEME) do
        if c == color then
            return role
        end
    end
    return nil
end

local themeBindings = {}
local main = nil
local bgGradient = nil
local bgGradientEffect = nil
local refreshTabStyles = nil

-- Aplica as cores customizadas em todos os elementos registrados e no degradê.
local function applyTheme()
    computeTheme()
    for i = 1, #themeBindings do
        local b = themeBindings[i]
        b.obj[b.prop] = THEME[b.role]
    end
    local transparency = math.clamp(tonumber(CONFIG.CustomBackgroundTransparency) or 0, 0, 0.8)
    if main then
        main.BackgroundColor3 = THEME.bg
        main.BackgroundTransparency = transparency
    end
    if bgGradient then
        bgGradient.BackgroundColor3 = CONFIG.CustomBackground
        bgGradient.BackgroundTransparency = transparency
    end
    if bgGradientEffect then
        bgGradientEffect.Enabled = CONFIG.CustomGradient and true or false
        local c1 = CONFIG.CustomBackground or Color3.fromRGB(15, 17, 23)
        local c2 = CONFIG.CustomGradientColor or c1
        bgGradientEffect.Color = ColorSequence.new(c1, c2)
        bgGradientEffect.Rotation = tonumber(CONFIG.CustomGradientAngle) or 0
    end
    if refreshTabStyles then
        refreshTabStyles()
    end
    if refreshUI then
        refreshUI()
    end
end

local function getGuiParent()
    if typeof(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then
            return hui
        end
    end
    local ok, cg = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok and cg then
        return cg
    end
    return LocalPlayer:WaitForChild("PlayerGui")
end

-- Cria instância e registra automaticamente cores da paleta para o tema ao vivo.
local function new(className, props, skipThemeBind)
    local inst = Instance.new(className)
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
        if not skipThemeBind then
            for k, v in pairs(props) do
                if typeof(v) == "Color3" then
                    local role = findThemeRole(v)
                    if role then
                        themeBindings[#themeBindings + 1] = { obj = inst, prop = k, role = role }
                    end
                end
            end
        end
    end
    return inst
end

computeTheme()

local menuGui = new("ScreenGui", {
    Name = "CVHubMenu",
    ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    IgnoreGuiInset = true,
    DisplayOrder = 999999,
})
if syn and type(syn) == "table" and type(syn.protect_gui) == "function" then
    pcall(syn.protect_gui, menuGui)
end
do
    local parent = getGuiParent()
    local ok = pcall(function()
        menuGui.Parent = parent
    end)
    if not ok then
        menuGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
end

