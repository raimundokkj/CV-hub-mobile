-- ================= PÁGINA: AUTO PARRY ==============================
currentPage = addPage("parry", "PARRY")
addSection("AUTO PARRY")
addToggle("Auto Parry", function()
    return CONFIG.AutoParry
end, setAutoParry)
addToggle("Parar M1 dos inimigos", function()
    return CONFIG.ParryM1
end, function(v)
    CONFIG.ParryM1 = v
end)
addToggle("Parar Crit (M2) dos inimigos", function()
    return CONFIG.ParryCrit
end, function(v)
    CONFIG.ParryCrit = v
end)
addToggle("Only Facing Me (só dá parry se o hit for pegar em mim)", function()
    return CONFIG.OnlyFacingMe ~= false
end, function(v)
    CONFIG.OnlyFacingMe = v and true or false
end)
addSlider("Facing Strictness", 0, 100, 1, 0, "%",
    function() return CONFIG.FacingStrictness or 0 end,
    function(v) CONFIG.FacingStrictness = math.clamp(math.floor(v + 0.5), 0, 100) end)
addInfo("Facing Strictness: 0% = desligado (da parry em qualquer direcao, padrao). Acima de 0%, o Auto Parry (M1 e Crit/M2) so levanta o Block se o atacante estiver virado pra voce na hora do golpe: 50% = ate ~60 graus de desvio, 75% = ate ~41 graus, 100% = quase reto em voce (~2,5 graus). Vale junto com o Only Facing Me.", 34)
addSlider("Antecedência do Block (lead)", 0, 120, 1, 0, " ms",
    function() return CONFIG.ParryLeadMs end,
    function(v) CONFIG.ParryLeadMs = math.floor(v + 0.5) end)
addSlider("Tempo segurando após o golpe", 0, 400, 1, 0, " ms",
    function() return CONFIG.BlockHoldAfterHitMs end,
    function(v) CONFIG.BlockHoldAfterHitMs = math.floor(v + 0.5) end)
addSlider("Alcance do parry", 5, 80, 1, 0, " studs",
    function() return CONFIG.ParryRange end,
    function(v) CONFIG.ParryRange = math.floor(v + 0.5) end)
addSlider("FOV do Auto Parry (graus)", 30, 360, 5, 0, "°",
    function() return CONFIG.ParryFOV end,
    function(v) CONFIG.ParryFOV = math.clamp(math.floor(v + 0.5), 30, 360) end)

addSlider("Lok Speed — puxa a câmera no ataque fora do FOV (0-100)", 0, 100, 1, 0, "",
    function() return CONFIG.LokSpeed or 0 end,
    function(v) CONFIG.LokSpeed = math.clamp(math.floor(v + 0.5), 0, 100) end)
addSlider("Alcance do Lok Speed (studs)", 5, 100, 1, 0, " studs",
    function() return CONFIG.LokSpeedRange or 45 end,
    function(v) CONFIG.LokSpeedRange = math.clamp(math.floor(v + 0.5), 5, 100) end)
addToggle("Humanizar Lok Speed (câmera mais suave)", function()
    return CONFIG.LokSpeedHumanize ~= false
end, function(v)
    CONFIG.LokSpeedHumanize = v and true or false
end)
addToggle("Lok Speed Blatante (vira o personagem no hit fora do FOV)", function()
    return CONFIG.LokSpeedBlatant == true
end, function(v)
    CONFIG.LokSpeedBlatant = v and true or false
    if not CONFIG.LokSpeedBlatant and state.blatantTurn then
        pcall(state.blatantTurn.stop)
    end
end)
addSlider("Velocidade do Lok Speed Blatante (graus/s)", 60, 1440, 10, 0, " °/s",
    function() return CONFIG.LokSpeedBlatantSpeed or 540 end,
    function(v) CONFIG.LokSpeedBlatantSpeed = math.clamp(math.floor(v + 0.5), 60, 1440) end)
addSlider("Miss chance do Auto Parry (%)", 0, 100, 1, 0, "%",
    function() return CONFIG.ParryMissChance or 0 end,
    function(v) CONFIG.ParryMissChance = math.clamp(math.floor(v + 0.5), 0, 100) end)

addInfo("Only Facing Me (opcional, padrão OFF): só levanta o Block quando o M1 vai realmente acertar em você (atacante virado pra você / dentro do hitbox). Desligado = dá parry em tudo. Miss chance: 0% = rage (dá parry em todo golpe, padrão); valores maiores = chance de ignorar um golpe para parecer mais legit (100% = nunca dá parry).\nTecla/modo do parry ficam em SETTINGS. Ative \"Mostrar FOV em cone no chão\" para ver o ângulo do FOV enquanto ajusta.", 42)

