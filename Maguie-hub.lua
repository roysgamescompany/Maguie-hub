--[[
    Maguie Hud
    Creditos: Roysgames company
    Panel negro 600x300, bordes redondeados, 10 secciones y burbuja arrastrable
    Luau / Roblox - LocalScript

    SECCIONES (lo relacionado va junto en una sola seccion):
     1. ESP          -> un solo switch: amigos y enemigos, nombres, alcance, colores
     2. OBSERVAR     -> modo espectador + panel flotante
     3. BOTONES      -> Auto Lock (objetivo automatico dentro de un rango, camara y cuerpo hacia el) + Ulti boton (presiona la G)
     4. RENDIMIENTO  -> opciones para ganar FPS (todas reversibles)
     5. AUTOCOMBATE  -> IA de combate para Naoya (camino inteligente, 5 combos con variaciones, bloqueo, esquiva lateral, lista de objetivos)
     6 a 9           -> vacias, listas para nuevas mecanicas
    10. INFO         -> nombre y creditos
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

-- Limpiar version anterior
if _G.MaguieHud_Destroy then pcall(_G.MaguieHud_Destroy) end
local old = PlayerGui:FindFirstChild("MaguieHud")
if old then old:Destroy() end
local oldLoading = PlayerGui:FindFirstChild("MaguieHudLoading")
if oldLoading then oldLoading:Destroy() end

--============================================================
-- CONFIG
--============================================================

local Config = {
    ESP = false,
    Names = true,
    MaxDistance = 3000,
    AllyColor = Color3.fromRGB(170, 105, 255),
    EnemyColor = Color3.fromRGB(235, 65, 75),
    Transparency = 0.20,
    UITransparency = 0,
}

local ACCENT = Color3.fromRGB(170, 105, 255)
local PANEL_BG = Color3.fromRGB(0, 0, 0)
local BAR = Color3.fromRGB(18, 18, 18)
local BTN = Color3.fromRGB(28, 28, 28)
local ROW = Color3.fromRGB(37, 29, 49)
local SELECTED = Color3.fromRGB(77, 48, 112)
local WHITE = Color3.fromRGB(248, 245, 255)
local GRAY = Color3.fromRGB(174, 165, 190)

-- Nombres de las secciones (si cambias uno, cambialo SOLO aqui)
local S_ESP = "ESP"
local S_OBSERVAR = "OBSERVAR"
local S_BOTONES = "BOTONES"
local S_RENDIMIENTO = "RENDIMIENTO"
local S_AUTOCOMBATE = "AUTOCOMBATE"
local S_INFO = "INFO"

local SECCIONES = {
    S_ESP, S_OBSERVAR, S_BOTONES, S_RENDIMIENTO, S_AUTOCOMBATE,
    "SECCION 6", "SECCION 7", "SECCION 8", "SECCION 9",
    S_INFO,
}

local tracked = {}
local destroyed = false
local connections = {}
local destroyHub

local function connect(signal, callback)
    local c = signal:Connect(callback)
    table.insert(connections, c)
    return c
end

--============================================================
-- HELPERS
--============================================================

local function getRoot(model)
    if not model then return nil end
    return model:FindFirstChild("HumanoidRootPart")
        or model.PrimaryPart
        or model:FindFirstChild("Head")
        or model:FindFirstChildWhichIsA("BasePart", true)
end

local function isAlive(model)
    local hum = model and model:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0
end

local function getHeight(model)
    local _, size = model:GetBoundingBox()
    return size.Y + 1.5
end

local function corner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = obj
end

local function outline(obj, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Thickness = thickness or 1
    s.Transparency = 0.25
    s.Parent = obj
end

local function label(parent, text, size, position, color)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Size = size
    l.Position = position
    l.Text = text
    l.TextColor3 = color or WHITE
    l.Font = Enum.Font.Gotham
    l.TextSize = 12
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = parent
    return l
end

-- Arrastrar (devuelve un estado para saber si hubo arrastre o fue un toque)
local function hacerArrastrable(handle, objetivo, estaBloqueado, opciones)
    opciones = opciones or {}
    local umbral = opciones.umbral or 5      -- pixeles antes de contar como arrastre
    local suave = opciones.suave or false    -- movimiento con inercia
    local estado = { movido = false }
    local arrastrando, inicio, posInicial
    local metaX, metaY

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            estado.movido = false

            -- Con la posicion bloqueada no se arrastra, pero el toque SI funciona
            local bloqueado = estaBloqueado and estaBloqueado()
            if not bloqueado then
                arrastrando = true
                inicio = input.Position
                posInicial = objetivo.Position
                metaX, metaY = posInicial.X.Offset, posInicial.Y.Offset
            end

            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    arrastrando = false
                    -- Toque corto (sin arrastre): se ejecuta la accion del boton
                    if opciones.alTocar and not estado.movido then
                        opciones.alTocar()
                    end
                end
            end)
        end
    end)

    connect(UserInputService.InputChanged, function(input)
        if arrastrando and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local d = input.Position - inicio
            if not estado.movido then
                -- Un toque con el dedo temblando NO cuenta como arrastre
                if d.Magnitude < umbral then return end
                estado.movido = true
            end
            metaX = posInicial.X.Offset + d.X
            metaY = posInicial.Y.Offset + d.Y
            if not suave then
                objetivo.Position = UDim2.new(posInicial.X.Scale, metaX, posInicial.Y.Scale, metaY)
            end
        end
    end)

    if suave then
        connect(RunService.RenderStepped, function(dt)
            if not metaX then return end
            local actual = objetivo.Position
            local dx = metaX - actual.X.Offset
            local dy = metaY - actual.Y.Offset
            if math.abs(dx) < 0.3 and math.abs(dy) < 0.3 then return end
            local alpha = 1 - math.exp(-24 * dt)
            objetivo.Position = UDim2.new(
                actual.X.Scale, actual.X.Offset + dx * alpha,
                actual.Y.Scale, actual.Y.Offset + dy * alpha)
        end)
    end

    return estado
end

--============================================================
-- PANTALLA DE CARGA (barra, nombre del panel y nombre del juego)
--============================================================

local loadingGui, terminarCarga

do
local function bloqueAislado()
local LOADING_DURACION = 3 -- segundos que tarda la barra en llegar al 100%

loadingGui = Instance.new("ScreenGui")
loadingGui.Name = "MaguieHudLoading"
loadingGui.ResetOnSpawn = false
loadingGui.IgnoreGuiInset = true
loadingGui.DisplayOrder = 1000
loadingGui.Parent = PlayerGui

-- CanvasGroup: permite desvanecer toda la pantalla de una sola vez
local loadingFondo = Instance.new("CanvasGroup")
loadingFondo.Name = "Fondo"
loadingFondo.Size = UDim2.fromScale(1, 1)
loadingFondo.BackgroundColor3 = Color3.fromRGB(8, 8, 10)
loadingFondo.BorderSizePixel = 0
loadingFondo.Active = true
loadingFondo.GroupTransparency = 1
loadingFondo.Parent = loadingGui

local loadingContenido = Instance.new("Frame")
loadingContenido.AnchorPoint = Vector2.new(0.5, 0.5)
loadingContenido.Position = UDim2.fromScale(0.5, 0.5)
loadingContenido.Size = UDim2.fromOffset(420, 160)
loadingContenido.BackgroundTransparency = 1
loadingContenido.Parent = loadingFondo

local loadingTitulo = label(loadingContenido, "Maguie Hud", UDim2.new(1, 0, 0, 50), UDim2.fromOffset(0, 0), WHITE)
loadingTitulo.Font = Enum.Font.GothamBlack
loadingTitulo.TextSize = 40
loadingTitulo.TextXAlignment = Enum.TextXAlignment.Center

local loadingJuego = label(loadingContenido, "", UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 54), GRAY)
loadingJuego.Font = Enum.Font.GothamBold
loadingJuego.TextSize = 16
loadingJuego.TextXAlignment = Enum.TextXAlignment.Center
loadingJuego.TextTruncate = Enum.TextTruncate.AtEnd

local loadingPista = Instance.new("Frame")
loadingPista.Position = UDim2.fromOffset(0, 104)
loadingPista.Size = UDim2.new(1, 0, 0, 10)
loadingPista.BackgroundColor3 = Color3.fromRGB(32, 30, 38)
loadingPista.BorderSizePixel = 0
loadingPista.Parent = loadingContenido
corner(loadingPista, 5)

local loadingRelleno = Instance.new("Frame")
loadingRelleno.Size = UDim2.new(0, 0, 1, 0)
loadingRelleno.BackgroundColor3 = ACCENT
loadingRelleno.BorderSizePixel = 0
loadingRelleno.Parent = loadingPista
corner(loadingRelleno, 5)

local loadingPorcentaje = label(loadingContenido, "0%", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 122), ACCENT)
loadingPorcentaje.Font = Enum.Font.GothamBold
loadingPorcentaje.TextSize = 13
loadingPorcentaje.TextXAlignment = Enum.TextXAlignment.Center

local loadingCompleta = false

-- Aparece suavemente y la barra empieza a llenarse
TweenService:Create(loadingFondo, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
    GroupTransparency = 0,
}):Play()

local loadingBarra = TweenService:Create(loadingRelleno,
    TweenInfo.new(LOADING_DURACION, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
    { Size = UDim2.new(1, 0, 1, 0) })
loadingBarra.Completed:Connect(function()
    loadingCompleta = true
end)
loadingBarra:Play()

-- Porcentaje
task.spawn(function()
    while not loadingCompleta and not destroyed and loadingGui.Parent do
        loadingPorcentaje.Text = math.floor(loadingRelleno.Size.X.Scale * 100 + 0.5) .. "%"
        task.wait()
    end
    loadingPorcentaje.Text = "100%"
end)

-- Nombre del juego
task.spawn(function()
    local nombre
    local ok, info = pcall(function()
        return MarketplaceService:GetProductInfo(game.PlaceId)
    end)
    if ok and type(info) == "table" and info.Name and info.Name ~= "" then
        nombre = info.Name
    end
    if not nombre then nombre = game.Name end
    if loadingJuego and loadingJuego.Parent then
        loadingJuego.Text = nombre
    end
end)

-- Cuando la barra llega al 100% se desvanece y se abre el panel
terminarCarga = function(alTerminar)
    task.spawn(function()
        while not loadingCompleta and not destroyed do
            task.wait(0.05)
        end
        if destroyed then return end

        task.wait(0.3)
        TweenService:Create(loadingFondo, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            GroupTransparency = 1,
        }):Play()
        task.wait(0.5)

        loadingGui:Destroy()
        if destroyed then return end
        if alTerminar then alTerminar() end
    end)
end

-- Deja que se dibuje el primer cuadro antes de construir el resto del panel
task.wait(0.1)

end
bloqueAislado()
end

--============================================================
-- GUI PRINCIPAL (600x300)
--============================================================

local Gui = Instance.new("ScreenGui")
Gui.Name = "MaguieHud"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.DisplayOrder = 999
Gui.Parent = PlayerGui

local Panel = Instance.new("Frame")
Panel.Name = "Panel"
Panel.Size = UDim2.fromOffset(600, 300)
Panel.AnchorPoint = Vector2.new(0.5, 0.5)
Panel.Position = UDim2.fromScale(0.5, 0.5)
Panel.BackgroundColor3 = PANEL_BG
Panel.BackgroundTransparency = Config.UITransparency
Panel.BorderSizePixel = 0
Panel.Active = true
Panel.Parent = Gui
corner(Panel, 16)
outline(Panel, ACCENT, 1.5)

-- Escala del panel (se anima al abrir / cerrar)
local escala = Instance.new("UIScale")
escala.Scale = 1
escala.Parent = Panel

-- Barra superior
local Barra = Instance.new("Frame")
Barra.Size = UDim2.new(1, 0, 0, 40)
Barra.BackgroundColor3 = BAR
Barra.BorderSizePixel = 0
Barra.Parent = Panel
corner(Barra, 16)

local Titulo = label(Barra, "Maguie Hud", UDim2.new(0.5, 0, 1, 0), UDim2.fromOffset(16, 0), WHITE)
Titulo.Font = Enum.Font.GothamBold
Titulo.TextSize = 18

local Cerrar = Instance.new("TextButton")
Cerrar.Size = UDim2.fromOffset(28, 28)
Cerrar.Position = UDim2.new(1, -36, 0, 6)
Cerrar.BackgroundColor3 = Color3.fromRGB(160, 40, 40)
Cerrar.Text = "X"
Cerrar.TextColor3 = WHITE
Cerrar.Font = Enum.Font.GothamBold
Cerrar.TextSize = 14
Cerrar.Parent = Barra
corner(Cerrar, 8)

local Minimizar = Instance.new("TextButton")
Minimizar.Size = UDim2.fromOffset(28, 28)
Minimizar.Position = UDim2.new(1, -70, 0, 6)
Minimizar.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
Minimizar.Text = "-"
Minimizar.TextColor3 = WHITE
Minimizar.Font = Enum.Font.GothamBold
Minimizar.TextSize = 18
Minimizar.Parent = Barra
corner(Minimizar, 8)

-- Creditos
local Creditos = label(Panel, "Creditos: Roysgames company", UDim2.new(1, -32, 0, 24),
    UDim2.new(0, 16, 1, -30), ACCENT)
Creditos.Font = Enum.Font.GothamBold
Creditos.TextSize = 12
Creditos.TextXAlignment = Enum.TextXAlignment.Center

-- Menu lateral
local Menu = Instance.new("ScrollingFrame")
Menu.Position = UDim2.fromOffset(10, 50)
Menu.Size = UDim2.fromOffset(150, 214)
Menu.BackgroundTransparency = 1
Menu.BorderSizePixel = 0
Menu.ScrollBarThickness = 3
Menu.ScrollBarImageColor3 = ACCENT
Menu.CanvasSize = UDim2.new(0, 0, 0, 0)
Menu.AutomaticCanvasSize = Enum.AutomaticSize.Y
Menu.Parent = Panel

local menuLayout = Instance.new("UIListLayout")
menuLayout.Padding = UDim.new(0, 5)
menuLayout.SortOrder = Enum.SortOrder.LayoutOrder
menuLayout.Parent = Menu

-- Contenido
local Contenido = Instance.new("Frame")
Contenido.Position = UDim2.fromOffset(170, 50)
Contenido.Size = UDim2.fromOffset(420, 214)
Contenido.BackgroundColor3 = BAR
Contenido.BorderSizePixel = 0
Contenido.Parent = Panel
corner(Contenido, 12)
Contenido.ClipsDescendants = true

-- Cortina: se desvanece al cambiar de seccion (efecto fade-in)
local cortina = Instance.new("Frame")
cortina.Name = "Cortina"
cortina.Size = UDim2.fromScale(1, 1)
cortina.BackgroundColor3 = BAR
cortina.BackgroundTransparency = 1
cortina.BorderSizePixel = 0
cortina.ZIndex = 50
cortina.Active = false
cortina.Parent = Contenido
corner(cortina, 12)

local Paginas = {}
local Botones = {}

local seccionActual = nil

local function estilizarBoton(nombre, sel, animar)
    local b = Botones[nombre]
    local fondo = sel and SELECTED or BTN
    local textoColor = sel and ACCENT or GRAY
    if animar then
        TweenService:Create(b, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundColor3 = fondo,
            TextColor3 = textoColor,
        }):Play()
    else
        b.BackgroundColor3 = fondo
        b.TextColor3 = textoColor
    end
end

local function mostrar(nombre, animar)
    if nombre == seccionActual then return end
    seccionActual = nombre

    for n, pagina in pairs(Paginas) do
        local sel = (n == nombre)
        pagina.Visible = sel
        estilizarBoton(n, sel, animar)
    end

    if animar and Paginas[nombre] then
        -- La pagina entra deslizandose desde la derecha mientras la cortina se desvanece
        local pagina = Paginas[nombre]
        pagina.Position = UDim2.fromOffset(7 + 24, 7)
        cortina.BackgroundTransparency = 0
        TweenService:Create(pagina, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
            Position = UDim2.fromOffset(7, 7),
        }):Play()
        TweenService:Create(cortina, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = 1,
        }):Play()
    end
end

for i, nombre in ipairs(SECCIONES) do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1, -6, 0, 28)
    b.BackgroundColor3 = BTN
    b.Text = nombre
    b.TextColor3 = GRAY
    b.Font = Enum.Font.GothamBold
    b.TextSize = 11
    b.LayoutOrder = i
    b.Parent = Menu
    corner(b, 8)
    Botones[nombre] = b

    local page = Instance.new("ScrollingFrame")
    page.Name = nombre .. "_Page"
    page.Size = UDim2.new(1, -14, 1, -14)
    page.Position = UDim2.fromOffset(7, 7)
    page.BackgroundTransparency = 1
    page.BorderSizePixel = 0
    page.ScrollBarThickness = 3
    page.ScrollBarImageColor3 = ACCENT
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.CanvasSize = UDim2.new(0, 0, 0, 0)
    page.Visible = false
    page.Parent = Contenido
    Paginas[nombre] = page

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 7)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = page

    b.Activated:Connect(function() mostrar(nombre, true) end)
end

-- Arrastrar panel desde la barra
hacerArrastrable(Barra, Panel)

--============================================================
-- BURBUJA (minimizar / maximizar)
--============================================================

local Burbuja = Instance.new("TextButton")
Burbuja.Name = "Burbuja"
Burbuja.Size = UDim2.fromOffset(56, 56)
Burbuja.Position = UDim2.fromOffset(20, 120)
Burbuja.BackgroundColor3 = PANEL_BG
Burbuja.Text = "M"
Burbuja.TextColor3 = ACCENT
Burbuja.Font = Enum.Font.GothamBlack
Burbuja.TextSize = 24
Burbuja.AutoButtonColor = false
Burbuja.ZIndex = 10
Burbuja.Parent = Gui
corner(Burbuja, 28)
outline(Burbuja, ACCENT, 2)

local estadoBurbuja = hacerArrastrable(Burbuja, Burbuja)

local panelAbierto = true
local panelTween

local function alternarPanel(abrir)
    panelAbierto = abrir
    if panelTween then panelTween:Cancel() end

    if abrir then
        if not Panel.Visible then
            escala.Scale = 0.05
            Panel.Visible = true
        end
        panelTween = TweenService:Create(escala,
            TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
    else
        panelTween = TweenService:Create(escala,
            TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.05 })
        local tw = panelTween
        tw.Completed:Connect(function(estado)
            if estado == Enum.PlaybackState.Completed and not panelAbierto then
                Panel.Visible = false
            end
        end)
    end

    panelTween:Play()
end

Burbuja.Activated:Connect(function()
    if estadoBurbuja.movido then return end
    alternarPanel(not panelAbierto)
end)

Minimizar.Activated:Connect(function()
    alternarPanel(false)
end)

Cerrar.Activated:Connect(function()
    alternarPanel(false)
    task.delay(0.25, function()
        if destroyHub then destroyHub() end
    end)
end)

--============================================================
-- ESP ENGINE (amigos y enemigos con un solo switch)
--============================================================

local function removeESP(model)
    local data = tracked[model]
    if not data then return end
    if data.Highlight then data.Highlight:Destroy() end
    if data.Billboard then data.Billboard:Destroy() end
    tracked[model] = nil
end

local function colorFor(kind)
    return kind == "ALLY" and Config.AllyColor or Config.EnemyColor
end

-- Amigos de Roblox (se consulta una vez por jugador y se guarda el resultado)
local friendCache = {}

local function isFriend(plr)
    local cached = friendCache[plr.UserId]
    if cached ~= nil then return cached end
    friendCache[plr.UserId] = false
    task.spawn(function()
        local ok, res = pcall(function()
            return Player:IsFriendsWith(plr.UserId)
        end)
        if ok then friendCache[plr.UserId] = res and true or false end
    end)
    return false
end

-- ALLY = mismo equipo o amigo de Roblox | ENEMY = todos los demas
local function getPlayerKind(plr)
    if plr == Player then return nil end
    if Player.Team ~= nil and plr.Team == Player.Team then return "ALLY" end
    if isFriend(plr) then return "ALLY" end
    return "ENEMY"
end

local function createESP(model, kind)
    if destroyed or not model or not model.Parent then return end
    if tracked[model] then return end

    local root = getRoot(model)
    if not root then return end

    local color = colorFor(kind)

    local success, data = pcall(function()
        local highlight = Instance.new("Highlight")
        highlight.Name = "MaguieHud_PlayerHighlight"
        highlight.Adornee = model
        highlight.FillColor = color
        highlight.OutlineColor = color
        highlight.FillTransparency = Config.Transparency
        highlight.OutlineTransparency = 0
        highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        highlight.Parent = Gui

        local billboard = Instance.new("BillboardGui")
        billboard.Name = "MaguieHud_PlayerName"
        billboard.Size = UDim2.fromOffset(180, 25)
        billboard.StudsOffsetWorldSpace = Vector3.new(0, getHeight(model), 0)
        billboard.AlwaysOnTop = true
        billboard.MaxDistance = Config.MaxDistance
        billboard.Adornee = root
        billboard.Parent = Gui

        local text = Instance.new("TextLabel")
        text.Size = UDim2.fromScale(1, 1)
        text.BackgroundTransparency = 1
        text.TextColor3 = color
        text.TextStrokeTransparency = 0.2
        text.Font = Enum.Font.GothamBold
        text.TextSize = 12
        text.Parent = billboard

        return {
            Highlight = highlight,
            Billboard = billboard,
            Label = text,
            Root = root,
            Kind = kind,
            Model = model,
        }
    end)

    if success and data then
        tracked[model] = data
    end
end

-- Revisa a todos los jugadores: crea el ESP de los que falten
local function scanPlayers()
    for _, plr in ipairs(Players:GetPlayers()) do
        local kind = getPlayerKind(plr)
        if kind and plr.Character and isAlive(plr.Character) then
            createESP(plr.Character, kind)
        end
    end
end

local function clearAll()
    for model in pairs(tracked) do
        removeESP(model)
    end
end

local function updateColors()
    for _, data in pairs(tracked) do
        local color = colorFor(data.Kind)
        data.Highlight.FillColor = color
        data.Highlight.OutlineColor = color
        data.Label.TextColor3 = color
    end
end

--============================================================
-- CONTROLES (section / toggle / action / paleta)
--============================================================

-- Cada elemento de una pagina recibe su orden de creacion (arriba -> abajo)
local ordenes = setmetatable({}, { __mode = "k" })
local function ordenar(parent, obj)
    ordenes[parent] = (ordenes[parent] or 0) + 1
    obj.LayoutOrder = ordenes[parent]
    return obj
end

local function texto(parent, text, color, font, size)
    local l = label(parent, text, UDim2.new(1, -5, 0, 22), UDim2.new(), color or WHITE)
    if font then l.Font = font end
    if size then l.TextSize = size end
    ordenar(parent, l)
    return l
end

local function section(parent, title)
    local l = label(parent, title, UDim2.new(1, -5, 0, 25), UDim2.new(), ACCENT)
    ordenar(parent, l)
    l.Font = Enum.Font.GothamBold
    l.TextSize = 12
    return l
end

-- Devuelve el boton y una funcion set(valor) que actualiza el switch y ejecuta el callback
local function toggle(parent, title, initial, callback)
    local state = initial

    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -5, 0, 40)
    ordenar(parent, button)
    button.BackgroundColor3 = ROW
    button.Text = ""
    button.Parent = parent
    corner(button, 7)

    local txt = label(button, title, UDim2.new(1, -75, 1, 0), UDim2.fromOffset(12, 0), WHITE)
    txt.TextSize = 11

    local indicator = Instance.new("Frame")
    indicator.Size = UDim2.fromOffset(40, 21)
    indicator.Position = UDim2.new(1, -50, 0.5, -10)
    indicator.BackgroundColor3 = Color3.fromRGB(65, 65, 70)
    indicator.Parent = button
    corner(indicator, 20)

    local dot = Instance.new("Frame")
    dot.Size = UDim2.fromOffset(15, 15)
    dot.Position = UDim2.fromOffset(3, 3)
    dot.BackgroundColor3 = WHITE
    dot.Parent = indicator
    corner(dot, 20)

    local function update()
        indicator.BackgroundColor3 = state and ACCENT or Color3.fromRGB(65, 65, 70)
        dot.Position = state and UDim2.new(1, -18, 0, 3) or UDim2.fromOffset(3, 3)
    end

    local function set(value)
        state = value
        update()
        callback(state)
    end

    button.Activated:Connect(function() set(not state) end)
    update()
    return button, set
end

local function action(parent, title, color, callback)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -5, 0, 37)
    ordenar(parent, button)
    button.BackgroundColor3 = color
    button.Text = title
    button.TextColor3 = WHITE
    button.Font = Enum.Font.GothamBold
    button.TextSize = 11
    button.Parent = parent
    corner(button, 7)
    button.Activated:Connect(callback)
    return button
end

-- Paleta fija de colores (20 = 2 filas de 10). Se toca un color y listo.
local colorPalette = {
    Color3.fromRGB(235, 65, 75),   -- rojo
    Color3.fromRGB(255, 112, 95),  -- coral
    Color3.fromRGB(245, 145, 55),  -- naranja
    Color3.fromRGB(255, 185, 40),  -- oro
    Color3.fromRGB(245, 210, 65),  -- amarillo
    Color3.fromRGB(175, 220, 65),  -- lima
    Color3.fromRGB(55, 190, 105),  -- verde
    Color3.fromRGB(95, 220, 175),  -- menta
    Color3.fromRGB(45, 195, 190),  -- turquesa
    Color3.fromRGB(65, 195, 225),  -- cian
    Color3.fromRGB(100, 170, 245), -- celeste
    Color3.fromRGB(65, 115, 235),  -- azul
    Color3.fromRGB(85, 80, 195),   -- indigo
    Color3.fromRGB(135, 85, 225),  -- violeta
    Color3.fromRGB(170, 105, 255), -- morado
    Color3.fromRGB(195, 160, 245), -- lavanda
    Color3.fromRGB(220, 50, 200),  -- magenta
    Color3.fromRGB(240, 115, 185), -- rosa
    Color3.fromRGB(245, 245, 250), -- blanco
    Color3.fromRGB(135, 135, 150), -- gris
}

local function esClaro(c)
    return (c.R * 0.299 + c.G * 0.587 + c.B * 0.114) > 0.6
end

local function paleta(parent, title, currentColor, callback)
    local columnas, celda, sep = 10, 32, 5
    local filas = math.ceil(#colorPalette / columnas)

    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, -5, 0, 34 + filas * (celda + sep) + 4)
    card.BackgroundColor3 = ROW
    ordenar(parent, card)
    card.Parent = parent
    corner(card, 8)

    local t = label(card, title, UDim2.new(1, -24, 0, 26), UDim2.fromOffset(12, 4), WHITE)
    t.Font = Enum.Font.GothamBold
    t.TextSize = 11

    local grid = Instance.new("Frame")
    grid.BackgroundTransparency = 1
    grid.Position = UDim2.fromOffset(12, 34)
    grid.Size = UDim2.new(1, -24, 0, filas * (celda + sep))
    grid.Parent = card

    local gl = Instance.new("UIGridLayout")
    gl.CellSize = UDim2.fromOffset(celda, celda)
    gl.CellPadding = UDim2.fromOffset(sep, sep)
    gl.SortOrder = Enum.SortOrder.LayoutOrder
    gl.Parent = grid

    local swatches = {}

    local function marcar(color)
        for _, sw in ipairs(swatches) do
            local sel = (sw.color == color)
            sw.button.Text = sel and "✓" or ""
        end
    end

    for index, color in ipairs(colorPalette) do
        local b = Instance.new("TextButton")
        b.LayoutOrder = index
        b.BackgroundColor3 = color
        b.Text = ""
        b.TextColor3 = esClaro(color) and Color3.fromRGB(20, 20, 25) or WHITE
        b.Font = Enum.Font.GothamBold
        b.TextSize = 16
        b.AutoButtonColor = true
        b.Parent = grid
        corner(b, 8)
        table.insert(swatches, { button = b, color = color })

        b.Activated:Connect(function()
            callback(color)
            marcar(color)
            updateColors()
        end)
    end

    marcar(currentColor)
end

--============================================================
-- OBSERVAR: maquinaria del spectate (switch + panel flotante compacto)
--============================================================

local specTargets = {}
local specIndex = 1
local specEnabled = false

local SpectatePanel = Instance.new("Frame")
SpectatePanel.Name = "SpectatePanel"
SpectatePanel.Size = UDim2.fromOffset(220, 132)
SpectatePanel.Position = UDim2.new(1, -232, 0.5, -66)
SpectatePanel.BackgroundColor3 = PANEL_BG
SpectatePanel.BackgroundTransparency = 0.08
SpectatePanel.BorderSizePixel = 0
SpectatePanel.Visible = false
SpectatePanel.Active = true
SpectatePanel.Parent = Gui
corner(SpectatePanel, 10)
outline(SpectatePanel, ACCENT, 1.5)

local specHeader = label(SpectatePanel, "SPECTATE", UDim2.new(1, -18, 0, 23), UDim2.fromOffset(10, 5), ACCENT)
specHeader.Font = Enum.Font.GothamBold
specHeader.TextSize = 12

local specName = label(SpectatePanel, "Jugador: ninguno", UDim2.new(1, -18, 0, 22), UDim2.fromOffset(10, 31), WHITE)
specName.TextTruncate = Enum.TextTruncate.AtEnd
local specKills = label(SpectatePanel, "Kills: --", UDim2.new(1, -18, 0, 19), UDim2.fromOffset(10, 54), ACCENT)
local specHealth = label(SpectatePanel, "Vida: --", UDim2.new(1, -18, 0, 19), UDim2.fromOffset(10, 73), WHITE)

local randomButton = Instance.new("TextButton")
randomButton.Size = UDim2.new(1, -20, 0, 29)
randomButton.Position = UDim2.fromOffset(10, 97)
randomButton.BackgroundColor3 = ACCENT
randomButton.Text = "RANDOM"
randomButton.TextColor3 = PANEL_BG
randomButton.Font = Enum.Font.GothamBold
randomButton.TextSize = 11
randomButton.Parent = SpectatePanel
corner(randomButton, 6)

hacerArrastrable(specHeader, SpectatePanel)

local function getSpectatorTargets()
    local currentTarget = specTargets[specIndex]
    specTargets = {}
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= Player and plr.Parent == Players then
            table.insert(specTargets, plr)
        end
    end
    if currentTarget then
        for i, plr in ipairs(specTargets) do
            if plr == currentTarget then
                specIndex = i
                break
            end
        end
    end
    specIndex = math.clamp(specIndex, 1, math.max(1, #specTargets))
end

local function getPlayerKills(plr)
    local stats = plr and plr:FindFirstChild("leaderstats")
    if not stats then return "--" end
    for _, stat in ipairs(stats:GetChildren()) do
        local n = string.lower(stat.Name)
        if n == "kills" or n == "kos" or n == "eliminations" then
            return tostring(stat.Value)
        end
    end
    return "--"
end

local function updateSpectator()
    getSpectatorTargets()
    local target = specTargets[specIndex]
    if not specEnabled then return end
    if not target then
        specName.Text = "Jugador: ninguno"
        specKills.Text = "Kills: --"
        specHealth.Text = "Vida: --"
        return
    end
    specName.Text = "Jugador: " .. target.DisplayName
    specKills.Text = "Kills: " .. getPlayerKills(target)
    local character = target.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        specHealth.Text = string.format("Vida: %d / %d", math.floor(humanoid.Health), math.floor(humanoid.MaxHealth))
        local camera = Workspace.CurrentCamera
        if camera and camera.CameraSubject ~= humanoid then
            camera.CameraSubject = humanoid
        end
    else
        specHealth.Text = "Vida: sin personaje"
    end
end

local function chooseRandomPlayer()
    getSpectatorTargets()
    if #specTargets == 0 then
        specName.Text = "Jugador: no hay jugadores"
        specKills.Text = "Kills: --"
        specHealth.Text = "Vida: --"
        return
    end
    if #specTargets == 1 then
        specIndex = 1
    else
        local previous = specIndex
        repeat
            specIndex = math.random(1, #specTargets)
        until specIndex ~= previous
    end
    updateSpectator()
end

randomButton.Activated:Connect(chooseRandomPlayer)

local function resetCamera()
    local character = Player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    local camera = Workspace.CurrentCamera
    if humanoid and camera then
        camera.CameraSubject = humanoid
    end
end

--============================================================
-- OBSERVAR: mi personaje dorado + flecha "Tu" sobre mi cabeza
--============================================================

local GOLD = Color3.fromRGB(255, 200, 40)
local selfHighlight, selfBillboard

local function removeSelfMarker()
    if selfHighlight then selfHighlight:Destroy() selfHighlight = nil end
    if selfBillboard then selfBillboard:Destroy() selfBillboard = nil end
end

local function createSelfMarker()
    removeSelfMarker()

    local character = Player.Character
    if not character then return end

    local head = character:FindFirstChild("Head") or getRoot(character)
    if not head then return end

    -- Personaje en amarillo dorado (visible incluso detras de paredes)
    selfHighlight = Instance.new("Highlight")
    selfHighlight.Name = "MaguieHud_SelfHighlight"
    selfHighlight.Adornee = character
    selfHighlight.FillColor = GOLD
    selfHighlight.OutlineColor = GOLD
    selfHighlight.FillTransparency = 0.1
    selfHighlight.OutlineTransparency = 0
    selfHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    selfHighlight.Parent = Gui

    -- Texto "Tú" con una flecha apuntando hacia la cabeza
    selfBillboard = Instance.new("BillboardGui")
    selfBillboard.Name = "MaguieHud_SelfArrow"
    -- El centro del billboard queda justo encima de la cabeza y el contenido
    -- ocupa solo la mitad de arriba: asi la punta de la flecha siempre toca la
    -- cabeza, sin importar la distancia de la camara.
    selfBillboard.Size = UDim2.fromOffset(70, 112)
    selfBillboard.StudsOffsetWorldSpace = Vector3.new(0, (head.Size.Y / 2) + 0.3, 0)
    selfBillboard.AlwaysOnTop = true
    selfBillboard.Adornee = head
    selfBillboard.Parent = Gui

    local tuLabel = Instance.new("TextLabel")
    tuLabel.Size = UDim2.new(1, 0, 0.25, 0)
    tuLabel.Position = UDim2.new(0, 0, 0, 0)
    tuLabel.TextYAlignment = Enum.TextYAlignment.Bottom
    tuLabel.BackgroundTransparency = 1
    tuLabel.Text = "Tú"
    tuLabel.TextColor3 = GOLD
    tuLabel.TextStrokeTransparency = 0
    tuLabel.Font = Enum.Font.GothamBlack
    tuLabel.TextSize = 22
    tuLabel.Parent = selfBillboard

    local flecha = Instance.new("TextLabel")
    flecha.Size = UDim2.new(1, 0, 0.25, 0)
    flecha.Position = UDim2.new(0, 0, 0.25, 0)
    flecha.TextYAlignment = Enum.TextYAlignment.Bottom
    flecha.BackgroundTransparency = 1
    flecha.Text = "▼"
    flecha.TextColor3 = GOLD
    flecha.TextStrokeTransparency = 0
    flecha.Font = Enum.Font.GothamBold
    flecha.TextSize = 24
    flecha.Parent = selfBillboard
end

-- Si reapareces con el spectate activo, se vuelve a poner
connect(Player.CharacterAdded, function()
    task.wait(0.5)
    if destroyed or not specEnabled then return end
    createSelfMarker()
end)

task.spawn(function()
    while not destroyed and Gui.Parent do
        if specEnabled then updateSpectator() end
        task.wait(0.35)
    end
end)

--============================================================
-- LOCK: camara fija en la cabeza del jugador mas cercano
--============================================================

local LOCK_OFF = Color3.fromRGB(105, 105, 105)
local LOCK_TRANSPARENCIA = 0.15
local LOCK_DISTANCIA = 10  -- distancia de la camara detras de mi personaje
local LOCK_ALTURA = 0.5    -- altura de la camara sobre mi personaje
local LOCK_LATERAL = -3.0  -- posicion de MI personaje respecto al centro (negativo = izquierda, positivo = derecha)
local lockLadoMeta = 1     -- 1 = normal, -1 = lado cambiado (switch "Cambiar lado")
local lockLadoActual = 1   -- valor animado para que el cambio de lado sea suave
local lockOpcionPrimera = false     -- switch "Primera persona": la camara del lock se queda en la cabeza
local lockPrimeraAlActivar = false  -- true si ya estabas en primera persona al activar el lock
local lockErrorLabel = nil          -- texto de error visible en la seccion BOTONES
local lockErrorAvisado = false
local lockRango = 60             -- rango de busqueda del Auto Lock (studs), se cambia con la barrita
local lockAutoBuscar = true      -- true: busca otro objetivo solo; false: se desactiva al morir el objetivo
local lockBusqueda = 0           -- temporizador entre busquedas de objetivo
local MIRA_COLOR = Color3.fromRGB(255, 70, 70)
local LOCK_TRANSPARENCIA_ON = 0.7 -- al presionarlo solo se vuelve mas transparente

local lockActivo = false
local lockTarget = nil
local posicionBloqueada = false
local setLockSwitch -- lo asigna la seccion LOCK

-- Boton flotante (arrastrable)
local lockHolder = Instance.new("Frame")
lockHolder.Name = "LockHolder"
lockHolder.Size = UDim2.fromOffset(90, 90)
lockHolder.Position = UDim2.new(0.75, 0, 0.5, 0)
lockHolder.BackgroundTransparency = 1
lockHolder.ZIndex = 5
lockHolder.Parent = Gui

local lockButton = Instance.new("TextButton")
lockButton.Name = "LockButton"
lockButton.Size = UDim2.fromOffset(90, 90)
lockButton.Position = UDim2.fromOffset(0, 0)
lockButton.BackgroundColor3 = LOCK_OFF
lockButton.BackgroundTransparency = LOCK_TRANSPARENCIA
lockButton.AutoButtonColor = false
lockButton.Text = "LOCK"
lockButton.TextColor3 = WHITE
lockButton.TextSize = 17
lockButton.Font = Enum.Font.GothamBold
lockButton.ZIndex = 5
lockButton.Parent = lockHolder
corner(lockButton, 45)

-- Anillo blanco transparente DENTRO del boton (al 90% de su tamano)
local lockAnillo = Instance.new("Frame")
lockAnillo.Name = "Anillo"
lockAnillo.AnchorPoint = Vector2.new(0.5, 0.5)
lockAnillo.Position = UDim2.fromScale(0.5, 0.5)
lockAnillo.Size = UDim2.fromScale(0.9, 0.9)
lockAnillo.BackgroundTransparency = 1
lockAnillo.Active = false
lockAnillo.ZIndex = 5
lockAnillo.Parent = lockButton

local lockAnilloCorner = Instance.new("UICorner")
lockAnilloCorner.CornerRadius = UDim.new(1, 0)
lockAnilloCorner.Parent = lockAnillo

local lockStroke = Instance.new("UIStroke")
lockStroke.Thickness = 2
lockStroke.Color = WHITE
lockStroke.Transparency = 0.25
lockStroke.Parent = lockAnillo

-- Toque suave: el boton se "hunde" un poco al presionarlo
local lockEscala = Instance.new("UIScale")
lockEscala.Scale = 1
lockEscala.Parent = lockButton

local function presionarLock(abajo)
    TweenService:Create(lockEscala,
        TweenInfo.new(abajo and 0.08 or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Scale = abajo and 0.9 or 1 }):Play()
end

lockButton.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        presionarLock(true)
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        presionarLock(false)
    end
end)

local alternarLock -- se define mas abajo

local estadoLockHolder = hacerArrastrable(lockButton, lockHolder, function()
    return posicionBloqueada
end, { suave = true, umbral = 14, alTocar = function()
    if alternarLock then alternarLock() end
end })

local function actualizarBotonLock()
    local presionado = lockActivo
    local info = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

    TweenService:Create(lockButton, info, {
        BackgroundTransparency = presionado and LOCK_TRANSPARENCIA_ON or LOCK_TRANSPARENCIA,
        TextTransparency = presionado and 0.4 or 0,
    }):Play()

    TweenService:Create(lockStroke, info, {
        Transparency = presionado and 0.7 or 0.25,
    }):Play()
end

-- Mira sobre el jugador marcado (su tamano depende de la distancia)
local mira = Instance.new("BillboardGui")
mira.Name = "MaguieHud_LockMira"
mira.Size = UDim2.fromOffset(120, 110)
mira.AlwaysOnTop = true
mira.Enabled = false
mira.Parent = Gui

local miraCuadro = Instance.new("Frame")
miraCuadro.AnchorPoint = Vector2.new(0.5, 0.5)
miraCuadro.Position = UDim2.fromScale(0.5, 0.5)
miraCuadro.Size = UDim2.fromOffset(60, 60)
miraCuadro.BackgroundTransparency = 1
miraCuadro.Parent = mira

local miraAro = Instance.new("Frame")
miraAro.AnchorPoint = Vector2.new(0.5, 0.5)
miraAro.Position = UDim2.fromScale(0.5, 0.5)
miraAro.Size = UDim2.fromScale(0.7, 0.7)
miraAro.BackgroundTransparency = 1
miraAro.Parent = miraCuadro

local miraAroCorner = Instance.new("UICorner")
miraAroCorner.CornerRadius = UDim.new(1, 0)
miraAroCorner.Parent = miraAro

local miraAroStroke = Instance.new("UIStroke")
miraAroStroke.Thickness = 2
miraAroStroke.Color = MIRA_COLOR
miraAroStroke.Parent = miraAro

local function miraMarca(posicion, tamano)
    local f = Instance.new("Frame")
    f.AnchorPoint = Vector2.new(0.5, 0.5)
    f.Position = posicion
    f.Size = tamano
    f.BackgroundColor3 = MIRA_COLOR
    f.BorderSizePixel = 0
    f.Parent = miraCuadro
    return f
end

miraMarca(UDim2.fromScale(0.5, 0.15), UDim2.new(0, 2, 0.16, 0))  -- arriba
miraMarca(UDim2.fromScale(0.5, 0.85), UDim2.new(0, 2, 0.16, 0))  -- abajo
miraMarca(UDim2.fromScale(0.15, 0.5), UDim2.new(0.16, 0, 0, 2))  -- izquierda
miraMarca(UDim2.fromScale(0.85, 0.5), UDim2.new(0.16, 0, 0, 2))  -- derecha

local miraPunto = miraMarca(UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(5, 5))
miraPunto.BackgroundColor3 = WHITE
corner(miraPunto, 3)

local miraNombre = Instance.new("TextLabel")
miraNombre.AnchorPoint = Vector2.new(0.5, 0)
miraNombre.BackgroundTransparency = 1
miraNombre.Position = UDim2.new(0.5, 0, 0.5, 32)
miraNombre.Size = UDim2.new(1, 0, 0, 18)
miraNombre.TextColor3 = WHITE
miraNombre.TextStrokeTransparency = 0.3
miraNombre.Font = Enum.Font.GothamBold
miraNombre.TextSize = 12
miraNombre.Parent = mira

-- La mira abarca todo el personaje: grande de cerca, chica de lejos
local function ajustarMira(camera, objetivoChar, aim)
    local distancia = math.max((camera.CFrame.Position - aim.Position).Magnitude, 1)
    local _, tamano = objetivoChar:GetBoundingBox()
    local fov = math.rad(camera.FieldOfView)
    local px = tamano.Y * camera.ViewportSize.Y / (2 * math.tan(fov / 2) * distancia)
    local lado = math.clamp(px, 34, 170)

    miraCuadro.Size = UDim2.fromOffset(lado, lado)
    mira.Size = UDim2.fromOffset(math.max(lado, 120), lado + 50)
    miraNombre.Position = UDim2.new(0.5, 0, 0.5, lado / 2 + 2)
end

local function ocultarMira()
    mira.Enabled = false
    mira.Adornee = nil
end

-- Control de la camara (Scriptable mientras el lock tenga objetivo).
-- Solo se toca la camara y el giro del personaje: NO se cambia el dispositivo de
-- entrada, asi que el joystick y los botones tactiles nunca desaparecen.
local lockCamaraTomada = false
local lockCamaraTipo = nil   -- tipo original de camara (se conserva hasta devolverlo)
local lockCamaraTween = nil

local function tomarCamara(camera)
    if lockCamaraTomada then return end
    if lockCamaraTween then
        lockCamaraTween:Cancel()
        lockCamaraTween = nil
    end
    if lockCamaraTipo == nil then lockCamaraTipo = camera.CameraType end
    camera.CameraType = Enum.CameraType.Scriptable
    lockCamaraTomada = true
end

local function devolverCamara(camera)
    camera.CameraType = lockCamaraTipo or Enum.CameraType.Custom
    lockCamaraTipo = nil
end

-- suave = true: la camara se desliza hasta quedar detras del personaje antes de
-- devolverle el control a la camara normal (sin saltos bruscos)
local function soltarCamara(suave)
    if not lockCamaraTomada then return end
    lockCamaraTomada = false

    local camera = Workspace.CurrentCamera
    if not camera then
        lockCamaraTipo = nil
        return
    end

    local character = Player.Character
    local head = character and character:FindFirstChild("Head")

    if suave and head and not destroyed then
        local desde = camera.CFrame
        local distancia = (desde.Position - head.Position).Magnitude
        if distancia > 1.5 then
            local mirada = desde.LookVector
            local hasta = CFrame.lookAt(head.Position - mirada * math.min(distancia, 14), head.Position)
            local tween = TweenService:Create(camera,
                TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = hasta })
            lockCamaraTween = tween
            tween.Completed:Connect(function(estado)
                if estado == Enum.PlaybackState.Completed and not lockCamaraTomada then
                    lockCamaraTween = nil
                    devolverCamara(camera)
                end
            end)
            tween:Play()
            return
        end
    end

    devolverCamara(camera)
end

-- Primera persona
local lockPersonajeOculto = false
local lockOcultoAcum = 0

local function ocultarPersonajePropio(character, ocultar)
    for _, d in ipairs(character:GetDescendants()) do
        if d:IsA("BasePart") then
            d.LocalTransparencyModifier = ocultar and 1 or 0
        end
    end
end

local function estaEnPrimeraPersona()
    local camera = Workspace.CurrentCamera
    local character = Player.Character
    local head = character and character:FindFirstChild("Head")
    if not (camera and head) then return false end
    return (camera.CFrame.Position - head.Position).Magnitude < 1.5
end

local lockRayParams = RaycastParams.new()
lockRayParams.FilterType = Enum.RaycastFilterType.Exclude
lockRayParams.RespectCanCollide = true

-- Parte del cuerpo a la que se apunta (torso)
local function getAimPart(character)
    return character:FindFirstChild("UpperTorso")
        or character:FindFirstChild("Torso")
        or character:FindFirstChild("HumanoidRootPart")
end

-- Al soltar el lock: personaje, camara y mira vuelven a la normalidad
local function soltarPersonaje(suave)
    local character = Player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if humanoid then humanoid.AutoRotate = true end
    soltarCamara(suave)
    ocultarMira()
    if lockPersonajeOculto then
        lockPersonajeOculto = false
        if character then ocultarPersonajePropio(character, false) end
    end
end

-- Auto Lock: elige al jugador vivo DENTRO DEL RANGO que mejor alinee con tu camara,
-- como el bloqueo de objetivo de las consolas (prioriza al que esta enfrente y cerca)
local function getObjetivoEnfrente()
    local camera = Workspace.CurrentCamera
    local myCharacter = Player.Character
    local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart")
    if not (camera and myRoot) then return nil end

    local origen = camera.CFrame.Position
    local mirada = camera.CFrame.LookVector

    local mejor = nil
    local mejorPuntaje = -math.huge

    for _, other in ipairs(Players:GetPlayers()) do
        if other ~= Player and other.Character then
            local aim = getAimPart(other.Character)
            local humanoid = other.Character:FindFirstChildOfClass("Humanoid")

            if aim and humanoid and humanoid.Health > 0 then
                local distancia = (aim.Position - myRoot.Position).Magnitude

                if distancia <= lockRango then
                    local direccion = aim.Position - origen
                    if direccion.Magnitude > 0.1 then
                        local alineacion = mirada:Dot(direccion.Unit)
                        -- Pesa mas estar enfrente; entre dos parecidos gana el mas cercano
                        local puntaje = alineacion - (distancia / math.max(lockRango, 1)) * 0.25
                        if puntaje > mejorPuntaje then
                            mejorPuntaje = puntaje
                            mejor = other
                        end
                    end
                end
            end
        end
    end

    return mejor
end

-- Sacudida del boton: avisa que no hay a quien marcar
local function sacudirLock()
    task.spawn(function()
        for _, dx in ipairs({ 8, -8, 5, -5, 0 }) do
            TweenService:Create(lockButton, TweenInfo.new(0.05), {
                Position = UDim2.fromOffset(dx, 0),
            }):Play()
            task.wait(0.05)
        end
    end)
end

local function aplicarLock(value)
    if value then
        lockTarget = getObjetivoEnfrente()
        if lockTarget or lockAutoBuscar then
            lockActivo = true
            lockBusqueda = 0
            lockErrorAvisado = false
            lockPrimeraAlActivar = estaEnPrimeraPersona()
        else
            -- Sin jugadores: se regresa el switch a apagado y el boton se sacude
            lockActivo = false
            warn("[Maguie Hud] Lock: no hay jugadores para marcar")
            sacudirLock()
            if setLockSwitch then
                task.defer(function() setLockSwitch(false) end)
            end
        end
    else
        lockActivo = false
        lockTarget = nil
        lockPrimeraAlActivar = false
        soltarPersonaje(true)
    end
    actualizarBotonLock()
end

-- Apaga el lock completo (switch, boton, camara, personaje y mira)
local function desactivarLock()
    if setLockSwitch then
        setLockSwitch(false)
    else
        aplicarLock(false)
    end
end

alternarLock = function()
    if setLockSwitch then
        setLockSwitch(not lockActivo)
    else
        aplicarLock(not lockActivo)
    end
end

-- Consolas: R3 activa / desactiva el Auto Lock (solo lee el boton, no cambia el modo de entrada)
connect(UserInputService.InputBegan, function(input, procesado)
    if procesado then return end
    if input.KeyCode == Enum.KeyCode.ButtonR3 then
        alternarLock()
    end
end)

local miraObjetivo = nil

-- Objetivo valido: sigue en el juego, vivo y dentro del rango (con margen para evitar parpadeos)
local function datosObjetivo(plr, myRoot)
    if not plr or plr.Parent ~= Players then return nil end

    local character = plr.Character
    local aim = character and getAimPart(character)
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not (aim and humanoid and humanoid.Health > 0) then return nil end

    if (aim.Position - myRoot.Position).Magnitude > lockRango * 1.15 then return nil end

    return character, aim, humanoid
end

local function actualizarLock(dt)
    if destroyed or not lockActivo then return end

    local camera = Workspace.CurrentCamera
    if not camera then return end

    -- Mi personaje
    local myCharacter = Player.Character
    local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart")
    local myHumanoid = myCharacter and myCharacter:FindFirstChildOfClass("Humanoid")

    if not (myRoot and myHumanoid and myHumanoid.Health > 0) then
        miraObjetivo = nil
        lockTarget = nil
        if lockAutoBuscar then
            -- Pausa mientras reapareces; el Auto Lock sigue encendido
            soltarPersonaje()
        else
            desactivarLock()
        end
        return
    end

    -- Objetivo actual (vivo, en el juego y dentro del rango)
    local objetivoChar, aim, humanoid = datosObjetivo(lockTarget, myRoot)

    if not aim then
        lockTarget = nil
        miraObjetivo = nil

        if not lockAutoBuscar then
            desactivarLock()
            return
        end

        -- Auto buscar: elige otro objetivo valido (5 veces por segundo)
        lockBusqueda += dt
        if lockBusqueda >= 0.2 then
            lockBusqueda = 0
            lockTarget = getObjetivoEnfrente()
        end

        objetivoChar, aim, humanoid = datosObjetivo(lockTarget, myRoot)
        if not aim then
            -- Sin objetivo: camara y personaje normales hasta que aparezca alguien
            soltarPersonaje(true)
            return
        end
    end

    tomarCamara(camera)

    local pivot = myRoot.Position + Vector3.new(0, 1.5, 0)
    local aimPos = aim.Position

    -- Primera persona: por el switch, o porque ya estabas en primera persona al activar
    local primera = lockOpcionPrimera or lockPrimeraAlActivar
    local objetivoCamara
    local velocidad = 16

    if primera then
        -- La camara se queda en la cabeza y solo gira hacia el objetivo
        local cabeza = myCharacter:FindFirstChild("Head")
        local posCabeza = cabeza and cabeza.Position or pivot
        local mirada = CFrame.lookAt(posCabeza, aimPos)
        objetivoCamara = mirada + mirada.LookVector * 0.2
        velocidad = 30

        -- Si no estabas ya en primera persona, se oculta tu personaje para que no estorbe
        if not lockPrimeraAlActivar then
            lockOcultoAcum += dt
            if not lockPersonajeOculto or lockOcultoAcum > 0.3 then
                lockOcultoAcum = 0
                lockPersonajeOculto = true
                ocultarPersonajePropio(myCharacter, true)
            end
        end
    else
        if lockPersonajeOculto then
            lockPersonajeOculto = false
            ocultarPersonajePropio(myCharacter, false)
        end

        -- Direccion horizontal hacia el objetivo
        local plano = Vector3.new(aimPos.X - pivot.X, 0, aimPos.Z - pivot.Z)
        if plano.Magnitude < 0.5 then
            local look = camera.CFrame.LookVector
            plano = Vector3.new(look.X, 0, look.Z)
            if plano.Magnitude < 0.01 then plano = Vector3.new(0, 0, -1) end
        end
        plano = plano.Unit

        -- Camara detras de MI personaje y corrida hacia un lado (sobre el hombro),
        -- mirando al objetivo: el personaje no tapa el centro de la pantalla
        local derecha = plano:Cross(Vector3.yAxis)
        lockLadoActual = lockLadoActual + (lockLadoMeta - lockLadoActual) * (1 - math.exp(-8 * dt))
        local desplazamiento = -LOCK_LATERAL * lockLadoActual
        local deseada = pivot - plano * LOCK_DISTANCIA + derecha * desplazamiento + Vector3.new(0, LOCK_ALTURA, 0)

        -- Si hay una pared en medio, la camara se acerca en vez de atravesarla o atascarse
        lockRayParams.FilterDescendantsInstances = { myCharacter, objetivoChar }
        local hit = Workspace:Raycast(pivot, deseada - pivot, lockRayParams)
        if hit then
            deseada = hit.Position + hit.Normal * 0.5
        end

        objetivoCamara = CFrame.lookAt(deseada, aimPos)
    end

    camera.CFrame = camera.CFrame:Lerp(objetivoCamara, 1 - math.exp(-velocidad * dt))

    -- Mi personaje tambien mira al objetivo, aunque camine en otra direccion
    myHumanoid.AutoRotate = false
    if not myHumanoid.Sit then
        local objetivoPlano = Vector3.new(aimPos.X, myRoot.Position.Y, aimPos.Z)
        if (objetivoPlano - myRoot.Position).Magnitude > 0.1 then
            local giro = CFrame.lookAt(myRoot.Position, objetivoPlano)
            myRoot.CFrame = myRoot.CFrame:Lerp(giro, 1 - math.exp(-22 * dt))
        end
    end

    -- Mira sobre el jugador marcado
    if mira.Adornee ~= aim then mira.Adornee = aim end
    if miraObjetivo ~= lockTarget then
        miraObjetivo = lockTarget
        miraNombre.Text = lockTarget.DisplayName
    end
    ajustarMira(camera, objetivoChar, aim)
    mira.Enabled = true
end

RunService:BindToRenderStep("MaguieHud_PlayerLock", Enum.RenderPriority.Camera.Value + 1, function(dt)
    local ok, err = pcall(actualizarLock, dt)
    if not ok then
        if not lockErrorAvisado then
            lockErrorAvisado = true
            warn("[Maguie Hud] Error en el Lock: " .. tostring(err))
            if lockErrorLabel then
                lockErrorLabel.Text = "Error Lock: " .. tostring(err)
                lockErrorLabel.Visible = true
            end
        end
        pcall(desactivarLock)
    end
end)

--============================================================
-- ULTI BOTON: boton flotante que presiona la letra G
--============================================================

local ultiHolder, ultiPosicionBloqueada, ultiModoDirecto, VirtualInputManager, restaurarModoTactil

do
local function bloqueAislado()
local ULTI_TECLA = Enum.KeyCode.G
local ULTI_DURACION = 0.08 -- segundos que la G se mantiene presionada
local ULTI_TECLA_EXTRA = Enum.KeyCode.R -- "Modo directo": tecla que se mantiene despues de la G
local ULTI_ESPERA_EXTRA = 1              -- segundos de espera entre la G y la R
local ULTI_DURACION_EXTRA = 10           -- segundos que se mantiene la R

local okVIM
okVIM, VirtualInputManager = pcall(function()
    return game:GetService("VirtualInputManager")
end)
if not okVIM then VirtualInputManager = nil end

ultiPosicionBloqueada = false
ultiModoDirecto = false
local ultiSecuenciaActiva = false
local ultiAvisado = false

local function ultiAviso(motivo)
    if ultiAvisado then return end
    ultiAvisado = true
    warn("[Maguie Hud] Ulti boton: no se pudo presionar la tecla (" .. tostring(motivo) .. ")")
end

-- Despues de simular una tecla, Roblox cree que usas teclado y oculta los controles
-- tactiles. Un toque virtual en una esquina vacia le devuelve el modo tactil.
restaurarModoTactil = function()
    if not VirtualInputManager then return end
    local camera = Workspace.CurrentCamera
    local ancho = camera and camera.ViewportSize.X or 800
    pcall(function()
        VirtualInputManager:SendTouchEvent(77, 0, ancho - 3, 3)
        VirtualInputManager:SendTouchEvent(77, 2, ancho - 3, 3)
    end)
end

local function enviarTeclaUlti(tecla, abajo)
    if not VirtualInputManager then return false end
    local ok, err = pcall(function()
        VirtualInputManager:SendKeyEvent(abajo, tecla, false, game)
    end)
    if not ok then ultiAviso(err) end
    return ok
end

-- Presiona la G. Con "Modo directo": espera 1 segundo y mantiene la R durante 10 segundos.
-- alTerminar se llama al acabar toda la secuencia.
local function presionarUlti(alTerminar)
    if ultiSecuenciaActiva then return end

    if not VirtualInputManager then
        ultiAviso("VirtualInputManager no esta disponible")
        if alTerminar then alTerminar() end
        return
    end

    ultiSecuenciaActiva = true
    local conSecuencia = ultiModoDirecto

    task.spawn(function()
        -- 1) La G
        if enviarTeclaUlti(ULTI_TECLA, true) then
            task.wait(ULTI_DURACION)
            enviarTeclaUlti(ULTI_TECLA, false)

            -- 2) Modo directo: 1 segundo de espera y luego la R mantenida 10 segundos
            if conSecuencia and not destroyed then
                task.wait(ULTI_ESPERA_EXTRA)

                if not destroyed and enviarTeclaUlti(ULTI_TECLA_EXTRA, true) then
                    local transcurrido = 0
                    while transcurrido < ULTI_DURACION_EXTRA and not destroyed do
                        transcurrido += task.wait(0.1)
                    end
                    enviarTeclaUlti(ULTI_TECLA_EXTRA, false)
                end
            end
        end

        -- Devuelve el modo tactil (joystick y botones de movil)
        task.wait(0.05)
        restaurarModoTactil()

        ultiSecuenciaActiva = false
        if alTerminar then alTerminar() end
    end)
end

-- Boton flotante (mismo estilo que el Lock: gris transparente con anillo interior)
ultiHolder = Instance.new("Frame")
ultiHolder.Name = "UltiHolder"
ultiHolder.Size = UDim2.fromOffset(90, 90)
ultiHolder.Position = UDim2.new(0.62, 0, 0.5, 0)
ultiHolder.BackgroundTransparency = 1
ultiHolder.ZIndex = 5
ultiHolder.Parent = Gui

local ultiButton = Instance.new("TextButton")
ultiButton.Name = "UltiButton"
ultiButton.Size = UDim2.fromOffset(90, 90)
ultiButton.Position = UDim2.fromOffset(0, 0)
ultiButton.BackgroundColor3 = LOCK_OFF
ultiButton.BackgroundTransparency = LOCK_TRANSPARENCIA
ultiButton.AutoButtonColor = false
ultiButton.Text = "ULTI"
ultiButton.TextColor3 = WHITE
ultiButton.TextSize = 17
ultiButton.Font = Enum.Font.GothamBold
ultiButton.ZIndex = 5
ultiButton.Parent = ultiHolder
corner(ultiButton, 45)

local ultiAnillo = Instance.new("Frame")
ultiAnillo.Name = "Anillo"
ultiAnillo.AnchorPoint = Vector2.new(0.5, 0.5)
ultiAnillo.Position = UDim2.fromScale(0.5, 0.5)
ultiAnillo.Size = UDim2.fromScale(0.9, 0.9)
ultiAnillo.BackgroundTransparency = 1
ultiAnillo.Active = false
ultiAnillo.ZIndex = 5
ultiAnillo.Parent = ultiButton

local ultiAnilloCorner = Instance.new("UICorner")
ultiAnilloCorner.CornerRadius = UDim.new(1, 0)
ultiAnilloCorner.Parent = ultiAnillo

local ultiStroke = Instance.new("UIStroke")
ultiStroke.Thickness = 2
ultiStroke.Color = WHITE
ultiStroke.Transparency = 0.25
ultiStroke.Parent = ultiAnillo

-- Toque suave: el boton se "hunde" un poco al presionarlo
local ultiEscala = Instance.new("UIScale")
ultiEscala.Scale = 1
ultiEscala.Parent = ultiButton

local function hundirUlti(abajo)
    TweenService:Create(ultiEscala,
        TweenInfo.new(abajo and 0.08 or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Scale = abajo and 0.9 or 1 }):Play()
end

ultiButton.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        hundirUlti(true)
    end
end)

connect(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        hundirUlti(false)
    end
end)

local function tocarUlti()
    if ultiSecuenciaActiva then return end

    -- Mientras corre la secuencia, el boton se ve mas transparente
    TweenService:Create(ultiButton,
        TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { BackgroundTransparency = LOCK_TRANSPARENCIA_ON }):Play()

    presionarUlti(function()
        TweenService:Create(ultiButton,
            TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            { BackgroundTransparency = LOCK_TRANSPARENCIA }):Play()
    end)
end

-- Arrastrable con inercia (se puede bloquear desde la seccion BOTONES)
hacerArrastrable(ultiButton, ultiHolder, function()
    return ultiPosicionBloqueada
end, { suave = true, umbral = 14, alTocar = tocarUlti })

end
bloqueAislado()
end

--============================================================
-- RENDIMIENTO: opciones para ganar FPS (todas reversibles)
--============================================================

local opcionesRendimiento, restaurarRendimiento

do
local function bloqueAislado()
local Lighting = game:GetService("Lighting")

-- Crea un optimizador: recorre `raiz`, aplica un cambio a todo lo que cumpla
-- el filtro (guardando el valor original) y lo revierte al apagarlo.
-- Tambien atiende lo que aparezca despues mientras este activo.
local function crearOptimizador(raiz, filtro, aplicar, revertir)
    local originales = setmetatable({}, { __mode = "k" })
    local conexion
    local version = 0

    local function procesar(inst)
        if originales[inst] ~= nil or not filtro(inst) then return end
        local ok, valor = pcall(aplicar, inst)
        if ok then originales[inst] = { valor = valor } end
    end

    return function(activar)
        version += 1
        local miVersion = version

        if activar then
            if not conexion then
                conexion = connect(raiz.DescendantAdded, procesar)
            end
            task.spawn(function()
                local n = 0
                for _, inst in ipairs(raiz:GetDescendants()) do
                    if destroyed or version ~= miVersion then return end
                    procesar(inst)
                    n += 1
                    if n % 300 == 0 then task.wait() end
                end
            end)
        else
            if conexion then
                conexion:Disconnect()
                conexion = nil
            end
            task.spawn(function()
                local lista = {}
                for inst, dato in pairs(originales) do
                    table.insert(lista, { inst, dato })
                end
                local n = 0
                for _, par in ipairs(lista) do
                    if version ~= miVersion then return end
                    local inst, dato = par[1], par[2]
                    if inst.Parent ~= nil then
                        pcall(revertir, inst, dato.valor)
                    end
                    originales[inst] = nil
                    n += 1
                    if n % 300 == 0 then task.wait() end
                end
            end)
        end
    end
end

local function esDeClase(inst, clases)
    for _, clase in ipairs(clases) do
        if inst:IsA(clase) then return true end
    end
    return false
end

local CLASES_EFECTOS = { "BloomEffect", "BlurEffect", "DepthOfFieldEffect", "SunRaysEffect" }
local CLASES_PARTICULAS = { "ParticleEmitter", "Trail", "Beam", "Smoke", "Fire", "Sparkles" }

local function apagar(inst)
    local original = inst.Enabled
    inst.Enabled = false
    return original
end

local function restaurarEnabled(inst, original)
    inst.Enabled = original
end

local optEfectos = crearOptimizador(Lighting,
    function(inst) return esDeClase(inst, CLASES_EFECTOS) end,
    apagar, restaurarEnabled)

local optParticulas = crearOptimizador(Workspace,
    function(inst) return esDeClase(inst, CLASES_PARTICULAS) end,
    apagar, restaurarEnabled)

local optMateriales = crearOptimizador(Workspace,
    function(inst) return inst:IsA("BasePart") and not inst:IsA("Terrain") end,
    function(inst)
        local original = inst.Material
        inst.Material = Enum.Material.SmoothPlastic
        return original
    end,
    function(inst, original) inst.Material = original end)

local optDecals = crearOptimizador(Workspace,
    function(inst) return inst:IsA("Decal") end,
    function(inst)
        local original = inst.Transparency
        inst.Transparency = 1
        return original
    end,
    function(inst, original) inst.Transparency = original end)

-- Graficos al minimo
local calidadOriginal
local function setGraficosMinimos(value)
    pcall(function()
        local render = settings().Rendering
        if value then
            if calidadOriginal == nil then calidadOriginal = render.QualityLevel end
            render.QualityLevel = Enum.QualityLevel.Level01
        elseif calidadOriginal ~= nil then
            render.QualityLevel = calidadOriginal
            calidadOriginal = nil
        end
    end)
end

-- Sin sombras
local sombrasOriginal
local function setSinSombras(value)
    if value then
        if sombrasOriginal == nil then sombrasOriginal = Lighting.GlobalShadows end
        Lighting.GlobalShadows = false
    elseif sombrasOriginal ~= nil then
        Lighting.GlobalShadows = sombrasOriginal
        sombrasOriginal = nil
    end
end

-- Terreno y agua simples
local TERRENO_VALORES = {
    WaterWaveSize = 0,
    WaterWaveSpeed = 0,
    WaterReflectance = 0,
    Decoration = false,
}
local terrenoOriginal

local function setTerrenoSimple(value)
    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if not terrain then return end

    if value then
        if not terrenoOriginal then terrenoOriginal = {} end
        for prop, nuevo in pairs(TERRENO_VALORES) do
            if terrenoOriginal[prop] == nil then
                local ok, actual = pcall(function() return terrain[prop] end)
                if ok then terrenoOriginal[prop] = { valor = actual } end
            end
            pcall(function() terrain[prop] = nuevo end)
        end
    elseif terrenoOriginal then
        for prop, dato in pairs(terrenoOriginal) do
            pcall(function() terrain[prop] = dato.valor end)
        end
        terrenoOriginal = nil
    end
end

-- Lista de opciones (nombre + funcion que recibe true / false)
opcionesRendimiento = {
    { nombre = "Gráficos mínimos", fn = setGraficosMinimos },
    { nombre = "Sin sombras", fn = setSinSombras },
    { nombre = "Sin efectos de luz", fn = optEfectos },
    { nombre = "Sin partículas", fn = optParticulas },
    { nombre = "Texturas simples", fn = function(value)
        optMateriales(value)
        optDecals(value)
    end },
    { nombre = "Terreno y agua simples", fn = setTerrenoSimple },
}

restaurarRendimiento = function()
    for _, op in ipairs(opcionesRendimiento) do
        pcall(op.fn, false)
    end
end

end
bloqueAislado()
end

--============================================================
-- AUTOCOMBATE: IA de combate sencilla contra NPC (jugadores no jugables)
-- Solo ataca NPC, nunca a otros jugadores.
--============================================================

local AutoCombate = {
    rango = 60,       -- rango de busqueda (studs), se cambia con la barrita
    seguir = true,    -- correr hacia el objetivo
    atacar = false,   -- combos: 3 M1 + una de las 4 habilidades
    porTecla = false, -- true: las habilidades se usan simulando las teclas 1-4
    dash = true,      -- usar el dash (en modo Naoya: solo esquivas laterales)
    naoya = true,     -- combos y reglas pensadas para Naoya (Head of the Hei)
    bloquear = true,  -- bloquear cuando el objetivo empieza un ataque
    usarR = true,     -- Naoya: R (Projection Sorcery) para cruzar la distancia
    elegido = nil,    -- objetivo elegido en la lista (Player o Humanoid); nil = automatico
}

do
local function bloqueAislado()
    local DISTANCIA_IDEAL = 4.5    -- distancia a la que "baila" alrededor del objetivo
    local DISTANCIA_MIN = 2.5      -- mas cerca que esto retrocede un poco
    local DISTANCIA_COMBATE = 8    -- desde aqui ya lanza combos
    local ESPERA_DASH_EVASIVO = 4  -- segundos minimos entre esquivas con dash
    local PROB_ESQUIVAR = 0.25     -- probabilidad de esquivar con dash lateral cuando el objetivo ataca
    local PROB_BLOQUEAR = 0.35     -- probabilidad de bloquear cuando el objetivo ataca
    local ESPERA_REACCION = 0.8    -- segundos minimos entre una reaccion y otra
    local TECLA_BLOQUEO = Enum.KeyCode.F  -- bloqueo del juego (se mantiene presionada un momento)
    local DURACION_BLOQUEO = 0.6   -- segundos que se mantiene el bloqueo
    -- Naoya (Head of the Hei): distancia maxima a la que conviene usar cada habilidad.
    -- Si una habilidad falla, la proyeccion se acumula en TI y quedas congelado un rato,
    -- asi que solo se usan cuando el objetivo esta al alcance.
    local ALCANCE_HABILIDAD = { [1] = 6.5, [2] = 6.5, [3] = 12, [4] = 8 }
    local TECLA_R = Enum.KeyCode.R          -- Projection Sorcery: cruza la distancia hasta un punto
    local TECLA_VENGANZA = Enum.KeyCode.G   -- activa Venganza cuando la barra esta llena
    local DISTANCIA_R = 24         -- usa R si el objetivo esta mas lejos que esto
    local ALCANCE_R = 48           -- R llega hasta unos 50 studs
    local ESPERA_R = 8             -- segundos minimos entre usos de R
    local VELOCIDAD_CORRER = 26    -- velocidad al ir hacia el objetivo
    local INTERVALO_M1 = 0.27      -- segundos entre cada M1 (un poco mas rapido)
    local PAUSA_COMBO = 0.5        -- pausa despues del combo
    local REVISION_ATACANTE = 10   -- cada cuantos segundos revisa si otro NPC lo ataca
    local RADIO_ATACANTE = 18      -- a que distancia busca NPC que lo ataquen
    local TECLA_CORRER = Enum.KeyCode.LeftShift -- sprint del juego (se mantiene presionada)
    local TECLA_DASH = Enum.KeyCode.Q           -- dash del juego
    local DISTANCIA_DASH = 22      -- fuera del modo Naoya: solo usa el dash si el objetivo esta MUY lejos
    local ESPERA_DASH = 2.5        -- segundos minimos entre dashes
    -- Cadenas: despues de la 4 sigue la 3, y despues de la 3 sigue la 2 (solo si estan listas)
    local SIGUIENTE_HABILIDAD = { [3] = 2, [4] = 3 }
    local TECLAS_HABILIDAD = {
        Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four,
    }

    -- Las animaciones de ataque usan prioridad "Action"; idle, caminar y saltar usan otras
    local PRIORIDADES_ATAQUE = {
        [Enum.AnimationPriority.Action] = true,
        [Enum.AnimationPriority.Action2] = true,
        [Enum.AnimationPriority.Action3] = true,
        [Enum.AnimationPriority.Action4] = true,
    }

    local activo = false
    local objetivo = nil           -- Humanoid del NPC marcado
    local npcs = setmetatable({}, { __mode = "k" })
    local habilidades = {}         -- herramientas (habilidades) en orden de aparicion
    local conexionNPC = nil
    local version = 0
    local acumulado = 0
    local tiempoRevision = 0
    local tiempoAtasco = 0
    local posAnterior = nil
    local enCombo = false
    local ultimaHabilidad = 0
    local ultimoEnvio = 0
    local huboEnvio = false
    local ultimoDano = 0
    local saludPrevia = nil
    local velocidadOriginal = nil
    local corriendoConShift = false
    local ultimoDash = 0
    local ultimoDashEvasivo = 0
    local ladoOrbita = 1           -- 1 = a su derecha, -1 = a su izquierda
    local proximoCambioLado = 0
    local proximoSalto = 0
    local empujeHasta = 0          -- mientras golpea, avanza hacia el objetivo
    local evadirHasta = 0          -- mientras esquiva, se mueve hacia un lado
    local ataquesVistos = setmetatable({}, { __mode = "k" })
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.RespectCanCollide = true
    local PathfindingService = game:GetService("PathfindingService")
    local ultimoR = 0
    local ultimaVenganza = 0
    local etiquetaVenganza = nil
    local ultimaBusquedaVenganza = 0
    local comboId = 0              -- identifica el combo en curso (para poder cancelarlo)
    local ultimoCombo = 0          -- ultimo combo elegido (para no repetirlo seguido)
    local bloqueandoHasta = 0
    local reaccionLibre = 0
    local rutaWaypoints = nil      -- camino calculado hacia el objetivo
    local rutaIndice = 1
    local rutaCalculando = false
    local ultimaRuta = 0
    local forzarRutaHasta = 0
    local avisado = false
    local programarRestauracion

    -- NPC = Humanoid que no es de ningun jugador (ni el mio)
    local function esNPC(humanoid)
        local modelo = humanoid.Parent
        if not modelo or not modelo:IsA("Model") then return false end
        if modelo == Player.Character then return false end
        if Players:GetPlayerFromCharacter(modelo) then return false end
        return true
    end

    local function registrar(inst)
        if inst:IsA("Humanoid") then
            npcs[inst] = true
        end
    end

    local function raizDe(humanoid)
        local modelo = humanoid.Parent
        if not modelo then return nil end
        return modelo:FindFirstChild("HumanoidRootPart")
            or modelo.PrimaryPart
            or modelo:FindFirstChildWhichIsA("BasePart")
    end

    -- Devuelve la raiz del NPC si sigue siendo un objetivo valido (vivo y dentro del rango)
    local function valido(humanoid, myRoot, margen)
        if not humanoid or humanoid.Parent == nil then return nil end
        if humanoid.Health <= 0 then return nil end
        if not esNPC(humanoid) then return nil end

        local root = raizDe(humanoid)
        if not root then return nil end
        if (root.Position - myRoot.Position).Magnitude > AutoCombate.rango * margen then return nil end

        return root
    end

    -- El NPC valido mas cercano
    local function elegir(myRoot)
        local mejor, mejorDistancia = nil, math.huge
        for humanoid in pairs(npcs) do
            local root = valido(humanoid, myRoot, 1)
            if root then
                local d = (root.Position - myRoot.Position).Magnitude
                if d < mejorDistancia then
                    mejor, mejorDistancia = humanoid, d
                end
            end
        end
        return mejor
    end

    -- NPC que me esta atacando: el que tiene una animacion de ataque mirandome.
    -- Si no se detecta ninguna pero me hicieron dano hace poco, el NPC mas cercano.
    local function buscarAtacante(myRoot)
        local porAnimacion, distanciaAnimacion = nil, math.huge
        local cercano, distanciaCercano = nil, math.huge

        for humanoid in pairs(npcs) do
            local root = valido(humanoid, myRoot, 1)
            if root then
                local offset = myRoot.Position - root.Position
                local distancia = offset.Magnitude

                if distancia <= RADIO_ATACANTE then
                    if distancia < distanciaCercano then
                        cercano, distanciaCercano = humanoid, distancia
                    end

                    local animator = humanoid:FindFirstChildOfClass("Animator")
                    if animator and distancia < distanciaAnimacion then
                        local mirandome = distancia < 0.1
                            or root.CFrame.LookVector:Dot(offset.Unit) > 0.2
                        if mirandome then
                            for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
                                if PRIORIDADES_ATAQUE[track.Priority] then
                                    porAnimacion, distanciaAnimacion = humanoid, distancia
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end

        if porAnimacion then return porAnimacion end
        if cercano and os.clock() - ultimoDano < REVISION_ATACANTE then return cercano end
        return nil
    end

    -- Registra los NPC que ya existen (por partes para no congelar el juego)
    local function escanearTodo()
        local n = 0
        for _, inst in ipairs(Workspace:GetDescendants()) do
            if destroyed then return end
            if inst:IsA("Humanoid") then registrar(inst) end
            n += 1
            if n % 400 == 0 then task.wait() end
        end
    end

    local function aviso(motivo)
        if avisado then return end
        avisado = true
        warn("[Maguie Hud] AutoCombate: " .. tostring(motivo))
    end

    -- Un clic o una tecla simulada hace que Roblox crea que usas mouse o teclado y oculte
    -- los controles tactiles: cuando pasa un momento sin envios se devuelve el modo tactil.
    programarRestauracion = function()
        huboEnvio = true
        ultimoEnvio = os.clock()
        task.delay(0.7, function()
            if os.clock() - ultimoEnvio >= 0.65 and restaurarModoTactil then
                restaurarModoTactil()
            end
        end)
    end

    -- Correr: mantiene presionado Shift (el sprint del juego) mientras haya objetivo.
    -- Si no se puede simular la tecla, sube la velocidad como respaldo.
    local function correr(humanoid, si)
        if VirtualInputManager then
            if si ~= corriendoConShift then
                local ok = pcall(function()
                    VirtualInputManager:SendKeyEvent(si, TECLA_CORRER, false, game)
                end)
                if ok then
                    corriendoConShift = si
                    programarRestauracion()
                end
            end
            return
        end

        if not humanoid then return end
        if si then
            if velocidadOriginal == nil then velocidadOriginal = humanoid.WalkSpeed end
            humanoid.WalkSpeed = math.max(velocidadOriginal, VELOCIDAD_CORRER)
        elseif velocidadOriginal ~= nil then
            humanoid.WalkSpeed = velocidadOriginal
            velocidadOriginal = nil
        end
    end


    -- M1: usa la herramienta equipada si hay una; si no, un clic en el centro de la pantalla
    local function golpear()
        local character = Player.Character
        local tool = character and character:FindFirstChildOfClass("Tool")
        if tool then
            pcall(function() tool:Activate() end)
            return
        end

        if not VirtualInputManager then
            aviso("VirtualInputManager no esta disponible")
            return
        end

        local camera = Workspace.CurrentCamera
        local x = camera and camera.ViewportSize.X / 2 or 400
        local y = camera and camera.ViewportSize.Y / 2 or 200

        local ok = pcall(function()
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
            VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
        end)
        if ok then programarRestauracion() end
    end

    local function enviarTecla(tecla)
        if not VirtualInputManager then
            aviso("VirtualInputManager no esta disponible")
            return
        end

        local ok = pcall(function()
            VirtualInputManager:SendKeyEvent(true, tecla, false, game)
        end)
        if not ok then return end

        task.wait(0.08)
        pcall(function()
            VirtualInputManager:SendKeyEvent(false, tecla, false, game)
        end)
        programarRestauracion()
    end

    -- Habilidades = herramientas del hotbar, en el orden en que aparecen
    local function registrarHerramienta(tool)
        if not tool:IsA("Tool") then return end
        for _, t in ipairs(habilidades) do
            if t == tool then return end
        end
        table.insert(habilidades, tool)
    end

    local function actualizarHabilidades()
        for i = #habilidades, 1, -1 do
            if habilidades[i].Parent == nil then table.remove(habilidades, i) end
        end

        local mochila = Player:FindFirstChildOfClass("Backpack")
        if mochila then
            for _, hijo in ipairs(mochila:GetChildren()) do registrarHerramienta(hijo) end
        end

        local character = Player.Character
        if character then
            for _, hijo in ipairs(character:GetChildren()) do registrarHerramienta(hijo) end
        end
    end

    -- Estado de cada habilidad: cuando se puede volver a intentar y cuanto tarda en recargar
    -- (la recarga se va aprendiendo sola de cuanto pasa entre un uso y el siguiente)
    local estadoHabilidad = {}
    for n = 1, 4 do
        estadoHabilidad[n] = { bloqueadaHasta = 0, ultimoExito = nil, recarga = 3 }
    end

    local function miAnimator()
        local character = Player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        return humanoid and humanoid:FindFirstChildOfClass("Animator")
    end

    local function pistasAccion(animator)
        local lista = {}
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            if PRIORIDADES_ATAQUE[track.Priority] then lista[track] = true end
        end
        return lista
    end

    -- Lista = no esta en espera y, si es una herramienta, esta habilitada
    local function habilidadLista(n, distancia)
        if os.clock() < estadoHabilidad[n].bloqueadaHasta then return false end
        -- Modo Naoya: solo si el objetivo esta al alcance (evita fallar y congelarse)
        if AutoCombate.naoya and distancia and distancia > ALCANCE_HABILIDAD[n] then return false end
        actualizarHabilidades()
        local tool = habilidades[n]
        if tool and not tool.Enabled then return false end
        return true
    end

    -- Usa la habilidad n (1-4): si son herramientas se equipan y activan sin simular teclado;
    -- si no hay herramientas (o se eligio "por tecla"), se simula la tecla n.
    -- Devuelve (true, animacion) si de verdad se uso.
    local function usarHabilidad(n)
        actualizarHabilidades()

        local character = Player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local animator = miAnimator()
        local antes = animator and pistasAccion(animator) or {}
        local tool = habilidades[n]
        local porHerramienta = tool and humanoid and not AutoCombate.porTecla

        if porHerramienta then
            pcall(function() humanoid:EquipTool(tool) end)
            task.wait(0.2)
            -- Si el juego ya la uso al equiparla, la herramienta vuelve sola a la mochila
            if tool.Parent == character then
                pcall(function() tool:Activate() end)
            end
        else
            enviarTecla(TECLAS_HABILIDAD[n])
        end

        -- Comprueba que se uso: empieza una animacion de accion nueva (o la herramienta se deshabilita)
        local nueva = nil
        if animator then
            local limite = os.clock() + 0.5
            repeat
                for track in pairs(pistasAccion(animator)) do
                    if not antes[track] then
                        nueva = track
                        break
                    end
                end
                if not nueva then task.wait(0.05) end
            until nueva or os.clock() >= limite
        end

        local exito = (animator == nil) or (nueva ~= nil) or (tool ~= nil and not tool.Enabled)

        if porHerramienta then
            task.wait(0.15)
            pcall(function() humanoid:UnequipTools() end)
        end

        local e = estadoHabilidad[n]
        local ahora = os.clock()

        if exito then
            if e.ultimoExito then
                local intervalo = ahora - e.ultimoExito
                if intervalo > 1 and intervalo < 90 then
                    e.recarga = math.max(1, intervalo - 0.5)
                end
            end
            e.ultimoExito = ahora
            e.bloqueadaHasta = ahora + e.recarga
            return true, nueva
        end

        -- No estaba lista: se vuelve a intentar mas tarde
        e.bloqueadaHasta = ahora + 1.5
        return false, nil
    end

    -- Espera a que termine la animacion de la habilidad (maximo 2.5 s)
    local function esperarFin(track)
        if typeof(track) ~= "Instance" then
            task.wait(0.5)
            return
        end
        local limite = os.clock() + 2.5
        while track.IsPlaying and os.clock() < limite and not destroyed and activo do
            task.wait(0.05)
        end
    end

    -- Distancia (studs) hasta el objetivo actual
    local function distanciaAlObjetivo()
        local character = Player.Character
        local myRoot = character and character:FindFirstChild("HumanoidRootPart")
        local root = objetivo and raizDe(objetivo)
        if not (myRoot and root) then return math.huge end
        return (root.Position - myRoot.Position).Magnitude
    end

    -- Combos de Naoya (Head of the Hei). Cada paso: {"M1", cantidad} o {"S", habilidad};
    -- habilidad 0 = una al azar entre las listas (con cadenas 4 -> 3 -> 2).
    -- Los pasos de habilidad que no estan listos (o estan fuera de alcance) se saltan.
    local COMBOS_NAOYA = {
        -- Apertura: Projection Breaker, 4 M1 para completar el Frame Freeze y remate
        { { "S", 1 }, { "M1", 4 }, { "S", 3 }, { "S", 2 } },
        -- Sangrado: Bleedout y luego Cursory Impact
        { { "M1", 3 }, { "S", 2 }, { "M1", 2 }, { "S", 4 } },
        -- Carga: Decisive Strike, M1 y remate
        { { "S", 3 }, { "M1", 3 }, { "S", 4 } },
        -- Cadena: 4 -> 3 -> 2
        { { "M1", 2 }, { "S", 4 }, { "S", 3 }, { "S", 2 } },
        -- Basico: 3 M1 y una habilidad al azar
        { { "M1", 3 }, { "S", 0 } },
    }
    local COMBO_BASICO = { { "M1", 3 }, { "S", 0 } }

    -- Elige un combo al azar, favoreciendo los que tienen mas habilidades listas
    local function elegirCombo(distancia)
        if not AutoCombate.naoya then return COMBO_BASICO end

        local pesos, total = {}, 0
        for i, combo in ipairs(COMBOS_NAOYA) do
            local peso = 1
            for _, paso in ipairs(combo) do
                if paso[1] == "S" and paso[2] ~= 0 and habilidadLista(paso[2], distancia) then
                    peso += 1.5
                end
            end
            local primero = combo[1]
            if primero[1] == "S" and primero[2] ~= 0 and habilidadLista(primero[2], distancia) then
                peso += 2 -- abrir con una habilidad lista es lo mejor
            end
            if i == ultimoCombo then peso = peso * 0.2 end -- evita repetir el mismo combo
            pesos[i] = peso
            total += peso
        end

        local tirada = math.random() * total
        for i, peso in ipairs(pesos) do
            tirada -= peso
            if tirada <= 0 then
                ultimoCombo = i
                return COMBOS_NAOYA[i]
            end
        end

        ultimoCombo = 1
        return COMBOS_NAOYA[1]
    end

    local function ejecutarCombo(miVersion)
        local function vigente()
            return not destroyed and activo and version == miVersion
        end

        -- Usa una habilidad y, si es la 4 o la 3, sigue la cadena 4 -> 3 -> 2 (si estan listas)
        local function usarConCadena(n)
            while n and vigente() do
                local exito, animacion = usarHabilidad(n)
                if not exito then break end

                esperarFin(animacion)

                local siguiente = SIGUIENTE_HABILIDAD[n]
                if siguiente and vigente() and habilidadLista(siguiente, distanciaAlObjetivo()) then
                    n = siguiente
                else
                    n = nil
                end
            end
        end

        local combo = elegirCombo(distanciaAlObjetivo())

        for _, paso in ipairs(combo) do
            if not vigente() then return end

            if paso[1] == "M1" then
                for _ = 1, paso[2] do
                    if not vigente() then return end
                    empujeHasta = os.clock() + INTERVALO_M1 + 0.15 -- avanza hacia el objetivo mientras golpea
                    golpear()
                    -- Pequena variacion de ritmo para que no se vea de robot
                    task.wait(INTERVALO_M1 + math.random() * 0.06 - 0.02)
                end
            else
                local n = paso[2]
                local distancia = distanciaAlObjetivo()

                if n == 0 then
                    local disponibles = {}
                    for i = 1, 4 do
                        if habilidadLista(i, distancia) then table.insert(disponibles, i) end
                    end
                    if #disponibles > 0 then
                        usarConCadena(disponibles[math.random(1, #disponibles)])
                    end
                elseif habilidadLista(n, distancia) then
                    local exito, animacion = usarHabilidad(n)
                    if exito then esperarFin(animacion) end
                end
            end
        end

        if vigente() then task.wait(PAUSA_COMBO + math.random() * 0.3) end
    end

    local function soltar()
        local character = Player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")

        correr(humanoid, false)
        if humanoid and not lockActivo then humanoid.AutoRotate = true end
        if humanoid and root then
            pcall(function() humanoid:MoveTo(root.Position) end)
        end

        objetivo = nil
        posAnterior = nil
        tiempoAtasco = 0
        rutaWaypoints = nil
    end

    -- Detecta cuando el objetivo EMPIEZA un ataque dirigido hacia mi
    local function objetivoAtaca(humanoid, root, myRoot)
        local animator = humanoid:FindFirstChildOfClass("Animator")
        if not animator then return false end

        local offset = myRoot.Position - root.Position
        local distancia = offset.Magnitude
        if distancia > 14 then return false end
        if distancia > 0.1 and root.CFrame.LookVector:Dot(offset.Unit) < 0.1 then return false end

        local nuevo = false
        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
            if PRIORIDADES_ATAQUE[track.Priority] then
                local anterior = ataquesVistos[track]
                local posicion = track.TimePosition
                ataquesVistos[track] = posicion
                if (anterior == nil or posicion < anterior) and posicion < 0.35 then
                    nuevo = true
                end
            end
        end
        return nuevo
    end

    -- Venganza (awakening de Naoya): el juego muestra "Presiona G para activar" con la barra llena
    local function textoVenganza(texto)
        local t = string.lower(texto or "")
        return string.find(t, "presiona g", 1, true) ~= nil
            or string.find(t, "press g", 1, true) ~= nil
    end

    local function venganzaLista()
        local ahora = os.clock()

        if (not etiquetaVenganza or not etiquetaVenganza.Parent)
            and ahora - ultimaBusquedaVenganza >= 2 then
            ultimaBusquedaVenganza = ahora
            etiquetaVenganza = nil
            local pgui = Player:FindFirstChildOfClass("PlayerGui")
            if pgui then
                for _, d in ipairs(pgui:GetDescendants()) do
                    if (d:IsA("TextLabel") or d:IsA("TextButton"))
                        and not d:IsDescendantOf(Gui)
                        and textoVenganza(d.Text) then
                        etiquetaVenganza = d
                        break
                    end
                end
            end
        end

        local etiqueta = etiquetaVenganza
        if not etiqueta or not etiqueta.Parent then return false end
        if not textoVenganza(etiqueta.Text) then return false end

        local obj = etiqueta
        while obj and obj:IsA("GuiObject") do
            if not obj.Visible then return false end
            obj = obj.Parent
        end
        return true
    end

    -- Apunta la camara al objetivo unos instantes (para que la R de Naoya cruce hacia el)
    local function apuntarCamara(duracion)
        if lockActivo then return end -- el Auto Lock ya esta apuntando
        local nombre = "MaguieHud_AutoCombateApuntar"
        local fin = os.clock() + duracion

        pcall(function() RunService:UnbindFromRenderStep(nombre) end)
        RunService:BindToRenderStep(nombre, Enum.RenderPriority.Camera.Value + 1, function()
            local camera = Workspace.CurrentCamera
            local raiz = objetivo and raizDe(objetivo)
            if destroyed or not camera or not raiz or os.clock() > fin then
                RunService:UnbindFromRenderStep(nombre)
                return
            end
            camera.CFrame = CFrame.lookAt(camera.CFrame.Position, raiz.Position)
        end)
    end

    -- Esquiva hacia un LADO (nunca hacia atras): primero se mueve de lado y luego el dash
    local function esquivarLateral(ahora)
        ladoOrbita = (math.random() < 0.5) and 1 or -1
        proximoCambioLado = ahora + 1.2
        evadirHasta = ahora + 0.4
        if AutoCombate.dash then
            task.spawn(function()
                task.wait(0.06)
                enviarTecla(TECLA_DASH)
            end)
        end
    end

    -- CAMINO: pide la mejor ruta al objetivo para rodear estructuras sin atorarse
    local function pedirRuta(inicio, destino)
        if rutaCalculando then return end
        rutaCalculando = true
        ultimaRuta = os.clock()

        task.spawn(function()
            local path = PathfindingService:CreatePath({
                AgentRadius = 2.5,
                AgentHeight = 5.5,
                AgentCanJump = true,
                WaypointSpacing = 5,
            })
            local ok = pcall(function() path:ComputeAsync(inicio, destino) end)
            rutaCalculando = false

            if destroyed or not activo then return end
            if ok and path.Status == Enum.PathStatus.Success then
                rutaWaypoints = path:GetWaypoints()
                rutaIndice = 2 -- el primero es el punto de salida
            else
                rutaWaypoints = nil
            end
        end)
    end

    -- Direccion hacia el siguiente punto del camino (nil si no hay camino)
    local function seguirRuta(myRoot, myHumanoid)
        if not rutaWaypoints then return nil end

        local piesY = myRoot.Position.Y - (myHumanoid.HipHeight + myRoot.Size.Y / 2)
        local punto = rutaWaypoints[rutaIndice]

        while punto do
            local plano = Vector3.new(punto.Position.X - myRoot.Position.X, 0, punto.Position.Z - myRoot.Position.Z)
            if plano.Magnitude < 3 then
                if punto.Action == Enum.PathWaypointAction.Jump then myHumanoid.Jump = true end
                rutaIndice += 1
                punto = rutaWaypoints[rutaIndice]
            else
                if punto.Position.Y - piesY > 2.2 then myHumanoid.Jump = true end
                return plano.Unit
            end
        end

        rutaWaypoints = nil -- llego al final del camino
        return nil
    end

    local function hayLineaDeVista(myRoot, root)
        local desde = myRoot.Position
        if Workspace:Raycast(desde, root.Position - desde, rayParams) then return false end

        local bajo = Vector3.new(0, 1.5, 0)
        if Workspace:Raycast(desde - bajo, (root.Position - bajo) - (desde - bajo), rayParams) then
            return false
        end
        return true
    end

    local function libre(origen, direccion)
        return Workspace:Raycast(origen, direccion * 3.5, rayParams) == nil
    end

    -- Cancela el combo en curso (sus pasos dejan de ser vigentes)
    local function cancelarCombo()
        version += 1
        comboId += 1
        enCombo = false
    end

    -- Bloquea manteniendo la tecla de bloqueo un momento
    local function bloquear()
        local ahora = os.clock()
        if ahora < bloqueandoHasta + 0.2 then return end
        if not VirtualInputManager then
            aviso("VirtualInputManager no esta disponible")
            return
        end

        bloqueandoHasta = ahora + DURACION_BLOQUEO

        task.spawn(function()
            local ok = pcall(function()
                VirtualInputManager:SendKeyEvent(true, TECLA_BLOQUEO, false, game)
            end)
            if not ok then return end
            programarRestauracion()

            task.wait(DURACION_BLOQUEO)

            pcall(function()
                VirtualInputManager:SendKeyEvent(false, TECLA_BLOQUEO, false, game)
            end)
            programarRestauracion()
        end)
    end

    -- El Humanoid del objetivo elegido en la lista (jugador o NPC); nil si ya no existe
    local function humanoideDeElegido()
        local elegido = AutoCombate.elegido
        if not elegido then return nil, false end

        if elegido:IsA("Player") then
            if elegido.Parent ~= Players then
                AutoCombate.elegido = nil
                return nil, false
            end
            local ch = elegido.Character
            return ch and ch:FindFirstChildOfClass("Humanoid"), true
        end

        if elegido:IsA("Humanoid") then
            if elegido.Parent == nil then
                AutoCombate.elegido = nil
                return nil, false
            end
            return elegido, true
        end

        AutoCombate.elegido = nil
        return nil, false
    end

    -- Decisiones de la IA (10 veces por segundo): objetivo, R, venganza, esquiva y combos
    local function decidir(myRoot, myHumanoid)
        local root
        local humanoideFijo, fijo = humanoideDeElegido()

        if fijo then
            -- Objetivo elegido en la lista: se persigue sin importar el rango
            if humanoideFijo and humanoideFijo.Health > 0 and humanoideFijo.Parent then
                objetivo = humanoideFijo
                root = raizDe(humanoideFijo)
            else
                objetivo = nil -- murio o esta reapareciendo: espera, no cambia de objetivo
            end
        else
            root = valido(objetivo, myRoot, 1.2)

            if not root then
                objetivo = elegir(myRoot)
                root = objetivo and valido(objetivo, myRoot, 1)
            end

            -- Cada 10 segundos revisa si otro NPC lo esta atacando y cambia de objetivo
            tiempoRevision += 0.1
            if tiempoRevision >= REVISION_ATACANTE then
                tiempoRevision = 0
                local atacante = buscarAtacante(myRoot)
                if atacante and atacante ~= objetivo then
                    objetivo = atacante
                    root = valido(objetivo, myRoot, 1) or root
                end
            end
        end

        if not root then
            -- Sin objetivo: se detiene y el personaje vuelve a girar normal
            objetivo = nil
            posAnterior = nil
            tiempoAtasco = 0
            rutaWaypoints = nil
            correr(myHumanoid, false)
            if not lockActivo then myHumanoid.AutoRotate = true end
            return
        end

        local ahora = os.clock()
        local distancia = (root.Position - myRoot.Position).Magnitude

        -- Siempre corriendo mientras haya objetivo
        if AutoCombate.seguir then correr(myHumanoid, true) end

        -- Venganza: se activa con G cuando la barra esta llena
        if AutoCombate.naoya and distancia < 30 and ahora - ultimaVenganza >= 4 and venganzaLista() then
            ultimaVenganza = ahora
            task.spawn(enviarTecla, TECLA_VENGANZA)
        end

        if AutoCombate.seguir then
            if AutoCombate.naoya then
                -- Naoya: el dash frontal es lateral, asi que para acercarse usa R (Projection Sorcery)
                if AutoCombate.usarR and distancia > DISTANCIA_R and distancia < ALCANCE_R
                    and ahora - ultimoR >= ESPERA_R then
                    ultimoR = ahora
                    task.spawn(function()
                        apuntarCamara(0.6)
                        task.wait(0.12)
                        enviarTecla(TECLA_R)
                    end)
                end
            elseif AutoCombate.dash and distancia > DISTANCIA_DASH and ahora - ultimoDash >= ESPERA_DASH then
                -- Otros personajes: dash hacia adelante para acercarse
                ultimoDash = ahora
                task.spawn(enviarTecla, TECLA_DASH)
            end
        end

        -- Reaccion cuando el objetivo EMPIEZA un ataque hacia mi: bloquear, esquivar con un dash
        -- lateral o ignorarlo y seguir atacando. Con poca vida se defiende mas.
        if AutoCombate.seguir and ahora >= reaccionLibre and distancia <= 12
            and objetivoAtaca(objetivo, root, myRoot) then
            reaccionLibre = ahora + ESPERA_REACCION

            local saludBaja = myHumanoid.Health < myHumanoid.MaxHealth * 0.35
            local pBloquear = saludBaja and 0.55 or PROB_BLOQUEAR
            local pEsquivar = saludBaja and 0.35 or PROB_ESQUIVAR
            local tirada = math.random()

            if tirada < pBloquear then
                -- No interrumpe un combo a medias, salvo que tenga poca vida
                if AutoCombate.bloquear and (not enCombo or saludBaja) then
                    cancelarCombo()
                    bloquear()
                end
            elseif tirada < pBloquear + pEsquivar then
                if AutoCombate.dash and not enCombo and ahora - ultimoDashEvasivo >= ESPERA_DASH_EVASIVO then
                    ultimoDashEvasivo = ahora
                    esquivarLateral(ahora)
                end
            end
        end

        -- Combo cuando esta a rango (y no esta bloqueando)
        if AutoCombate.atacar and not enCombo
            and ahora >= bloqueandoHasta + 0.1
            and distancia <= DISTANCIA_COMBATE then
            enCombo = true
            local miVersion = version
            comboId += 1
            local miId = comboId
            task.spawn(function()
                ejecutarCombo(miVersion)
                if comboId == miId then enCombo = false end
            end)
        end
    end

    -- Movimiento fluido, cada cuadro: carrera con camino inteligente, orbita al pelear,
    -- esquiva lateral, saltos y direccion libre de estructuras
    local function mover(character, myRoot, myHumanoid, root, modeloObjetivo, dt)
        local ahora = os.clock()

        local haciaVec = Vector3.new(root.Position.X - myRoot.Position.X, 0, root.Position.Z - myRoot.Position.Z)
        local distancia = haciaVec.Magnitude
        if distancia < 0.1 then return end

        local adelante = haciaVec.Unit
        local derecha = Vector3.new(-adelante.Z, 0, adelante.X)

        rayParams.FilterDescendantsInstances = { character, modeloObjetivo }

        -- Mientras bloquea se queda quieto mirando al objetivo
        if ahora < bloqueandoHasta then
            myHumanoid:Move(Vector3.zero, false)
            return
        end

        -- Cambia de lado de forma impredecible
        if ahora >= proximoCambioLado then
            ladoOrbita = -ladoOrbita
            proximoCambioLado = ahora + 0.8 + math.random() * 1.6
        end

        local evadiendo = ahora < evadirHasta
        local dir = nil

        -- Camino: si hay una estructura en medio (o se atoro), sigue la mejor ruta
        local usarRuta = false
        if not evadiendo then
            usarRuta = ahora < forzarRutaHasta or (distancia > 7 and not hayLineaDeVista(myRoot, root))
        end

        if usarRuta then
            if not rutaCalculando and (rutaWaypoints == nil or ahora - ultimaRuta > 0.9) then
                pedirRuta(myRoot.Position, root.Position)
            end
            dir = seguirRuta(myRoot, myHumanoid) or adelante
        else
            rutaWaypoints = nil
        end

        if not dir then
            if evadiendo then
                dir = derecha * ladoOrbita -- esquiva de lado, nunca hacia atras
            elseif distancia > DISTANCIA_COMBATE + 2 then
                -- Lejos: carrera directa con un pequeno zigzag
                dir = adelante + derecha * math.sin(ahora * 4) * 0.2
            elseif ahora < empujeHasta and distancia > DISTANCIA_MIN + 0.5 then
                -- Mientras golpea, se pega al objetivo
                dir = adelante + derecha * ladoOrbita * 0.25
            else
                -- Pelea: orbita al objetivo manteniendo la distancia ideal
                local ajuste = math.clamp((distancia - DISTANCIA_IDEAL) / DISTANCIA_IDEAL, -0.7, 0.7)
                dir = derecha * ladoOrbita * 0.9 + adelante * ajuste
                if distancia < DISTANCIA_MIN then dir = dir - adelante * 0.8 end
            end
        end

        if dir.Magnitude < 0.05 then dir = adelante end
        dir = dir.Unit

        -- Evita estructuras: si algo bloquea el paso, busca una direccion libre y salta
        local rodilla = myRoot.Position - Vector3.new(0, 1.5, 0)
        if not libre(rodilla, dir) then
            local elegida = nil
            for _, grados in ipairs({ 40, -40, 80, -80, 120, -120 }) do
                local candidata = CFrame.Angles(0, math.rad(grados), 0):VectorToWorldSpace(dir)
                if libre(rodilla, candidata) then
                    elegida = candidata
                    break
                end
            end

            if elegida then
                dir = elegida
            else
                ladoOrbita = -ladoOrbita
            end

            if ahora >= proximoSalto then
                myHumanoid.Jump = true
                proximoSalto = ahora + 0.7
            end
        end

        -- Saltos ocasionales mientras pelea
        if distancia < DISTANCIA_COMBATE + 3 and ahora >= proximoSalto then
            myHumanoid.Jump = true
            proximoSalto = ahora + 1.5 + math.random() * 3
        end

        -- Si casi no avanza estando lejos: salta, cambia de lado y fuerza el camino inteligente
        tiempoAtasco += dt
        if tiempoAtasco >= 0.8 then
            tiempoAtasco = 0
            if posAnterior and distancia > DISTANCIA_COMBATE
                and (myRoot.Position - posAnterior).Magnitude < 0.8 then
                myHumanoid.Jump = true
                ladoOrbita = -ladoOrbita
                rutaWaypoints = nil
                forzarRutaHasta = ahora + 3
            end
            posAnterior = myRoot.Position
        end

        -- Movimiento directo (no se usa MoveTo: es tosco y se corta solo)
        myHumanoid:Move(dir, false)
    end

    -- Se ejecuta DESPUES de los controles de Roblox para que nuestro movimiento no se cancele
    RunService:BindToRenderStep("MaguieHud_AutoCombate", Enum.RenderPriority.Input.Value + 2, function(dt)
        if destroyed or not activo then return end

        local character = Player.Character
        local myRoot = character and character:FindFirstChild("HumanoidRootPart")
        local myHumanoid = character and character:FindFirstChildOfClass("Humanoid")

        if not (myRoot and myHumanoid and myHumanoid.Health > 0) then
            objetivo = nil
            velocidadOriginal = nil
            saludPrevia = nil
            rutaWaypoints = nil
            correr(nil, false)
            return
        end

        -- Registro de dano recibido (ayuda a detectar quien me ataca)
        if saludPrevia and myHumanoid.Health < saludPrevia - 0.5 then
            ultimoDano = os.clock()
        end
        saludPrevia = myHumanoid.Health

        acumulado += dt
        if acumulado >= 0.1 then
            acumulado = 0
            decidir(myRoot, myHumanoid)
        end

        if objetivo then
            local root = raizDe(objetivo)
            if root then
                if AutoCombate.seguir then
                    mover(character, myRoot, myHumanoid, root, objetivo.Parent, dt)
                end

                -- Giro suave hacia el objetivo (si el Auto Lock esta activo, el se encarga del giro)
                if not lockActivo then
                    myHumanoid.AutoRotate = false
                    if not myHumanoid.Sit then
                        local punto = Vector3.new(root.Position.X, myRoot.Position.Y, root.Position.Z)
                        if (punto - myRoot.Position).Magnitude > 0.1 then
                            local giro = CFrame.lookAt(myRoot.Position, punto)
                            myRoot.CFrame = myRoot.CFrame:Lerp(giro, 1 - math.exp(-22 * dt))
                        end
                    end
                end
            end
        end
    end)

    AutoCombate.activar = function(value)
        version += 1
        activo = value

        if value then
            tiempoRevision = 0
        else
            enCombo = false
            soltar()

            -- Devuelve el modo tactil (joystick y botones) si se envio algun clic o tecla
            if huboEnvio and restaurarModoTactil then
                huboEnvio = false
                task.delay(0.2, restaurarModoTactil)
            end
        end
    end

    AutoCombate.limpiar = function()
        activo = false
        pcall(function() RunService:UnbindFromRenderStep("MaguieHud_AutoCombate") end)
        pcall(function() RunService:UnbindFromRenderStep("MaguieHud_AutoCombateApuntar") end)
        pcall(soltar)
    end

    -- Lista para elegir objetivo: jugadores primero y luego los NPC mas cercanos
    AutoCombate.entradas = function()
        local lista = {}
        local character = Player.Character
        local myRoot = character and character:FindFirstChild("HumanoidRootPart")

        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= Player then
                local ch = plr.Character
                local r = ch and ch:FindFirstChild("HumanoidRootPart")
                local d = (r and myRoot) and (r.Position - myRoot.Position).Magnitude or math.huge
                table.insert(lista, { id = plr, texto = "JUGADOR · " .. plr.DisplayName, distancia = d, grupo = 1 })
            end
        end

        local cercanos = {}
        for humanoid in pairs(npcs) do
            if humanoid.Parent and humanoid.Health > 0 and esNPC(humanoid) then
                local r = raizDe(humanoid)
                if r and myRoot then
                    table.insert(cercanos, {
                        id = humanoid,
                        nombre = humanoid.Parent.Name,
                        distancia = (r.Position - myRoot.Position).Magnitude,
                    })
                end
            end
        end
        table.sort(cercanos, function(x, y) return x.distancia < y.distancia end)

        for i = 1, math.min(#cercanos, 20) do
            local e = cercanos[i]
            table.insert(lista, {
                id = e.id,
                texto = "NPC · " .. e.nombre .. " · " .. math.floor(e.distancia) .. "m",
                distancia = e.distancia,
                grupo = 2,
            })
        end

        table.sort(lista, function(x, y)
            if x.grupo ~= y.grupo then return x.grupo < y.grupo end
            return x.distancia < y.distancia
        end)

        return lista
    end

    -- Registro de NPC siempre al dia (lo usan la lista y el AutoCombate)
    connect(Workspace.DescendantAdded, registrar)
    task.spawn(escanearTodo)
end
bloqueAislado()
end

--============================================================
-- CONTROLES EXTRA: barrita (slider) reutilizable
--============================================================

-- Barrita (slider) arrastrable
local function slider(parent, titulo, minimo, maximo, inicial, callback)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, -5, 0, 66)
    card.BackgroundColor3 = ROW
    ordenar(parent, card)
    card.Parent = parent
    corner(card, 8)

    local t = label(card, titulo, UDim2.new(1, -90, 0, 22), UDim2.fromOffset(12, 6), WHITE)
    t.TextSize = 11

    local valorLabel = label(card, tostring(inicial), UDim2.fromOffset(60, 22), UDim2.new(1, -72, 0, 6), ACCENT)
    valorLabel.Font = Enum.Font.GothamBold
    valorLabel.TextSize = 13
    valorLabel.TextXAlignment = Enum.TextXAlignment.Right

    -- Zona de toque amplia (30 px) para que sea facil de usar con el dedo
    local zona = Instance.new("TextButton")
    zona.Position = UDim2.fromOffset(12, 30)
    zona.Size = UDim2.new(1, -24, 0, 30)
    zona.BackgroundTransparency = 1
    zona.Text = ""
    zona.AutoButtonColor = false
    zona.Parent = card

    local pista = Instance.new("Frame")
    pista.AnchorPoint = Vector2.new(0, 0.5)
    pista.Position = UDim2.new(0, 0, 0.5, 0)
    pista.Size = UDim2.new(1, 0, 0, 8)
    pista.BackgroundColor3 = BTN
    pista.BorderSizePixel = 0
    pista.Parent = zona
    corner(pista, 4)

    local relleno = Instance.new("Frame")
    relleno.Size = UDim2.new(0, 0, 1, 0)
    relleno.BackgroundColor3 = ACCENT
    relleno.BorderSizePixel = 0
    relleno.Parent = pista
    corner(relleno, 4)

    local perilla = Instance.new("Frame")
    perilla.AnchorPoint = Vector2.new(0.5, 0.5)
    perilla.Size = UDim2.fromOffset(20, 20)
    perilla.BackgroundColor3 = WHITE
    perilla.BorderSizePixel = 0
    perilla.ZIndex = 2
    perilla.Parent = pista
    corner(perilla, 10)

    local valor = inicial

    local function pintar(v)
        local ratio = (v - minimo) / (maximo - minimo)
        relleno.Size = UDim2.new(ratio, 0, 1, 0)
        perilla.Position = UDim2.new(ratio, 0, 0.5, 0)
        valorLabel.Text = tostring(v)
    end

    local function desdeX(x)
        local ancho = math.max(pista.AbsoluteSize.X, 1)
        local ratio = math.clamp((x - pista.AbsolutePosition.X) / ancho, 0, 1)
        local v = math.floor(minimo + ratio * (maximo - minimo) + 0.5)
        if v ~= valor then
            valor = v
            pintar(v)
            callback(v)
        end
    end

    local arrastrando = false

    zona.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            arrastrando = true
            -- Mientras se arrastra la barrita, la pagina no se desplaza
            if parent:IsA("ScrollingFrame") then parent.ScrollingEnabled = false end
            desdeX(input.Position.X)
        end
    end)

    connect(UserInputService.InputChanged, function(input)
        if arrastrando and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            desdeX(input.Position.X)
        end
    end)

    connect(UserInputService.InputEnded, function(input)
        if arrastrando and (input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch) then
            arrastrando = false
            if parent:IsA("ScrollingFrame") then parent.ScrollingEnabled = true end
        end
    end)

    pintar(valor)
    return card
end

-- Lista desplazable para elegir una opcion (por ejemplo, a quien atacar)
local function listaSeleccion(parent, titulo, obtenerEntradas, obtenerElegido, alElegir)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, -5, 0, 190)
    card.BackgroundColor3 = ROW
    ordenar(parent, card)
    card.Parent = parent
    corner(card, 8)

    local t = label(card, titulo, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 6), WHITE)
    t.Font = Enum.Font.GothamBold
    t.TextSize = 11

    local scroll = Instance.new("ScrollingFrame")
    scroll.Position = UDim2.fromOffset(8, 32)
    scroll.Size = UDim2.new(1, -16, 1, -40)
    scroll.BackgroundColor3 = BAR
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = ACCENT
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = card
    corner(scroll, 6)

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 4)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll

    local relleno = Instance.new("UIPadding")
    relleno.PaddingTop = UDim.new(0, 4)
    relleno.PaddingLeft = UDim.new(0, 4)
    relleno.PaddingBottom = UDim.new(0, 4)
    relleno.Parent = scroll

    local botones = {} -- [id] = TextButton
    local refrescar

    refrescar = function()
        local entradas = obtenerEntradas()
        local elegido = obtenerElegido()
        local vistos = {}

        for i, e in ipairs(entradas) do
            vistos[e.id] = true

            local boton = botones[e.id]
            if not boton then
                boton = Instance.new("TextButton")
                boton.Size = UDim2.new(1, -12, 0, 28)
                boton.BackgroundColor3 = BTN
                boton.AutoButtonColor = false
                boton.Font = Enum.Font.Gotham
                boton.TextSize = 12
                boton.TextXAlignment = Enum.TextXAlignment.Left
                boton.TextTruncate = Enum.TextTruncate.AtEnd
                boton.Parent = scroll
                corner(boton, 6)
                botones[e.id] = boton

                boton.Activated:Connect(function()
                    if e.id == "auto" then
                        alElegir(nil)
                    else
                        alElegir(e.id)
                    end
                    refrescar()
                end)
            end

            local seleccionado = (elegido == nil and e.id == "auto") or (elegido ~= nil and elegido == e.id)
            boton.Text = "  " .. e.texto
            boton.LayoutOrder = i
            boton.BackgroundColor3 = seleccionado and SELECTED or BTN
            boton.TextColor3 = seleccionado and ACCENT or WHITE
        end

        -- Quita lo que ya no existe (jugadores que se fueron, NPC muertos)
        for id, boton in pairs(botones) do
            if not vistos[id] then
                boton:Destroy()
                botones[id] = nil
            end
        end
    end

    refrescar()

    task.spawn(function()
        while card.Parent and not destroyed do
            task.wait(1.5)
            if parent.Visible then refrescar() end
        end
    end)

    return card
end

--============================================================
-- CONSTRUCTOR DE SECCIONES
-- Si algo falla dentro de una seccion, se muestra el error en
-- esa pagina (y en la consola) en vez de dejarla en blanco.
--============================================================

local function construir(nombre, fn)
    local page = Paginas[nombre]
    if not page then
        warn("[Maguie Hud] No existe la seccion: " .. tostring(nombre))
        return
    end
    local ok, err = pcall(fn, page)
    if not ok then
        warn("[Maguie Hud] Error en la seccion " .. nombre .. ": " .. tostring(err))
        local l = texto(page, "Error en esta seccion: " .. tostring(err), Color3.fromRGB(255, 110, 110))
        l.Size = UDim2.new(1, -5, 0, 70)
        l.TextWrapped = true
        l.TextYAlignment = Enum.TextYAlignment.Top
    end
end

--============================================================
-- SECCION 1: ESP (un solo switch para amigos y enemigos)
--============================================================

local setESP

construir(S_ESP, function(p)
    section(p, "ESP")

    setESP = select(2, toggle(p, "ESP", false, function(value)
        Config.ESP = value
        if value then scanPlayers() else clearAll() end
    end))

    toggle(p, "Mostrar nombres", true, function(value)
        Config.Names = value
    end)

    -- Alcance
    section(p, "ALCANCE")

    local distanceLabel = texto(p, "Distancia máxima: " .. Config.MaxDistance, WHITE)

    local distanceRow = Instance.new("Frame")
    distanceRow.Size = UDim2.new(1, -5, 0, 35)
    distanceRow.BackgroundTransparency = 1
    ordenar(p, distanceRow)
    distanceRow.Parent = p

    local function distanceButton(title, x, callback)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0.5, -4, 1, 0)
        b.Position = UDim2.new(x, 0, 0, 0)
        b.BackgroundColor3 = ROW
        b.Text = title
        b.TextColor3 = ACCENT
        b.Font = Enum.Font.GothamBold
        b.TextSize = 12
        b.Parent = distanceRow
        corner(b, 6)
        b.Activated:Connect(callback)
    end

    distanceButton("- 500", 0, function()
        Config.MaxDistance = math.max(100, Config.MaxDistance - 500)
        distanceLabel.Text = "Distancia máxima: " .. Config.MaxDistance
    end)

    distanceButton("+ 500", 0.5, function()
        Config.MaxDistance = math.min(10000, Config.MaxDistance + 500)
        distanceLabel.Text = "Distancia máxima: " .. Config.MaxDistance
    end)

    -- Colores (paleta: toca el color que quieras)
    section(p, "COLORES")

    paleta(p, "Color de amigos", Config.AllyColor, function(color)
        Config.AllyColor = color
    end)

    paleta(p, "Color de enemigos", Config.EnemyColor, function(color)
        Config.EnemyColor = color
    end)

    -- Mantenimiento del ESP
    section(p, "MANTENIMIENTO")

    action(p, "DESACTIVAR ESP", Color3.fromRGB(135, 45, 45), function()
        if setESP then setESP(false) end
    end)

    action(p, "RESTAURAR ESP ACTIVADO", Color3.fromRGB(40, 105, 75), function()
        if Config.ESP then
            clearAll()
            scanPlayers()
        end
    end)
end)

--============================================================
-- SECCION 2: OBSERVAR (spectate)
--============================================================

construir(S_OBSERVAR, function(p)
    section(p, "MODO ESPECTADOR")

    toggle(p, "Spectate", false, function(value)
        specEnabled = value
        SpectatePanel.Visible = value
        if value then
            createSelfMarker()
            chooseRandomPlayer()
        else
            removeSelfMarker()
            resetCamera()
        end
    end)

end)

--============================================================
-- SECCION 4: RENDIMIENTO
--============================================================

construir(S_RENDIMIENTO, function(p)
    section(p, "RENDIMIENTO")

    local setters = {}

    for _, op in ipairs(opcionesRendimiento) do
        local set = select(2, toggle(p, op.nombre, false, function(value)
            pcall(op.fn, value)
        end))
        table.insert(setters, set)
    end

    action(p, "ACTIVAR TODO", Color3.fromRGB(40, 105, 75), function()
        for _, set in ipairs(setters) do set(true) end
    end)

    action(p, "RESTAURAR TODO", Color3.fromRGB(135, 45, 45), function()
        for _, set in ipairs(setters) do set(false) end
    end)
end)

--============================================================
-- SECCION 5: AUTOCOMBATE
--============================================================

construir(S_AUTOCOMBATE, function(p)
    section(p, "AUTOCOMBATE")

    toggle(p, "Auto combate", false, function(value)
        AutoCombate.activar(value)
    end)

    toggle(p, "Seguir objetivo", true, function(value)
        AutoCombate.seguir = value
    end)

    toggle(p, "Combos", false, function(value)
        AutoCombate.atacar = value
    end)

    toggle(p, "Bloquear", true, function(value)
        AutoCombate.bloquear = value
    end)

    toggle(p, "Modo Naoya", true, function(value)
        AutoCombate.naoya = value
    end)

    toggle(p, "R para acercarse", true, function(value)
        AutoCombate.usarR = value
    end)

    toggle(p, "Usar dash", true, function(value)
        AutoCombate.dash = value
    end)

    toggle(p, "Habilidades por tecla", false, function(value)
        AutoCombate.porTecla = value
    end)

    slider(p, "Rango", 10, 150, AutoCombate.rango, function(valor)
        AutoCombate.rango = valor
    end)

    -- Objetivo: automatico (NPC mas cercano) o uno elegido de la lista
    section(p, "OBJETIVO")

    listaSeleccion(p, "Jugadores y NPC",
        function()
            local entradas = AutoCombate.entradas()
            table.insert(entradas, 1, { id = "auto", texto = "AUTOMÁTICO" })
            return entradas
        end,
        function() return AutoCombate.elegido end,
        function(id) AutoCombate.elegido = id end)
end)

--============================================================
-- SECCIONES 6 A 9: vacias, listas para nuevas mecanicas
--============================================================

for i = 6, 9 do
    construir("SECCION " .. i, function(p)
        section(p, "SECCION " .. i)
    end)
end

--============================================================
-- SECCION 3: BOTONES (Lock y Ulti boton)
--============================================================

construir(S_BOTONES, function(p)
    section(p, "AUTO LOCK")

    setLockSwitch = select(2, toggle(p, "Lock", false, aplicarLock))

    toggle(p, "Botón Lock", true, function(value)
        lockHolder.Visible = value
    end)

    toggle(p, "Mover botón", true, function(value)
        posicionBloqueada = not value
    end)

    toggle(p, "Cambiar lado", false, function(value)
        lockLadoMeta = value and -1 or 1
    end)

    toggle(p, "Primera persona", false, function(value)
        lockOpcionPrimera = value
    end)

    toggle(p, "Auto buscar", true, function(value)
        lockAutoBuscar = value
    end)

    slider(p, "Rango", 10, 150, lockRango, function(valor)
        lockRango = valor
    end)

    -- Si el Lock falla, aqui aparece el error (oculto mientras todo va bien)
    lockErrorLabel = texto(p, "", Color3.fromRGB(255, 110, 110))
    lockErrorLabel.Size = UDim2.new(1, -5, 0, 54)
    lockErrorLabel.TextWrapped = true
    lockErrorLabel.TextYAlignment = Enum.TextYAlignment.Top
    lockErrorLabel.Visible = false

    -- Ulti boton
    section(p, "ULTI BOTÓN")

    toggle(p, "Botón Ulti", true, function(value)
        ultiHolder.Visible = value
    end)

    toggle(p, "Mover botón", true, function(value)
        ultiPosicionBloqueada = not value
    end)

    toggle(p, "Modo directo", false, function(value)
        ultiModoDirecto = value
    end)
end)

--============================================================
-- SECCION 10: INFO
--============================================================

construir(S_INFO, function(p)
    section(p, "MAGUIE HUD")
    texto(p, "Creditos: Roysgames company", ACCENT)
end)

--============================================================
-- TRACKING: EVENTOS DE JUGADORES
--============================================================

local function watchPlayer(plr)
    if plr == Player then return end

    connect(plr.CharacterAdded, function(character)
        task.wait(0.5)
        if destroyed or not Config.ESP then return end
        local kind = getPlayerKind(plr)
        if kind and character.Parent then
            createESP(character, kind)
        end
    end)

    connect(plr.CharacterRemoving, function(character)
        removeESP(character)
    end)

    connect(plr:GetPropertyChangedSignal("Team"), function()
        if Config.ESP then scanPlayers() end
    end)

    if Config.ESP and plr.Character then
        local kind = getPlayerKind(plr)
        if kind then createESP(plr.Character, kind) end
    end
end

for _, plr in ipairs(Players:GetPlayers()) do
    watchPlayer(plr)
end

connect(Players.PlayerAdded, watchPlayer)

connect(Players.PlayerRemoving, function(plr)
    if plr.Character then removeESP(plr.Character) end
end)

--============================================================
-- ACTUALIZACION CONSTANTE (10 veces por segundo)
--============================================================

local elapsed = 0

connect(RunService.Heartbeat, function(dt)
    if destroyed then return end

    elapsed += dt
    if elapsed < 0.10 then return end
    elapsed = 0

    local camera = Workspace.CurrentCamera
    if not camera then return end
    local cameraPosition = camera.CFrame.Position

    for model, data in pairs(tracked) do
        if not model.Parent or not isAlive(model) then
            removeESP(model)
            continue
        end

        local targetPlayer = Players:GetPlayerFromCharacter(model)

        -- Si cambio de equipo / resulto ser amigo, se actualiza su tipo
        if targetPlayer then
            local kind = getPlayerKind(targetPlayer)
            if kind then data.Kind = kind end
        end

        -- Color siempre al dia con la paleta
        local color = colorFor(data.Kind)
        data.Highlight.FillColor = color
        data.Highlight.OutlineColor = color
        data.Label.TextColor3 = color

        local root = data.Root
        if not root or not root.Parent then
            root = getRoot(model)
            data.Root = root
            if root then data.Billboard.Adornee = root end
        end

        if not root then
            data.Highlight.Enabled = false
            data.Billboard.Enabled = false
            continue
        end

        local distance = (cameraPosition - root.Position).Magnitude
        local visible = Config.ESP and distance <= Config.MaxDistance

        data.Highlight.Enabled = visible
        data.Billboard.Enabled = visible and Config.Names

        if visible and Config.Names then
            data.Label.Text = targetPlayer and targetPlayer.DisplayName or model.Name
        end

        data.Billboard.MaxDistance = Config.MaxDistance
    end
end)

--============================================================
-- ESCANEO PERIODICO (jugadores nuevos, respawns, cambios)
--============================================================

task.spawn(function()
    while not destroyed and Gui.Parent do
        task.wait(1)
        if destroyed then break end
        if Config.ESP then scanPlayers() end
    end
end)

--============================================================
-- DESTROY
--============================================================

destroyHub = function()
    if destroyed then return end
    destroyed = true

    pcall(function()
        if loadingGui then loadingGui:Destroy() end
    end)

    pcall(function() RunService:UnbindFromRenderStep("MaguieHud_PlayerLock") end)
    pcall(restaurarRendimiento)
    pcall(function() AutoCombate.limpiar() end)
    pcall(soltarPersonaje)

    for _, connection in ipairs(connections) do
        pcall(function() connection:Disconnect() end)
    end

    for model in pairs(tracked) do
        removeESP(model)
    end
    table.clear(tracked)

    resetCamera()

    if Gui then Gui:Destroy() end

    _G.MaguieHud_Destroy = nil
    print("[MAGUIE HUD] Panel y efectos eliminados")
end

_G.MaguieHud_Destroy = destroyHub

--============================================================
-- INICIO
--============================================================

mostrar(S_ESP, false)

-- El panel se abre con su animacion cuando termina la pantalla de carga
escala.Scale = 0.05
terminarCarga(function()
    alternarPanel(true)
end)

print("======================================")
print("       MAGUIE HUD | Roysgames company")
print("       GUI: LOADED")
print("       TEAM / ENEMY ESP: READY")
print("======================================")
