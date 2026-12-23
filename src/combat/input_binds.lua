local function cvhubResolveBind(v)
    if typeof(v) == "EnumItem" then
        return v
    end
    if type(v) == "string" then
        local ok, key = pcall(function()
            return Enum.KeyCode[v]
        end)
        if ok and key then
            return key
        end
        ok, key = pcall(function()
            return Enum.UserInputType[v]
        end)
        if ok and key then
            return key
        end
    end
    return nil
end

local function cvhubMatchesBind(bind, input)
    if not bind or not input then
        return false
    end
    local etype = bind.EnumType
    if etype == Enum.KeyCode then
        return input.KeyCode == bind
    end
    if etype == Enum.UserInputType then
        return input.UserInputType == bind
    end
    return false
end

local function cvhubBindFromInput(input)
    if not input then
        return nil
    end
    local kc = input.KeyCode
    if kc and kc ~= Enum.KeyCode.Unknown then
        return kc
    end
    local ut = input.UserInputType
    if ut and ut ~= Enum.UserInputType.None then
        local ok, name = pcall(function()
            return ut.Name
        end)
        if ok and type(name) == "string" and string.match(name, "^MouseButton%d+$") then
            return ut
        end
    end
    return nil
end

