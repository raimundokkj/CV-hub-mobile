-- ============================ SERVICES =============================
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace        = game:GetService("Workspace")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui       = game:GetService("StarterGui")
local VirtualInputManager = nil
do
    local ok, svc = pcall(function()
        return game:GetService("VirtualInputManager")
    end)
    if ok and svc then
        VirtualInputManager = svc
    else
        local ok2, svc2 = pcall(function()
            return game:FindService("VirtualInputManager")
        end)
        if ok2 and svc2 then
            VirtualInputManager = svc2
        end
    end
end

local LocalPlayer = Players.LocalPlayer

-- Alguns executores expõem setthreadidentity/setidentity. Chamar funções de
-- módulos do jogo (ex.: M2.OnM2Activated) de dentro do thread do executor
-- pode dar "Cannot require a non-RobloxScript module from a RobloxScript";
-- baixar a identidade para 2 (nível de LocalScript do jogo) durante a chamada
-- faz os require() internos do módulo funcionarem.
local identitySetter, identityGetter
do
    local setters = {
        setthreadidentity, setidentity, set_thread_identity, set_identity, setThreadIdentity,
    }
    local getters = {
        getthreadidentity, getidentity, get_thread_identity, get_identity, getThreadIdentity,
    }
    for i = 1, #setters do
        if type(setters[i]) == "function" then
            identitySetter = setters[i]
            break
        end
    end
    for i = 1, #getters do
        if type(getters[i]) == "function" then
            identityGetter = getters[i]
            break
        end
    end
    if not identitySetter and type(syn) == "table" then
        for _, name in ipairs({ "set_thread_identity", "setthreadidentity" }) do
            if type(syn[name]) == "function" then
                identitySetter = syn[name]
                break
            end
        end
    end
    if not identityGetter and type(syn) == "table" then
        for _, name in ipairs({ "get_thread_identity", "getthreadidentity" }) do
            if type(syn[name]) == "function" then
                identityGetter = syn[name]
                break
            end
        end
    end
end

-- Muda a identidade do thread e retorna uma função para restaurar (ou nil se
-- o executor não suportar).
local function pushIdentity(level)
    if not identitySetter then
        return nil
    end
    local old = nil
    if identityGetter then
        local ok, v = pcall(identityGetter)
        if ok and type(v) == "number" then
            old = v
        end
    end
    local ok = pcall(identitySetter, level)
    if not ok then
        return nil
    end
    return function()
        pcall(identitySetter, old or 8)
    end
end

-- Logs do script: mantidos apenas em memória, NUNCA vão para o console do
-- Roblox (print/warn apareceriam no Developer Console / logs do cliente).
local debugLogBuffer = {}
local DEBUG_LOG_MAX = 60

