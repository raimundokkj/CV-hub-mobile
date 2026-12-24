-- ===================== MOBILE / RESPONSIVO =========================
cvhubInitMenuLayout({
    state = state,
    config = CONFIG,
    main = main,
    new = new,
    workspace = Workspace,
    uis = UserInputService,
    setSize = UI.setSize,
    textExtra = UI.textExtra,
})
if UserInputService.TouchEnabled == true then
    cvhubSetupMobile({
        state = state,
        config = CONFIG,
        theme = THEME,
        menuGui = menuGui,
        new = new,
        addRefresh = UI.addRefresh,
        main = main,
        track = track,
        log = log,
        uis = UserInputService,
        triggerToggleAll = triggerToggleAll,
        setAutoParry = setAutoParry,
        setAutoCounter = setAutoCounter,
        setAPBreaker = setAPBreaker,
        setDsync = setDsync,
        setRTurn = state.setRTurn,
        runHome = state.runHome,
    })
    UI.capText(state.mobile.bar, 1)
end
