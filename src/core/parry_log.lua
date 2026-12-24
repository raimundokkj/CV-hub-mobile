-- ======================= CONSOLE DO PARRY ===========================
-- O que aconteceu com cada golpe e o motivo. Aparece na página Console e na janelinha,
-- e vai pro CVHub_parry_log.txt. Tipos: parry, block, hit (tomei), skip (ignorado), info.
state.plog = { list = {}, version = 0, count = { parry = 0, block = 0, hit = 0 } }
do
    local MAX = 200
    local FLUSH_EVERY = 1
    local P = state.plog
    local dirty = false

    function P.add(kind, title, why)
        local last = P.list[#P.list]
        P.count[kind] = (P.count[kind] or 0) + 1
        P.version = P.version + 1
        dirty = true
        if last and last.kind == kind and last.title == title and last.why == why then
            last.times = last.times + 1
            last.at = os.date("%H:%M:%S")
            return
        end
        P.list[#P.list + 1] = { kind = kind, title = title, why = why, times = 1, at = os.date("%H:%M:%S") }
        if #P.list > MAX then
            local oldest = 1   -- sai primeiro o ignorado mais velho: os golpes em mim ficam
            for i, e in ipairs(P.list) do
                if e.kind == "skip" then
                    oldest = i
                    break
                end
            end
            table.remove(P.list, oldest)
        end
    end

    function P.clear()
        P.list = {}
        P.count = { parry = 0, block = 0, hit = 0 }
        P.version = P.version + 1
        dirty = true
    end

    function P.text()
        local out = {}
        for i, e in ipairs(P.list) do
            out[i] = string.format("[%s] %-5s %s%s%s", e.at, e.kind, e.title,
                e.times > 1 and (" x" .. e.times) or "", e.why and (" | " .. e.why) or "")
        end
        return table.concat(out, "\n") .. "\n"
    end

    -- Arquivo só aqui, uma vez por segundo: gravar a cada evento travava o quadro na luta.
    function P.flush()
        cvhubDiagFlush(state)
        if dirty then
            dirty = false
            cfgWriteFile("CVHub_parry_log.txt", P.text())
        end
    end
    task.spawn(function()
        while configSaverAlive do
            task.wait(FLUSH_EVERY)
            pcall(P.flush)
        end
    end)
end
