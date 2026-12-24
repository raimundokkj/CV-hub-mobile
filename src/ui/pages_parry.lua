-- ================= PÁGINA: AUTO PARRY ==============================
UI.page("parry", "Auto Parry", "shield", function() return CONFIG.AutoParry end)

UI.sub("Geral")
UI.group("Auto Parry", "shield", "L")
UI.toggle("Ligado", function() return CONFIG.AutoParry end, setAutoParry)
UI.keybind("Tecla", "parry")
UI.dropdown("Modo da tecla", {
    { label = "Toggle", value = "toggle" },
    { label = "Hold", value = "hold" },
}, function() return CONFIG.ParryActivationMode end, setParryActivationMode)
UI.toggle("Parar M1", function() return CONFIG.ParryM1 end, function(v) CONFIG.ParryM1 = v end)
UI.toggle("Parar Crit (M2)", function() return CONFIG.ParryCrit end, function(v) CONFIG.ParryCrit = v end)
UI.toggle("Soltar meu M1", function() return CONFIG.ReleaseMyM1 end, function(v) CONFIG.ReleaseMyM1 = v end)
UI.slider("Miss chance", 0, 100, 1, 0, "%",
    function() return CONFIG.ParryMissChance or 0 end,
    function(v) CONFIG.ParryMissChance = math.clamp(math.floor(v + 0.5), 0, 100) end)
UI.help("Soltar meu M1 (padrão ON): o jogo não deixa defender no meio do teu soco. Se vem um golpe que chega antes do teu, o clique fica solto até o parry e volta sozinho se tu continuar segurando.\n\nToggle = aperta e alterna ON/OFF; Hold = só fica ON enquanto segura.\nMiss chance: 0% = rage (dá parry em todo golpe, padrão); valores maiores = chance de ignorar um golpe para parecer mais legit (100% = nunca dá parry).")

UI.group("Tempo", "clock", "R")
UI.toggle("Auto tune", function() return CONFIG.AutoTune end, function(v) CONFIG.AutoTune = v end)
UI.status(function()
    local latency = cvhubLatency(state, getPing)
    return string.format("Levantando %d ms antes%s", state.tune.lead(latency) * 1000 + 0.5,
        CONFIG.AutoTune and string.format(" (ping de ida: %d ms)", latency * 1000 + 0.5) or " (manual)")
end)
UI.slider("Antecedência", 0, 120, 1, 0, " ms",
    function() return CONFIG.ParryLeadMs end,
    function(v) CONFIG.ParryLeadMs = math.floor(v + 0.5) end)
UI.slider("Segurar após o golpe", 0, 400, 1, 0, " ms",
    function() return CONFIG.BlockHoldAfterHitMs end,
    function(v) CONFIG.BlockHoldAfterHitMs = math.floor(v + 0.5) end)
UI.slider("Compensar ping", 0.0, 2.0, 0.1, 1, "x",
    function() return CONFIG.PingCompensation end,
    function(v) CONFIG.PingCompensation = v end)
UI.help("Auto tune ligado: a antecedência sai do ping medido e se corrige pelo resultado de cada parry, e os sliders Antecedência e Compensar ping ficam sem efeito. O que ele aprendeu está na aba Auto tune.\n\nDesligado: se o parry sair tarde, aumente a antecedência ou a compensação de ping; se sair cedo, diminua. As duas somadas adiantam o Block em no máximo 100 ms.")

UI.group("Alcance", "target", "R")
UI.slider("Alcance", 5, 80, 1, 0, " studs",
    function() return CONFIG.ParryRange end,
    function(v) CONFIG.ParryRange = math.floor(v + 0.5) end)
UI.slider("FOV", 30, 360, 5, 0, "°",
    function() return CONFIG.ParryFOV end,
    function(v) CONFIG.ParryFOV = math.clamp(math.floor(v + 0.5), 30, 360) end)
UI.toggle("Revalidar alcance", function()
    return CONFIG.RangeCheckAtPress
end, function(v)
    CONFIG.RangeCheckAtPress = v
end)
UI.help("Revalidar alcance: confere de novo se o inimigo está no alcance na hora do golpe, e cancela se ele saiu. Vale também para o Counter.")

UI.group("Hitbox e direção", "eye", "L")
UI.toggle("Hitbox real", function() return CONFIG.HitboxCheck end, function(v) CONFIG.HitboxCheck = v end)
UI.slider("Facing Strictness", 0, 100, 1, 0, "%",
    function() return CONFIG.FacingStrictness or 0 end,
    function(v) CONFIG.FacingStrictness = math.clamp(math.floor(v + 0.5), 0, 100) end)
UI.help("Hitbox real (padrão ON): faz a mesma conta do jogo (altura do cara, estilo, passo do golpe e velocidade dos dois) e só levanta a guarda pro golpe que alcança você. Levantar pra golpe que não pega deixa a guarda em recarga por 0,5 s, e aí o próximo entra. Desligado = levanta pra tudo dentro do alcance.\n\nFacing Strictness: 0% = desligado (dá parry em qualquer direção, padrão). Acima de 0%, o Auto Parry (M1 e Crit/M2) só levanta o Block se o atacante estiver virado pra você na hora do golpe: 50% = até ~60 graus de desvio, 75% = até ~41 graus, 100% = quase reto em você (~2,5 graus).")

UI.sub("Whitelist")
UI.group("Whitelist", "user", "L")
UI.dropdown("Reagir a", {
    { label = "Todo mundo", value = "off" },
    { label = "Só os marcados", value = "only" },
    { label = "Todos menos os marcados", value = "ignore" },
}, function() return CONFIG.WhitelistMode end, function(v) CONFIG.WhitelistMode = v end)
UI.keybind("Marcar na mira", "whitelist")
UI.toggle("Marca na tela", function() return CONFIG.WhitelistMark end, function(v) CONFIG.WhitelistMark = v end)
UI.group("Estado", "info", "R")
UI.status(function()
    local here, total = state.white.present(), 0
    for _ in pairs(state.white.marked) do
        total = total + 1
    end
    local text = string.format("%d marcados, %d neste servidor", total, here)
    if CONFIG.WhitelistMode == "off" and total > 0 then
        return text .. "\nDesligada: escolha em Reagir a"
    end
    if CONFIG.WhitelistMode == "only" and here == 0 then
        return text .. "\nNenhum marcado aqui: não reage a ninguém"
    end
    return text
end)
UI.button("Limpar marcados", function()
    state.white.clear()
    refreshUI()
end)
UI.help("Vale pro Auto Parry e pro Counter. Toque no nome pra marcar ou use a tecla olhando pro cara: marcar pela tecla com ela desligada já muda pra Só os marcados.\n\nMarca na tela: contorno e etiqueta em cima do boneco, em qualquer distância. Vermelho = ALVO (só os marcados), verde = IGNORADO (menos os marcados), cinza = whitelist desligada.\n\nA marca fica salva e vale em qualquer servidor.")
UI.group("Jogadores", "list", "F")
UI.playerRows()

UI.sub("Auto tune")
UI.group("Auto tune", "clock", "L")
UI.status(function()
    local latency = cvhubLatency(state, getPing)
    return string.format("%s\nPing de ida: %d ms\nAjuste pelos meus parrys: %+d ms\nLevantando: %d ms antes",
        CONFIG.AutoTune and "Ligado" or "Desligado (liga em Auto Parry > Tempo)",
        latency * 1000 + 0.5, math.round(state.tune.adjust * 1000), state.tune.lead(latency) * 1000 + 0.5)
end)
UI.button("Zerar aprendizado", function()
    state.tune.reset()
    refreshUI()
end)
UI.help("O soco (M1) vem com a hora exata anunciada pelo servidor, então nele só entra o ping. No crit o jogo não anuncia a hora: o script aprende olhando toda luta em volta, por estilo, e corrige depois de 2 golpes quase iguais (ou 4 parecidos). Ele também guarda até onde cada crit já acertou alguém, pra hitbox.\n\nSe um cara te acertar de onde a hitbox dizia que não pegava (lag dele), a folga pra ele aumenta sozinha.")
UI.group("Crits aprendidos", "list", "R")
UI.status(function()
    local lines = {}
    for _, m in ipairs(state.tune.learned()) do
        local style, n = string.match(m.key, "^(.-)|C(%d)")
        lines[#lines + 1] = string.format("%s %s: %+d ms, até %.0f studs", style or m.key, n or "", math.round(m.bias * 1000), m.reach)
    end
    return #lines > 0 and table.concat(lines, "\n") or "Nenhum ainda: aprende vendo as lutas em volta."
end)

UI.sub("Lok Speed")
UI.group("Câmera", "camera", "L")
UI.slider("Lok Speed", 0, 100, 1, 0, "",
    function() return CONFIG.LokSpeed or 0 end,
    function(v) CONFIG.LokSpeed = math.clamp(math.floor(v + 0.5), 0, 100) end)
UI.slider("Alcance", 5, 100, 1, 0, " studs",
    function() return CONFIG.LokSpeedRange or 45 end,
    function(v) CONFIG.LokSpeedRange = math.clamp(math.floor(v + 0.5), 5, 100) end)
UI.toggle("Câmera mais suave", function()
    return CONFIG.LokSpeedHumanize ~= false
end, function(v)
    CONFIG.LokSpeedHumanize = v and true or false
end)
UI.help("Puxa a câmera pro inimigo quando ele vai bater e está fora do FOV do Auto Parry. 0 = desligado, 100 = máximo.")

UI.group("Personagem", "user", "R")
UI.toggle("Lok Speed Blatante", function()
    return CONFIG.LokSpeedBlatant == true
end, function(v)
    CONFIG.LokSpeedBlatant = v and true or false
    if not CONFIG.LokSpeedBlatant and state.blatantTurn then
        pcall(state.blatantTurn.stop)
    end
end)
UI.slider("Velocidade do giro", 60, 1440, 10, 0, " °/s",
    function() return CONFIG.LokSpeedBlatantSpeed or 540 end,
    function(v) CONFIG.LokSpeedBlatantSpeed = math.clamp(math.floor(v + 0.5), 60, 1440) end)
UI.help("Vira o personagem pro inimigo na hora do hit, quando ele está fora do FOV do Auto Parry.")
