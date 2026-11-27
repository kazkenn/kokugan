-- Kokugan Universal ESP - standalone lightweight build for Xeno.
-- No HTTP, no external API, no dependencies. Loads instantly.
if _G._KokuganEspLite then return _G._KokuganEspLite end
_G._KokuganEspLite = true

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local lp = Players.LocalPlayer
local RED = Color3.fromRGB(230, 30, 30)
local RED_SOFT = Color3.fromRGB(255, 80, 80)
local RED_TEXT = Color3.fromRGB(255, 140, 140)
local DARK = Color3.fromRGB(18, 12, 13)
local CARD = Color3.fromRGB(32, 22, 24)
local CONFIG = "Kokugan/esp_lite.json"
local LINK = "https://kokugan.wtf"

local state = {
	enabled = true,
	boxes = true,
	names = true,
	health = true,
	tracers = true,
	fov = false,
	fovSize = 160,
	teamCheck = true,
	npcs = false,
	maxDistance = 0,
}

local function loadConfig()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	local ok, data = pcall(function()
		return isfile(CONFIG) and HttpService:JSONDecode(readfile(CONFIG)) or nil
	end)
	if ok and type(data) == "table" then
		for k, v in data do
			if state[k] ~= nil and type(state[k]) == type(v) then state[k] = v end
		end
	end
end

local saveToken = 0
local function saveConfig()
	if type(writefile) ~= "function" then return end
	saveToken += 1
	local mine = saveToken
	task.delay(0.35, function()
		if mine ~= saveToken then return end
		pcall(function()
			if type(isfolder) == "function" and not isfolder("Kokugan") then makefolder("Kokugan") end
			writefile(CONFIG, HttpService:JSONEncode(state))
		end)
	end)
end

loadConfig()

local function host()
	local h
	pcall(function()
		if type(gethui) == "function" then h = gethui()
		elseif type(get_hui) == "function" then h = get_hui() end
	end)
	if typeof(h) == "Instance" then return h end
	pcall(function() h = game:GetService("CoreGui") end)
	if typeof(h) == "Instance" then return h end
	return lp and lp:WaitForChild("PlayerGui") or game:GetService("CoreGui")
end

local screen = Instance.new("ScreenGui")
screen.Name = "KokuganLiteESP"
screen.IgnoreGuiInset = true
screen.ResetOnSpawn = false
screen.DisplayOrder = 50
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
pcall(function() screen.Parent = host() end)
pcall(function()
	if type(syn) == "table" and type(syn.protect_gui) == "function" then syn.protect_gui(screen)
	elseif type(protect_gui) == "function" then protect_gui(screen)
	elseif type(protectgui) == "function" then protectgui(screen) end
end)

local container = Instance.new("Frame")
container.Name = "Overlay"
container.Parent = screen
container.BackgroundTransparency = 1
container.BorderSizePixel = 0
container.Size = UDim2.fromScale(1, 1)

local fovRing = Instance.new("Frame")
fovRing.Name = "FovRing"
fovRing.Parent = container
fovRing.BackgroundTransparency = 1
fovRing.BorderSizePixel = 0
fovRing.AnchorPoint = Vector2.new(0.5, 0.5)
fovRing.Position = UDim2.fromScale(0.5, 0.5)
fovRing.ZIndex = 1
fovRing.Visible = false
local fovCorner = Instance.new("UICorner")
fovCorner.CornerRadius = UDim.new(1, 0)
fovCorner.Parent = fovRing
local fovStroke = Instance.new("UIStroke")
fovStroke.Color = RED_SOFT
fovStroke.Thickness = 1.5
fovStroke.Transparency = 0.25
fovStroke.Parent = fovRing

local entries = {}
local npcEntries = {}
local function newFrame(parent, name, z)
	local f = Instance.new("Frame")
	f.Name = name
	f.Parent = parent
	f.BackgroundColor3 = RED_SOFT
	f.BorderSizePixel = 0
	f.ZIndex = z or 2
	f.Visible = false
	return f
end

local function newLabel(parent, name, size, align)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Parent = parent
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Font = Enum.Font.GothamBold
	l.TextSize = size
	l.TextColor3 = RED_TEXT
	l.TextStrokeTransparency = 0.55
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.ZIndex = 5
	l.Visible = false
	return l
end

local function makeEntry(parent)
	local e = {}
	e.box = Instance.new("Frame")
	e.box.Parent = parent
	e.box.BackgroundTransparency = 1
	e.box.BorderSizePixel = 0
	e.box.ZIndex = 2
	e.box.Visible = false
	e.stroke = Instance.new("UIStroke")
	e.stroke.Parent = e.box
	e.stroke.Color = RED_SOFT
	e.stroke.Thickness = 1.5
	e.stroke.Transparency = 0.08
	e.stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	e.name = newLabel(parent, "Name", 12)
	e.dist = newLabel(parent, "Distance", 11, Enum.TextXAlignment.Right)
	e.back = newFrame(parent, "HealthBack", 3)
	e.back.BackgroundColor3 = Color3.fromRGB(20, 14, 15)
	e.back.BackgroundTransparency = 0.2
	e.fill = newFrame(parent, "HealthFill", 4)
	e.fill.BackgroundColor3 = Color3.fromRGB(90, 225, 130)
	e.tracer = newFrame(parent, "Tracer", 1)
	e.tracer.BackgroundTransparency = 0.12
	return e
end

local function getEntry(key)
	local e = entries[key]
	if not e then
		e = makeEntry(container)
		entries[key] = e
	end
	return e
end

local function hide(e)
	e.box.Visible = false
	e.name.Visible = false
	e.dist.Visible = false
	e.back.Visible = false
	e.fill.Visible = false
	e.tracer.Visible = false
end

local function project(cam, pos)
	local ok, point, onScreen = pcall(function() return cam:WorldToViewportPoint(pos) end)
	if not ok then return nil, false end
	return point, onScreen
end

local function drawEntry(e, cam, root, head, humanoid, label, color, origin, vp, distance)
	local center, onScreen = project(cam, root.Position)
	if not center or not onScreen or center.Z <= 0 then hide(e) return end
	if center.X < -320 or center.X > vp.X + 320 or center.Y < -320 or center.Y > vp.Y + 320 then hide(e) return end

	local topPoint = project(cam, (head or root).Position + Vector3.new(0, 0.45, 0))
	local bottomPoint = project(cam, root.Position - Vector3.new(0, 0.95, 0))
	local minY, maxY
	if topPoint and bottomPoint and topPoint.Z > 0 and bottomPoint.Z > 0 then
		minY, maxY = math.min(topPoint.Y, bottomPoint.Y), math.max(topPoint.Y, bottomPoint.Y)
	else
		minY, maxY = center.Y - 42, center.Y + 42
	end
	if maxY - minY < 6 then
		local mid = (minY + maxY) / 2
		minY, maxY = mid - 24, mid + 24
	end
	local halfW = math.clamp((maxY - minY) * 0.3, 10, 72)
	local minX, maxX = center.X - halfW, center.X + halfW

	e.box.Visible = state.boxes
	if state.boxes then
		e.box.Position = UDim2.fromOffset(minX, minY)
		e.box.Size = UDim2.fromOffset(math.max(2, maxX - minX), math.max(2, maxY - minY))
		e.stroke.Color = color
	end

	local labelY = math.max(0, minY - 18)
	e.name.Visible = state.names
	if state.names then
		e.name.Position = UDim2.fromOffset(minX, labelY)
		e.name.Size = UDim2.fromOffset(math.max(90, maxX - minX), 16)
		e.name.TextColor3 = color
		e.name.Text = label
	end
	e.dist.Visible = state.names
	if state.names then
		e.dist.Position = UDim2.fromOffset(math.max(0, maxX - 96), labelY)
		e.dist.Size = UDim2.fromOffset(96, 16)
		e.dist.Text = math.floor((distance or 0) + 0.5) .. "m"
	end

	local hp = humanoid and humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
	e.back.Visible = state.health
	e.fill.Visible = state.health
	if state.health then
		e.back.Position = UDim2.fromOffset(minX, math.max(0, minY - 4))
		e.back.Size = UDim2.fromOffset(math.max(2, maxX - minX), 4)
		e.fill.Position = e.back.Position
		e.fill.Size = UDim2.fromOffset(math.max(1, (maxX - minX) * hp), 4)
		e.fill.BackgroundColor3 = Color3.fromRGB(255 - math.floor(hp * 160), 80 + math.floor(hp * 150), 90)
	end

	e.tracer.Visible = state.tracers
	if state.tracers then
		local target = Vector2.new(center.X, center.Y)
		local delta = target - origin
		local length = delta.Magnitude
		if length > 2 then
			e.tracer.Position = UDim2.fromOffset(origin.X + delta.X / 2, origin.Y + delta.Y / 2)
			e.tracer.Size = UDim2.fromOffset(length, 1.5)
			e.tracer.Rotation = math.deg(math.atan2(delta.Y, delta.X))
			e.tracer.BackgroundColor3 = color
		else
			e.tracer.Visible = false
		end
	end
end

local function rootOf(char, humanoid)
	local root = humanoid and humanoid.RootPart or nil
	if root and root.Parent then return root end
	root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	if root and root.Parent then return root end
	return char and char:FindFirstChildWhichIsA("BasePart") or nil
end

local acc, npcAcc = 0, 0
local function update(dt)
	if not state.enabled then return end
	acc += dt
	if acc < 1 / 30 then return end
	acc = 0
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local origin = Vector2.new(vp.X / 2, vp.Y)
	local myChar = lp and lp.Character or nil
	local myRoot = rootOf(myChar, myChar and myChar:FindFirstChildOfClass("Humanoid") or nil)
	local myTeam = lp and lp.Team or nil
	local alive = {}

	for _, p in Players:GetPlayers() do
		if p ~= lp then
			local char = p.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				if not (state.teamCheck and myTeam and p.Team and p.Team == myTeam) then
					local key = p
					alive[key] = true
					local e = getEntry(key)
					local root = rootOf(char, humanoid)
					local head = char:FindFirstChild("Head")
					local color = RED_SOFT
					pcall(function()
						if p.TeamColor then local c = p.TeamColor.Color; if typeof(c) == "Color3" then color = c end end
					end)
					local distance = myRoot and root and (myRoot.Position - root.Position).Magnitude or 0
					if state.maxDistance > 0 and distance > state.maxDistance then hide(e) else
						drawEntry(e, cam, root, head, humanoid, p.DisplayName ~= "" and p.DisplayName or p.Name, color, origin, vp, distance)
					end
				end
			end
		end
	end

	npcAcc += 1 / 30
	if state.npcs and npcAcc >= 0.6 then
		npcAcc = 0
		for key, e in npcEntries do hide(e) end
		for _, obj in workspace:GetDescendants() do
			if obj:IsA("Humanoid") and obj.Health > 0 then
				local char = obj.Parent
				if char and char:IsA("Model") then
					local e = npcEntries[obj]
					if not e then e = makeEntry(container); npcEntries[obj] = e end
					local root = rootOf(char, obj)
					drawEntry(e, cam, root, char:FindFirstChild("Head"), obj, char.Name, RED_SOFT, origin, vp)
				end
			end
		end
	elseif not state.npcs then
		for _, e in npcEntries do hide(e) end
	end

	for key, e in entries do
		if not alive[key] then
			hide(e)
			entries[key] = nil
			pcall(function()
				e.box:Destroy(); e.name:Destroy(); e.dist:Destroy()
				e.back:Destroy(); e.fill:Destroy(); e.tracer:Destroy()
			end)
		end
	end

	fovRing.Visible = state.fov
	if state.fov then
		local s = state.fovSize * 2
		fovRing.Size = UDim2.fromOffset(s, s)
	end
end

local conn
conn = RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(update, dt)
	if not ok then
		warn("Kokugan ESP: " .. tostring(err))
		pcall(function() conn:Disconnect() end)
	end
end)

-- Small red control panel. No external UI library.
local panel = Instance.new("Frame")
panel.Name = "EspPanel"
panel.Parent = screen
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.Position = UDim2.new(1, -18, 0.5, 0)
panel.Size = UDim2.fromOffset(246, 404)
panel.BackgroundColor3 = DARK
panel.BorderSizePixel = 0
panel.ZIndex = 10
panel.Visible = false
local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(72, 34, 36)
panelStroke.Thickness = 1
panelStroke.Parent = panel
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = panel

local title = Instance.new("TextLabel")
title.Parent = panel
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(14, 10)
title.Size = UDim2.fromOffset(180, 28)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextColor3 = RED_SOFT
title.Text = "KOKUGAN  |  ESP"
title.TextXAlignment = Enum.TextXAlignment.Left
title.ZIndex = 11

local close = Instance.new("TextButton")
close.Parent = panel
close.Position = UDim2.fromOffset(210, 10)
close.Size = UDim2.fromOffset(24, 24)
close.BackgroundColor3 = Color3.fromRGB(62, 20, 24)
close.BorderSizePixel = 0
close.Font = Enum.Font.GothamBold
close.TextSize = 14
close.TextColor3 = RED_SOFT
close.Text = "×"
close.ZIndex = 11
close.MouseButton1Click:Connect(function() panel.Visible = false end)

local y = 48
local function row(label, key)
	local b = Instance.new("TextButton")
	b.Parent = panel
	b.Position = UDim2.fromOffset(14, y)
	b.Size = UDim2.fromOffset(218, 30)
	b.BackgroundColor3 = CARD
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextColor3 = RED_TEXT
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.ZIndex = 11
	local dot = Instance.new("Frame")
	dot.Parent = b
	dot.AnchorPoint = Vector2.new(1, 0.5)
	dot.Position = UDim2.new(1, -12, 0.5, 0)
	dot.Size = UDim2.fromOffset(10, 10)
	dot.BackgroundColor3 = state[key] and RED_SOFT or Color3.fromRGB(80, 45, 48)
	dot.BorderSizePixel = 0
	dot.ZIndex = 12
	local dc = Instance.new("UICorner")
	dc.CornerRadius = UDim.new(1, 0)
	dc.Parent = dot
	b.MouseButton1Click:Connect(function()
		state[key] = not state[key]
		dot.BackgroundColor3 = state[key] and RED_SOFT or Color3.fromRGB(80, 45, 48)
		saveConfig()
	end)
	y += 34
	return b
end

row("Universal ESP", "enabled")
row("Boxes", "boxes")
row("Names + distance", "names")
row("Health bar", "health")
row("Tracers", "tracers")
row("FOV ring", "fov")
row("Team check", "teamCheck")
row("NPC ESP", "npcs")

local fovLabel = Instance.new("TextLabel")
fovLabel.Parent = panel
fovLabel.BackgroundTransparency = 1
fovLabel.Position = UDim2.fromOffset(14, y + 4)
fovLabel.Size = UDim2.fromOffset(218, 20)
fovLabel.Font = Enum.Font.GothamBold
fovLabel.TextSize = 11
fovLabel.TextColor3 = RED_TEXT
fovLabel.TextXAlignment = Enum.TextXAlignment.Left
fovLabel.ZIndex = 11
local function refreshFov() fovLabel.Text = "FOV radius: " .. state.fovSize .. " px" end
refreshFov()
local minus = Instance.new("TextButton")
minus.Parent = panel
minus.Position = UDim2.fromOffset(14, y + 28)
minus.Size = UDim2.fromOffset(32, 24)
minus.BackgroundColor3 = Color3.fromRGB(62, 20, 24)
minus.BorderSizePixel = 0
minus.Text = "-"
minus.TextColor3 = RED_SOFT
minus.Font = Enum.Font.GothamBold
minus.TextSize = 14
minus.ZIndex = 11
minus.MouseButton1Click:Connect(function() state.fovSize = math.clamp(state.fovSize - 10, 60, 360); refreshFov(); saveConfig() end)
local plus = Instance.new("TextButton")
plus.Parent = panel
plus.Position = UDim2.fromOffset(54, y + 28)
plus.Size = UDim2.fromOffset(32, 24)
plus.BackgroundColor3 = Color3.fromRGB(62, 20, 24)
plus.BorderSizePixel = 0
plus.Text = "+"
plus.TextColor3 = RED_SOFT
plus.Font = Enum.Font.GothamBold
plus.TextSize = 14
plus.ZIndex = 11
plus.MouseButton1Click:Connect(function() state.fovSize = math.clamp(state.fovSize + 10, 60, 360); refreshFov(); saveConfig() end)

local discord = Instance.new("TextButton")
discord.Parent = panel
discord.Position = UDim2.fromOffset(14, y + 64)
discord.Size = UDim2.fromOffset(218, 30)
discord.BackgroundColor3 = RED
discord.BorderSizePixel = 0
discord.Font = Enum.Font.GothamBold
discord.TextSize = 12
discord.TextColor3 = Color3.fromRGB(255, 235, 235)
discord.Text = "DISCORD  -  kokugan.wtf"
discord.ZIndex = 11
discord.MouseButton1Click:Connect(function()
	pcall(function() if setclipboard then setclipboard(LINK) elseif toclipboard then toclipboard(LINK) end end)
end)

local hint = Instance.new("TextLabel")
hint.Parent = panel
hint.BackgroundTransparency = 1
hint.Position = UDim2.fromOffset(14, y + 104)
hint.Size = UDim2.fromOffset(218, 18)
hint.Font = Enum.Font.Gotham
hint.TextSize = 10
hint.TextColor3 = Color3.fromRGB(175, 62, 62)
hint.Text = "RightShift: toggle panel"
hint.ZIndex = 11

UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	if input.KeyCode == Enum.KeyCode.RightShift then panel.Visible = not panel.Visible end
end)

task.defer(function()
	pcall(function() if _G._nvL and type(_G._nvL.notify) == "function" then _G._nvL.notify("Kokugan ESP", "Loaded. RightShift opens the panel.") end end)
end)

return _G._KokuganEspLite
