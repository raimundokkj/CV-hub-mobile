-- ===================== SUPORTE MOBILE (fora do CVHubMain) ============
-- Fica fora do CVHubMain para nao estourar o limite de locals do Lua/Luau.
local function cvhubInitMenuLayout(deps)
    local MIN_W, MIN_H = 430, 300      -- menor que isso as abas e os controles nao cabem
    local state = deps.state
    local config = deps.config
    local main = deps.main
    local uis = deps.uis
    local ws = deps.workspace
    local scaleObj = deps.new("UIScale", { Scale = 1, Parent = main })
    local m = {
        bar = nil,
        btns = {},
        parryHeld = false,
        moved = false,
        lastW = -1,
        lastH = -1,
        scaleObj = scaleObj,
        minW = MIN_W,
        minH = MIN_H,
    }
    state.mobile = m
    m.updateLayout = function(force)
        local cam = ws.CurrentCamera
        local vp = cam and cam.ViewportSize or uis.ViewportSize
        if not vp then return end
        local vw = tonumber(vp.X) or 1280
        local vh = tonumber(vp.Y) or 720
        if vw <= 0 or vh <= 0 then return end
        local extra = deps.textExtra()
        if not force and vw == m.lastW and vh == m.lastH and extra == m.lastExtra then return end
        m.lastW, m.lastH, m.lastExtra = vw, vh, extra

        local isTouch = uis.TouchEnabled == true
        local topInset = isTouch and 44 or 0
        local availW, availH = math.max(1, vw - 16), math.max(1, vh - topInset - 16)
        -- No celular encolhe um pouco pra sobrar jogo na tela; no PC fica 1:1.
        local scale = isTouch and math.clamp(availH / 420, 0.8, 1) or 1
        scale = scale * (1 + extra / 24)   -- letra grande nas opcoes do Roblox = menu maior
        scale = math.max(0.4, math.min(scale, availW / MIN_W, availH / MIN_H))
        local w = config.MenuWidth > 0 and config.MenuWidth or 620
        local h = config.MenuHeight > 0 and config.MenuHeight or 430
        w = math.floor(math.clamp(w, MIN_W, math.max(MIN_W, availW / scale)))
        h = math.floor(math.clamp(h, MIN_H, math.max(MIN_H, availH / scale)))
        scaleObj.Scale = scale
        deps.setSize(w, h, scale)

        local absW, absH = w * scale, h * scale
        local x, y
        if m.moved then
            x = math.clamp(main.Position.X.Offset, 0, math.max(0, vw - absW))
            y = math.clamp(main.Position.Y.Offset, topInset, math.max(topInset, vh - absH))
        else
            x = (vw - absW) * 0.5
            y = topInset + math.max(0, (vh - topInset - absH) * 0.5)
        end
        main.Position = UDim2.new(0, math.floor(x + 0.5), 0, math.floor(y + 0.5))
    end
    m.updateLayout(true)
    return m
end
