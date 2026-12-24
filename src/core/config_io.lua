-- ===================== CONFIG AUTO-SAVE (arquivo) ==================
-- Salva o CONFIG em um arquivo no workspace do executor (CVHub_config.lua)
-- e carrega automaticamente na próxima injeção, para não precisar configurar
-- tudo de novo. Funciona com writefile/readfile/isfile/loadstring.
local CONFIG_FILE = "CVHub_config.lua"

local function cfgSerialize()
    local lines = { "return {" }
    local keys = {}
    for k in pairs(CONFIG) do
        keys[#keys + 1] = k
    end
    table.sort(keys)
    for _, k in ipairs(keys) do
        local v = CONFIG[k]
        local tv = type(v)
        if string.sub(k, 1, 1) == "_" then
            -- chaves internas de status (não vão pro arquivo)
        else
        if tv == "boolean" then
            lines[#lines + 1] = string.format("    [%q] = %s,", k, tostring(v))
        elseif tv == "number" then
            local n = v
            if n ~= n or n == math.huge or n == -math.huge then
                n = 0
            end
            lines[#lines + 1] = string.format("    [%q] = %.6f,", k, n)
        elseif tv == "string" and #v <= 1024 then   -- a whitelist guarda até 40 ids
            lines[#lines + 1] = string.format("    [%q] = %q,", k, v)
        elseif typeof(v) == "Color3" then
            lines[#lines + 1] = string.format(
                "    [%q] = {__color = {%.6f, %.6f, %.6f}},",
                k, v.R, v.G, v.B
            )
        end
        end
    end
    lines[#lines + 1] = "}"
    return table.concat(lines, "\n")
end

local function cfgApplyLoaded(data)
    if type(data) ~= "table" then
        return
    end
    for k, v in pairs(data) do
        local default = CONFIG[k]
        if default ~= nil then
            if type(default) == "boolean" and type(v) == "boolean" then
                CONFIG[k] = v
            elseif type(default) == "number" and type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge then
                CONFIG[k] = v
            elseif type(default) == "string" and type(v) == "string" and #v <= 1024 and #v > 0 then
                CONFIG[k] = v
            elseif typeof(default) == "Color3" and type(v) == "table" and type(v.__color) == "table" then
                local c = v.__color
                CONFIG[k] = Color3.new(
                    math.clamp(tonumber(c[1]) or 0, 0, 1),
                    math.clamp(tonumber(c[2]) or 0, 0, 1),
                    math.clamp(tonumber(c[3]) or 0, 0, 1)
                )
            end
        end
    end
end

local function cfgLoad()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then
        return false
    end
    local okFile, exists = pcall(isfile, CONFIG_FILE)
    if not okFile or not exists then
        return false
    end
    local okRead, src = pcall(readfile, CONFIG_FILE)
    if not okRead or type(src) ~= "string" or src == "" then
        return false
    end
    local loader = (type(loadstring) == "function") and loadstring or load
    if type(loader) ~= "function" then
        return false
    end
    local okLoad, chunk = pcall(loader, src)
    if not okLoad or type(chunk) ~= "function" then
        return false
    end
    if type(setfenv) == "function" then
        pcall(setfenv, chunk, {})
    end
    local okRun, data = pcall(chunk)
    if not okRun or type(data) ~= "table" then
        return false
    end
    cfgApplyLoaded(data)
    CONFIG._cfgLoaded = true
    return true
end

cfgLoad()

-- Sincroniza os tuneis do topo com o config salvo (UI/persistencia).
do
    RTURN_ENABLED = CONFIG.RTurnEnabled ~= false

    -- Config antiga da virada (RTurnCfgV < 5): zera para o modelo novo de
    -- 3 sliders (Back Turn Speed / Turn Back Time / Back Turn Lead).
    if tonumber(CONFIG.RTurnCfgV or 0) ~= 5 then
        CONFIG.RTurnSpeed = 780
        CONFIG.RTurnBackTimeMs = 130
        CONFIG.RTurnLeadMs = 100
        CONFIG.RTurnSideAngle = 180
        CONFIG.RTurnHitDelay = 0.45
        CONFIG.RTurnReturnEarly = 0.10
        CONFIG.RTurnSmooth = 0
        CONFIG.RTurnPreset = "custom"
        CONFIG.RTurnCfgV = 5
    end

    CONFIG.RTurnSpeed = math.clamp(tonumber(CONFIG.RTurnSpeed) or 780, 0, 2880)
    CONFIG.RTurnBackTimeMs = math.clamp(tonumber(CONFIG.RTurnBackTimeMs) or 130, 20, 1000)
    CONFIG.RTurnLeadMs = math.clamp(tonumber(CONFIG.RTurnLeadMs) or 100, 0, 1000)
    CONFIG.RTurnHitDelay = math.clamp(tonumber(CONFIG.RTurnHitDelay) or 0.45, 0.02, 5)
    CONFIG.RTurnSide = (CONFIG.RTurnSide == "esq") and "esq" or "dir"

    TURN_SPEED = CONFIG.RTurnSpeed
    SIDE_ANGLE = 180
    HIT_DELAY = CONFIG.RTurnHitDelay
    RETURN_EARLY = CONFIG.RTurnLeadMs / 1000
    RTURN_SMOOTH = 0
end

-- Migracao do parry (v3): garante o modo rage (miss 0%).
if tonumber(CONFIG.ParryCfgV or 0) ~= 3 then
    CONFIG.ParryMissChance = 0
    CONFIG.ParryCfgV = 3
end

-- Console do Roblox (F9): liga uma vez para o script nao aparecer no F9.
if tonumber(CONFIG.HideConsoleV or 0) ~= 1 then
    CONFIG.HideDevConsole = true
    CONFIG.HideConsoleV = 1
end

-- AutoSave: se o config antigo estava com AutoSave=false (ou nunca salvou),
-- religa uma vez para o auto save voltar a funcionar.
if tonumber(CONFIG.CfgSaveV or 0) ~= 2 then
    CONFIG.AutoSave = true
    CONFIG.CfgSaveV = 2
end

-- O fundo padrão deixou de ser o degradê vinho. Quem nunca mexeu nas cores tem o
-- padrão antigo salvo no arquivo: troca pelo novo. Quem escolheu a própria cor fica com ela.
if CONFIG.MenuThemeV < 2 then
    local function isColor(c, r, g, b)
        return math.abs(c.R * 255 - r) < 0.5 and math.abs(c.G * 255 - g) < 0.5 and math.abs(c.B * 255 - b) < 0.5
    end
    if isColor(CONFIG.CustomBackground, 15, 17, 23) and isColor(CONFIG.CustomPanel, 26, 30, 41)
        and isColor(CONFIG.CustomGradientColor, 45, 15, 38) then
        CONFIG.CustomBackground = Color3.fromRGB(10, 10, 12)
        CONFIG.CustomPanel = Color3.fromRGB(24, 24, 28)
        CONFIG.CustomGradient = false
    end
    CONFIG.MenuThemeV = 2
end

-- Space/ButtonA sao o pulo padrao do jogo: nunca deixe o toggle do parry
-- preso neles (senao pular desliga o Auto Parry). Migra sempre para F7 e
-- religa o Auto Parry se estava desligado por causa disso.
if CONFIG.ToggleParryKey == "Space" or CONFIG.ToggleParryKey == "ButtonA" then
    CONFIG.ToggleParryKey = "F7"
    CONFIG.AutoParry = true
end

local configSaverAlive = true
local lastSavedConfigText = nil

local function cfgWriteFile(path, text)
    local fn = nil
    if type(writefile) == "function" then
        fn = writefile
    elseif type(syn) == "table" and type(syn.writefile) == "function" then
        fn = syn.writefile
    elseif type(fluxus) == "table" and type(fluxus.writefile) == "function" then
        fn = fluxus.writefile
    end
    if not fn then
        return false, "executor sem writefile"
    end
    local ok, err = pcall(fn, path, text)
    return ok, err
end

local function cfgSaveNow(force)
    local okSer, text = pcall(cfgSerialize)
    if not okSer or type(text) ~= "string" then
        CONFIG._cfgErr = "serialize: " .. tostring(text)
        return false
    end
    if not force and text == lastSavedConfigText then
        return true
    end
    local okWrite, err = cfgWriteFile(CONFIG_FILE, text)
    if okWrite then
        lastSavedConfigText = text
        CONFIG._cfgSavedAt = os.date("%H:%M:%S")
        CONFIG._cfgErr = nil
    else
        CONFIG._cfgErr = tostring(err)
    end
    return okWrite
end

task.spawn(function()
    task.wait(0.2)
    if CONFIG.AutoSave then
        cfgSaveNow(true)
    end
    while configSaverAlive do
        task.wait(0.3)
        if CONFIG.AutoSave then
            local okSer, text = pcall(cfgSerialize)
            if okSer and type(text) == "string" and text ~= lastSavedConfigText then
                cfgSaveNow(false)
            end
        end
    end
end)

