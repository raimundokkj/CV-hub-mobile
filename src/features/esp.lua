-- ============================================================================
-- ESP / HUD (vida, estilo e cooldown do M2/R) — fora do CVHubMain p/ locals
-- ============================================================================
local function cvhubInitESP(deps)
    local config = deps.config or {}
    local theme = deps.theme or {}
    local players = deps.players
    local localPlayer = deps.localPlayer
    local Workspace = deps.workspace
    local RunService = deps.runService
    local menuGui = deps.menuGui
    if not (players and localPlayer and Workspace and RunService) then
        return { Destroy = function() end }
    end

    local parent = nil
    pcall(function()
        parent = menuGui and menuGui.Parent or nil
    end)
    if not parent then
        local okPG, pg = pcall(function() return localPlayer:WaitForChild("PlayerGui") end)
        if okPG then parent = pg end
    end

    -- Remove instância antiga (reinjeção segura)
    pcall(function()
        if parent then
            for _, ch in ipairs(parent:GetChildren()) do
                if ch ~= menuGui and ch:IsA("ScreenGui")
                    and (ch.Name == "CVHub_ESP" or ch.Name == "CVHubESP") then
                    ch:Destroy()
                end
            end
        end
    end)

    local espGui = Instance.new("ScreenGui")
    espGui.Name = "CVHub_ESP"
    espGui.ResetOnSpawn = false
    espGui.IgnoreGuiInset = true
    espGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local order = tonumber(menuGui and menuGui.DisplayOrder) or 999999
    espGui.DisplayOrder = math.max(1, order - 1)
    espGui.Enabled = true
    if type(syn) == "table" and type(syn.protect_gui) == "function" then
        pcall(syn.protect_gui, espGui)
    end
    local parentOk = false
    if parent then
        parentOk = pcall(function() espGui.Parent = parent end)
    end
    if not parentOk or espGui.Parent == nil then
        pcall(function() espGui.Parent = localPlayer:WaitForChild("PlayerGui") end)
    end
    if espGui.Parent == nil then
        return { Destroy = function() pcall(function() espGui:Destroy() end) end }
    end

    local P = {
        bg = Color3.fromRGB(11, 13, 19),
        panel = Color3.fromRGB(18, 22, 32),
        border = Color3.fromRGB(52, 62, 82),
        track = Color3.fromRGB(38, 45, 60),
        text = Color3.fromRGB(242, 245, 250),
        sub = Color3.fromRGB(154, 164, 184),
        ready = Color3.fromRGB(110, 231, 168),
        cool = Color3.fromRGB(255, 176, 88),
        style = Color3.fromRGB(164, 196, 255),
        danger = Color3.fromRGB(240, 86, 86),
        warn = Color3.fromRGB(255, 196, 80),
    }

    local function make(className, props, parentObj)
        local inst = Instance.new(className)
        if props then
            for k, v in pairs(props) do
                inst[k] = v
            end
        end
        if parentObj then
            inst.Parent = parentObj
        end
        return inst
    end
    local function corner(inst, radius)
        make("UICorner", { CornerRadius = UDim.new(0, radius or 5) }, inst)
    end
    local function addStroke(inst, color, thickness, transparency)
        return make("UIStroke", {
            Color = color or P.border,
            Thickness = thickness or 1,
            Transparency = transparency or 0.35,
        }, inst)
    end
    local function healthColor(pct)
        if pct > 0.6 then return P.ready end
        if pct > 0.3 then return P.warn end
        return P.danger
    end
    local function serverNow()
        local ok, t = pcall(function() return Workspace:GetServerTimeNow() end)
        if ok and type(t) == "number" then return t end
        return os.time()
    end
    local function getM2Total(model, styleKey)
        -- Fallback quando M2CooldownEndsAt não vem replicado. O valor real
        -- (M2CooldownEndsAt) é usado sempre que presente; 8s é o cooldown base.
        return 8
    end
    local function readStyleRaw(model, plr)
        local data = model and model:FindFirstChild("PlayerData")
        if data then
            local v = data:GetAttribute("CombatStyleOverride")
            if type(v) == "string" and v ~= "" then return v end
            v = data:GetAttribute("CombatStyle")
            if type(v) == "string" and v ~= "" then return v end
        end
        if model then
            local v = model:GetAttribute("CombatStyleOverride")
            if type(v) == "string" and v ~= "" then return v end
            v = model:GetAttribute("CombatStyle")
            if type(v) == "string" and v ~= "" then return v end
        end
        if plr then
            local v = plr:GetAttribute("CombatStyleOverride")
            if type(v) == "string" and v ~= "" then return v end
            v = plr:GetAttribute("CombatStyle")
            if type(v) == "string" and v ~= "" then return v end
        end
        return nil
    end
    local function styleKeyFromRaw(raw)
        if type(raw) == "string" and raw ~= "" then
            return string.lower(raw)
        end
        return "basic"
    end
    local function getStyleKeySafe(model)
        return styleKeyFromRaw(readStyleRaw(model, nil))
    end
    local function getStyleDisplay(plr, model)
        local raw = readStyleRaw(model, plr)
        if type(raw) ~= "string" or raw == "" then raw = "Basic" end
        local key = styleKeyFromRaw(raw)
        local display = raw
        if #display > 3 and display:sub(1, 3) == "Old" then
            display = display:sub(4)
        end
        display = display:gsub("(%l)(%u)", "%1 %2")
        return display, key
    end
    -- Retorna (restante, total, emCooldown). Usa M2Cooldown + M2CooldownEndsAt
    -- (atributos que o próprio cliente do jogo usa); se faltar EndsAt, estima
    -- pelo cooldown total do estilo.
    local function getM2State(entry, model, styleKey)
        local cooling = model:GetAttribute("M2Cooldown") == true
        local nowLocal = os.clock()
        local function total()
            local t = tonumber(entry.totalCooldown)
            if not t or t <= 0 then
                t = getM2Total(model, styleKey or getStyleKeySafe(model))
                entry.totalCooldown = t
            end
            return t
        end
        if not cooling then
            entry.wasCooling = false
            entry.fallbackUntil = 0
            return 0, tonumber(entry.totalCooldown) or 0, false
        end
        local endsAt = tonumber(model:GetAttribute("M2CooldownEndsAt"))
        if endsAt and endsAt > 0 then
            local rem = endsAt - serverNow()
            if rem > 0 then
                entry.wasCooling = true
                return rem, total(), true
            elseif rem > -0.5 then
                entry.wasCooling = true
                return 0, total(), true
            end
        end
        if entry.wasCooling ~= true or not entry.fallbackUntil or entry.fallbackUntil <= 0 then
            entry.totalCooldown = total()
            entry.fallbackUntil = nowLocal + entry.totalCooldown
        end
        entry.wasCooling = true
        local rem = entry.fallbackUntil - nowLocal
        if rem < 0 then rem = 0 end
        return rem, total(), true
    end

    -- ---------- HUD próprio (canto inferior esquerdo) ----------
    local selfPanel = make("Frame", {
        Name = "OwnStatus",
        Parent = espGui,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 18, 1, -18),
        Size = UDim2.new(0, 258, 0, 78),
        BackgroundColor3 = P.bg,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Visible = false,
        Active = false,
    })
    corner(selfPanel, 11)
    local selfStroke = addStroke(selfPanel, theme.accent or P.border, 1.2, 0.2)
    local selfAccent = make("Frame", {
        Parent = selfPanel,
        Position = UDim2.new(0, 0, 0, 8),
        Size = UDim2.new(0, 3, 0, 62),
        BackgroundColor3 = theme.accent or P.ready,
        BorderSizePixel = 0,
    })
    corner(selfAccent, 2)
    make("TextLabel", {
        Parent = selfPanel, Position = UDim2.new(0, 14, 0, 7), Size = UDim2.new(0, 120, 0, 12),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 9,
        TextColor3 = P.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = "SUA VIDA",
    })
    local selfHpText = make("TextLabel", {
        Name = "OwnHpText",
        Parent = selfPanel, Position = UDim2.new(1, -140, 0, 5), Size = UDim2.new(0, 126, 0, 16),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12,
        TextColor3 = P.text, TextXAlignment = Enum.TextXAlignment.Right, Text = "",
    })
    local selfHpTrack = make("Frame", {
        Parent = selfPanel, Position = UDim2.new(0, 14, 0, 25), Size = UDim2.new(1, -28, 0, 8),
        BackgroundColor3 = P.track, BorderSizePixel = 0,
    })
    corner(selfHpTrack, 4)
    local selfHpFill = make("Frame", {
        Name = "OwnHpFill",
        Parent = selfHpTrack, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = P.ready, BorderSizePixel = 0,
    })
    corner(selfHpFill, 4)
    make("TextLabel", {
        Parent = selfPanel, Position = UDim2.new(0, 14, 0, 38), Size = UDim2.new(0, 150, 0, 15),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10,
        TextColor3 = P.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = "R  (M2 / HEAVY)",
    })
    local selfRText = make("TextLabel", {
        Name = "OwnRText",
        Parent = selfPanel, Position = UDim2.new(1, -140, 0, 36), Size = UDim2.new(0, 126, 0, 16),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11,
        TextColor3 = P.ready, TextXAlignment = Enum.TextXAlignment.Right, Text = "",
    })
    local selfRTrack = make("Frame", {
        Parent = selfPanel, Position = UDim2.new(0, 14, 0, 61), Size = UDim2.new(1, -28, 0, 5),
        BackgroundColor3 = P.track, BorderSizePixel = 0,
    })
    corner(selfRTrack, 3)
    local selfRFill = make("Frame", {
        Name = "OwnRFill",
        Parent = selfRTrack, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = P.ready, BorderSizePixel = 0,
    })
    corner(selfRFill, 3)

    -- ---------- Tags dos jogadores ----------
    local tags = {}
    local function createTag(plr)
        local root = make("Frame", {
            Name = "CVHubPlayerTag",
            Parent = espGui,
            AnchorPoint = Vector2.new(0.5, 1),
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(0, 178, 0, 54),
            BackgroundColor3 = P.bg,
            BackgroundTransparency = 0.12,
            BorderSizePixel = 0,
            Visible = false,
            Active = false,
            ZIndex = 2,
        })
        corner(root, 7)
        local rootStroke = addStroke(root, P.border, 1, 0.35)
        local nameLbl = make("TextLabel", {
            Name = "PlayerName",
            Parent = root, Position = UDim2.new(0, 8, 0, 4), Size = UDim2.new(0, 102, 0, 17),
            BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11,
            TextColor3 = P.text, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 3,
        })
        local hpLbl = make("TextLabel", {
            Name = "PlayerHpText",
            Parent = root, Position = UDim2.new(1, -66, 0, 4), Size = UDim2.new(0, 58, 0, 17),
            BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10,
            TextColor3 = P.text, TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 3,
        })
        local barBack = make("Frame", {
            Parent = root, Position = UDim2.new(0, 8, 0, 23), Size = UDim2.new(1, -16, 0, 5),
            BackgroundColor3 = P.track, BorderSizePixel = 0, ZIndex = 3,
        })
        corner(barBack, 3)
        local barFill = make("Frame", {
            Name = "PlayerHpFill",
            Parent = barBack, Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = P.ready,
            BorderSizePixel = 0, ZIndex = 4,
        })
        corner(barFill, 3)
        local styleLbl = make("TextLabel", {
            Name = "PlayerStyle",
            Parent = root, Position = UDim2.new(0, 8, 0, 32), Size = UDim2.new(0, 84, 0, 16),
            BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 10,
            TextColor3 = P.style, TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd, Text = "", ZIndex = 3,
        })
        local m2Lbl = make("TextLabel", {
            Name = "PlayerM2",
            Parent = root, Position = UDim2.new(1, -92, 0, 32), Size = UDim2.new(0, 84, 0, 16),
            BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10,
            TextColor3 = P.ready, TextXAlignment = Enum.TextXAlignment.Right, Text = "", ZIndex = 3,
        })
        return {
            root = root, stroke = rootStroke, nameLbl = nameLbl, hpLbl = hpLbl,
            barFill = barFill, styleLbl = styleLbl, m2Lbl = m2Lbl, player = plr,
            wasCooling = false, fallbackUntil = 0, totalCooldown = nil,
            styleAt = 0, styleKey = nil, lastName = nil, lastHpStr = nil,
            lastStyle = nil, lastM2Text = nil,
        }
    end

    -- ---------- Marca da whitelist ----------
    -- Contorno no boneco + etiqueta em cima da cabeça. Não depende do ESP nem do alcance dele.
    local TAG_H, MARK_GAP = 54, 5
    local marks = {}
    local function destroyMark(plr)
        local mark = marks[plr]
        if mark then
            marks[plr] = nil
            mark.pill:Destroy()
            mark.outline:Destroy()
        end
    end
    local function updateMark(plr, char, text, color, sp, tagVisible)
        local mark = marks[plr]
        if not mark then
            mark = {
                pill = make("TextLabel", {
                    Name = "WhitelistMark", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.new(0, 78, 0, 18),
                    BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 11,
                    TextColor3 = Color3.new(1, 1, 1), Text = "", Visible = false, ZIndex = 4,
                }, espGui),
                outline = make("Highlight", {
                    Name = "WhitelistOutline", FillTransparency = 0.8, OutlineTransparency = 0,
                    DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
                }, espGui),
            }
            corner(mark.pill, 9)
            marks[plr] = mark
        end
        if mark.outline.Adornee ~= char then
            mark.outline.Adornee = char
        end
        if mark.color ~= color then
            mark.color = color
            mark.pill.BackgroundColor3 = color
            mark.outline.FillColor = color
            mark.outline.OutlineColor = color
        end
        if mark.text ~= text then
            mark.text = text
            mark.pill.Text = text
        end
        mark.pill.Visible = sp ~= nil
        if sp then
            local up = tagVisible and TAG_H + MARK_GAP or 0
            mark.pill.Position = UDim2.new(0, math.floor(sp.X + 0.5), 0, math.floor(sp.Y + 0.5) - up)
        end
    end

    -- Ponto na tela em cima da cabeça, ou nil se estiver fora dela.
    local function screenPoint(cam, part)
        local ok, sp = pcall(function() return cam:WorldToViewportPoint(part.Position + Vector3.new(0, 3.0, 0)) end)
        local vp = cam.ViewportSize
        if ok and sp and sp.Z and sp.Z > 0 and vp
            and sp.X >= -40 and sp.X <= vp.X + 40
            and sp.Y >= -30 and sp.Y <= vp.Y + 90 then
            return sp
        end
        return nil
    end

    local function inEspRange(cam, part)
        local own = localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart")
        local from = own and own.Position or cam.CFrame.Position
        return (part.Position - from).Magnitude <= (tonumber(config.ESPRange) or 150)
    end

    local function updatePlayerTags()
        local showTags = config.ShowPlayerESP == true
        local cam = Workspace.CurrentCamera
        local nowL = os.clock()
        if cam then
            for _, plr in ipairs(players:GetPlayers()) do
                if plr ~= localPlayer and plr.Parent ~= nil then
                    local char = plr.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    local part = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
                    local tag = tags[plr]
                    local alive = char and hum and part and hum.Health > 0
                    local show = alive and showTags and inEspRange(cam, part)
                    local markText, markColor
                    if alive and deps.getMark then
                        markText, markColor = deps.getMark(plr)
                    end
                    local sp = (show or markText) and screenPoint(cam, part) or nil
                    if markText then
                        updateMark(plr, char, markText, markColor, sp, show)
                    else
                        destroyMark(plr)
                    end
                    if show then
                        if not tag then
                            tag = createTag(plr)
                            tags[plr] = tag
                        end
                        if sp then
                            tag.root.Visible = true
                            tag.root.Position = UDim2.new(0, math.floor(sp.X + 0.5), 0, math.floor(sp.Y + 0.5))
                            local disp = plr.DisplayName
                            if type(disp) ~= "string" or disp == "" then disp = plr.Name end
                            if tag.lastName ~= disp then
                                tag.lastName = disp
                                tag.nameLbl.Text = disp
                            end
                            local hp = tonumber(hum.Health) or 0
                            local maxHp = tonumber(hum.MaxHealth) or 100
                            if maxHp <= 0 then maxHp = 100 end
                            local pct = math.clamp(hp / maxHp, 0, 1)
                            local hpStr = string.format("%d/%d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))
                            if tag.lastHpStr ~= hpStr then
                                tag.lastHpStr = hpStr
                                tag.hpLbl.Text = hpStr
                            end
                            local hcol = healthColor(pct)
                            tag.barFill.Size = UDim2.new(pct, 0, 1, 0)
                            tag.barFill.BackgroundColor3 = hcol
                            tag.stroke.Color = hcol
                            tag.stroke.Transparency = 0.35
                            if nowL >= tag.styleAt then
                                tag.styleAt = nowL + 0.5
                                local styleName, styleKey = getStyleDisplay(plr, char)
                                if tag.styleKey ~= styleKey then
                                    tag.styleKey = styleKey
                                    tag.totalCooldown = nil
                                end
                                if tag.lastStyle ~= styleName then
                                    tag.lastStyle = styleName
                                    tag.styleLbl.Text = styleName
                                end
                            end
                            local rem, total, cooling = getM2State(tag, char, tag.styleKey)
                            local m2Text, m2Col
                            if cooling then
                                if rem > 0.05 then
                                    m2Text = string.format("M2 %.1fs", rem)
                                else
                                    m2Text = "M2 0.0s"
                                end
                                m2Col = P.cool
                            else
                                m2Text = "M2 PRONTO"
                                m2Col = P.ready
                            end
                            if tag.lastM2Text ~= m2Text then
                                tag.lastM2Text = m2Text
                                tag.m2Lbl.Text = m2Text
                            end
                            tag.m2Lbl.TextColor3 = m2Col
                        else
                            tag.root.Visible = false
                        end
                    elseif tag then
                        tag.root.Visible = false
                    end
                end
            end
        end
        for plr in pairs(marks) do
            if plr.Parent == nil then
                destroyMark(plr)
            end
        end
        for plr, tag in pairs(tags) do
            if plr.Parent == nil then
                pcall(function() tag.root:Destroy() end)
                tags[plr] = nil
            end
        end
    end

    local ownEntry = { wasCooling = false, fallbackUntil = 0, totalCooldown = nil }
    local ownStyleKey = nil
    local ownStyleAt = 0
    local lastOwnHp, lastOwnRText = nil, nil
    local function updateSelf()
        local show = config.ShowOwnHealth == true
        local char = localPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not (show and char and hum and hum.Health > 0) then
            if selfPanel.Visible then selfPanel.Visible = false end
            ownEntry.wasCooling = false
            ownEntry.fallbackUntil = 0
            return
        end
        selfPanel.Visible = true
        local nowL = os.clock()
        if nowL >= ownStyleAt then
            ownStyleAt = nowL + 0.5
            local key = getStyleKeySafe(char)
            if ownStyleKey ~= key then
                ownStyleKey = key
                ownEntry.totalCooldown = nil
            end
        end
        local hp = tonumber(hum.Health) or 0
        local maxHp = tonumber(hum.MaxHealth) or 100
        if maxHp <= 0 then maxHp = 100 end
        local pct = math.clamp(hp / maxHp, 0, 1)
        local hpStr = string.format("%d / %d", math.floor(hp + 0.5), math.floor(maxHp + 0.5))
        if lastOwnHp ~= hpStr or selfHpText.Text ~= hpStr then
            lastOwnHp = hpStr
            selfHpText.Text = hpStr
        end
        local hcol = healthColor(pct)
        selfHpFill.Size = UDim2.new(pct, 0, 1, 0)
        selfHpFill.BackgroundColor3 = hcol
        local rem, total, cooling = getM2State(ownEntry, char, ownStyleKey)
        local rText, rCol, rFrac
        if cooling then
            rCol = P.cool
            rFrac = (total and total > 0) and math.clamp(rem / total, 0, 1) or 0
            if rem > 0.05 then
                rText = string.format("R %.1fs", rem)
            else
                rText = "R 0.0s"
            end
        else
            rText = "R PRONTO"
            rCol = P.ready
            rFrac = 1
        end
        if lastOwnRText ~= rText then
            lastOwnRText = rText
            selfRText.Text = rText
        end
        selfRText.TextColor3 = rCol
        selfRFill.Size = UDim2.new(rFrac, 0, 1, 0)
        selfRFill.BackgroundColor3 = rCol
        selfStroke.Color = theme.accent or P.border
        selfAccent.BackgroundColor3 = theme.accent or P.ready
    end

    local function updateAll()
        updatePlayerTags()
        updateSelf()
    end
    local conn = nil
    pcall(function()
        conn = RunService.RenderStepped:Connect(function()
            pcall(updateAll)
        end)
    end)
    if conn and deps.track then
        deps.track(conn)
    end
    -- Importante: NÃO chamar updateAll() sincronamente aqui. A primeira
    -- atualização acontece no próximo RenderStepped, evitando mexer em
    -- identidade/require de módulos do jogo na thread principal do executor.

    return {
        Gui = espGui,
        Update = updateAll,
        Destroy = function()
            if conn then
                pcall(function() conn:Disconnect() end)
                conn = nil
            end
            pcall(function() espGui:Destroy() end)
        end,
    }
end

local function cvhubSafeInitESP(deps)
    local ok, obj = pcall(cvhubInitESP, deps)
    if ok then
        return obj
    end
    return nil
end

