-- Noclip + AntiTP (toggle) + Notify + Keybind Menu + Themes (MaksimNeon) + BasePart fix
if not game:IsLoaded() then game.Loaded:Wait() end
task.wait(1)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local lp = Players.LocalPlayer

local noclip = false
local antiTpEnabled = true
local toggleKey = Enum.KeyCode.N
local menuKey = Enum.KeyCode.RightShift
local waitingForKey = nil
local char = lp.Character or lp.CharacterAdded:Wait()
local lastGoodCFrame = nil
local antiTpConnection = nil
local originalCollide = {}

-- ================= ТЕМЫ =================
local Themes = {
    Dark = {
        bg = Color3.fromRGB(22, 22, 26),
        header = Color3.fromRGB(30, 30, 36),
        row = Color3.fromRGB(30, 30, 36),
        button = Color3.fromRGB(45, 45, 52),
        stroke = Color3.fromRGB(60, 60, 70),
        text = Color3.fromRGB(240, 240, 245),
        textDim = Color3.fromRGB(200, 200, 210),
        accent = Color3.fromRGB(0, 255, 120),
        accentOff = Color3.fromRGB(255, 70, 70),
        neon = false,
    },
    Purple = {
        bg = Color3.fromRGB(26, 23, 31),
        header = Color3.fromRGB(40, 35, 45),
        row = Color3.fromRGB(33, 29, 38),
        button = Color3.fromRGB(55, 48, 61),
        stroke = Color3.fromRGB(121, 80, 162),
        text = Color3.fromRGB(246, 243, 250),
        textDim = Color3.fromRGB(148, 139, 157),
        accent = Color3.fromRGB(165, 108, 216),
        accentOff = Color3.fromRGB(255, 70, 70),
        neon = false,
    },
    MaksimNeon = {
        bg = Color3.fromRGB(8, 8, 14),
        header = Color3.fromRGB(12, 12, 22),
        row = Color3.fromRGB(14, 14, 26),
        button = Color3.fromRGB(20, 20, 40),
        stroke = Color3.fromRGB(0, 255, 255),
        text = Color3.fromRGB(0, 255, 255),
        textDim = Color3.fromRGB(255, 0, 255),
        accent = Color3.fromRGB(0, 255, 255),
        accentOff = Color3.fromRGB(255, 0, 255),
        neon = true,
    },
    Ocean = {
        bg = Color3.fromRGB(10, 20, 30),
        header = Color3.fromRGB(15, 30, 45),
        row = Color3.fromRGB(18, 35, 50),
        button = Color3.fromRGB(25, 50, 70),
        stroke = Color3.fromRGB(0, 180, 255),
        text = Color3.fromRGB(200, 240, 255),
        textDim = Color3.fromRGB(100, 180, 220),
        accent = Color3.fromRGB(0, 200, 255),
        accentOff = Color3.fromRGB(255, 80, 80),
        neon = false,
    },
    Blood = {
        bg = Color3.fromRGB(20, 8, 8),
        header = Color3.fromRGB(35, 10, 10),
        row = Color3.fromRGB(40, 12, 12),
        button = Color3.fromRGB(60, 15, 15),
        stroke = Color3.fromRGB(200, 0, 0),
        text = Color3.fromRGB(255, 200, 200),
        textDim = Color3.fromRGB(200, 100, 100),
        accent = Color3.fromRGB(255, 0, 0),
        accentOff = Color3.fromRGB(255, 150, 0),
        neon = false,
    },
}
local themeNames = {"Dark", "Purple", "MaksimNeon", "Ocean", "Blood"}
local currentThemeIndex = 1
local currentTheme = Themes[themeNames[currentThemeIndex]]
local neonPulseConnection = nil
local neonPulseTween = nil

-- ================= GUI УВЕДОМЛЕНИЙ =================
local notifyGui = Instance.new("ScreenGui")
notifyGui.Name = "NoclipNotify"
notifyGui.ResetOnSpawn = false
notifyGui.IgnoreGuiInset = true
notifyGui.Parent = CoreGui

local activeNotifications = {}
local NOTIFY_WIDTH = 260
local NOTIFY_HEIGHT = 44
local GAP = 8
local MARGIN_RIGHT = 20
local MARGIN_TOP = 20

local function repositionNotifications()
    local y = MARGIN_TOP
    for i, data in ipairs(activeNotifications) do
        local targetPos = UDim2.new(1, -(NOTIFY_WIDTH + MARGIN_RIGHT), 0, y)
        if data.frame and data.frame.Parent then
            TweenService:Create(data.frame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Position = targetPos
            }):Play()
        end
        y = y + NOTIFY_HEIGHT + GAP
    end
end

local function notify(text, color)
    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, NOTIFY_WIDTH, 0, NOTIFY_HEIGHT)
    frame.Position = UDim2.new(1, 40, 0, MARGIN_TOP)
    frame.BackgroundColor3 = currentTheme.bg
    frame.BackgroundTransparency = 0.1
    frame.BorderSizePixel = 0
    frame.Parent = notifyGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = color
    stroke.Thickness = currentTheme.neon and 2 or 1
    stroke.Transparency = currentTheme.neon and 0 or 0.3
    stroke.Parent = frame

    local accent = Instance.new("Frame")
    accent.Size = UDim2.new(0, 4, 1, -16)
    accent.Position = UDim2.new(0, 8, 0, 8)
    accent.BackgroundColor3 = color
    accent.BorderSizePixel = 0
    accent.Parent = frame
    local accentCorner = Instance.new("UICorner")
    accentCorner.CornerRadius = UDim.new(0, 2)
    accentCorner.Parent = accent

    local icon = Instance.new("Frame")
    icon.Size = UDim2.new(0, 26, 0, 26)
    icon.Position = UDim2.new(0, 22, 0.5, -13)
    icon.BackgroundColor3 = color
    icon.BackgroundTransparency = currentTheme.neon and 0.3 or 0.75
    icon.BorderSizePixel = 0
    icon.Parent = frame
    local iconCorner = Instance.new("UICorner")
    iconCorner.CornerRadius = UDim.new(1, 0)
    iconCorner.Parent = icon

    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, 10, 0, 10)
    dot.Position = UDim2.new(0.5, -5, 0.5, -5)
    dot.BackgroundColor3 = color
    dot.BorderSizePixel = 0
    dot.Parent = icon
    local dotCorner = Instance.new("UICorner")
    dotCorner.CornerRadius = UDim.new(1, 0)
    dotCorner.Parent = dot

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -80, 1, 0)
    label.Position = UDim2.new(0, 60, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = currentTheme.neon and color or currentTheme.text
    label.Font = Enum.Font.GothamMedium
    label.TextSize = 15
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = frame

    local glow = Instance.new("TextLabel")
    glow.Size = UDim2.new(1, -80, 0, 14)
    glow.Position = UDim2.new(0, 60, 1, -18)
    glow.BackgroundTransparency = 1
    glow.Text = text
    glow.TextColor3 = color
    glow.TextTransparency = 0.7
    glow.Font = Enum.Font.GothamMedium
    glow.TextSize = 15
    glow.TextXAlignment = Enum.TextXAlignment.Left
    glow.ZIndex = 0
    glow.Parent = frame

    local data = {frame = frame}
    table.insert(activeNotifications, data)
    repositionNotifications()

    local targetOff = -(NOTIFY_WIDTH + MARGIN_RIGHT)
    TweenService:Create(frame, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Position = UDim2.new(1, targetOff, 0, frame.Position.Y.Offset)
    }):Play()

    task.delay(1.6, function()
        if not frame or not frame.Parent then return end
        local tween = TweenService:Create(frame, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
            Position = UDim2.new(1, 40, 0, frame.Position.Y.Offset),
            BackgroundTransparency = 1
        })
        tween:Play()
        tween.Completed:Connect(function()
            for i, d in ipairs(activeNotifications) do
                if d.frame == frame then
                    table.remove(activeNotifications, i)
                    break
                end
            end
            if frame then frame:Destroy() end
            repositionNotifications()
        end)
    end)
end

-- ================= МЕНЮ =================
local menuGui = Instance.new("ScreenGui")
menuGui.Name = "NoclipMenu"
menuGui.ResetOnSpawn = false
menuGui.IgnoreGuiInset = true
menuGui.Parent = CoreGui

local menu = Instance.new("Frame")
menu.Size = UDim2.new(0, 280, 0, 290)
menu.Position = UDim2.new(0, 20, 0, 20)
menu.BackgroundColor3 = currentTheme.bg
menu.BorderSizePixel = 0
menu.Parent = menuGui
menu.Active = true

local menuCorner = Instance.new("UICorner")
menuCorner.CornerRadius = UDim.new(0, 10)
menuCorner.Parent = menu

local menuStroke = Instance.new("UIStroke")
menuStroke.Color = currentTheme.stroke
menuStroke.Thickness = currentTheme.neon and 2 or 1
menuStroke.Transparency = currentTheme.neon and 0 or 0.3
menuStroke.Parent = menu

-- Заголовок
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 34)
header.BackgroundColor3 = currentTheme.header
header.BorderSizePixel = 0
header.Parent = menu
local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0, 10)
headerCorner.Parent = header

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -40, 1, 0)
title.Position = UDim2.new(0, 14, 0, 0)
title.BackgroundTransparency = 1
title.Text = "Noclip Menu"
title.TextColor3 = currentTheme.text
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local collapseBtn = Instance.new("TextButton")
collapseBtn.Size = UDim2.new(0, 26, 0, 26)
collapseBtn.Position = UDim2.new(1, -32, 0, 4)
collapseBtn.BackgroundColor3 = currentTheme.button
collapseBtn.BorderSizePixel = 0
collapseBtn.Text = "-"
collapseBtn.TextColor3 = currentTheme.text
collapseBtn.Font = Enum.Font.GothamBold
collapseBtn.TextSize = 16
collapseBtn.AutoButtonColor = false
collapseBtn.Parent = header
local cbCorner = Instance.new("UICorner")
cbCorner.CornerRadius = UDim.new(0, 6)
cbCorner.Parent = collapseBtn

-- Контент
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -20, 1, -44)
content.Position = UDim2.new(0, 10, 0, 38)
content.BackgroundTransparency = 1
content.Parent = menu

local function makeBindRow(y, labelText)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 40)
    row.Position = UDim2.new(0, 0, 0, y)
    row.BackgroundColor3 = currentTheme.row
    row.BorderSizePixel = 0
    row.Parent = content
    local rc = Instance.new("UICorner")
    rc.CornerRadius = UDim.new(0, 8)
    rc.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -120, 1, 0)
    lbl.Position = UDim2.new(0, 12, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = currentTheme.textDim
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local keyBtn = Instance.new("TextButton")
    keyBtn.Size = UDim2.new(0, 80, 0, 28)
    keyBtn.Position = UDim2.new(1, -92, 0.5, -14)
    keyBtn.BackgroundColor3 = currentTheme.button
    keyBtn.BorderSizePixel = 0
    keyBtn.Text = "Change"
    keyBtn.TextColor3 = currentTheme.text
    keyBtn.Font = Enum.Font.GothamMedium
    keyBtn.TextSize = 13
    keyBtn.AutoButtonColor = false
    keyBtn.Parent = row
    local kc = Instance.new("UICorner")
    kc.CornerRadius = UDim.new(0, 6)
    kc.Parent = keyBtn

    return row, keyBtn, lbl
end

local noclipRow, noclipBtn, noclipLbl = makeBindRow(0, "Noclip key")
local menuRow, menuBtn, menuLbl = makeBindRow(48, "Menu key")

-- Кнопка темы
local themeBtn = Instance.new("TextButton")
themeBtn.Size = UDim2.new(1, 0, 0, 36)
themeBtn.Position = UDim2.new(0, 0, 0, 100)
themeBtn.BackgroundColor3 = currentTheme.button
themeBtn.BorderSizePixel = 0
themeBtn.Text = "Theme: " .. themeNames[currentThemeIndex]
themeBtn.TextColor3 = currentTheme.text
themeBtn.Font = Enum.Font.GothamMedium
themeBtn.TextSize = 13
themeBtn.AutoButtonColor = false
themeBtn.Parent = content
local tbCorner = Instance.new("UICorner")
tbCorner.CornerRadius = UDim.new(0, 8)
tbCorner.Parent = themeBtn
local tbStroke = Instance.new("UIStroke")
tbStroke.Color = currentTheme.stroke
tbStroke.Thickness = currentTheme.neon and 2 or 1
tbStroke.Transparency = currentTheme.neon and 0 or 0.3
tbStroke.Parent = themeBtn

-- Кнопка Anti-TP
local antiTpBtn = Instance.new("TextButton")
antiTpBtn.Size = UDim2.new(1, 0, 0, 36)
antiTpBtn.Position = UDim2.new(0, 0, 0, 148)
antiTpBtn.BackgroundColor3 = currentTheme.button
antiTpBtn.BorderSizePixel = 0
antiTpBtn.Text = "Anti-TP: ON"
antiTpBtn.TextColor3 = currentTheme.accent
antiTpBtn.Font = Enum.Font.GothamMedium
antiTpBtn.TextSize = 13
antiTpBtn.AutoButtonColor = false
antiTpBtn.Parent = content
local atbCorner = Instance.new("UICorner")
atbCorner.CornerRadius = UDim.new(0, 8)
atbCorner.Parent = antiTpBtn
local atbStroke = Instance.new("UIStroke")
atbStroke.Color = currentTheme.stroke
atbStroke.Thickness = currentTheme.neon and 2 or 1
atbStroke.Transparency = currentTheme.neon and 0 or 0.3
atbStroke.Parent = antiTpBtn

local function updateAntiTpLabel()
    if antiTpEnabled then
        antiTpBtn.Text = "Anti-TP: ON"
        antiTpBtn.TextColor3 = currentTheme.accent
    else
        antiTpBtn.Text = "Anti-TP: OFF"
        antiTpBtn.TextColor3 = currentTheme.accentOff
    end
end
updateAntiTpLabel()

antiTpBtn.MouseButton1Click:Connect(function()
    antiTpEnabled = not antiTpEnabled
    updateAntiTpLabel()
    if noclip then
        if antiTpEnabled then
            setupAntiTp()
            notify("Anti-TP ON", currentTheme.accent)
        else
            if antiTpConnection then
                antiTpConnection:Disconnect()
                antiTpConnection = nil
            end
            lastGoodCFrame = nil
            notify("Anti-TP OFF", currentTheme.accentOff)
        end
    end
end)

local function updateBindLabels()
    noclipBtn.Text = toggleKey.Name
    menuBtn.Text = menuKey.Name
end
updateBindLabels()

local function startWaiting(kind, btn)
    waitingForKey = kind
    btn.Text = "Press key..."
    btn.TextColor3 = Color3.fromRGB(255, 200, 80)
end

noclipBtn.MouseButton1Click:Connect(function()
    startWaiting("noclip", noclipBtn)
end)
menuBtn.MouseButton1Click:Connect(function()
    startWaiting("menu", menuBtn)
end)

-- ================= АНИМАЦИЯ НЕОНА =================
local function stopNeonPulse()
    if neonPulseTween then neonPulseTween:Cancel() neonPulseTween = nil end
    if neonPulseConnection then neonPulseConnection:Disconnect() neonPulseConnection = nil end
end

local function startNeonPulse()
    stopNeonPulse()
    local t = currentTheme
    if not t.neon then return end

    local function pulse()
        neonPulseTween = TweenService:Create(menuStroke, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
            Color = t.accentOff,
            Transparency = 0.2,
        })
        neonPulseTween:Play()
        neonPulseTween.Completed:Connect(function()
            if not currentTheme.neon then return end
            neonPulseTween = TweenService:Create(menuStroke, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
                Color = t.stroke,
                Transparency = 0,
            })
            neonPulseTween:Play()
        end)
    end
    pulse()
    neonPulseConnection = RunService.Heartbeat:Connect(function()
        if not currentTheme.neon then return end
        if neonPulseTween and neonPulseTween.PlaybackState == Enum.PlaybackState.Completed then
            pulse()
        end
    end)
end

-- ================= ПРИМЕНЕНИЕ ТЕМЫ =================
local function applyTheme()
    currentTheme = Themes[themeNames[currentThemeIndex]]
    local t = currentTheme
    stopNeonPulse()

    menu.BackgroundColor3 = t.bg
    menuStroke.Color = t.stroke
    menuStroke.Thickness = t.neon and 2 or 1
    menuStroke.Transparency = t.neon and 0 or 0.3
    header.BackgroundColor3 = t.header
    title.TextColor3 = t.text
    collapseBtn.BackgroundColor3 = t.button
    collapseBtn.TextColor3 = t.text

    for _, row in ipairs({noclipRow, menuRow}) do
        row.BackgroundColor3 = t.row
        for _, child in ipairs(row:GetChildren()) do
            if child:IsA("TextLabel") then child.TextColor3 = t.textDim end
            if child:IsA("TextButton") then
                if child.Text ~= "Press key..." then child.TextColor3 = t.text end
                child.BackgroundColor3 = t.button
            end
        end
    end

    themeBtn.BackgroundColor3 = t.button
    themeBtn.TextColor3 = t.text
    themeBtn.Text = "Theme: " .. themeNames[currentThemeIndex]
    tbStroke.Color = t.stroke
    tbStroke.Thickness = t.neon and 2 or 1
    tbStroke.Transparency = t.neon and 0 or 0.3

    antiTpBtn.BackgroundColor3 = t.button
    if antiTpEnabled then
        antiTpBtn.TextColor3 = t.accent
    else
        antiTpBtn.TextColor3 = t.accentOff
    end
    atbStroke.Color = t.stroke
    atbStroke.Thickness = t.neon and 2 or 1
    atbStroke.Transparency = t.neon and 0 or 0.3

    for _, data in ipairs(activeNotifications) do
        if data.frame and data.frame.Parent then
            data.frame.BackgroundColor3 = t.bg
        end
    end

    if t.neon then
        startNeonPulse()
    end
end

themeBtn.MouseButton1Click:Connect(function()
    currentThemeIndex = currentThemeIndex + 1
    if currentThemeIndex > #themeNames then currentThemeIndex = 1 end
    applyTheme()
end)

-- ================= NOCLIP (фикс BasePart) =================
local function applyNoclip()
    if not char or not char.Parent then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            -- Запоминаем оригинал ТОЛЬКО если ещё не записали
            if originalCollide[part] == nil then
                originalCollide[part] = part.CanCollide
            end
            part.CanCollide = false
        end
    end
end

local function removeNoclip()
    if not char or not char.Parent then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            -- Всегда восстанавливаем оригинал, если он есть
            if originalCollide[part] ~= nil then
                part.CanCollide = originalCollide[part]
                originalCollide[part] = nil
            end
        end
    end
    -- На всякий случай очищаем таблицу полностью
    originalCollide = {}
end

-- ================= ANTI-TP =================
local function setupAntiTp()
    if not antiTpEnabled then return end
    if antiTpConnection then antiTpConnection:Disconnect() end
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    RunService.Heartbeat:Connect(function()
        if noclip and antiTpEnabled and hrp and hrp.Parent then
            lastGoodCFrame = hrp.CFrame
        end
    end)

    antiTpConnection = hrp:GetPropertyChangedSignal("CFrame"):Connect(function()
        if not noclip or not antiTpEnabled or not lastGoodCFrame then return end
        task.wait()
        if hrp and hrp.Parent and noclip then
            hrp.CFrame = lastGoodCFrame
        end
    end)
end

-- ================= LOOP =================
RunService.Stepped:Connect(function()
    if noclip and char and char.Parent then
        applyNoclip()
    end
end)

-- ================= BIND =================
UIS.InputBegan:Connect(function(input, gp)
    if waitingForKey then
        if input.KeyCode == Enum.KeyCode.Unknown then return end
        if waitingForKey == "noclip" then
            toggleKey = input.KeyCode
        elseif waitingForKey == "menu" then
            menuKey = input.KeyCode
        end
        waitingForKey = nil
        noclipBtn.TextColor3 = currentTheme.text
        menuBtn.TextColor3 = currentTheme.text
        updateBindLabels()
        return
    end

    if gp then return end

    if input.KeyCode == menuKey then
        menu.Visible = not menu.Visible
        return
    end

    if input.KeyCode == toggleKey then
        noclip = not noclip
        if noclip then
            applyNoclip()
            if antiTpEnabled then setupAntiTp() end
            notify("Noclip ON", currentTheme.accent)
        else
            removeNoclip()
            if antiTpConnection then antiTpConnection:Disconnect() antiTpConnection = nil end
            lastGoodCFrame = nil
            notify("Noclip OFF", currentTheme.accentOff)
        end
    end
end)

lp.CharacterAdded:Connect(function(newChar)
    char = newChar
    originalCollide = {} -- сброс при респавне
    lastGoodCFrame = nil
    task.wait(0.5)
    if noclip then
        applyNoclip()
        if antiTpEnabled then setupAntiTp() end
    end
end)

-- ================= ПЕРЕТАСКИВАНИЕ + СВОРАЧИВАНИЕ =================
local dragging = false
local dragStart = nil
local startPos = nil

header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = menu.Position
    end
end)
UIS.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        menu.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

local collapsed = false
local fullSize = UDim2.new(0, 280, 0, 290)
collapseBtn.MouseButton1Click:Connect(function()
    collapsed = not collapsed
    if collapsed then
        content.Visible = false
        menu.Size = UDim2.new(0, 280, 0, 34)
        collapseBtn.Text = "+"
    else
        content.Visible = true
        menu.Size = fullSize
        collapseBtn.Text = "-"
    end
end)

print("[Noclip] Loaded. Menu: " .. menuKey.Name .. " | Noclip: " .. toggleKey.Name .. " | Anti-TP: " .. (antiTpEnabled and "ON" or "OFF"))
