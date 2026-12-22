-- CV Hub Mobile — loader
-- Mantem o mesmo loadstring do README.md e sempre pega a versao mais nova
-- do script (gakuran.lua) com cache-bust, sem esperar cache do raw.
local BASE = "https://raw.githubusercontent.com/raimundokkj/CV-hub-mobile/refs/heads/main/gakuran.lua"
local ok, err = pcall(function()
    loadstring(game:HttpGet(BASE .. "?v=" .. tostring(math.random(1, 999999999))))()
end)
if not ok then
    warn("CV Hub loader erro: " .. tostring(err))
end
