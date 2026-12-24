-- ========================== CLEANUP ================================
local api = {}
function api.Destroy()
    devConsoleGuardAlive = false
    dsyncLoopAlive = false
    state.dsyncActive = false
    state.dsyncLoc = nil
    configSaverAlive = false
    if CONFIG.AutoSave then
        cfgSaveNow(true)
    end
    pcall(state.plog.flush)
    pcall(state.tune.save)
    stopAPBreaker()
    state.lokSpeed.stop()
    pcall(state.myM1.restore)
    if state.blatantTurn then pcall(state.blatantTurn.stop) end
    state.rTurn.destroy()
    for _, c in ipairs(conns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    table.clear(conns)
    pcall(function()
        ContextActionService:UnbindAction("GakuranAutoCombat_ToggleAll")
    end)
    if rangeFolder then
        pcall(function()
            rangeFolder:Destroy()
        end)
        rangeFolder = nil
    end
    if menuGui then
        pcall(function()
            menuGui:Destroy()
        end)
        menuGui = nil
    end
    if state.esp then
        pcall(function()
            state.esp.Destroy()
        end)
        state.esp = nil
    end
    pcall(cvhubClearLoadErrorUi)
    table.clear(themeBindings)
    if state.heldBlock then
        state.heldBlock = false
        if Block then
            pcall(Block.Unblock)
        end
    end
    if ENV.GakuranAutoCombat == api then
        ENV.GakuranAutoCombat = nil
    end
    log("[Gakuran AC] Script descarregado (unload).")
end
unloadScript = api.Destroy
ENV.GakuranAutoCombat = api

log(string.format(
    "Carregado | Parry=%s Counter=%s APB=%s | RightShift=menu | F7=parry F8=counter F6=tudo",
    tostring(CONFIG.AutoParry), tostring(CONFIG.AutoCounter), tostring(CONFIG.APBreaker)
))
