--!nonstrict
--[[
    school.lua
    liquid glass panel · mobile ready
    target: 119167442172024 (school brawl)
    features: hitbox expander + visualiser, player esp, speed / jump / noclip,
              door + trash + player teleports, auto trash sweep, claim sweep,
              server list + hop, phone cash, remote probe deck, token bucket
    close: X uses Activated so mouse and touch both work
    launcher: drag it anywhere, tap to open
]]

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local TweenService      = game:GetService("TweenService")
local UserInputService  = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting          = game:GetService("Lighting")
local HttpService       = game:GetService("HttpService")

local lp = Players.LocalPlayer
if not lp then
	warn("[school] no LocalPlayer")
	return
end

if type(_G.__school_cleanup) == "function" then
	pcall(_G.__school_cleanup)
end

local connections = {}
local screen

local function track(conn)
	table.insert(connections, conn)
	return conn
end

local function create(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function tween(inst, goal, time, style)
	local tw = TweenService:Create(
		inst,
		TweenInfo.new(time or 0.18, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		goal
	)
	tw:Play()
	return tw
end

local function stage(msg)
	print("[school] " .. msg)
end

local function rname(len)
	local pool = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
	local out = {}
	for i = 1, (len or 12) do
		local n = math.random(1, #pool)
		out[i] = pool:sub(n, n)
	end
	return table.concat(out)
end

-- ── config ──────────────────────────────────────────────────────────────────

local cfg = {
	-- character
	walkSpeed = 16,
	jumpPower = 50,
	infJump = false,
	noclip = false,
	antiAfk = true,
	-- combat
	hb = false,
	hbSize = 8,
	hbPlayers = true,
	hbVis = false,
	hbAlpha = 45,
	-- esp
	esp = false,
	espTracers = false,
	-- farm
	autoTrash = false,
	trashDelay = 1.5,
	autoWeekly = false,
	autoEvent = false,
	autoQuest = false,
	autoLuck = false,
	-- phone
	lastCashTarget = "",
	lastTarget = "",
	lastCashAmount = 100,
	-- remote deck
	adonisGuard = false,
	stealth = true,
	jitter = 0.35,
	rate = 8,
	maxTokens = 12,
	guiProtect = true,
	randomNames = true,
	-- shell
	uiScale = 1,
	blur = true,
	log = true,
}

local DEFAULTS = {}
for k, v in pairs(cfg) do
	DEFAULTS[k] = v
end

local SAVE_KEYS = {
	"walkSpeed", "jumpPower", "infJump", "noclip", "antiAfk",
	"hb", "hbSize", "hbPlayers", "hbVis", "hbAlpha",
	"esp", "espTracers",
	"autoTrash", "trashDelay", "autoWeekly", "autoEvent", "autoQuest", "autoLuck",
	"lastCashTarget", "lastCashAmount", "lastTarget",
	"adonisGuard", "stealth", "jitter", "rate", "maxTokens", "guiProtect", "randomNames",
	"uiScale", "blur", "log",
}

local CONFIG_PATH = "school_config.json"

local function serializeConfig()
	local data = {}
	for _, key in ipairs(SAVE_KEYS) do
		data[key] = cfg[key]
	end
	local ok, json = pcall(function()
		return HttpService:JSONEncode(data)
	end)
	if ok and type(json) == "string" then
		return json
	end
	return "{}"
end

local function writeFile(path, body)
	if type(writefile) == "function" then
		local ok = pcall(writefile, path, body)
		return ok
	end
	if type(isfile) == "function" then
		return false
	end
	return false
end

local function readFile(path)
	if type(readfile) ~= "function" then
		return nil
	end
	local ok, body = pcall(readfile, path)
	if ok and type(body) == "string" then
		return body
	end
	return nil
end

local function saveConfig()
	local ok = writeFile(CONFIG_PATH, serializeConfig())
	return ok
end

local function loadConfig()
	local body = readFile(CONFIG_PATH)
	if not body then
		return false
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(body)
	end)
	if not ok or type(data) ~= "table" then
		return false
	end
	for _, key in ipairs(SAVE_KEYS) do
		if data[key] ~= nil then
			cfg[key] = data[key]
		end
	end
	return true
end

local saveQueued = false
local function queueSave()
	if saveQueued then
		return
	end
	saveQueued = true
	task.delay(1.5, function()
		saveQueued = false
		saveConfig()
	end)
end

local configLoaded = loadConfig()

local COL = {
	bg = Color3.fromRGB(14, 16, 24),
	text = Color3.fromRGB(236, 240, 250),
	sub = Color3.fromRGB(148, 157, 180),
	cyan = Color3.fromRGB(111, 231, 255),
	violet = Color3.fromRGB(167, 139, 250),
	pink = Color3.fromRGB(255, 122, 198),
	danger = Color3.fromRGB(255, 108, 122),
}

local RS = ReplicatedStorage

local function ev(path)
	local node = RS
	for part in string.gmatch(path, "[^.]+") do
		node = node:FindFirstChild(part)
		if not node then
			return nil
		end
	end
	return node
end

local REMOTES = {
	speed      = "SetPlayerSpeed",
	coins      = "GiveCoins",
	adminGrant = "GrantAdmin",
	adminGive  = "Events.AdminGiveFunction",
	gangAdmin  = "Events.GangAdminFunction",
	trash      = "Events.TrashCleaningEvent",
	weekly     = "Events.WeeklyRewardsEvent",
	eventClaim = "Events.EventRewardClaim",
	quest      = "Events.QuestEvent",
	luck       = "Events.LuckPotionEvent",
	serverList = "Events.ServerListFunction",
	serverTp   = "Events.ServerTeleportEvent",
	roleSwitch = "Events.RoleSwitchFunction",
	parry      = "Events.ParryEvent",
	slam       = "Events.SlamEvent",
	heavy      = "Events.HeavyEvent",
	clash      = "Events.ClashEvent",
	combat     = "Events.CombatEvent",
	block      = "Events.BlockEvent",
	hitReact   = "Events.HitReactionEvent",
	food       = "Events.BuyFoodFunction",
	janitor    = "Events.JanitorPurchaseFunction",
	cosmetic   = "Events.CosmeticInventoryEvent",
	cashJay    = "stxPhoneSystem#RS@1.1.Events.cashJayFunction",
	phoneMsg   = "stxPhoneSystem#RS@1.1.Events.messageFunction",
	twitter    = "stxPhoneSystem#RS@1.1.Events.twitterFunction",
	mobile     = "Events.MobileLayoutFunction",
	profile    = "Events.ProfileFunction",
	staff      = "AegisNet.StaffRequest",
}

local function remoteObj(name)
	local path = REMOTES[name] or name
	if path == "Events" then
		return RS:FindFirstChild("Events")
	end
	return ev(path)
end

-- ── token bucket ────────────────────────────────────────────────────────────

local tokens = cfg.maxTokens
local lastRefill = os.clock()

local function refill()
	local now = os.clock()
	local dt = now - lastRefill
	lastRefill = now
	tokens = math.min(cfg.maxTokens, tokens + dt * cfg.rate)
end

local function spend()
	refill()
	if tokens < 1 then
		local waitFor = (1 - tokens) / math.max(cfg.rate, 0.5)
		task.wait(waitFor)
		refill()
	end
	tokens = tokens - 1
end

-- ── adonis guard ────────────────────────────────────────────────────────────

local adonisStop

local function startAdonisGuard()
	local env = (type(getrenv) == "function" and getrenv()) or getfenv()
	local gc_fn = rawget(_G, "getgc") or getgc
	local hook_fn = rawget(_G, "hookfunction") or hookfunction
	local wrap = rawget(_G, "newcclosure") or newcclosure
	if type(wrap) ~= "function" then
		wrap = function(fn)
			return fn
		end
	end

	if type(gc_fn) ~= "function" or type(hook_fn) ~= "function" then
		logLine("adonis guard: executor lacks getgc/hookfunction")
		return nil
	end

	pcall(function()
		setthreadidentity(7)
	end)

	local st = { detected = nil, kill = nil, rehooked = 0, scans = 0 }
	local seen_d = {}
	local seen_k = {}
	local originals = {}
	local dead = false

	local function fake_info(opts)
		if type(opts) ~= "string" or opts == "" then
			opts = "slnaf"
		end
		local out = {}
		for ch in string.gmatch(opts, ".") do
			if ch == "s" then
				out[#out + 1] = "[C]"
			elseif ch == "l" then
				out[#out + 1] = -1
			elseif ch == "n" then
				out[#out + 1] = ""
			elseif ch == "a" then
				out[#out + 1] = false
			elseif ch == "f" then
				out[#out + 1] = st.detected or st.kill
			end
		end
		if #out == 0 then
			return nil
		elseif #out == 1 then
			return out[1]
		end
		return table.unpack(out)
	end

	local target_info = env.debug and env.debug.info
	if type(target_info) == "function" and not originals.info then
		originals.info = target_info
		pcall(hook_fn, target_info, wrap(function(a, b, ...)
			if st.detected and rawequal(a, st.detected) then
				return fake_info(b)
			end
			if st.kill and rawequal(a, st.kill) then
				return fake_info(b)
			end
			return target_info(a, b, ...)
		end))
	end

	local function hook_detected(fn)
		if seen_d[fn] then
			return
		end
		local ok = pcall(hook_fn, fn, wrap(function(Action, Info)
			if Action ~= "_" then
				logLine(string.format("adonis swallowed %s · %s", tostring(Action), tostring(Info)))
			end
			return true
		end))
		if ok then
			seen_d[fn] = true
			st.detected = fn
			st.rehooked = st.rehooked + 1
			logLine("adonis Detected hooked")
		end
	end

	local function hook_kill(fn)
		if seen_k[fn] then
			return
		end
		local ok = pcall(hook_fn, fn, wrap(function(Info)
			logLine("adonis Kill swallowed · " .. tostring(Info))
			return nil
		end))
		if ok then
			seen_k[fn] = true
			st.kill = fn
			st.rehooked = st.rehooked + 1
			logLine("adonis Kill hooked")
		end
	end

	local function scan()
		if dead then
			return
		end
		st.scans = st.scans + 1
		local ok, gc = pcall(gc_fn, true)
		if not ok or type(gc) ~= "table" then
			return
		end
		for _, v in pairs(gc) do
			if typeof(v) == "table" then
				local d = rawget(v, "Detected")
				if typeof(d) == "function" then
					hook_detected(d)
				end
				local k = rawget(v, "Kill")
				if typeof(k) == "function" and rawget(v, "Variables") ~= nil and rawget(v, "Process") ~= nil then
					hook_kill(k)
				end
			end
		end
	end

	local thread = task.spawn(function()
		while not dead do
			task.wait(1.5)
			pcall(scan)
		end
	end)

	scan()

	return function()
		dead = true
		pcall(task.cancel, thread)
		if type(restorefunction) == "function" then
			for _, old in pairs(originals) do
				pcall(restorefunction, old)
			end
		end
		originals = {}
		st.detected = nil
		st.kill = nil
		logLine("adonis guard stopped")
	end
end

-- ── remote plumbing ─────────────────────────────────────────────────────────

local logBuf = {}
local logRef

local function logLine(msg)
	local stamp = string.format("%02d:%02d:%02d", os.date("*t").hour, os.date("*t").min, os.date("*t").sec)
	local line = "[" .. stamp .. "] " .. tostring(msg)
	table.insert(logBuf, 1, line)
	while #logBuf > 40 do
		table.remove(logBuf)
	end
	if cfg.log and logRef then
		logRef.Text = table.concat(logBuf, "\n")
	end
end

local function fire(name, ...)
	local obj = remoteObj(name)
	if not obj then
		logLine("missing remote " .. tostring(name))
		return nil
	end
	if cfg.stealth then
		spend()
		if cfg.jitter > 0 then
			task.wait(math.random() * cfg.jitter)
		end
	end
	local args = table.pack(...)
	local ok, result = pcall(function()
		if obj:IsA("RemoteFunction") then
			return obj:InvokeServer(table.unpack(args, 1, args.n))
		end
		obj:FireServer(table.unpack(args, 1, args.n))
		return true
	end)
	if not ok then
		logLine("fire " .. name .. " failed: " .. tostring(result))
		return nil
	end
	logLine("fire " .. name .. " -> " .. tostring(result))
	return result
end

-- ── character helpers ───────────────────────────────────────────────────────

local function charOf(plr)
	local ch = plr and plr.Character
	if ch and ch.Parent then
		return ch
	end
	return nil
end

local function hrpOf(plr)
	local ch = charOf(plr)
	if not ch then
		return nil
	end
	return ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Torso")
end

local function humOf(plr)
	local ch = charOf(plr)
	if not ch then
		return nil
	end
	return ch:FindFirstChildOfClass("Humanoid")
end

local function myChar()
	return charOf(lp)
end

local function myHrp()
	return hrpOf(lp)
end

local function myHum()
	return humOf(lp)
end

local function teleportTo(vec)
	local root = myHrp()
	if not root then
		return false
	end
	root.CFrame = CFrame.new(vec + Vector3.new(0, 3, 0))
	return true
end

-- ── hitbox ──────────────────────────────────────────────────────────────────

local hitboxRestore = {}

local function applyHitbox()
	for _, plr in ipairs(Players:GetPlayers()) do
		local skip = (plr == lp and not cfg.hbPlayers)
		local hrp = (not skip) and hrpOf(plr) or nil
		if hrp then
			if cfg.hb then
				if not hitboxRestore[hrp] then
					hitboxRestore[hrp] = { size = hrp.Size, transp = hrp.Transparency, touch = hrp.CanTouch }
				end
				hrp.Size = Vector3.new(cfg.hbSize, cfg.hbSize, cfg.hbSize)
				hrp.CanTouch = true
				hrp.Transparency = cfg.hbVis and (cfg.hbAlpha / 100) or 1
			elseif hitboxRestore[hrp] then
				local old = hitboxRestore[hrp]
				hrp.Size = old.size
				hrp.Transparency = old.transp
				hrp.CanTouch = old.touch
				hitboxRestore[hrp] = nil
			end
		end
	end
end

local function restoreHitboxes()
	for hrp, old in pairs(hitboxRestore) do
		if hrp and hrp.Parent then
			pcall(function()
				hrp.Size = old.size
				hrp.Transparency = old.transp
				hrp.CanTouch = old.touch
			end)
		end
	end
	hitboxRestore = {}
end

-- ── esp ─────────────────────────────────────────────────────────────────────

local espObjects = {}
local espHp = {}

local function clearEsp()
	for plr, obj in pairs(espObjects) do
		if obj and obj.Parent then
			obj:Destroy()
		end
		espObjects[plr] = nil
		espHp[plr] = nil
	end
end

local function buildEsp()
	clearEsp()
	if not cfg.esp then
		return
	end
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = (plr ~= lp) and hrpOf(plr) or nil
		if hrp then
		local tag = create("BillboardGui", {
			Name = "school_esp",
			Adornee = hrp,
			Size = UDim2.fromOffset(120, 34),
			StudsOffset = Vector3.new(0, 2.6, 0),
			AlwaysOnTop = true,
		}, hrp)
		create("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 11,
			TextColor3 = COL.cyan,
			TextStrokeTransparency = 0.4,
			Text = plr.Name,
		}, tag)
		local hp = create("TextLabel", {
			Position = UDim2.fromOffset(0, 15),
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundTransparency = 1,
			Font = Enum.Font.Code,
			TextSize = 10,
			TextColor3 = COL.sub,
			TextStrokeTransparency = 0.5,
			Text = "—",
		}, tag)
		espObjects[plr] = tag
		espHp[plr] = hp
		end
	end
end

local tracerFolder

local function tracerLoop()
	if tracerFolder then
		tracerFolder:Destroy()
		tracerFolder = nil
	end
	if not (cfg.esp and cfg.espTracers) then
		return
	end
	tracerFolder = create("Folder", { Name = "school_tracers" }, screen)
end

-- ── loops ───────────────────────────────────────────────────────────────────

local loops = {}

local function startLoop(name, fn)
	loops[name] = task.spawn(function()
		while loops[name] do
			local ok, err = pcall(fn)
			if not ok then
				logLine(name .. " loop: " .. tostring(err))
			end
			task.wait(0.25)
		end
	end)
end

local function stopLoop(name)
	loops[name] = nil
end

local function characterLoop()
	local hum = myHum()
	local root = myHrp()
	if hum then
		hum.WalkSpeed = cfg.walkSpeed
		hum.UseJumpPower = true
		hum.JumpPower = cfg.jumpPower
		if cfg.infJump then
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
			if hum:GetState() == Enum.HumanoidStateType.Freefall and UserInputService:IsKeyDown(Enum.KeyCode.Space) then
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end
	end
	if root then
		if cfg.noclip then
			for _, part in ipairs(myChar():GetDescendants()) do
				if part:IsA("BasePart") then
					part.CanCollide = false
				end
			end
		else
			for _, part in ipairs(myChar():GetDescendants()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
					pcall(function()
						part.CanCollide = true
					end)
				end
			end
		end
	end
end

local function hitboxLoop()
	applyHitbox()
	for plr, gui in pairs(espObjects) do
		if gui and gui.Parent then
			local hum = humOf(plr)
			local hp = espHp[plr]
			if hum and hp then
				hp.Text = string.format("%d / %d", math.floor(hum.Health), math.floor(hum.MaxHealth))
			end
		end
	end
end

local function trashLoop()
	if not cfg.autoTrash then
		return
	end
	local trash = workspace:FindFirstChild("Trash")
	if trash then
		for _, item in ipairs(trash:GetChildren()) do
			local cd = item:FindFirstChildOfClass("ClickDetector")
			if cd then
				pcall(function()
					fireclickdetector(cd)
				end)
			end
		end
	end
	fire("trash", "clean")
	task.wait(cfg.trashDelay)
end

local function claimLoop()
	if cfg.autoWeekly then
		fire("weekly", "claim")
		task.wait(0.4)
	end
	if cfg.autoEvent then
		fire("eventClaim", "claim")
		task.wait(0.4)
	end
	if cfg.autoQuest then
		for i = 1, 6 do
			fire("quest", i)
			task.wait(0.25)
		end
	end
	if cfg.autoLuck then
		fire("luck", "use")
		task.wait(0.4)
	end
	task.wait(2)
end

local function statusLoop()
	refreshStatus()
end

-- ── teleport targets ────────────────────────────────────────────────────────

local DOORS = {}
local function scanDoors()
	DOORS = {}
	local doors = workspace:FindFirstChild("Doors")
	if not doors then
		return
	end
	for _, d in ipairs(doors:GetChildren()) do
		local pivot = d:FindFirstChild("Proximity")
		if pivot then
			table.insert(DOORS, d)
		end
	end
end

local function teleportDoor(index)
	local d = DOORS[index]
	if not d then
		return false, "no door " .. tostring(index)
	end
	local target = (d:FindFirstChild("Door") or d:FindFirstChildOfClass("BasePart") or d)
	local pos
	if target:IsA("Model") then
		pos = target:GetPivot().Position
	elseif target:IsA("BasePart") then
		pos = target.Position
	end
	if not pos then
		return false, "no pivot"
	end
	return teleportTo(pos), d.Name
end

local function teleportTrash()
	local trash = workspace:FindFirstChild("Trash")
	if not trash then
		return false
	end
	local first = trash:GetChildren()[1]
	if not first then
		return false
	end
	if first:IsA("BasePart") then
		return teleportTo(first.Position)
	end
	local part = first:FindFirstChildOfClass("BasePart")
	if part then
		return teleportTo(part.Position)
	end
	return false
end

local function teleportPlayer(name)
	local plr = Players:FindFirstChild(name)
	local hrp = hrpOf(plr)
	if not hrp then
		return false, "no root"
	end
	return teleportTo(hrp.Position), plr.Name
end

-- ── server list ─────────────────────────────────────────────────────────────

local serverCache = {}

local function refreshServers()
	local data = fire("serverList")
	if type(data) == "table" then
		serverCache = data
		logLine("server list: " .. tostring(#data) .. " entries")
	end
	return serverCache
end

local function joinServer(jobId)
	if type(jobId) ~= "string" then
		return false
	end
	fire("serverTp", jobId)
	return true
end

-- ── ui helpers ──────────────────────────────────────────────────────────────

local function addRipple(button, color)
	button.ClipsDescendants = true
	track(button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local dot = create("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				input.Position.X - button.AbsolutePosition.X,
				input.Position.Y - button.AbsolutePosition.Y
			),
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = color or COL.cyan,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
		}, button)
		create("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
		tween(dot, {
			Size = UDim2.fromOffset(button.AbsoluteSize.X * 2.2, button.AbsoluteSize.X * 2.2),
			BackgroundTransparency = 1,
		}, 0.45)
		task.delay(0.5, function()
			if dot and dot.Parent then
				dot:Destroy()
			end
		end)
	end))
end

local layoutIndex = 0
local function nextOrder()
	layoutIndex = layoutIndex + 1
	return layoutIndex
end

local syncers = {}

local function addSection(parent, text)
	local label = create("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = COL.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = nextOrder(),
	}, parent)
	create("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 4) }, label)
	return label
end

local function makeToggleRow(parent, title, desc, key, onChange)
	local row = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 46),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.94,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = nextOrder(),
	}, parent)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, row)
	create("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Transparency = 0.92,
		Thickness = 1,
	}, row)

	local accent = create("Frame", {
		Size = UDim2.fromOffset(3, 18),
		Position = UDim2.fromOffset(10, 14),
		BackgroundColor3 = COL.violet,
		BorderSizePixel = 0,
	}, row)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, accent)

	create("TextLabel", {
		Position = UDim2.fromOffset(22, 6),
		Size = UDim2.new(1, -86, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = COL.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
	}, row)

	create("TextLabel", {
		Position = UDim2.fromOffset(22, 22),
		Size = UDim2.new(1, -86, 0, 13),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = COL.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = desc,
	}, row)

	local pill = create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(38, 20),
		BackgroundColor3 = Color3.fromRGB(48, 52, 68),
		BorderSizePixel = 0,
	}, row)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, pill)

	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(210, 216, 232),
		BorderSizePixel = 0,
	}, pill)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)

	local function render()
		local on = cfg[key] and true or false
		tween(knob, { Position = UDim2.new(0, on and 21 or 3, 0.5, 0) }, 0.16)
		pill.BackgroundColor3 = on and COL.violet or Color3.fromRGB(48, 52, 68)
		accent.BackgroundColor3 = on and COL.cyan or COL.violet
	end

	track(row.Activated:Connect(function()
		cfg[key] = not cfg[key]
		render()
		queueSave()
		if onChange then
			onChange(cfg[key])
		end
	end))

	track(row.MouseEnter:Connect(function()
		tween(row, { BackgroundTransparency = 0.88 }, 0.12)
	end))
	track(row.MouseLeave:Connect(function()
		tween(row, { BackgroundTransparency = 0.94 }, 0.12)
	end))

	addRipple(row, COL.cyan)
	render()
	syncers[#syncers + 1] = render
	return row
end

local function makeSliderRow(parent, title, key, min, max, opts)
	opts = opts or {}
	local suffix = opts.suffix or ""
	local step = opts.step or 1
	local fmt = opts.fmt

	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, 62),
		BackgroundTransparency = 1,
		LayoutOrder = nextOrder(),
	}, parent)

	create("TextLabel", {
		Position = UDim2.fromOffset(14, 4),
		Size = UDim2.new(0.6, 0, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = COL.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
	}, row)

	local initial = tonumber(cfg[key]) or min

	local valueLabel = create("TextLabel", {
		Position = UDim2.new(1, -110, 0, 4),
		Size = UDim2.fromOffset(96, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextColor3 = COL.cyan,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = fmt and fmt(initial) or (tostring(initial) .. suffix),
	}, row)

	local trackBar = create("Frame", {
		Position = UDim2.fromOffset(14, 40),
		Size = UDim2.new(1, -28, 0, 4),
		BackgroundColor3 = Color3.fromRGB(64, 70, 92),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, row)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, trackBar)

	local fraction = math.clamp((initial - min) / (max - min), 0, 1)
	local fill = create("Frame", {
		Size = UDim2.fromScale(fraction, 1),
		BackgroundColor3 = COL.cyan,
		BorderSizePixel = 0,
	}, trackBar)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	create("UIGradient", { Color = ColorSequence.new(COL.cyan, COL.violet) }, fill)

	local knob = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(fraction, 0, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(240, 244, 255),
		BorderSizePixel = 0,
	}, trackBar)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
	create("UIStroke", { Color = Color3.new(0, 0, 0), Transparency = 0.7, Thickness = 1 }, knob)

	local hit = create("Frame", {
		Position = UDim2.fromOffset(4, 30),
		Size = UDim2.new(1, -8, 0, 28),
		BackgroundTransparency = 1,
		Active = true,
	}, row)

	local dragging = false

	local function snap(value)
		local steps = math.floor((value - min) / step + 0.5)
		return math.clamp(min + steps * step, min, max)
	end

	local function setValue(value, fireChange)
		value = snap(value)
		cfg[key] = value
		local f = math.clamp((value - min) / (max - min), 0, 1)
		fill.Size = UDim2.fromScale(f, 1)
		knob.Position = UDim2.new(f, 0, 0.5, 0)
		valueLabel.Text = fmt and fmt(value) or (tostring(value) .. suffix)
		if fireChange then
			if opts.onChange then
				opts.onChange(value)
			end
			queueSave()
		end
	end

	local function updateFromX(x)
		local abs = trackBar.AbsolutePosition.X
		local width = math.max(trackBar.AbsoluteSize.X, 1)
		local frac = math.clamp((x - abs) / width, 0, 1)
		setValue(min + (max - min) * frac, true)
	end

	track(hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			updateFromX(input.Position.X)
		end
	end))

	track(UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			updateFromX(input.Position.X)
		end
	end))

	track(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	setValue(initial, false)
	syncers[#syncers + 1] = function()
		setValue(cfg[key], false)
	end
	return row
end

local function makeActionRow(parent, title, desc, onPress)
	local row = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = nextOrder(),
	}, parent)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, row)
	create("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Transparency = 0.92,
		Thickness = 1,
	}, row)

	create("TextLabel", {
		Position = UDim2.fromOffset(22, 5),
		Size = UDim2.new(1, -30, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = COL.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
	}, row)

	local descLabel = create("TextLabel", {
		Position = UDim2.fromOffset(22, 21),
		Size = UDim2.new(1, -30, 0, 13),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 10,
		TextColor3 = COL.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = desc,
	}, row)

	track(row.Activated:Connect(function()
		onPress(row, descLabel)
	end))
	addRipple(row, COL.violet)
	return row, descLabel
end

local function makeInputRow(parent, title, key, placeholder)
	local row = create("Frame", {
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.94,
		LayoutOrder = nextOrder(),
	}, parent)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, row)
	create("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.92 }, row)

	create("TextLabel", {
		Position = UDim2.fromOffset(14, 4),
		Size = UDim2.new(0.5, 0, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		TextColor3 = COL.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = title,
	}, row)

	local box = create("TextBox", {
		Position = UDim2.fromOffset(14, 24),
		Size = UDim2.new(1, -28, 0, 24),
		BackgroundColor3 = Color3.fromRGB(10, 12, 18),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Font = Enum.Font.Code,
		TextSize = 12,
		TextColor3 = COL.cyan,
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		PlaceholderText = placeholder or "",
		PlaceholderColor3 = COL.sub,
		Text = tostring(cfg[key] or ""),
	}, row)
	create("UICorner", { CornerRadius = UDim.new(0, 8) }, box)
	create("UIPadding", { PaddingLeft = UDim.new(0, 8) }, box)

	track(box.FocusLost:Connect(function()
		cfg[key] = box.Text
		queueSave()
	end))
	return box
end

-- ── mount ───────────────────────────────────────────────────────────────────

local function mount(gui)
	local attempts = {}

	attempts[#attempts + 1] = function()
		if type(gethui) == "function" then
			local ok, c = pcall(gethui)
			if ok and c then
				return c, "gethui"
			end
		end
		return nil
	end

	attempts[#attempts + 1] = function()
		local ok, c = pcall(function()
			return game:GetService("CoreGui")
		end)
		if ok and c then
			return c, "coregui"
		end
		return nil
	end

	attempts[#attempts + 1] = function()
		local ok, c = pcall(function()
			return lp:WaitForChild("PlayerGui", 8)
		end)
		if ok and c then
			return c, "playergui"
		end
		return nil
	end

	for _, fn in ipairs(attempts) do
		local ok, parent, label = pcall(fn)
		if ok and parent then
			local placed = pcall(function()
				gui.Parent = parent
			end)
			if placed and gui.Parent then
				stage("mounted on " .. tostring(label))
				return true, label
			end
		end
	end
	return false, nil
end

local function viewport()
	local cam = workspace.CurrentCamera
	if cam then
		local ok, v = pcall(function()
			return cam.ViewportSize
		end)
		if ok and typeof(v) == "Vector2" and v.X > 0 and v.Y > 0 then
			return v
		end
	end
	return Vector2.new(1280, 720)
end

-- ── build ───────────────────────────────────────────────────────────────────

local unload
local refreshStatus
local applyFit
local hudLine, hudDetail
local blur

local function build()
	local gui = create("ScreenGui", {
		Name = cfg.randomNames and rname(9) or "school",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 9999,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	local mounted = mount(gui)
	if not mounted then
		error("could not mount ScreenGui on gethui / CoreGui / PlayerGui")
	end
	screen = gui

	blur = create("BlurEffect", {
		Name = cfg.randomNames and rname(6) or "school_blur",
		Size = 18,
		Enabled = cfg.blur,
	}, Lighting)

	-- floating launcher
	local float = create("Frame", {
		Name = "float",
		Size = UDim2.fromOffset(52, 52),
		Position = UDim2.fromOffset(20, 220),
		BackgroundColor3 = COL.bg,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, gui)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, float)

	local floatStroke = create("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Transparency = 0.8,
		Thickness = 1,
	}, float)
	create("UIGradient", { Color = ColorSequence.new(COL.cyan, COL.violet), Rotation = 30 }, floatStroke)

	local floatGlow = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
	}, float)
	create("UIGradient", {
		Color = ColorSequence.new(COL.violet, COL.cyan),
		Transparency = NumberSequence.new(0.55, 1),
		Rotation = 135,
	}, floatGlow)

	local crossH = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(18, 2),
		BackgroundColor3 = Color3.fromRGB(240, 244, 255),
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, float)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, crossH)

	local crossV = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(2, 18),
		BackgroundColor3 = Color3.fromRGB(240, 244, 255),
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, float)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, crossV)

	local crossDot = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BackgroundColor3 = COL.cyan,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, float)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, crossDot)

	-- panel
	local panel = create("Frame", {
		Name = "panel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(292, 486),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)

	local fitScale = create("UIScale", { Scale = 1 }, panel)

	local shadow = create("Frame", {
		Position = UDim2.fromOffset(0, 9),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.62,
		BorderSizePixel = 0,
		ZIndex = 0,
	}, panel)
	create("UICorner", { CornerRadius = UDim.new(0, 22) }, shadow)

	local shadowSoft = create("Frame", {
		Position = UDim2.fromOffset(0, 20),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
		ZIndex = 0,
	}, panel)
	create("UICorner", { CornerRadius = UDim.new(0, 24) }, shadowSoft)

	local body = create("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = COL.bg,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 1,
	}, panel)
	create("UICorner", { CornerRadius = UDim.new(0, 20) }, body)

	local bodyStroke = create("UIStroke", {
		Color = Color3.new(1, 1, 1),
		Transparency = 0.84,
		Thickness = 1,
	}, body)
	create("UIGradient", {
		Color = ColorSequence.new(COL.cyan, COL.violet, COL.pink),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.5, 0.95),
			NumberSequenceKeypoint.new(1, 0.6),
		}),
		Rotation = 35,
	}, bodyStroke)

	local orbA = create("Frame", {
		Position = UDim2.fromOffset(-90, -110),
		Size = UDim2.fromOffset(230, 230),
		BackgroundColor3 = COL.violet,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, body)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, orbA)
	create("UIGradient", {
		Color = ColorSequence.new(COL.violet, COL.cyan),
		Transparency = NumberSequence.new(0.25, 1),
		Rotation = 140,
	}, orbA)

	local orbB = create("Frame", {
		Position = UDim2.fromOffset(130, 280),
		Size = UDim2.fromOffset(210, 210),
		BackgroundColor3 = COL.cyan,
		BackgroundTransparency = 0.62,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, body)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, orbB)
	create("UIGradient", {
		Color = ColorSequence.new(COL.cyan, COL.pink),
		Transparency = NumberSequence.new(0.3, 1),
		Rotation = 20,
	}, orbB)

	local header = create("Frame", {
		Size = UDim2.new(1, 0, 0, 50),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, body)

	local dragZone = create("Frame", {
		Size = UDim2.new(1, -58, 1, 0),
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 3,
	}, header)

	local logo = create("Frame", {
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.fromOffset(14, 11),
		BackgroundColor3 = COL.violet,
		BorderSizePixel = 0,
	}, dragZone)
	create("UICorner", { CornerRadius = UDim.new(0, 9) }, logo)
	create("UIGradient", { Color = ColorSequence.new(COL.cyan, COL.violet), Rotation = 40 }, logo)

	local logoH = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(12, 1.5),
		BackgroundColor3 = Color3.fromRGB(14, 16, 24),
		BorderSizePixel = 0,
		ZIndex = 5,
	}, logo)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, logoH)

	local logoV = create("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1.5, 12),
		BackgroundColor3 = Color3.fromRGB(14, 16, 24),
		BorderSizePixel = 0,
		ZIndex = 5,
	}, logo)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, logoV)

	create("TextLabel", {
		Position = UDim2.fromOffset(50, 9),
		Size = UDim2.new(1, -110, 0, 16),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = COL.text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "school · 119167442172024",
		ZIndex = 4,
	}, dragZone)

	create("TextLabel", {
		Position = UDim2.fromOffset(50, 24),
		Size = UDim2.new(1, -110, 0, 13),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 9,
		TextColor3 = COL.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = cfg.randomNames and rname(8) or "liquid glass",
		ZIndex = 4,
	}, dragZone)

	local closeButton = create("TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Text = "×",
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		TextColor3 = COL.text,
		AutoButtonColor = false,
		ZIndex = 5,
	}, header)
	create("UICorner", { CornerRadius = UDim.new(0, 10) }, closeButton)
	create("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.88 }, closeButton)

	local scroller = create("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 1, -80),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = COL.violet,
		ScrollBarImageTransparency = 0.4,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 3,
	}, body)

	local content = create("Frame", {
		Size = UDim2.new(1, -20, 0, 0),
		Position = UDim2.fromOffset(10, 4),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 3,
	}, scroller)

	create("UIPadding", {
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 10),
	}, content)

	create("UIListLayout", {
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, content)

	-- footer
	local footer = create("Frame", {
		Position = UDim2.new(0, 0, 1, -26),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, body)

	local statusDot = create("Frame", {
		Size = UDim2.fromOffset(6, 6),
		Position = UDim2.fromOffset(16, 10),
		BackgroundColor3 = COL.sub,
		BorderSizePixel = 0,
	}, footer)
	create("UICorner", { CornerRadius = UDim.new(1, 0) }, statusDot)

	local statusLabel = create("TextLabel", {
		Position = UDim2.fromOffset(28, 4),
		Size = UDim2.new(1, -100, 0, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		TextColor3 = COL.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "idle",
	}, footer)

	-- ── sections ────────────────────────────────────────────────────────────

	addSection(content, "CHARACTER")

	makeSliderRow(content, "Walk speed", "walkSpeed", 16, 200, {
		suffix = " ws",
		onChange = function()
			local hum = myHum()
			if hum then
				hum.WalkSpeed = cfg.walkSpeed
			end
		end,
	})
	makeSliderRow(content, "Jump power", "jumpPower", 50, 300, {
		suffix = " jp",
		onChange = function()
			local hum = myHum()
			if hum then
				hum.UseJumpPower = true
				hum.JumpPower = cfg.jumpPower
			end
		end,
	})
	makeToggleRow(content, "Infinite jump", "Re-fires Jumping mid-air", "infJump", nil)
	makeToggleRow(content, "Noclip", "CanCollide off on every part", "noclip", nil)
	makeToggleRow(content, "Anti-AFK", "Camera nudge every 45s", "antiAfk", nil)

	addSection(content, "COMBAT")

	makeToggleRow(content, "Hitbox expander", "Resizes roots so fists connect", "hb", function()
		applyHitbox()
	end)
	makeSliderRow(content, "Hitbox size", "hbSize", 2, 20, {
		step = 0.5,
		suffix = " studs",
		onChange = function()
			applyHitbox()
		end,
	})
	makeToggleRow(content, "Include self", "Expand your own root too", "hbPlayers", nil)
	makeToggleRow(content, "Show hitboxes", "Visible translucent boxes", "hbVis", function()
		applyHitbox()
	end)
	makeSliderRow(content, "Hitbox alpha", "hbAlpha", 5, 90, {
		suffix = "%",
		onChange = function()
			applyHitbox()
		end,
	})

	addSection(content, "PLAYERS")

	makeToggleRow(content, "Name ESP", "Billboard name + hp over players", "esp", function()
		buildEsp()
	end)
	makeToggleRow(content, "Tracers", "Line from camera to each player", "espTracers", function()
		tracerLoop()
	end)
	makeInputRow(content, "Teleport target", "lastTarget", "username")
	makeActionRow(content, "Teleport to player", "Uses the username above", function(_, desc)
		local ok, who = teleportPlayer(cfg.lastTarget)
		desc.Text = ok and ("moved to " .. tostring(who)) or "player not found"
		desc.TextColor3 = ok and COL.cyan or COL.danger
	end)
	makeActionRow(content, "List players in log", "Dumps name, distance, hp", function()
		local root = myHrp()
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= lp then
				local hrp = hrpOf(plr)
				local hum = humOf(plr)
				local dist = root and hrp and math.floor((hrp.Position - root.Position).Magnitude) or -1
				logLine(string.format("%s · %d studs · %d hp", plr.Name, dist, hum and math.floor(hum.Health) or 0))
			end
		end
	end)

	addSection(content, "TELEPORTS")

	makeActionRow(content, "To nearest trash", "First Trash part", function(_, desc)
		local ok = teleportTrash()
		desc.Text = ok and "moved" or "no trash found"
		desc.TextColor3 = ok and COL.cyan or COL.danger
	end)
	makeActionRow(content, "Rescan doors", "Rebuilds the door list", function(_, desc)
		scanDoors()
		desc.Text = #DOORS .. " doors mapped"
		desc.TextColor3 = COL.cyan
	end)
	for i = 1, 7 do
		makeActionRow(content, "Door " .. i, "Teleport to door slot " .. i, function(_, desc)
			local ok, name = teleportDoor(i)
			desc.Text = ok and ("moved to " .. tostring(name)) or ("slot empty")
			desc.TextColor3 = ok and COL.cyan or COL.sub
		end)
	end

	addSection(content, "FARM")

	makeToggleRow(content, "Auto trash sweep", "Fires TrashCleaningEvent on a timer", "autoTrash", function(on)
		if on then
			startLoop("trash", trashLoop)
		else
			stopLoop("trash")
		end
	end)
	makeSliderRow(content, "Sweep interval", "trashDelay", 0.5, 6, {
		step = 0.1,
		fmt = function(v)
			return string.format("%.1fs", v)
		end,
	})
	makeToggleRow(content, "Weekly reward", "Clocks WeeklyRewardsEvent", "autoWeekly", function(on)
		if on then startLoop("claims", claimLoop) else stopLoop("claims") end
	end)
	makeToggleRow(content, "Event reward", "EventRewardClaim once per cycle", "autoEvent", function(on)
		if on then startLoop("claims", claimLoop) else stopLoop("claims") end
	end)
	makeToggleRow(content, "Quest sweep", "Walks quest indices 1-6", "autoQuest", function(on)
		if on then startLoop("claims", claimLoop) else stopLoop("claims") end
	end)
	makeToggleRow(content, "Luck potion", "Fires LuckPotionEvent use", "autoLuck", function(on)
		if on then startLoop("claims", claimLoop) else stopLoop("claims") end
	end)
	makeActionRow(content, "Claim everything once", "One pass across all claim remotes", function(_, desc)
		task.spawn(function()
			fire("weekly", "claim")
			task.wait(0.3)
			fire("eventClaim", "claim")
			task.wait(0.3)
			for i = 1, 6 do
				fire("quest", i)
				task.wait(0.2)
			end
			fire("luck", "use")
		end)
		desc.Text = "claim pass sent"
		desc.TextColor3 = COL.cyan
	end)

	addSection(content, "PHONE")

	makeInputRow(content, "Cash target userid", "lastCashTarget", "123456789")
	makeSliderRow(content, "Cash amount", "lastCashAmount", 1, 5000, {
		step = 1,
		suffix = " $",
	})
	makeActionRow(content, "Send cash", "cashJayFunction(target, amount)", function(_, desc)
		local uid = tonumber(cfg.lastCashTarget)
		if not uid then
			desc.Text = "target must be a userid"
			desc.TextColor3 = COL.danger
			return
		end
		fire("cashJay", uid, cfg.lastCashAmount)
		desc.Text = "sent " .. cfg.lastCashAmount .. " to " .. uid
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Phone book", "phoneBookFunction()", function(_, desc)
		local res = fire("phoneBook")
		desc.Text = "book returned " .. type(res)
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Fake tweet", "twitterFunction(text)", function(_, desc)
		fire("twitter", "gm")
		desc.Text = "tweet fired"
		desc.TextColor3 = COL.cyan
	end)

	addSection(content, "SERVERS")

	makeActionRow(content, "Refresh server list", "ServerListFunction()", function(_, desc)
		local list = refreshServers()
		desc.Text = "loaded " .. tostring(#list) .. " servers"
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Hop to fullest", "ServerTeleportEvent(jobId)", function(_, desc)
		local list = refreshServers()
		local best
		for _, srv in pairs(list) do
			if type(srv) == "table" and srv.Players and not srv.IsCurrent then
				if not best or srv.Players > best.Players then
					best = srv
				end
			end
		end
		if not best then
			desc.Text = "no candidate"
			desc.TextColor3 = COL.danger
			return
		end
		joinServer(best.JobId)
		desc.Text = "hopping to " .. tostring(best.SchoolName)
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Hop to emptiest", "ServerTeleportEvent(jobId)", function(_, desc)
		local list = refreshServers()
		local best
		for _, srv in pairs(list) do
			if type(srv) == "table" and srv.Players and not srv.IsCurrent then
				if not best or srv.Players < best.Players then
					best = srv
				end
			end
		end
		if not best then
			desc.Text = "no candidate"
			desc.TextColor3 = COL.danger
			return
		end
		joinServer(best.JobId)
		desc.Text = "hopping to " .. tostring(best.SchoolName)
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Hop to same school", "Matches your current SchoolName", function(_, desc)
		local list = refreshServers()
		local mine
		for _, srv in pairs(list) do
			if type(srv) == "table" and srv.IsCurrent then
				mine = srv.SchoolName
				break
			end
		end
		local pick
		for _, srv in pairs(list) do
			if type(srv) == "table" and not srv.IsCurrent and mine and srv.SchoolName == mine then
				pick = srv
				break
			end
		end
		if not pick then
			desc.Text = "no other server for " .. tostring(mine)
			desc.TextColor3 = COL.danger
			return
		end
		joinServer(pick.JobId)
		desc.Text = "hopping to " .. tostring(pick.SchoolName)
		desc.TextColor3 = COL.cyan
	end)

	addSection(content, "REMOTE DECK")

	makeActionRow(content, "Profile", "ProfileFunction('self')", function(_, desc)
		local res = fire("profile", "self")
		desc.Text = "returned " .. type(res)
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Buy food (first)", "BuyFoodFunction(1)", function(_, desc)
		fire("food", 1)
		desc.Text = "buy sent"
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Janitor pass", "JanitorPurchaseFunction()", function(_, desc)
		fire("janitor")
		desc.Text = "purchase sent"
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Role switch", "RoleSwitchFunction('Teacher')", function(_, desc)
		local res = fire("roleSwitch", "Teacher")
		desc.Text = "returned " .. tostring(res)
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Admin probe", "AdminGiveFunction('cooldude', 'all')", function(_, desc)
		local res = fire("adminGive", "cooldude", "all")
		desc.Text = "returned " .. tostring(res)
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Grant admin probe", "GrantAdmin()", function(_, desc)
		fire("adminGrant")
		desc.Text = "fired"
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Give coins probe", "GiveCoins(1000)", function(_, desc)
		fire("coins", 1000)
		desc.Text = "fired"
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Speed remote", "SetPlayerSpeed(ws)", function(_, desc)
		fire("speed", cfg.walkSpeed)
		desc.Text = "sent " .. cfg.walkSpeed
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Staff request", "AegisNet.StaffRequest()", function(_, desc)
		local res = fire("staff")
		desc.Text = "returned " .. tostring(res)
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Combat burst", "Parry + Slam + Heavy in sequence", function(_, desc)
		task.spawn(function()
			fire("parry")
			task.wait(0.15)
			fire("slam")
			task.wait(0.15)
			fire("heavy")
		end)
		desc.Text = "burst sent"
		desc.TextColor3 = COL.cyan
	end)

	addSection(content, "DISCIPLINE")

	makeToggleRow(content, "Adonis guard", "Hooks Detected / Kill + debug.info", "adonisGuard", function(on)
		if on then
			if not adonisStop then
				adonisStop = startAdonisGuard()
			end
		elseif adonisStop then
			adonisStop()
			adonisStop = nil
		end
	end)
	makeToggleRow(content, "Stealth jitter", "Random wait before every remote", "stealth", nil)
	makeSliderRow(content, "Jitter", "jitter", 0, 1, {
		step = 0.05,
		fmt = function(v)
			return string.format("%.2fs", v)
		end,
	})
	makeSliderRow(content, "Rate budget", "rate", 1, 30, {
		suffix = "/s",
		onChange = function(v)
			cfg.rate = v
		end,
	})
	makeSliderRow(content, "Token cap", "maxTokens", 2, 30, {
		step = 1,
		onChange = function(v)
			tokens = math.min(tokens, v)
		end,
	})
	makeToggleRow(content, "GUI protection", "gethui / CoreGui parenting", "guiProtect", nil)
	makeToggleRow(content, "Random names", "Scramble gui + folder names", "randomNames", nil)

	addSection(content, "CONFIG")

	makeToggleRow(content, "Backdrop blur", "BlurEffect over the game", "blur", function(on)
		if blur then
			blur.Enabled = on
		end
	end)
	makeToggleRow(content, "Debug log", "Write remote results into the log", "log", function(on)
		if on and logRef then
			logRef.Text = table.concat(logBuf, "\n")
		end
	end)
	makeSliderRow(content, "UI scale", "uiScale", 0.5, 1.2, {
		step = 0.05,
		fmt = function(v)
			return string.format("%.2fx", v)
		end,
		onChange = function()
			if applyFit then
				applyFit()
			end
		end,
	})
	makeActionRow(content, "Save config", configLoaded and "Loaded on start" or "No saved config found", function(_, desc)
		local ok = saveConfig()
		desc.Text = ok and ("Saved to " .. CONFIG_PATH) or "writefile unavailable"
		desc.TextColor3 = ok and COL.cyan or COL.danger
	end)
	makeActionRow(content, "Reset config", "Defaults, saved, then applied", function(_, desc)
		for k, v in pairs(DEFAULTS) do
			cfg[k] = v
		end
		saveConfig()
		for _, fn in ipairs(syncers) do
			pcall(fn)
		end
		if blur then
			blur.Enabled = cfg.blur
		end
		refreshStatus()
		desc.Text = "defaults applied"
		desc.TextColor3 = COL.cyan
	end)
	makeActionRow(content, "Unload", "Remove gui, restore parts, disconnect", function()
		if unload then
			unload()
		end
	end)

	addSection(content, "LOG")

	local logBox = create("Frame", {
		Size = UDim2.new(1, 0, 0, 110),
		BackgroundColor3 = Color3.fromRGB(8, 10, 16),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = nextOrder(),
	}, content)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, logBox)
	create("UIStroke", { Color = Color3.new(1, 1, 1), Transparency = 0.94 }, logBox)

	logRef = create("TextLabel", {
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -16, 1, -12),
		BackgroundTransparency = 1,
		Font = Enum.Font.Code,
		TextSize = 9,
		TextColor3 = Color3.fromRGB(180, 226, 240),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = "",
	}, logBox)

	local hudFrame = create("Frame", {
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = Color3.fromRGB(8, 10, 16),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		LayoutOrder = nextOrder(),
		Visible = true,
	}, content)
	create("UICorner", { CornerRadius = UDim.new(0, 12) }, hudFrame)

	hudLine = create("TextLabel", {
		Position = UDim2.fromOffset(10, 5),
		Size = UDim2.new(1, -20, 0, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.Code,
		TextSize = 10,
		TextColor3 = COL.cyan,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "lobby —",
	}, hudFrame)

	hudDetail = create("TextLabel", {
		Position = UDim2.fromOffset(10, 20),
		Size = UDim2.new(1, -20, 0, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.Code,
		TextSize = 9,
		TextColor3 = COL.sub,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "waiting",
	}, hudFrame)

	-- ── open / close ────────────────────────────────────────────────────────

	local uiOpen = false
	local bodyScale = create("UIScale", { Scale = 1 }, body)

	local function setOpen(open)
		if open == uiOpen then
			return
		end
		uiOpen = open
		if open then
			panel.Visible = true
			bodyScale.Scale = 0.94
			tween(bodyScale, { Scale = 1 }, 0.18)
		else
			tween(bodyScale, { Scale = 0.94 }, 0.12)
			task.delay(0.14, function()
				if not uiOpen then
					panel.Visible = false
				end
			end)
		end
	end

	track(closeButton.Activated:Connect(function()
		setOpen(false)
	end))

	local floatDragging = false
	local floatMoved = false
	local floatStart
	local floatOrigin

	track(float.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			floatDragging = true
			floatMoved = false
			floatStart = input.Position
			floatOrigin = float.Position
		end
	end))

	track(UserInputService.InputChanged:Connect(function(input)
		if not floatDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			local delta = input.Position - floatStart
			if delta.Magnitude > 4 then
				floatMoved = true
			end
			float.Position = UDim2.new(
				floatOrigin.X.Scale, floatOrigin.X.Offset + delta.X,
				floatOrigin.Y.Scale, floatOrigin.Y.Offset + delta.Y
			)
		end
	end))

	track(UserInputService.InputEnded:Connect(function(input)
		if not floatDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			floatDragging = false
			if not floatMoved then
				setOpen(not uiOpen)
			end
		end
	end))

	local panelDragging = false
	local panelStart
	local panelOrigin

	track(dragZone.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			panelDragging = true
			panelStart = input.Position
			panelOrigin = panel.Position
		end
	end))

	track(UserInputService.InputChanged:Connect(function(input)
		if not panelDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			local delta = input.Position - panelStart
			panel.Position = UDim2.new(
				panelOrigin.X.Scale, panelOrigin.X.Offset + delta.X,
				panelOrigin.Y.Scale, panelOrigin.Y.Offset + delta.Y
			)
		end
	end))

	track(UserInputService.InputEnded:Connect(function(input)
		if not panelDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			panelDragging = false
		end
	end))

	-- ── fit ─────────────────────────────────────────────────────────────────

	function applyFit()
		local vp = viewport()
		local scale = math.clamp(math.min(vp.X / 360, vp.Y / 560), 0.5, 1.4) * cfg.uiScale
		fitScale.Scale = scale
	end
	applyFit()
	track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(applyFit))

	-- ── status ──────────────────────────────────────────────────────────────

	function refreshStatus()
		local count = #Players:GetPlayers()
		local hum = myHum()
		local ch = myChar()
		local gang = "—"
		local cash = "—"
		local kills = "—"
		if ch then
			local a = ch:GetAttribute("Gang")
			if a then
				gang = tostring(a)
			end
		end
		local stats = lp:FindFirstChild("leaderstats") or ch and ch:FindFirstChild("leaderstats")
		if stats then
			local cv = stats:FindFirstChild("Cash")
			local kv = stats:FindFirstChild("Kills")
			if cv then cash = cv.Value end
			if kv then kills = kv.Value end
		end
		if hudLine then
			hudLine.Text = string.format("%d players · gang %s", count, gang)
		end
		if hudDetail then
			hudDetail.Text = string.format("cash %s · kills %s · %s hp · %.0f ws", tostring(cash), tostring(kills), hum and math.floor(hum.Health) or 0, cfg.walkSpeed)
		end
		local active = 0
		if cfg.hb then active = active + 1 end
		if cfg.esp then active = active + 1 end
		if cfg.autoTrash then active = active + 1 end
		if cfg.noclip then active = active + 1 end
		statusLabel.Text = string.format("idle · %d active · %.1f/s budget", active, cfg.rate)
		statusDot.BackgroundColor3 = active > 0 and COL.cyan or COL.sub
	end

	-- ── unload ──────────────────────────────────────────────────────────────

	function unload()
		if adonisStop then
			adonisStop()
			adonisStop = nil
		end
		for name in pairs(loops) do
			loops[name] = nil
		end
		restoreHitboxes()
		clearEsp()
		if tracerFolder then
			tracerFolder:Destroy()
			tracerFolder = nil
		end
		for _, conn in ipairs(connections) do
			pcall(function()
				conn:Disconnect()
			end)
		end
		connections = {}
		if blur then
			blur:Destroy()
			blur = nil
		end
		if gui then
			gui:Destroy()
		end
		screen = nil
		stage("unloaded")
	end

	_G.__school_cleanup = unload

	-- ── start ───────────────────────────────────────────────────────────────

	scanDoors()
	startLoop("character", characterLoop)
	startLoop("hitbox", hitboxLoop)
	startLoop("status", statusLoop)

	if cfg.adonisGuard then
		adonisStop = startAdonisGuard()
	end

	local vu = game:GetService("VirtualUser")
	track(lp.Idled:Connect(function()
		if not cfg.antiAfk then
			return
		end
		pcall(function()
			vu:CaptureController()
			vu:ClickButton2(Vector2.new())
		end)
	end))

	track(lp.CharacterAdded:Connect(function()
		task.wait(0.6)
		applyHitbox()
		buildEsp()
		local hum = myHum()
		if hum then
			hum.WalkSpeed = cfg.walkSpeed
			hum.JumpPower = cfg.jumpPower
		end
	end))

	track(RunService.RenderStepped:Connect(function()
		if not (screen and screen.Parent) then
			return
		end
		if not (cfg.esp and cfg.espTracers and tracerFolder) then
			return
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= lp then
				local hrp = hrpOf(plr)
				if hrp then
					local line = tracerFolder:FindFirstChild(plr.Name)
					if not line then
						line = create("Frame", {
							Name = plr.Name,
							BackgroundColor3 = COL.violet,
							BackgroundTransparency = 0.55,
							BorderSizePixel = 0,
							ZIndex = 2,
						}, tracerFolder)
					end
					local cam = workspace.CurrentCamera
					local origin = Vector2.new(viewport().X / 2, viewport().Y)
					local screenPoint, onScreen = cam:WorldToViewportPoint(hrp.Position)
					if onScreen then
						local target = Vector2.new(screenPoint.X, screenPoint.Y)
						local delta = target - origin
						local length = delta.Magnitude
						local midpoint = origin + delta / 2
						local angle = math.deg(math.atan2(delta.Y, delta.X))
						line.AnchorPoint = Vector2.new(0.5, 0.5)
						line.Position = UDim2.fromOffset(midpoint.X, midpoint.Y)
						line.Size = UDim2.fromOffset(length, 1)
						line.Rotation = angle
						line.Visible = true
					else
						line.Visible = false
					end
				end
			end
		end
	end))

	track(lp.CharacterRemoving:Connect(function()
		task.wait(0.1)
		applyHitbox()
		buildEsp()
	end))

	track(Players.PlayerAdded:Connect(function()
		task.wait(0.6)
		buildEsp()
	end))

	track(Players.PlayerRemoving:Connect(function(plr)
		local gui = espObjects[plr]
		if gui then
			gui:Destroy()
		end
		espObjects[plr] = nil
		espHp[plr] = nil
	end))

	refreshStatus()
	logLine("bench loaded · " .. tostring(#Players:GetPlayers()) .. " players in server")

	setOpen(false)
	stage("ready")
end

pcall(build)
