-- ================= PÁGINA: CONSOLE DO PARRY ========================
UI.page("console", "Console", "list")

-- "mine" esconde os golpes ignorados (longe, fora da hitbox, whitelist...).
function UI.logEntries()
    if CONFIG.LogFilter == "all" then
        return state.plog.list
    end
    local out = {}
    for _, e in ipairs(state.plog.list) do
        if e.kind ~= "skip" then
            out[#out + 1] = e
        end
    end
    return out
end

UI.sub("Console")
UI.group("Resumo", "info", "L")
UI.status(function()
    local c = state.plog.count
    local total = c.parry + c.block + c.hit
    return string.format("Parry: %d\nBloqueio: %d\nTomei: %d\nAproveitamento: %s", c.parry, c.block, c.hit,
        total > 0 and string.format("%d%%", c.parry / total * 100 + 0.5) or "-")
end)
UI.toggle("Janelinha na tela", function() return CONFIG.LogOverlay end, function(v) CONFIG.LogOverlay = v end)

UI.group("Opções", "gear", "R")
UI.dropdown("Mostrar", {
    { label = "Só golpes em mim", value = "mine" },
    { label = "Tudo (com ignorados)", value = "all" },
}, function() return CONFIG.LogFilter end, function(v) CONFIG.LogFilter = v end)
UI.button("Copiar", function()
    local copy = setclipboard or toclipboard
    if type(copy) == "function" then
        pcall(copy, state.plog.text())
    end
end)
UI.button("Limpar", function()
    state.plog.clear()
    refreshUI()
end)

UI.group("Golpes", "list", "F")
UI.logRows(40, UI.logEntries)
