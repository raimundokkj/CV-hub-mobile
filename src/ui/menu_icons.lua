-- ------------------------- Ícones do menu --------------------------
-- UI guarda tudo do menu numa tabela só: o CVHubMain está perto do limite de
-- 200 locals do Luau, então peça nova do menu entra aqui, não em `local`.
local UI = {
    refreshers = {},
    pages = {},
    pageOrder = {},
    tabs = {},
    activePage = "parry",
    query = "",
    dragging = nil,   -- slider sendo arrastado: { apply, input, waiting?, px?, py? }
}

function UI.addRefresh(fn)
    UI.refreshers[#UI.refreshers + 1] = fn
end

-- Cada ícone é desenhado com Frames numa grade de 16x16 (nada de asset externo):
--   { x1, y1, x2, y2, ... }          linha
--   { ring = { cx, cy, r } }         círculo vazado
--   { dot  = { cx, cy, r } }         ponto
--   { arc  = { cx, cy, r, de, ate } } arco em graus (0 = direita, sentido horário)
do
    local SHAPES = {
        shield   = { { 3, 3.4, 8, 1.6, 13, 3.4, 13, 8.2, 11.2, 11.8, 8, 14.4, 4.8, 11.8, 3, 8.2, 3, 3.4 } },
        swords   = { { 2.4, 2.4, 11, 11 }, { 8.8, 13.2, 13.2, 8.8 }, { 11.4, 11.4, 14, 14 },
                     { 13.6, 2.4, 5, 11 }, { 2.8, 8.8, 7.2, 13.2 }, { 4.6, 11.4, 2, 14 } },
        bolt     = { { 9, 1.6, 3.4, 9, 7.6, 9, 7, 14.4, 12.6, 7, 8.4, 7, 9, 1.6 } },
        rotate   = { { arc = { 8, 8.4, 5.4, -40, 245 } }, { 12.4, 1.6, 12.4, 5.2, 8.8, 5.2 } },
        drop     = { { arc = { 8, 9.8, 4.4, -30, 210 } }, { 4.2, 7.6, 8, 1.6, 11.8, 7.6 } },
        gear     = { { ring = { 8, 8, 4.4 } }, { ring = { 8, 8, 1.6 } }, { 8, 1.4, 8, 3.4 }, { 8, 12.6, 8, 14.6 },
                     { 1.4, 8, 3.4, 8 }, { 12.6, 8, 14.6, 8 }, { 3.3, 3.3, 4.8, 4.8 }, { 11.2, 11.2, 12.7, 12.7 },
                     { 12.7, 3.3, 11.2, 4.8 }, { 4.8, 11.2, 3.3, 12.7 } },
        list     = { { 5.6, 4, 14, 4 }, { 5.6, 8, 14, 8 }, { 5.6, 12, 14, 12 }, { dot = { 2.6, 4, 1 } },
                     { dot = { 2.6, 8, 1 } }, { dot = { 2.6, 12, 1 } } },
        search   = { { ring = { 7, 7, 4.6 } }, { 10.4, 10.4, 14, 14 } },
        down     = { { 4, 6.2, 8, 10.2, 12, 6.2 } },
        up       = { { 4, 9.8, 8, 5.8, 12, 9.8 } },
        minus    = { { 3.6, 8, 12.4, 8 } },
        close    = { { 4, 4, 12, 12 }, { 12, 4, 4, 12 } },
        target   = { { ring = { 8, 8, 4.8 } }, { dot = { 8, 8, 1.4 } }, { 8, 1.2, 8, 4 }, { 8, 12, 8, 14.8 },
                     { 1.2, 8, 4, 8 }, { 12, 8, 14.8, 8 } },
        clock    = { { ring = { 8, 8, 6 } }, { 8, 4.6, 8, 8.2, 10.6, 9.8 } },
        eye      = { { 1.4, 8, 4.4, 4.9, 8, 3.8, 11.6, 4.9, 14.6, 8, 11.6, 11.1, 8, 12.2, 4.4, 11.1, 1.4, 8 },
                     { ring = { 8, 8, 1.9 } } },
        camera   = { { 1.8, 4.4, 10.4, 4.4, 10.4, 11.6, 1.8, 11.6, 1.8, 4.4 }, { 10.4, 8.8, 14.2, 11, 14.2, 5, 10.4, 7.2 } },
        user     = { { ring = { 8, 5.2, 2.8 } }, { arc = { 8, 14.6, 5.4, 190, 350 } } },
        key      = { { ring = { 5, 10.8, 3 } }, { 7.2, 8.6, 13.6, 2.2 }, { 11, 4.8, 13.2, 7 } },
        info     = { { ring = { 8, 8, 6 } }, { 8, 7.6, 8, 11.2 }, { dot = { 8, 5, 0.9 } } },
        layers   = { { 8, 2, 14, 5.3, 8, 8.6, 2, 5.3, 8, 2 }, { 2, 8.8, 8, 12.1, 14, 8.8 } },
        save     = { { 2.6, 2.6, 11, 2.6, 13.4, 5, 13.4, 13.4, 2.6, 13.4, 2.6, 2.6 }, { 5, 13.4, 5, 9, 11, 9, 11, 13.4 } },
        power    = { { arc = { 8, 8.8, 5.2, -55, 235 } }, { 8, 1.8, 8, 7.6 } },
        resize   = { { 13.6, 6, 6, 13.6 }, { 13.6, 10.6, 10.6, 13.6 } },
    }
    local THICK = 1.5

    local function line(holder, color, x1, y1, x2, y2)
        local dx, dy = x2 - x1, y2 - y1
        -- Scale (e não Offset): offset é inteiro e entortaria o desenho.
        return new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new((x1 + x2) / 32, 0, (y1 + y2) / 32, 0),
            Size = UDim2.new((math.sqrt(dx * dx + dy * dy) + THICK * 0.6) / 16, 0, THICK / 16, 0),
            Rotation = math.deg(math.atan2(dy, dx)),
            BackgroundColor3 = color,
            BorderSizePixel = 0,
            Parent = holder,
        })
    end

    -- Devolve { holder, paint(cor) }. `size` em pixels.
    function UI.icon(name, size, color, props)
        local holder = new("Frame", { Size = UDim2.new(0, size, 0, size), BackgroundTransparency = 1 })
        for k, v in pairs(props) do
            holder[k] = v
        end
        local solid, rings = {}, {}
        for _, s in ipairs(SHAPES[name]) do
            if s.ring or s.dot then
                local c = s.ring or s.dot
                local f = new("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0.5),
                    Position = UDim2.new(c[1] / 16, 0, c[2] / 16, 0),
                    Size = UDim2.new(c[3] / 8, 0, c[3] / 8, 0),
                    BackgroundColor3 = color,
                    BackgroundTransparency = s.ring and 1 or 0,
                    BorderSizePixel = 0,
                    Parent = holder,
                })
                new("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
                if s.ring then
                    rings[#rings + 1] = new("UIStroke", { Color = color, Thickness = THICK * size / 16, Parent = f })
                else
                    solid[#solid + 1] = f
                end
            else
                local pts = s
                if s.arc then
                    local cx, cy, r, from, to = table.unpack(s.arc)
                    local n = math.ceil((to - from) / 30)
                    pts = {}
                    for i = 0, n do
                        local a = math.rad(from + (to - from) * i / n)
                        pts[#pts + 1] = cx + r * math.cos(a)
                        pts[#pts + 1] = cy + r * math.sin(a)
                    end
                end
                for i = 1, #pts - 3, 2 do
                    solid[#solid + 1] = line(holder, color, pts[i], pts[i + 1], pts[i + 2], pts[i + 3])
                end
            end
        end
        return {
            holder = holder,
            paint = function(c)
                for _, f in ipairs(solid) do
                    f.BackgroundColor3 = c
                end
                for _, st in ipairs(rings) do
                    st.Color = c
                end
            end,
        }
    end
end

-- ------------------------- Tamanho do texto ------------------------
-- O Roblox tem uma opção "Tamanho do texto" (Large/Larger/Largest) que soma uns
-- pixels em toda letra e fazia o texto sair das caixas. Aqui o texto do menu fica
-- travado no tamanho da caixa, e quem usa letra grande ganha a janela inteira maior.
UI.scale = 1

function UI.measureText(text, size, font, width)
    return game:GetService("TextService"):GetTextSize(text, size, font, Vector2.new(width, 10000))
end

-- Quantos pixels essa opção está somando (0 no padrão).
function UI.textExtra()
    local ok, v = pcall(UI.measureText, "A", 20, Enum.Font.Gotham, 10000)
    return ok and math.max(0, v.Y - 20) or 0
end

-- Trava as letras de tudo que está dentro de root.
do
    local capped = {}
    function UI.capText(root, scale)
        if not capped[root] then
            capped[root] = {}
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
                    capped[root][new("UITextSizeConstraint", { Parent = d })] = d.TextSize
                end
            end
        end
        for constraint, size in pairs(capped[root]) do
            constraint.MaxTextSize = size * scale   -- em pixel da tela: não acompanha o UIScale
        end
    end

    -- Texto criado depois que o menu já abriu (linhas do console e da lista de jogadores).
    function UI.capNew(root, obj)
        if capped[root] then
            local constraint = new("UITextSizeConstraint", { Parent = obj })
            constraint.MaxTextSize = obj.TextSize * UI.scale
            capped[root][constraint] = obj.TextSize
        end
    end
end

-- Largura e altura do texto, nas medidas do menu.
function UI.textSize(text, size, font, width)
    local real = math.floor(size * UI.scale)
    local ok, v = pcall(UI.measureText, text, math.max(1, real - UI.textExtra()), font, (width or 10000) * UI.scale)
    if ok and v and v.X > 0 then
        return v.X / UI.scale, v.Y / UI.scale
    end
    local w = #text * size * 0.6
    return math.min(w, width or w), math.ceil(w / (width or w)) * size
end
