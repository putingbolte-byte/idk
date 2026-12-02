--=============================================================
-- BULLETTIME — cheat suite
-- shell: single window, left rail, scroll pages (gun.lua style)
--=============================================================

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local Workspace         = game:GetService("Workspace")
local CoreGui           = game:GetService("CoreGui")
local TeleportService   = game:GetService("TeleportService")
local VirtualUser       = game:GetService("VirtualUser")

local LP = Players.LocalPlayer
local Drawing = Drawing

local function safe(fn, ...)
    local ok, res = pcall(fn, ...)
    if ok then return res end
    return nil
end

local COL = {
    bg     = Color3.fromRGB(16, 16, 19),
    panel  = Color3.fromRGB(21, 21, 25),
    panel2 = Color3.fromRGB(28, 28, 33),
    panel3 = Color3.fromRGB(38, 38, 45),
    line   = Color3.fromRGB(44, 44, 52),
    text   = Color3.fromRGB(228, 228, 236),
    dim    = Color3.fromRGB(132, 132, 144),
    accent = Color3.fromRGB(110, 190, 255),
    warn   = Color3.fromRGB(255, 176, 84),
    bad    = Color3.fromRGB(255, 96, 96),
    good   = Color3.fromRGB(120, 220, 150),
}

--=============================================================
-- state
--=============================================================
local S = {
    aimbot = false, aimPlayers = false, showFov = true,
    fov = 240, smooth = 10,
    autoShoot = false, autoAbility = false, autoNade = false,

    esp = false, espBox = true, espName = true, espLine = false,

    walk = 16, jump = 50,
    fly = false, flySpeed = 70,
    noclip = false, infJump = false,

    autoNext = false, autoRestart = false, antiAfk = false,
}

--=============================================================
-- ui toolkit
--=============================================================
local function new(class, props, parent)
    local inst = Instance.new(class)
    for k, v in props do
        inst[k] = v
    end
    if parent then inst.Parent = parent end
    return inst
end

local gui = new("ScreenGui", {
    Name = "bulletTime",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 100,
})
if not safe(function() gui.Parent = CoreGui end) then
    gui.Parent = LP:WaitForChild("PlayerGui")
end

local main = new("Frame", {
    Size = UDim2.fromOffset(660, 470),
    Position = UDim2.fromScale(0.5, 0.5),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = COL.bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, main)
new("UIStroke", { Color = COL.line, Thickness = 1 }, main)

local top = new("Frame", {
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundColor3 = COL.panel,
    BorderSizePixel = 0,
}, main)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    Position = UDim2.new(0, 0, 1, -1),
    BackgroundColor3 = COL.line,
    BorderSizePixel = 0,
}, top)

new("TextLabel", {
    Size = UDim2.new(0, 280, 1, 0),
    Position = UDim2.fromOffset(14, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    Text = "BULLETTIME",
    TextSize = 14,
    TextColor3 = COL.accent,
    TextXAlignment = Enum.TextXAlignment.Left,
}, top)

local subtitle = new("TextLabel", {
    Size = UDim2.new(0, 320, 1, 0),
    Position = UDim2.fromOffset(150, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.Code,
    Text = "",
    TextSize = 10,
    TextColor3 = COL.dim,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, top)

local function topButton(text, x, color)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(26, 26),
        Position = UDim2.new(1, x, 0, 9),
        BackgroundColor3 = COL.panel2,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        Text = text,
        TextSize = 14,
        TextColor3 = color or COL.dim,
        AutoButtonColor = false,
    }, top)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    return b
end

local closeBtn = topButton("×", -34, COL.bad)
local minBtn   = topButton("–", -66, COL.dim)

local tabRail = new("Frame", {
    Size = UDim2.new(0, 140, 1, -80),
    Position = UDim2.fromOffset(0, 44),
    BackgroundColor3 = COL.panel,
    BorderSizePixel = 0,
}, main)
new("Frame", {
    Size = UDim2.new(0, 1, 1, 0),
    Position = UDim2.new(1, -1, 0, 0),
    BackgroundColor3 = COL.line,
    BorderSizePixel = 0,
}, tabRail)

local tabList = new("Frame", {
    Size = UDim2.new(1, -8, 1, -8),
    Position = UDim2.fromOffset(4, 4),
    BackgroundTransparency = 1,
}, tabRail)
new("UIListLayout", {
    Padding = UDim.new(0, 2),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, tabList)

local content = new("Frame", {
    Size = UDim2.new(1, -140, 1, -80),
    Position = UDim2.fromOffset(140, 44),
    BackgroundTransparency = 1,
}, main)

local bottom = new("Frame", {
    Size = UDim2.new(1, 0, 0, 36),
    Position = UDim2.new(0, 0, 1, -36),
    BackgroundColor3 = COL.panel,
    BorderSizePixel = 0,
}, main)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = COL.line,
    BorderSizePixel = 0,
}, bottom)

local status = new("TextLabel", {
    Size = UDim2.new(1, -24, 1, 0),
    Position = UDim2.fromOffset(12, 0),
    BackgroundTransparency = 1,
    Font = Enum.Font.Code,
    Text = "idle",
    TextSize = 11,
    TextColor3 = COL.dim,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
}, bottom)

local function setStatus(s) status.Text = s end

-- drag / minimize / close
local dragging, dragStart, startPos
top.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    tabRail.Visible = not minimized
    content.Visible = not minimized
    bottom.Visible = not minimized
    main.Size = minimized and UDim2.fromOffset(660, 44) or UDim2.fromOffset(660, 470)
end)
closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)

--=============================================================
-- pages
--=============================================================
local Pages = {}
local TabButtons = {}
local ActiveTab = nil
local renderers = {}

local function makeScrollPage(name)
    local page = new("ScrollingFrame", {
        Name = name,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = COL.line,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Visible = false,
    }, content)
    new("UIListLayout", {
        Padding = UDim.new(0, 3),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)
    new("UIPadding", {
        PaddingLeft = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 8),
        PaddingTop = UDim.new(0, 8),
        PaddingBottom = UDim.new(0, 8),
    }, page)
    Pages[name] = page
    return page
end

local function makeTab(name, order)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = COL.panel2,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Font = Enum.Font.Gotham,
        Text = "  " .. name,
        TextSize = 12,
        TextColor3 = COL.dim,
        TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = false,
        LayoutOrder = order,
    }, tabList)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    TabButtons[name] = b
    return b
end

local function selectTab(name)
    ActiveTab = name
    for n, p in Pages do p.Visible = (n == name) end
    for n, b in TabButtons do
        local on = (n == name)
        b.BackgroundTransparency = on and 0 or 1
        b.TextColor3 = on and COL.accent or COL.dim
    end
    if renderers[name] then renderers[name]() end
end

local function addHeader(page, text)
    new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        Text = text,
        TextSize = 11,
        TextColor3 = COL.accent,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, page)
end

local function addRow(page, left, right)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 22),
        BackgroundColor3 = COL.panel2,
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
    }, page)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, row)
    new("TextLabel", {
        Size = UDim2.new(1, -100, 1, 0),
        Position = UDim2.fromOffset(8, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.Code,
        Text = tostring(left),
        TextSize = 10,
        TextColor3 = COL.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)
    new("TextLabel", {
        Size = UDim2.new(0, 88, 1, 0),
        Position = UDim2.new(1, -94, 0, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.Code,
        Text = tostring(right),
        TextSize = 10,
        TextColor3 = COL.dim,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)
    return row
end

local function addButton(page, text, color, onClick)
    local b = new("TextButton", {
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = COL.panel2,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        Text = text,
        TextSize = 12,
        TextColor3 = color or COL.text,
        AutoButtonColor = false,
    }, page)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    new("UIStroke", { Color = COL.line, Thickness = 1 }, b)
    b.MouseButton1Click:Connect(onClick)
    return b
end

--=============================================================
-- game helpers
--=============================================================
local function guiNode(path)
    local node = LP:FindFirstChildOfClass("PlayerGui")
    for seg in string.gmatch(path, "[^%.]+") do
        if not node then return nil end
        node = node:FindFirstChild(seg)
    end
    return node
end

local function clickButton(b)
    if not b then return false end
    if firesignal then
        if safe(firesignal, b.MouseButton1Click) then return true end
    end
    if getconnections then
        local ok = safe(function()
            for _, c in getconnections(b.MouseButton1Click) do
                if c.Fire then c:Fire() end
            end
            return true
        end)
        if ok then return true end
    end
    return false
end

local function clickPath(path)
    return clickButton(guiNode(path))
end

local function clickAttack()
    if mouse1click then
        pcall(mouse1click)
        return true
    end
    if clickPath("BulletTimeHUD.Frame.Mobile.Buttons.M_attack") then
        return true
    end
    return safe(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton1(Vector2.new(0, 0))
        return true
    end) == true
end

--=============================================================
-- targets
--=============================================================
local targetCache = {}
local targetNext = 0
local aimTarget = nil

local function scanTargets()
    local out = {}
    for _, d in Workspace:GetDescendants() do
        if d:IsA("Humanoid") and d.Health > 0 then
            local model = d.Parent
            local head = model and model:FindFirstChild("Head")
            local hrp = model and model:FindFirstChild("HumanoidRootPart")
            if head and hrp and model ~= LP.Character then
                local plr = Players:GetPlayerFromCharacter(model)
                if not plr or S.aimPlayers then
                    out[#out + 1] = {
                        model = model, hum = d, head = head, hrp = hrp,
                        player = plr ~= nil,
                    }
                end
            end
        end
    end
    targetCache = out
end

local function pickTarget()
    local cam = Workspace.CurrentCamera
    if not cam then aimTarget = nil; return end
    local center = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
    local best, bestD = nil, S.fov
    for _, t in targetCache do
        local sp, on = cam:WorldToViewportPoint(t.head.Position)
        if on then
            local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
            if d < bestD then
                bestD = d
                best = t
            end
        end
    end
    aimTarget = best
end

--=============================================================
-- esp
--=============================================================
local espData = {}

local function clearEsp()
    for _, d in espData do
        for _, obj in d do
            pcall(function() obj:Remove() end)
        end
    end
    espData = {}
end

local fovCircle = nil
if Drawing then
    fovCircle = safe(function() return Drawing.new("Circle") end)
end

local function updateFov()
    if not fovCircle then return end
    local cam = Workspace.CurrentCamera
    if not cam then fovCircle.Visible = false; return end
    fovCircle.Visible = S.aimbot and S.showFov
    fovCircle.Position = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2)
    fovCircle.Radius = S.fov
    fovCircle.Thickness = 1
    fovCircle.Color = Color3.fromRGB(110, 190, 255)
    fovCircle.Filled = false
    fovCircle.Transparency = 0.55
end

local function updateEsp()
    if not Drawing then return end
    if not S.esp then
        if next(espData) ~= nil then clearEsp() end
        return
    end

    local cam = Workspace.CurrentCamera
    if not cam then return end
    local alive = {}

    for _, t in targetCache do
        alive[t.model] = true
        local d = espData[t.model]
        if not d then
            d = {
                box  = Drawing.new("Square"),
                name = Drawing.new("Text"),
                line = Drawing.new("Line"),
            }
            d.box.Thickness = 1
            d.box.Filled = false
            d.name.Size = 14
            d.name.Font = 2
            d.name.Outline = true
            d.name.Center = true
            espData[t.model] = d
        end

        local headPos = t.head.Position + Vector3.new(0, 0.9, 0)
        local footPos = t.hrp.Position - Vector3.new(0, 2.7, 0)
        local hs, hOn = cam:WorldToViewportPoint(headPos)
        local fs, fOn = cam:WorldToViewportPoint(footPos)

        if hOn and fOn then
            local height = math.abs(fs.Y - hs.Y)
            local width = height * 0.55
            local x = hs.X - width / 2
            local y = hs.Y
            local color = t.player and COL.good or COL.bad

            d.box.Visible = S.espBox and height > 1
            d.box.Size = Vector2.new(width, height)
            d.box.Position = Vector2.new(x, y)
            d.box.Color = color

            d.name.Visible = S.espName
            d.name.Text = t.model.Name
            d.name.Position = Vector2.new(x + width / 2, y - 16)
            d.name.Color = color

            d.line.Visible = S.espLine
            d.line.From = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y)
            d.line.To = Vector2.new(x + width / 2, y + height)
            d.line.Color = color
            d.line.Thickness = 1
        else
            d.box.Visible = false
            d.name.Visible = false
            d.line.Visible = false
        end
    end

    for model, d in espData do
        if not alive[model] then
            for _, obj in d do
                pcall(function() obj:Remove() end)
            end
            espData[model] = nil
        end
    end
end

--=============================================================
-- fly
--=============================================================
local flyBV, flyBG

local function stopFly()
    if flyBV then flyBV:Destroy() end
    if flyBG then flyBG:Destroy() end
    flyBV, flyBG = nil, nil
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.PlatformStand = false end
end

local function startFly()
    local char = LP.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return end
    hum.PlatformStand = true
    flyBV = Instance.new("BodyVelocity", hrp)
    flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    flyBV.Velocity = Vector3.zero
    flyBG = Instance.new("BodyGyro", hrp)
    flyBG.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
    flyBG.P = 10000
end

local function setFly(v)
    S.fly = v
    if v then startFly() else stopFly() end
end

--=============================================================
-- feature rows
--=============================================================
local capturing = nil
local ToggleEntries = {}

local function addToggle(page, text, key, get, set, onChange)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = COL.panel2,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
    }, page)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, row)

    new("TextLabel", {
        Size = UDim2.new(1, -110, 1, 0),
        Position = UDim2.fromOffset(9, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.Code,
        Text = text,
        TextSize = 11,
        TextColor3 = COL.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
    }, row)

    local keyBtn = new("TextButton", {
        Size = UDim2.fromOffset(50, 20),
        Position = UDim2.new(1, -100, 0.5, -10),
        BackgroundColor3 = COL.panel3,
        BorderSizePixel = 0,
        Font = Enum.Font.Code,
        Text = key and key.Name or "—",
        TextSize = 10,
        TextColor3 = COL.dim,
        AutoButtonColor = false,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, keyBtn)

    local toggle = new("TextButton", {
        Size = UDim2.fromOffset(36, 18),
        Position = UDim2.new(1, -40, 0.5, -9),
        BackgroundColor3 = COL.panel3,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, toggle)
    local knob = new("Frame", {
        Size = UDim2.fromOffset(14, 14),
        Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = COL.dim,
        BorderSizePixel = 0,
    }, toggle)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, knob)

    local entry = { key = key, keyBtn = keyBtn }
    entry.refresh = function()
        local on = get()
        toggle.BackgroundColor3 = on and COL.accent or COL.panel3
        knob.Position = on and UDim2.fromOffset(20, 2) or UDim2.fromOffset(2, 2)
        knob.BackgroundColor3 = on and COL.bg or COL.dim
        keyBtn.Text = entry.key and entry.key.Name or "—"
    end

    toggle.MouseButton1Click:Connect(function()
        set(not get())
        entry.refresh()
        if onChange then onChange(get()) end
    end)
    keyBtn.MouseButton1Click:Connect(function()
        capturing = entry
        keyBtn.Text = "…"
    end)

    entry.refresh()
    return entry
end

local function addSlider(page, text, min, max, step, get, set)
    local row = new("Frame", {
        Size = UDim2.new(1, 0, 0, 30),
        BackgroundColor3 = COL.panel2,
        BackgroundTransparency = 0.35,
        BorderSizePixel = 0,
    }, page)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, row)
    new("TextLabel", {
        Size = UDim2.new(1, -120, 1, 0),
        Position = UDim2.fromOffset(9, 0),
        BackgroundTransparency = 1,
        Font = Enum.Font.Code,
        Text = text,
        TextSize = 11,
        TextColor3 = COL.text,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local val = new("TextLabel", {
        Size = UDim2.fromOffset(46, 20),
        Position = UDim2.new(1, -112, 0.5, -10),
        BackgroundTransparency = 1,
        Font = Enum.Font.Code,
        Text = tostring(get()),
        TextSize = 11,
        TextColor3 = COL.accent,
        TextXAlignment = Enum.TextXAlignment.Center,
    }, row)
    local minus = new("TextButton", {
        Size = UDim2.fromOffset(22, 20),
        Position = UDim2.new(1, -76, 0.5, -10),
        BackgroundColor3 = COL.panel3,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        Text = "−",
        TextSize = 12,
        TextColor3 = COL.text,
        AutoButtonColor = false,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, minus)
    local plus = new("TextButton", {
        Size = UDim2.fromOffset(22, 20),
        Position = UDim2.new(1, -50, 0.5, -10),
        BackgroundColor3 = COL.panel3,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        Text = "+",
        TextSize = 12,
        TextColor3 = COL.text,
        AutoButtonColor = false,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, plus)

    local function refresh()
        val.Text = tostring(get())
    end
    minus.MouseButton1Click:Connect(function()
        set(math.max(min, get() - step)); refresh()
    end)
    plus.MouseButton1Click:Connect(function()
        set(math.min(max, get() + step)); refresh()
    end)
    refresh()
end

UserInputService.InputBegan:Connect(function(input, processed)
    if capturing then
        if input.UserInputType == Enum.UserInputType.Keyboard then
            capturing.key = input.KeyCode
            capturing.keyBtn.Text = input.KeyCode.Name
            capturing = nil
        end
        return
    end
    if processed then return end
    for _, entry in ipairs(ToggleEntries) do
        if entry.key and input.KeyCode == entry.key then
            entry.toggle()
        end
    end
end)

--=============================================================
-- pages build
--=============================================================
local combatPage = makeScrollPage("Combat")
local movePage   = makeScrollPage("Movement")
local espPage    = makeScrollPage("ESP")
local miscPage   = makeScrollPage("Misc")
local logPage    = makeScrollPage("Log")

local function toggleRow(page, text, key, field, onChange)
    local entry
    entry = addToggle(page, text, key,
        function() return S[field] end,
        function(v)
            S[field] = v
            if field == "fly" then setFly(v) end
        end,
        onChange
    )
    entry.toggle = function()
        S[field] = not S[field]
        if field == "fly" then setFly(S.fly) end
        entry.refresh()
        if onChange then onChange(S[field]) end
    end
    ToggleEntries[#ToggleEntries + 1] = entry
    return entry
end

-- Combat
addHeader(combatPage, "AIM")
toggleRow(combatPage, "Aimbot (camera lock)", Enum.KeyCode.Insert, "aimbot")
toggleRow(combatPage, "Target Players", nil, "aimPlayers")
toggleRow(combatPage, "Show FOV circle", nil, "showFov")
addSlider(combatPage, "FOV (px)", 50, 800, 20,
    function() return S.fov end,
    function(v) S.fov = v end)
addSlider(combatPage, "Smoothing", 2, 25, 1,
    function() return S.smooth end,
    function(v) S.smooth = v end)

addHeader(combatPage, "FIRE")
toggleRow(combatPage, "Auto Shoot", Enum.KeyCode.Home, "autoShoot")
toggleRow(combatPage, "Auto Ability (dash/skill)", Enum.KeyCode.PageUp, "autoAbility")
toggleRow(combatPage, "Auto Grenade", Enum.KeyCode.PageDown, "autoNade")

-- Movement
addHeader(movePage, "SPEED")
addSlider(movePage, "WalkSpeed", 16, 250, 8,
    function() return S.walk end,
    function(v) S.walk = v end)
addSlider(movePage, "JumpPower", 50, 500, 10,
    function() return S.jump end,
    function(v) S.jump = v end)
addSlider(movePage, "Fly Speed", 10, 300, 10,
    function() return S.flySpeed end,
    function(v) S.flySpeed = v end)

addHeader(movePage, "TRAVEL")
toggleRow(movePage, "Fly (WASD, Space/Ctrl)", Enum.KeyCode.F, "fly")
toggleRow(movePage, "Noclip", Enum.KeyCode.N, "noclip")
toggleRow(movePage, "Infinite Jump", Enum.KeyCode.J, "infJump")

-- ESP
addHeader(espPage, "ESP")
toggleRow(espPage, "ESP", Enum.KeyCode.End, "esp")
toggleRow(espPage, "Boxes", nil, "espBox")
toggleRow(espPage, "Names", nil, "espName")
toggleRow(espPage, "Tracers", nil, "espLine")

-- Misc
addHeader(miscPage, "AUTO RUN")
toggleRow(miscPage, "Auto Next Level (defeat)", nil, "autoNext")
toggleRow(miscPage, "Auto Restart (defeat)", nil, "autoRestart")
toggleRow(miscPage, "Anti-AFK", nil, "antiAfk")

addHeader(miscPage, "ACTIONS")
addButton(miscPage, "REJOIN SERVER", COL.warn, function()
    safe(function()
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP)
    end)
end)
addButton(miscPage, "CLEAR ESP", COL.text, function()
    clearEsp()
    setStatus("esp cleared")
end)

addHeader(miscPage, "INFO")
addRow(miscPage, "player", LP.Name)
addRow(miscPage, "place", tostring(game.PlaceId))
addRow(miscPage, "executor", (function()
    if identifyexecutor then return tostring(safe(identifyexecutor) or "?") end
    return "?"
end)())

--=============================================================
-- anti-afk
--=============================================================
local lastAfk = 0
LP.Idled:Connect(function()
    if S.antiAfk and os.clock() - lastAfk > 5 then
        lastAfk = os.clock()
        safe(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end
end)

--=============================================================
-- loops
--=============================================================
RunService.RenderStepped:Connect(function(dt)
    local now = os.clock()
    if now >= targetNext then
        targetNext = now + 0.3
        scanTargets()
    end

    if S.aimbot then
        pickTarget()
    else
        aimTarget = nil
    end

    if S.aimbot and aimTarget then
        local cam = Workspace.CurrentCamera
        local goal = CFrame.new(cam.CFrame.Position, aimTarget.head.Position)
        local alpha = math.clamp(1 - math.exp(-S.smooth * dt), 0, 1)
        cam.CFrame = cam.CFrame:Lerp(goal, alpha)
    end

    updateFov()
    updateEsp()

    if S.fly and flyBV and flyBG then
        local cam = Workspace.CurrentCamera
        local move = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - cam.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + cam.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move = move + Vector3.new(0, 1, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move = move - Vector3.new(0, 1, 0) end
        if move.Magnitude > 0 then
            flyBV.Velocity = move.Unit * S.flySpeed
        else
            flyBV.Velocity = Vector3.zero
        end
        flyBG.CFrame = cam.CFrame
    end
end)

-- movement / noclip
task.spawn(function()
    while gui.Parent do
        local char = LP.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            if hum.WalkSpeed ~= S.walk then hum.WalkSpeed = S.walk end
            hum.UseJumpPower = true
            if hum.JumpPower ~= S.jump then hum.JumpPower = S.jump end
            if S.noclip then
                for _, p in char:GetDescendants() do
                    if p:IsA("BasePart") then p.CanCollide = false end
                end
            end
        end
        task.wait(0.15)
    end
end)

-- infinite jump
UserInputService.JumpRequest:Connect(function()
    if not S.infJump then return end
    local char = LP.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end) end
end)

-- auto shoot
task.spawn(function()
    while gui.Parent do
        if S.autoShoot then
            clickAttack()
        end
        task.wait(0.08)
    end
end)

-- auto abilities / grenade
task.spawn(function()
    local t1, t2, t3 = 0, 0, 0
    while gui.Parent do
        local now = os.clock()
        if S.autoAbility then
            if now >= t1 then
                t1 = now + 3
                clickPath("BulletTimeHUD.Frame.Mobile.Buttons.M_ability1")
            end
            if now >= t2 then
                t2 = now + 4.5
                clickPath("BulletTimeHUD.Frame.Mobile.Buttons.M_ability2")
            end
        end
        if S.autoNade and now >= t3 then
            t3 = now + 8
            clickPath("BulletTimeHUD.Frame.Mobile.Buttons.M_grenade")
        end
        task.wait(0.1)
    end
end)

-- defeat screen handling
task.spawn(function()
    while gui.Parent do
        local hud = guiNode("BulletTimeHUD")
        local frame = hud and hud:FindFirstChild("Frame")
        local defeat = frame and frame:FindFirstChild("Defeat")
        if defeat and defeat.Visible then
            if S.autoNext then
                clickPath("BulletTimeHUD.Frame.Defeat.Card.Btn_nextleveln")
            elseif S.autoRestart then
                clickPath("BulletTimeHUD.Frame.Defeat.Card.Btn_restartr")
            end
        end
        task.wait(0.5)
    end
end)

-- respawn reapply
LP.CharacterAdded:Connect(function()
    task.wait(1)
    if S.fly then startFly() end
end)

-- status
task.spawn(function()
    while gui.Parent do
        local names = {}
        if S.aimbot then names[#names + 1] = "aim" end
        if S.autoShoot then names[#names + 1] = "shoot" end
        if S.esp then names[#names + 1] = "esp" end
        if S.fly then names[#names + 1] = "fly" end
        if S.noclip then names[#names + 1] = "noclip" end
        setStatus(("%d active · %s · targets %d%s"):format(
            #names,
            #names > 0 and table.concat(names, ", ") or "idle",
            #targetCache,
            aimTarget and (" · lock " .. aimTarget.model.Name) or ""))
        task.wait(1)
    end
end)

-- log page
renderers["Log"] = function()
    for _, c in logPage:GetChildren() do
        if c:IsA("GuiObject") then c:Destroy() end
    end
    addHeader(logPage, "SCRIPT INFO")
    addRow(logPage, "aimbot targets", "humanoids, exclude self")
    addRow(logPage, "esp targets", "same pool")
    addRow(logPage, "attack path", mouse1click and "mouse1click" or "hud button")
    addRow(logPage, "abilities", "HUD mobile buttons")
    addRow(logPage, "note", "client-side; server may override")
end

local tabOrder = { "Combat", "Movement", "ESP", "Misc", "Log" }
for i, name in ipairs(tabOrder) do
    local b = makeTab(name, i)
    b.MouseButton1Click:Connect(function() selectTab(name) end)
end

--=============================================================
-- boot
--=============================================================
subtitle.Text = ("%s · %s"):format(LP.Name, (function()
    if identifyexecutor then return tostring(safe(identifyexecutor) or "?") end
    return "?"
end)())

selectTab("Combat")
scanTargets()
setStatus("ready — targets " .. #targetCache)
