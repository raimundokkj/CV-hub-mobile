-- ===================== SUPORTE MOBILE (fora do CVHubMain) ============
-- Fica fora do CVHubMain para nao estourar o limite de locals do Lua/Luau.
local function cvhubInitMenuLayout(deps)
    local state = deps.state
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
    }
    state.mobile = m
    m.updateLayout = function(force)
        local cam = ws.CurrentCamera
        local vp = cam and cam.ViewportSize or uis.ViewportSize
        if not vp then return end
        local vw = tonumber(vp.X) or 1280
        local vh = tonumber(vp.Y) or 720
        if vw <= 0 or vh <= 0 then return end
        if not force and vw == m.lastW and vh == m.lastH then return end
        m.lastW, m.lastH = vw, vh
        local isTouch = uis.TouchEnabled == true
        local topInset = isTouch and 44 or 0
        local scale = math.clamp((vw - 16) / 660, 0.55, 1)
        local availH = math.max(180, vh - topInset - 16)
        local logicalH = math.min(540, availH / scale)
        scaleObj.Scale = scale
        main.Size = UDim2.new(0, 660, 0, logicalH)
        local absW = 660 * scale
        local absH = logicalH * scale
        if not m.moved then
            local px = (vw - absW) * 0.5
            local py = topInset + math.max(0, (vh - topInset - absH) * 0.5)
            main.Position = UDim2.new(0, math.floor(px + 0.5), 0, math.floor(py + 0.5))
        else
            local curX = (main.Position and main.Position.X and main.Position.X.Offset) or 0
            local curY = (main.Position and main.Position.Y and main.Position.Y.Offset) or 0
            local maxX = math.max(0, vw - absW)
            local maxY = math.max(topInset, vh - absH)
            main.Position = UDim2.new(
                0, math.floor(math.clamp(curX, 0, maxX) + 0.5),
                0, math.floor(math.clamp(curY, topInset, maxY) + 0.5)
            )
        end
    end
    m.updateLayout(true)
    return m
end

