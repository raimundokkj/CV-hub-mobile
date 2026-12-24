-- ================= PÁGINA: DSYNC ===================================
UI.page("dsync", "Dsync", "layers", function() return CONFIG.DSync end)

UI.sub("Dsync")
UI.group("Dsync", "layers", "L")
UI.toggle("Ligado", function() return CONFIG.DSync end, setDsync)
UI.keybind("Tecla", "dsync")
UI.slider("Offset", 0.5, 5.0, 0.1, 1, " studs",
    function() return CONFIG.DSyncOffsetStuds end,
    function(v) CONFIG.DSyncOffsetStuds = v end)

UI.group("Estado", "info", "R")
UI.status(function()
    if CONFIG.DSync and state.dsyncActive then
        return "ATIVO: oponentes veem você parado/lagado"
    elseif not (dsyncHookMetamethod and dsyncCheckCaller) then
        return "Desligado (executor sem hookmetamethod/checkcaller)"
    end
    return "Desligado"
end)
UI.help("Na tela dos oponentes você fica parado/lagado na posição antiga, mas no seu cliente continua andando e batendo. Usa hook de CFrame (hookmetamethod) do executor.")
