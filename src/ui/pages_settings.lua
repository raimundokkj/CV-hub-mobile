-- ================= PÁGINA: CONFIGURAÇÕES ===========================
-- Só o que é do menu/script. Opção de uma função fica na página da função.
UI.page("settings", "Configurações", "gear")

UI.sub("Geral")
UI.group("Atalhos", "key", "L")
UI.status(function()
    return string.format("Menu: %s\nLigar/desligar tudo: %s\nAuto Parry: %s\nCounter: %s\nVirada do R: %s\nAP Breaker: %s\nDsync: %s\nMarcar na whitelist: %s",
        CONFIG.MenuKey, CONFIG.ToggleAllKey, CONFIG.ToggleParryKey, CONFIG.ToggleCounterKey,
        CONFIG.ToggleRTurnKey, CONFIG.APBreakerKey, CONFIG.DSyncKey, CONFIG.WhitelistKey)
end)
UI.help("A tecla de cada função troca na página dela: clique no botão da tecla e aperte a nova tecla ou botão do mouse (Esc cancela).\n\nBotão – minimiza no ícone. Arraste pelo topo ou pela lateral para mover e puxe o canto de baixo para mudar o tamanho.\n\nMobile: use a barra touch (TUDO / PARRY / COUNTER / APB / DSYNC / VIRADA). Ela some enquanto o menu está aberto.")

UI.group("Salvamento", "save", "R")
UI.toggle("Salvar sozinho", function()
    return CONFIG.AutoSave
end, function(v)
    CONFIG.AutoSave = v and true or false
    if CONFIG.AutoSave then
        cfgSaveNow(true)
    end
end)
UI.status(function()
    if CONFIG._cfgErr then
        return "ERRO: " .. tostring(CONFIG._cfgErr)
    end
    return string.format("Último save: %s\nCarregado ao abrir: %s",
        tostring(CONFIG._cfgSavedAt or "-"), CONFIG._cfgLoaded and "sim" or "não")
end)
UI.help("As configurações ficam em CVHub_config.lua (writefile/readfile) e voltam sozinhas na próxima injeção.")

UI.group("Script", "power", "R")
if UserInputService.TouchEnabled == true then
    UI.toggle("Barra touch", function()
        return CONFIG.MobileControls ~= false
    end, function(v)
        CONFIG.MobileControls = v and true or false
        if state.mobile and state.mobile.refresh then
            state.mobile.refresh()
        end
    end)
end
UI.toggle("Esconder console (F9)", function()
    return CONFIG.HideDevConsole
end, function(v)
    CONFIG.HideDevConsole = v and true or false
    if CONFIG.HideDevConsole then
        hideDevConsole()
    end
end)
UI.toggle("Debug interno", function() return CONFIG.Debug end, function(v) CONFIG.Debug = v end)
UI.button("Descarregar script", function()
    if unloadScript then
        unloadScript()
    end
end)

UI.select("parry")
