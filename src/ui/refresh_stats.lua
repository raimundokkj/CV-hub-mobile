-- ------------------------- Refresh & estatísticas ------------------
refreshUI = function()
    local restoreHome = pushIdentity(state.homeIdentity or 8)
    for _, fn in ipairs(refreshers) do
        pcall(fn)
    end
    if refreshTabStyles then
        pcall(refreshTabStyles)
    end
    if restoreHome then restoreHome() end
end

task.spawn(function()
    while menuGui and menuGui.Parent do
        pcall(function()
            if state.mobile and state.mobile.updateLayout then
                state.mobile.updateLayout(false)
            end
            subtitle.Text = string.format(
                "Parry %s • Counter %s • APB %s • R %s • P:%d C:%d",
                CONFIG.AutoParry and "ON" or "OFF",
                CONFIG.AutoCounter and "ON" or "OFF",
                CONFIG.APBreaker and "ON" or "OFF",
                RTURN_ENABLED and "ON" or "OFF",
                state.parries or 0,
                state.counters or 0
            )
            if state.ui then
                local anyOn = CONFIG.AutoParry or CONFIG.AutoCounter or CONFIG.APBreaker or RTURN_ENABLED
                if state.ui.pill then
                    state.ui.pill.BackgroundColor3 = anyOn and Color3.fromRGB(32, 132, 82) or THEME.panel2
                    state.ui.pillDot.BackgroundColor3 = anyOn and Color3.fromRGB(110, 240, 165) or THEME.off
                    state.ui.pillLbl.Text = anyOn and "ON" or "OFF"
                end
                if state.ui.banner then
                    local on = CONFIG.AutoParry
                    state.ui.banner.BackgroundColor3 = on and Color3.fromRGB(24, 92, 58) or THEME.panel
                    state.ui.bannerDot.BackgroundColor3 = on and Color3.fromRGB(110, 240, 165) or THEME.off
                    state.ui.bannerLbl.Text = on and "AUTO PARRY LIGADO" or "AUTO PARRY DESLIGADO"
                    state.ui.bannerR.Text = string.format("Parry %s • Counter %s • APB %s",
                        CONFIG.AutoParry and "ON" or "OFF",
                        CONFIG.AutoCounter and "ON" or "OFF",
                        CONFIG.APBreaker and "ON" or "OFF")
                end
                if state.ui.resumo then
                    local r = state.ui.resumo
                    local okP, pv = pcall(getPing)
                    local ms = (okP and type(pv) == "number") and math.floor(pv * 1000 + 0.5) or 0
                    if r.ping then r.ping.Text = tostring(ms) .. " ms" end
                    if r.parry then r.parry.Text = tostring(state.parries or 0) end
                    if r.counter then r.counter.Text = tostring(state.counters or 0) end
                    if r.r then r.r.Text = (state.rTurn and state.rTurn.isActive and state.rTurn.isActive()) and "ON" or "OFF" end
                end
                if state.ui.footR and state.rTurn and state.rTurn.getStatus then
                    local okS, st = pcall(state.rTurn.getStatus)
                    if okS and type(st) == "string" then
                        state.ui.footR.Text = st
                    end
                end
            end
            if refreshAPBStatus then
                refreshAPBStatus()
            end
            if refreshUI then
                refreshUI()
            end
        end)
        task.wait(0.25)
    end
end)

