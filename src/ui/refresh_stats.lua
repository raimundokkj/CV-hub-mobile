-- ------------------------- Refresh & estatísticas ------------------
refreshUI = function()
    local restoreHome = pushIdentity(state.homeIdentity or 8)
    for _, fn in ipairs(UI.refreshers) do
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
            local ms = math.floor(getPing() * 1000 + 0.5)
            state.ui.userStats.Text = string.format("%d ms • P%d • C%d", ms, state.parries or 0, state.counters or 0)
            if refreshUI then
                refreshUI()
            end
        end)
        task.wait(0.25)
    end
end)

