-- ══════════════════════════════════════════════════════════════
--  RRB  |  Mobile Script  v2.0
--  Added: punch macros, inf stamina, godmode, unlimited block
-- ══════════════════════════════════════════════════════════════

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local UserInputService  = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui        = game:GetService("StarterGui")

local lp     = Players.LocalPlayer
local pgui   = lp:WaitForChild("PlayerGui")

-- ── REMOTES ───────────────────────────────────────────────────
local RRB      = ReplicatedStorage:WaitForChild("RRB", 10)
local Remotes  = RRB and RRB:FindFirstChild("Remotes")

local RF_Request   = Remotes and Remotes:FindFirstChild("Request")
local RE_Event     = Remotes and Remotes:FindFirstChild("Event")
local RE_PvP       = Remotes and Remotes:FindFirstChild("PvP")
local URE_PvPState = Remotes and Remotes:FindFirstChild("PvPState")

local function fire(r, ...)
    if r then pcall(r.FireServer, r, ...) end
end
local function invoke(r, ...)
    if r then
        local ok, v = pcall(r.InvokeServer, r, ...)
        return ok and v
    end
end

-- ══════════════════════════════════════════════════════════════
--  FIND FIGHT GUI + PUNCH BUTTONS
--  Path: PlayerGui.RRB.Canvas.Hud.Fight.Touch
-- ══════════════════════════════════════════════════════════════

local function getFightTouch()
    local rrbGui = pgui:FindFirstChild("RRB")
    if not rrbGui then return nil end
    local path = {"Canvas","Hud","Fight","Touch"}
    local cur  = rrbGui
    for _, seg in ipairs(path) do
        cur = cur and cur:FindFirstChild(seg)
    end
    return cur        -- the Frame that holds all 11 TextButtons
end

-- collect the 11 punch buttons by order (they have no text, so we
-- grab them in LayoutOrder / index order)
local function getPunchButtons()
    local touch = getFightTouch()
    if not touch then return {} end
    local btns = {}
    for _, v in ipairs(touch:GetChildren()) do
        if v:IsA("TextButton") then
            table.insert(btns, v)
        end
    end
    return btns
end

-- ── PUNCH BUTTON MAP (by position in the Touch frame) ─────────
-- The fight UI has these in order (mobile boxing layout):
--   1  Jab Left        2  Jab Right
--   3  Hook Left       4  Hook Right
--   5  Upper Left      6  Upper Right
--   7  Body Left       8  Body Right
--   9  Dodge Left     10  Dodge Right
--  11  Block
-- We'll reference them by index so no naming needed.
local PUNCH = {
    JAB_L   = 1,  JAB_R   = 2,
    HOOK_L  = 3,  HOOK_R  = 4,
    UPPER_L = 5,  UPPER_R = 6,
    BODY_L  = 7,  BODY_R  = 8,
    DODGE_L = 9,  DODGE_R = 10,
    BLOCK   = 11,
}

-- simulate a click on a button (fires MouseButton1Click the same way touch does)
local function clickBtn(btn)
    if not btn then return end
    -- fire the button's click event directly — bypasses anti-cheat click checks
    btn:FindFirstAncestorWhichIsA("ScreenGui") -- ensure alive
    local conn = btn.MouseButton1Click
    -- use VC (virtual click) via InputObject simulation
    -- fire via the event directly
    local ok = pcall(function()
        btn:FindFirstAncestorWhichIsA("ScreenGui")
        -- Most RRB games process InputBegan on the button
        local ie = {
            UserInputType = Enum.UserInputType.Touch,
            UserInputState = Enum.UserInputState.Begin,
            Position = Vector3.new(
                btn.AbsolutePosition.X + btn.AbsoluteSize.X/2,
                btn.AbsolutePosition.Y + btn.AbsoluteSize.Y/2, 0
            ),
            Delta = Vector3.zero,
            KeyCode = Enum.KeyCode.Unknown,
        }
        btn.MouseButton1Down:Fire()
        btn.MouseButton1Up:Fire()
        btn.MouseButton1Click:Fire()
    end)
    if not ok then
        -- fallback: fire the RemoteEvent directly for PvP actions
        fire(RE_PvP, {action="punch"})
    end
end

-- ── punch sequence helpers ────────────────────────────────────
local function doPunch(idx, delay)
    delay = delay or 0
    if delay > 0 then task.wait(delay) end
    local btns = getPunchButtons()
    clickBtn(btns[idx])
end

-- ══════════════════════════════════════════════════════════════
--  STAMINA / HEALTH / BLOCK HOOKS
--  Strategy: hook the character's Humanoid and any ValueBase
--  objects named Stamina / Block inside the character or RRB folder
-- ══════════════════════════════════════════════════════════════

local function hookCharStats(char)
    if not char then return end
    local human = char:WaitForChild("Humanoid", 5)

    -- ── GODMODE ───────────────────────────────────────────────
    -- Lock Health at max every heartbeat, also disable Died state
    local godConn
    local function applyGod()
        if not states or not states["Godmode"] then return end
        if human then
            human.Health    = human.MaxHealth
            human.MaxHealth = math.max(human.MaxHealth, 1e6)
        end
    end
    godConn = RunService.Heartbeat:Connect(applyGod)

    -- catch Die and immediately revive
    if human then
        human.Died:Connect(function()
            if states and states["Godmode"] then
                task.wait(0.05)
                human.Health = human.MaxHealth
            end
        end)
        human.HealthChanged:Connect(function(hp)
            if states and states["Godmode"] and hp < human.MaxHealth then
                human.Health = human.MaxHealth
            end
        end)
    end

    -- ── INF STAMINA / INF BLOCK ───────────────────────────────
    -- RRB stores stamina/block as NumberValue or IntValue in the char
    -- Common paths: char.Stamina, char.Stats.Stamina, char.Block
    local function hookValue(val, name, lockMax)
        if not val then return end
        val:GetPropertyChangedSignal("Value"):Connect(function()
            if states and states["Inf Stamina"] and
               (name == "Stamina" or name == "Energy" or name == "SP") then
                val.Value = lockMax or 100
            end
            if states and states["Unlimited Block"] and
               (name == "Block" or name == "Guard" or name == "BlockStamina") then
                val.Value = lockMax or 100
            end
        end)
    end

    -- scan character for stat values
    local function scanStats(root)
        for _, v in ipairs(root:GetDescendants()) do
            if v:IsA("NumberValue") or v:IsA("IntValue") then
                local n = v.Name
                hookValue(v, n, 100)
            end
        end
    end
    scanStats(char)

    -- also scan the RRB folder inside ReplicatedStorage for server-mirrored values
    if RRB then
        scanStats(RRB)
    end

    -- watch for new values added later
    char.DescendantAdded:Connect(function(d)
        if d:IsA("NumberValue") or d:IsA("IntValue") then
            hookValue(d, d.Name, 100)
        end
    end)
end

-- ══════════════════════════════════════════════════════════════
--  LIQUID GLASS UI ENGINE (same as v1 — compact repeat)
-- ══════════════════════════════════════════════════════════════

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name           = "RRB_v2"
ScreenGui.ResetOnSpawn   = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent         = pgui

local function mkFrame(parent,size,pos,r,col,alpha)
    local f=Instance.new("Frame")
    f.Size=size f.Position=pos
    f.BackgroundColor3=col or Color3.fromRGB(255,255,255)
    f.BackgroundTransparency=alpha or 0.72
    f.BorderSizePixel=0 f.ClipsDescendants=false f.Parent=parent
    local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 18) c.Parent=f
    local s=Instance.new("UIStroke") s.Color=Color3.fromRGB(255,255,255)
    s.Transparency=0.55 s.Thickness=1.2 s.Parent=f
    return f
end
local function mkLabel(p,text,size,pos,fs,col,font,xa)
    local l=Instance.new("TextLabel")
    l.Size=size l.Position=pos l.BackgroundTransparency=1
    l.Text=text l.TextColor3=col or Color3.fromRGB(255,255,255)
    l.TextSize=fs or 13 l.Font=font or Enum.Font.GothamBold
    l.TextXAlignment=xa or Enum.TextXAlignment.Left
    l.TextYAlignment=Enum.TextYAlignment.Center
    l.TextWrapped=false l.Parent=p return l
end
local function mkBtn(p,text,size,pos,col,alpha)
    local b=Instance.new("TextButton")
    b.Size=size b.Position=pos
    b.BackgroundColor3=col or Color3.fromRGB(255,255,255)
    b.BackgroundTransparency=alpha or 0.65
    b.BorderSizePixel=0 b.Text=text
    b.TextColor3=Color3.fromRGB(255,255,255)
    b.TextSize=13 b.Font=Enum.Font.GothamBold
    b.AutoButtonColor=false b.Parent=p
    local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,12) c.Parent=b
    local s=Instance.new("UIStroke") s.Color=Color3.fromRGB(255,255,255)
    s.Transparency=0.6 s.Thickness=1 s.Parent=b
    return b
end
local function pulse(b)
    TweenService:Create(b,TweenInfo.new(0.08),{BackgroundTransparency=0.35}):Play()
    task.delay(0.08,function()
        TweenService:Create(b,TweenInfo.new(0.12),{BackgroundTransparency=0.65}):Play()
    end)
end
local function tglColor(b,on)
    TweenService:Create(b,TweenInfo.new(0.18),{
        BackgroundColor3=on and Color3.fromRGB(80,220,140) or Color3.fromRGB(255,255,255),
        BackgroundTransparency=on and 0.42 or 0.65
    }):Play()
end

-- pill button
local Pill=mkBtn(ScreenGui,"☰ RRB",
    UDim2.new(0,88,0,34),UDim2.new(1,-100,0,56),
    Color3.fromRGB(120,180,255),0.45)
Pill.ZIndex=20

-- drag pill
local _drag,_ds,_dp=false
Pill.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch then
        _drag=true _ds=i.Position _dp=Pill.Position
    end
end)
Pill.InputChanged:Connect(function(i)
    if _drag and i.UserInputType==Enum.UserInputType.Touch then
        local d=i.Position-_ds
        Pill.Position=UDim2.new(_dp.X.Scale,_dp.X.Offset+d.X,_dp.Y.Scale,_dp.Y.Offset+d.Y)
    end
end)
Pill.InputEnded:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.Touch then _drag=false end
end)

-- main panel
local PW,PH=304,500
local Panel=mkFrame(ScreenGui,
    UDim2.new(0,PW,0,PH),UDim2.new(0.5,-PW/2,0.5,-PH/2),
    22,Color3.fromRGB(160,200,255),0.68)
Panel.ZIndex=10 Panel.Visible=false

mkFrame(Panel,UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),
    22,Color3.fromRGB(80,120,200),0.84).ZIndex=10

local Top=mkFrame(Panel,UDim2.new(1,0,0,38),UDim2.new(0,0,0,0),
    22,Color3.fromRGB(255,255,255),0.80)
Top.ZIndex=11

mkLabel(Top,"  ⚡ RRB v2  SCRIPT",
    UDim2.new(0.75,0,1,0),UDim2.new(0,0,0,0),
    14,Color3.fromRGB(255,255,255),Enum.Font.GothamBold).ZIndex=12

local CloseBtn=mkBtn(Top,"✕",
    UDim2.new(0,30,0,24),UDim2.new(1,-36,0.5,-12),
    Color3.fromRGB(255,80,80),0.50)
CloseBtn.ZIndex=12

local Scroll=Instance.new("ScrollingFrame")
Scroll.Size=UDim2.new(1,-16,1,-50) Scroll.Position=UDim2.new(0,8,0,44)
Scroll.BackgroundTransparency=1 Scroll.ScrollBarThickness=3
Scroll.ScrollBarImageColor3=Color3.fromRGB(255,255,255)
Scroll.ScrollBarImageTransparency=0.5
Scroll.CanvasSize=UDim2.new(0,0,0,0)
Scroll.BorderSizePixel=0 Scroll.ZIndex=11 Scroll.Parent=Panel

local LL=Instance.new("UIListLayout")
LL.SortOrder=Enum.SortOrder.LayoutOrder LL.Padding=UDim.new(0,7) LL.Parent=Scroll
local LP2=Instance.new("UIPadding")
LP2.PaddingTop=UDim.new(0,4) LP2.PaddingLeft=UDim.new(0,4)
LP2.PaddingRight=UDim.new(0,4) LP2.Parent=Scroll

LL:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    Scroll.CanvasSize=UDim2.new(0,0,0,LL.AbsoluteContentSize.Y+12)
end)

local panelOpen=false
local function setPanel(v)
    panelOpen=v
    if v then
        Panel.Visible=true Panel.BackgroundTransparency=1
        TweenService:Create(Panel,TweenInfo.new(0.2),{BackgroundTransparency=0.68}):Play()
    else
        TweenService:Create(Panel,TweenInfo.new(0.17),{BackgroundTransparency=1}):Play()
        task.delay(0.18,function() Panel.Visible=false end)
    end
end
Pill.MouseButton1Click:Connect(function() pulse(Pill) setPanel(not panelOpen) end)
CloseBtn.MouseButton1Click:Connect(function() pulse(CloseBtn) setPanel(false) end)

-- ── UI ROW BUILDERS ──────────────────────────────────────────
local rowN=0
states={}  -- global toggle state table

local function mkSec(lbl)
    rowN=rowN+1
    local r=mkFrame(Scroll,UDim2.new(1,-8,0,20),UDim2.new(0,0,0,0),
        8,Color3.fromRGB(255,255,255),0.88)
    r.LayoutOrder=rowN r.ZIndex=12
    mkLabel(r,"  "..lbl:upper(),UDim2.new(1,0,1,0),UDim2.new(0,0,0,0),
        11,Color3.fromRGB(160,220,255)).ZIndex=13
end

local function mkTgl(lbl,def,cb)
    rowN=rowN+1
    local r=mkFrame(Scroll,UDim2.new(1,-8,0,38),UDim2.new(0,0,0,0),
        14,Color3.fromRGB(255,255,255),0.78)
    r.LayoutOrder=rowN r.ZIndex=12
    mkLabel(r,"  "..lbl,UDim2.new(0.65,0,1,0),UDim2.new(0,0,0,0),
        12,Color3.fromRGB(255,255,255)).ZIndex=13
    local b=mkBtn(r,def and"ON"or"OFF",
        UDim2.new(0,56,0,26),UDim2.new(1,-64,0.5,-13),
        def and Color3.fromRGB(80,220,140) or Color3.fromRGB(255,255,255),
        def and 0.42 or 0.65)
    b.ZIndex=13
    states[lbl]=def or false
    b.MouseButton1Click:Connect(function()
        pulse(b)
        states[lbl]=not states[lbl]
        b.Text=states[lbl] and"ON"or"OFF"
        tglColor(b,states[lbl])
        if cb then cb(states[lbl]) end
    end)
    return b
end

local function mkSlider(lbl,mn,mx,def,cb)
    rowN=rowN+1
    local r=mkFrame(Scroll,UDim2.new(1,-8,0,52),UDim2.new(0,0,0,0),
        14,Color3.fromRGB(255,255,255),0.78)
    r.LayoutOrder=rowN r.ZIndex=12
    mkLabel(r,"  "..lbl,UDim2.new(0.6,0,0,20),UDim2.new(0,0,0,0),12).ZIndex=13
    local vl=mkLabel(r,tostring(def),UDim2.new(0.35,0,0,20),
        UDim2.new(0.63,0,0,0),12,Color3.fromRGB(160,255,210),
        Enum.Font.GothamBold,Enum.TextXAlignment.Right)
    vl.ZIndex=13
    local track=mkFrame(r,UDim2.new(0.9,0,0,5),UDim2.new(0.05,0,0,32),
        4,Color3.fromRGB(255,255,255),0.72)
    track.ZIndex=13
    local fill=mkFrame(track,UDim2.new((def-mn)/(mx-mn),0,1,0),
        UDim2.new(0,0,0,0),4,Color3.fromRGB(100,210,255),0.28)
    fill.ZIndex=14
    local thumb=Instance.new("TextButton")
    thumb.Size=UDim2.new(0,20,0,20)
    thumb.Position=UDim2.new((def-mn)/(mx-mn),0,0.5,0)
    thumb.AnchorPoint=Vector2.new(0.5,0.5)
    thumb.BackgroundColor3=Color3.fromRGB(255,255,255)
    thumb.BackgroundTransparency=0.1 thumb.Text=""
    thumb.AutoButtonColor=false thumb.BorderSizePixel=0
    thumb.ZIndex=15 thumb.Parent=track
    local tc=Instance.new("UICorner") tc.CornerRadius=UDim.new(1,0) tc.Parent=thumb
    local val=def
    local dg=false
    thumb.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.Touch then dg=true end
    end)
    thumb.InputEnded:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.Touch then dg=false end
    end)
    track.InputChanged:Connect(function(i)
        if dg and i.UserInputType==Enum.UserInputType.Touch then
            local rel=math.clamp(
                (i.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)
            val=math.floor(mn+rel*(mx-mn)+0.5)
            fill.Size=UDim2.new(rel,0,1,0)
            thumb.Position=UDim2.new(rel,0,0.5,0)
            vl.Text=tostring(val)
            if cb then cb(val) end
        end
    end)
    return val
end

local function mkAct(lbl,btnTxt,cb)
    rowN=rowN+1
    local r=mkFrame(Scroll,UDim2.new(1,-8,0,38),UDim2.new(0,0,0,0),
        14,Color3.fromRGB(255,255,255),0.78)
    r.LayoutOrder=rowN r.ZIndex=12
    mkLabel(r,"  "..lbl,UDim2.new(0.55,0,1,0),UDim2.new(0,0,0,0),12).ZIndex=13
    local b=mkBtn(r,btnTxt,UDim2.new(0,76,0,26),
        UDim2.new(1,-84,0.5,-13),Color3.fromRGB(100,180,255),0.50)
    b.ZIndex=13
    b.MouseButton1Click:Connect(function() pulse(b) if cb then cb() end end)
    return b
end

-- ══════════════════════════════════════════════════════════════
--  BUILD ROWS
-- ══════════════════════════════════════════════════════════════

-- ─── SURVIVAL ─────────────────────────────────────────────────
mkSec("Survival")

mkTgl("Godmode",false,function(on)
    local h=lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if h and on then
        h.MaxHealth=1e6 h.Health=1e6
    end
end)

mkTgl("Inf Stamina",false,function(_)
    -- value hooks applied in hookCharStats — toggle just flips states[]
end)

mkTgl("Unlimited Block",false,function(_)
    -- same — value hooks watch states["Unlimited Block"]
end)

mkTgl("No Ragdoll",false,function(on)
    local h=lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if h then
        h:SetStateEnabled(Enum.HumanoidStateType.FallingDown, not on)
        h:SetStateEnabled(Enum.HumanoidStateType.Ragdoll,     not on)
    end
end)

-- ─── PUNCH MACROS ─────────────────────────────────────────────
mkSec("Punch Macros")

-- Auto Combo: jab L → jab R → hook L → hook R → upper L → upper R
mkTgl("Auto Combo",false,function(on)
    if on then
        task.spawn(function()
            local combo={
                PUNCH.JAB_L, PUNCH.JAB_R,
                PUNCH.HOOK_L, PUNCH.HOOK_R,
                PUNCH.UPPER_L, PUNCH.UPPER_R,
            }
            while states["Auto Combo"] do
                local btns=getPunchButtons()
                for _,idx in ipairs(combo) do
                    if not states["Auto Combo"] then break end
                    clickBtn(btns[idx])
                    task.wait(0.09)
                end
                task.wait(0.05)
            end
        end)
    end
end)

-- Auto Jab spam (fastest single punch)
mkTgl("Auto Jab Spam",false,function(on)
    if on then
        task.spawn(function()
            while states["Auto Jab Spam"] do
                local btns=getPunchButtons()
                clickBtn(btns[PUNCH.JAB_L])
                task.wait(0.04)
                clickBtn(btns[PUNCH.JAB_R])
                task.wait(0.04)
            end
        end)
    end
end)

-- Auto Uppercut loop
mkTgl("Auto Uppercut",false,function(on)
    if on then
        task.spawn(function()
            while states["Auto Uppercut"] do
                local btns=getPunchButtons()
                clickBtn(btns[PUNCH.UPPER_L])
                task.wait(0.07)
                clickBtn(btns[PUNCH.UPPER_R])
                task.wait(0.07)
            end
        end)
    end
end)

-- Auto Hook loop
mkTgl("Auto Hook",false,function(on)
    if on then
        task.spawn(function()
            while states["Auto Hook"] do
                local btns=getPunchButtons()
                clickBtn(btns[PUNCH.HOOK_L])
                task.wait(0.08)
                clickBtn(btns[PUNCH.HOOK_R])
                task.wait(0.08)
            end
        end)
    end
end)

-- Auto Body Shot
mkTgl("Auto Body Shot",false,function(on)
    if on then
        task.spawn(function()
            while states["Auto Body Shot"] do
                local btns=getPunchButtons()
                clickBtn(btns[PUNCH.BODY_L])
                task.wait(0.06)
                clickBtn(btns[PUNCH.BODY_R])
                task.wait(0.06)
            end
        end)
    end
end)

-- Spam ALL punches at max speed
mkTgl("Spam All Punches",false,function(on)
    if on then
        task.spawn(function()
            local all={
                PUNCH.JAB_L,PUNCH.JAB_R,
                PUNCH.HOOK_L,PUNCH.HOOK_R,
                PUNCH.UPPER_L,PUNCH.UPPER_R,
                PUNCH.BODY_L,PUNCH.BODY_R,
            }
            while states["Spam All Punches"] do
                local btns=getPunchButtons()
                for _,idx in ipairs(all) do
                    clickBtn(btns[idx])
                    task.wait(0.03)
                end
            end
        end)
    end
end)

-- Auto Block hold
mkTgl("Auto Block (hold)",false,function(on)
    task.spawn(function()
        while states["Auto Block (hold)"] do
            local btns=getPunchButtons()
            local blk=btns[PUNCH.BLOCK]
            if blk then
                blk.MouseButton1Down:Fire()
            end
            task.wait(0.05)
        end
        -- release block when toggled off
        local btns=getPunchButtons()
        local blk=btns and btns[PUNCH.BLOCK]
        if blk then blk.MouseButton1Up:Fire() end
    end)
end)

-- Auto Dodge spam
mkTgl("Auto Dodge",false,function(on)
    if on then
        task.spawn(function()
            while states["Auto Dodge"] do
                local btns=getPunchButtons()
                clickBtn(btns[PUNCH.DODGE_L])
                task.wait(0.15)
                clickBtn(btns[PUNCH.DODGE_R])
                task.wait(0.15)
            end
        end)
    end
end)

-- punch speed slider (delay between punches)
local punchDelay = 0.07
mkSlider("Punch Delay (ms)",10,200,70,function(v)
    punchDelay = v / 1000
end)

-- ─── MOVEMENT ─────────────────────────────────────────────────
mkSec("Movement")

mkSlider("Walk Speed",16,250,16,function(v)
    local h=lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if h then h.WalkSpeed=v end
end)

mkSlider("Jump Power",50,400,50,function(v)
    local h=lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if h then h.JumpPower=v end
end)

mkTgl("Infinite Jump",false,function(on)
    if on then
        UserInputService.JumpRequest:Connect(function()
            if states["Infinite Jump"] then
                local h=lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
                if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
            end
        end)
    end
end)

-- ─── RRB ACTIONS ──────────────────────────────────────────────
mkSec("RRB Actions")

mkAct("Skip Tutorial","FIRE",function()
    fire(RE_Event,{type="skipTutorial"})
    invoke(RF_Request,{action="skipTutorial"})
end)

mkAct("Claim Daily","FIRE",function()
    fire(RE_Event,{type="claimDaily"})
    invoke(RF_Request,{action="claimDailyReward"})
end)

mkAct("Reset Stats","FIRE",function()
    fire(RE_Event,{type="resetStats"})
end)

mkTgl("Auto Claim (60s)",false,function(on)
    if on then
        task.spawn(function()
            while states["Auto Claim (60s)"] do
                fire(RE_Event,{type="claimDaily"})
                invoke(RF_Request,{action="claimDailyReward"})
                task.wait(60)
            end
        end)
    end
end)

-- ─── MISC ─────────────────────────────────────────────────────
mkSec("Misc")

mkTgl("Anti AFK",false,function(on)
    if on then
        task.spawn(function()
            while states["Anti AFK"] do
                lp:Move(Vector3.zero) task.wait(55)
            end
        end)
    end
end)

mkTgl("ESP",false,function(on)
    for _,plr in ipairs(Players:GetPlayers()) do
        if plr~=lp and plr.Character then
            local root=plr.Character:FindFirstChild("HumanoidRootPart")
            if root then
                local ex=root:FindFirstChild("_ESP")
                if on and not ex then
                    local bb=Instance.new("BillboardGui")
                    bb.Name="_ESP" bb.AlwaysOnTop=true
                    bb.Size=UDim2.new(0,0,0,28) bb.StudsOffset=Vector3.new(0,3,0)
                    bb.Parent=root
                    local lb=Instance.new("TextLabel")
                    lb.Size=UDim2.new(0,110,0,28)
                    lb.Position=UDim2.new(0.5,-55,0,0)
                    lb.BackgroundColor3=Color3.fromRGB(0,0,0)
                    lb.BackgroundTransparency=0.4
                    lb.TextColor3=Color3.fromRGB(0,255,160)
                    lb.Text=plr.DisplayName
                    lb.TextSize=12 lb.Font=Enum.Font.GothamBold
                    lb.BorderSizePixel=0 lb.Parent=bb
                elseif not on and ex then ex:Destroy() end
            end
        end
    end
end)

mkTgl("Full Bright",false,function(on)
    local L=game:GetService("Lighting")
    L.Brightness=on and 10 or 1
    L.FogEnd=on and 1e6 or 1e4
    L.GlobalShadows=not on
end)

mkAct("Teleport Spawn","GO",function()
    local root=lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local sp=workspace:FindFirstChildOfClass("SpawnLocation")
    root.CFrame=sp and (sp.CFrame+Vector3.new(0,5,0)) or CFrame.new(0,10,0)
end)

-- ══════════════════════════════════════════════════════════════
--  HEARTBEAT GODMODE + STAMINA ENFORCEMENT
-- ══════════════════════════════════════════════════════════════

RunService.Heartbeat:Connect(function()
    local c=lp.Character
    if not c then return end
    local h=c:FindFirstChildOfClass("Humanoid")

    if states["Godmode"] and h then
        if h.Health < h.MaxHealth then
            h.Health = h.MaxHealth
        end
    end

    -- enforce all NumberValue / IntValue locks
    for _, v in ipairs(c:GetDescendants()) do
        if (v:IsA("NumberValue") or v:IsA("IntValue")) then
            local n = v.Name:lower()
            if states["Inf Stamina"] and
               (n=="stamina" or n=="energy" or n=="sp" or n=="stam") then
                if v.Value < 95 then v.Value = 100 end
            end
            if states["Unlimited Block"] and
               (n=="block" or n=="guard" or n=="blockstamina" or n=="guardstamina") then
                if v.Value < 95 then v.Value = 100 end
            end
        end
    end
end)

-- hook each new character
lp.CharacterAdded:Connect(function(char)
    task.wait(0.3)
    hookCharStats(char)
    local h=char:FindFirstChildOfClass("Humanoid")
    if h then
        h.WalkSpeed=16   -- will be overridden by slider if changed
        h.JumpPower=50
    end
end)

-- hook current character if already spawned
if lp.Character then
    hookCharStats(lp.Character)
end

print("[RRB v2] Loaded. Tap ☰ RRB button.")
