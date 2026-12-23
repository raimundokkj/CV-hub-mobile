local function CVHubMain()
local ENV = (getgenv and getgenv()) or _G
if ENV.GakuranAutoCombat and typeof(ENV.GakuranAutoCombat.Destroy) == "function" then
    pcall(ENV.GakuranAutoCombat.Destroy)
end
pcall(cvhubClearLoadErrorUi)

