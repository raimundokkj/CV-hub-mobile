-- Calibra a latencia de ida (servidor -> cliente) usando o serverStart que vem
-- no M1Windup. Isso evita depender de GetNetworkPing ser ida ou ida+volta.
local function cvhubRecordLatency(state, serverStart, nowServer)
    if type(serverStart) ~= "number" or type(nowServer) ~= "number" then
        return
    end
    local lag = nowServer - serverStart
    if lag <= 0 or lag > 0.75 then
        return
    end
    local list = state.latencySamples
    if not list then
        list = {}
        state.latencySamples = list
    end
    list[#list + 1] = lag
    if #list > 8 then
        table.remove(list, 1)
    end
    local lo, lo2 = math.huge, math.huge
    for i = 1, #list do
        local v = list[i]
        if v < lo then
            lo2 = lo
            lo = v
        elseif v < lo2 then
            lo2 = v
        end
    end
    state.measuredLatency = (#list >= 3 and lo2 or lo)
end

local function cvhubLatency(state, getPingFn)
    local measured = state.measuredLatency
    if type(measured) == "number" and measured > 0 then
        return measured
    end
    local p = 0
    if type(getPingFn) == "function" then
        local ok, v = pcall(getPingFn)
        if ok and type(v) == "number" and v > 0 then
            p = v
        end
    end
    -- Fallback enquanto nao houve M1Windup: metade do ping (RTT) como ida.
    return p * 0.5
end

-- Antecedencia total do Block. O Block.lua manda o timestamp do cliente
-- (GetServerTimeNow) junto com o Activated, entao o alvo seguro fica ~100ms
-- antes do golpe: cobre tanto validacao por timestamp quanto por chegada no
-- servidor em pings normais, sem passar da janela de 125ms.
local function cvhubPressLead(config)
    local leadS = math.max(0, (tonumber(config.ParryLeadMs) or 60) / 1000)
    local comp = math.clamp(tonumber(config.PingCompensation) or 1, 0.5, 1.5)
    local total = leadS + (0.035 * comp)
    return math.clamp(total, 0.04, 0.10)
end

-- Log de diagnostico em arquivo (somente com Debug ligado). Fica no workspace
-- do executor como CVHub_debug_log.txt; nao usa print/warn no console.
local CVHUB_DIAG_ATTRS = {
    "Blocking", "GuardBroken", "PerfectBlocking", "Parried", "ParryWindowDisabled",
    "ParryBuffered", "Stunned", "GrabSlamDefend", "Equip", "CantAnything", "M2Cooldown",
}

local function cvhubDiag(state, enabled, msg)
    if not enabled or type(writefile) ~= "function" then
        return
    end
    local buf = state.diagBuffer
    if not buf then
        buf = {}
        state.diagBuffer = buf
    end
    local now = (type(tick) == "function") and tick() or os.clock()
    buf[#buf + 1] = string.format("[%.3f] %s", now, tostring(msg))
    if #buf > 160 then
        table.remove(buf, 1)
    end
    pcall(writefile, "CVHub_debug_log.txt", table.concat(buf, "\n") .. "\n")
end

