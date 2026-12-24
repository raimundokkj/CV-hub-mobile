-- ========================== AUTO TUNE ===============================
-- Aprende vendo TODA luta em volta, não só a minha:
--   * crit: quanto cada um sai antes ou depois do que o config do jogo diz, por estilo;
--   * alcance: a maior distância em que cada golpe já acertou alguém;
--   * antecedência: ping medido + o resultado dos meus próprios parrys.
-- O M1 não precisa de correção de tempo: o servidor já anuncia a hora exata dele.
state.tune = { moves = {}, adjust = 0, lagging = {} }
do
    local FILE = "CVHub_tune.txt"
    local MIN_SAMPLES, MAX_SAMPLES = 2, 15
    local FEW_SAMPLES, FEW_SPREAD = 4, 0.012   -- com menos que isso só corrige se baterem quase igual
    local MAX_DELTA = 0.25      -- acima disso o evento é de outro pedaço do golpe (agarrão)
    local MAX_SPREAD = 0.045    -- amostras espalhadas = depende da distância: não corrige
    local MAX_BIAS = 0.12
    local REACH_MAX = 25        -- mais longe que isso é boneco congelado pela otimização do jogo
    local WINDOW = 0.125        -- CombatConfig.Block.PerfectBlockWindow
    local ARRIVE_BEFORE = 0.05  -- a guarda precisa chegar no servidor antes do golpe
    local LEAD_MIN, LEAD_BASE_MAX = 0.06, 0.118
    local ADJUST_MIN, ADJUST_MAX = -0.03, 0.045
    local ARRIVE_LATE = 0.02    -- oscilação da rede: até aqui a guarda ainda pode ter chegado tarde
    local ARRIVE_MIN = 0.012    -- o ajuste nunca deixa a guarda chegar em cima do golpe
    local T = state.tune
    local dirty = false

    local function median(list)
        local s = table.clone(list)
        table.sort(s)
        return s[math.ceil(#s / 2)]
    end

    local function move(key)
        local m = T.moves[key]
        if not m then
            m = { deltas = {}, bias = 0, reach = 0 }
            T.moves[key] = m
        end
        return m
    end

    local function rebuild(m)
        m.bias = 0
        if #m.deltas < MIN_SAMPLES then
            return
        end
        local mid = median(m.deltas)
        local far = {}
        for i, d in ipairs(m.deltas) do
            far[i] = math.abs(d - mid)
        end
        table.sort(far)
        local steady = #far < FEW_SAMPLES and far[#far] <= FEW_SPREAD or #far >= FEW_SAMPLES and median(far) <= MAX_SPREAD
        if steady then
            m.bias = math.clamp(mid, -MAX_BIAS, MAX_BIAS)
        end
    end

    function T.bias(key)
        local m = CONFIG.AutoTune and T.moves[key]
        return m and m.bias or 0
    end

    function T.reach(key)
        local m = CONFIG.AutoTune and T.moves[key]
        return m and m.reach > 0 and m.reach or nil
    end

    -- Um golpe de alguém acertou alguém. `observed` = hora no servidor.
    function T.sample(hit, observed, distance)
        if not CONFIG.AutoTune then
            return
        end
        local m = move(hit.key)
        local delta = observed - hit.t0
        if hit.kind == "Crit" and not hit.timed and math.abs(delta) <= MAX_DELTA then
            hit.timed = true
            m.deltas[#m.deltas + 1] = delta
            if #m.deltas > MAX_SAMPLES then
                table.remove(m.deltas, 1)
            end
            rebuild(m)
            dirty = true
        end
        if distance and distance <= REACH_MAX and distance > m.reach then
            m.reach = distance
            dirty = true
        end
    end

    -- Folga extra pra quem me acertou de onde a hitbox dizia que não pegava (lag dele).
    function T.widen(name)
        return T.lagging[name] or 0
    end
    function T.missed(name)
        T.lagging[name] = math.min((T.lagging[name] or 0) + 1.5, 6)
    end

    -- Quantos segundos antes do golpe apertar.
    function T.lead(latency)
        if not CONFIG.AutoTune then
            return cvhubPressLead(CONFIG)
        end
        local lead = math.clamp(latency + ARRIVE_BEFORE, LEAD_MIN, LEAD_BASE_MAX) + T.adjust
        return math.max(lead, math.min(latency + ARRIVE_MIN, WINDOW - 0.003))
    end

    -- Resultado de um golpe em mim com a guarda levantada pra ele. early = segundos antes.
    -- Só é atraso se a guarda não teve tempo de viajar até o servidor; o resto é recusa dele.
    function T.learnLead(result, early, latency)
        local step = 0
        if result == "block" and early > WINDOW - 0.01 then
            step = -0.006
        elseif result == "hit" and early < latency + ARRIVE_LATE then
            step = 0.01
        end
        if CONFIG.AutoTune and step ~= 0 then
            T.adjust = math.clamp(T.adjust + step, ADJUST_MIN, ADJUST_MAX)
            dirty = true
        end
    end

    function T.learned()
        local out = {}
        for key, m in pairs(T.moves) do
            if #m.deltas >= MIN_SAMPLES then
                out[#out + 1] = { key = key, bias = m.bias, n = #m.deltas, reach = m.reach }
            end
        end
        table.sort(out, function(a, b) return a.key < b.key end)
        return out
    end

    function T.reset()
        T.moves, T.adjust, T.lagging = {}, 0, {}
        dirty = true
    end

    function T.save()
        if not dirty then
            return
        end
        dirty = false
        local lines = { string.format("v1 %.4f", T.adjust) }
        for key, m in pairs(T.moves) do
            local d = {}
            for i, v in ipairs(m.deltas) do
                d[i] = string.format("%.4f", v)
            end
            lines[#lines + 1] = string.format("%s\t%.2f\t%s", key, m.reach, table.concat(d, " "))
        end
        cfgWriteFile(FILE, table.concat(lines, "\n") .. "\n")
    end

    function T.load()
        if type(isfile) ~= "function" or type(readfile) ~= "function" then
            return
        end
        local okFile, exists = pcall(isfile, FILE)
        local okRead, text = pcall(readfile, FILE)
        if not (okFile and exists and okRead and type(text) == "string") then
            return
        end
        local adjust = tonumber(string.match(text, "^v1 (%-?[%d%.]+)"))
        if not adjust then
            return
        end
        T.adjust = math.clamp(adjust, ADJUST_MIN, ADJUST_MAX)
        for key, reach, deltas in string.gmatch(text, "([^\t\r\n]+)\t([%d%.]+)\t([^\r\n]*)") do
            local m = move(key)
            m.reach = math.clamp(tonumber(reach) or 0, 0, REACH_MAX)
            for v in string.gmatch(deltas, "%-?[%d%.]+") do
                local d = tonumber(v)
                if d and math.abs(d) <= MAX_DELTA and #m.deltas < MAX_SAMPLES then
                    m.deltas[#m.deltas + 1] = d
                end
            end
            rebuild(m)
        end
    end

    T.load()
    task.spawn(function()
        while configSaverAlive do
            task.wait(5)
            pcall(T.save)
        end
    end)
end
