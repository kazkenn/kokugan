-- Kokugan Menu - standalone universal ESP for Xeno.
-- Glass menu, no HTTP, no external API, no dependencies.
if _G._KokuganEspStudio then return _G._KokuganEspStudio end
_G._KokuganEspStudio = true

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local lp = Players.LocalPlayer

local RED = Color3.fromRGB(230, 30, 30)
local RED_SOFT = Color3.fromRGB(255, 80, 80)
local RED_TEXT = Color3.fromRGB(255, 140, 140)
local GLASS = Color3.fromRGB(18, 16, 18)
local CARD = Color3.fromRGB(42, 26, 30)
local LINK = "https://kokugan.wtf"
local CONFIG = "Kokugan/esp_studio.json"

local DEFAULT_COLORS = {
	box = {255, 80, 80},
	fill = {120, 20, 26},
	name = {255, 140, 140},
	distance = {235, 110, 110},
	health = {90, 225, 130},
	snapline = {255, 80, 80},
	skeleton = {255, 150, 60},
	head = {255, 220, 80},
	offscreen = {255, 80, 80},
	npc = {255, 80, 80},
}

local state = {
	enabled = true,
	boxes = true,
	filledBox = true,
	names = true,
	distance = true,
	health = true,
	snaplines = true,
	skeleton = false,
	head = true,
	offscreen = true,
	hitmarker = false,
	teamCheck = true,
	teamColors = false,
	visibleOnly = false,
	npcs = false,
	colors = {},
}
for key, rgb in DEFAULT_COLORS do state.colors[key] = {rgb[1], rgb[2], rgb[3]} end

local colorCache = {}
local function refreshCache()
	for key, rgb in state.colors do colorCache[key] = Color3.fromRGB(rgb[1], rgb[2], rgb[3]) end
end
refreshCache()
local function C3(key) return colorCache[key] or RED_SOFT end

local function loadConfig()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
	local ok, data = pcall(function()
		return isfile(CONFIG) and HttpService:JSONDecode(readfile(CONFIG)) or nil
	end)
	if not (ok and type(data) == "table") then return end
	for key, value in data do
		if key == "colors" and type(value) == "table" then
			for colorKey, rgb in value do
				if state.colors[colorKey] and type(rgb) == "table" and #rgb == 3 then
					state.colors[colorKey] = {
						math.clamp(math.floor(tonumber(rgb[1]) or 255), 0, 255),
						math.clamp(math.floor(tonumber(rgb[2]) or 255), 0, 255),
						math.clamp(math.floor(tonumber(rgb[3]) or 255), 0, 255),
					}
				end
			end
		elseif state[key] ~= nil and type(state[key]) == type(value) then
			state[key] = value
		end
	end
	refreshCache()
end
loadConfig()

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

local function hsvToRgb(h, s, v)
	s, v = s / 100, v / 100
	local c = v * s
	local x = c * (1 - math.abs((h / 60) % 2 - 1))
	local m = v - c
	local r, g, b
	if h < 60 then r, g, b = c, x, 0
	elseif h < 120 then r, g, b = x, c, 0
	elseif h < 180 then r, g, b = 0, c, x
	elseif h < 240 then r, g, b = 0, x, c
	elseif h < 300 then r, g, b = x, 0, c
	else r, g, b = c, 0, x end
	return {
		math.floor((r + m) * 255 + 0.5),
		math.floor((g + m) * 255 + 0.5),
		math.floor((b + m) * 255 + 0.5),
	}
end

local function rgbToHsv(rgb)
	local r, g, b = rgb[1] / 255, rgb[2] / 255, rgb[3] / 255
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == r then h = 60 * ((g - b) / d % 6)
		elseif mx == g then h = 60 * ((b - r) / d + 2)
		else h = 60 * ((r - g) / d + 4) end
	end
	if h < 0 then h += 360 end
	return math.floor(h + 0.5), math.floor((mx > 0 and d / mx or 0) * 100 + 0.5), math.floor(mx * 100 + 0.5)
end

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
screen.Name = "KokuganMenu"
screen.IgnoreGuiInset = true
screen.ResetOnSpawn = false
screen.DisplayOrder = 60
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

local hitmark = Instance.new("TextLabel")
hitmark.Name = "Hitmarker"
hitmark.Parent = container
hitmark.BackgroundTransparency = 1
hitmark.BorderSizePixel = 0
hitmark.AnchorPoint = Vector2.new(0.5, 0.5)
hitmark.Position = UDim2.fromScale(0.5, 0.5)
hitmark.Size = UDim2.fromOffset(40, 40)
hitmark.Font = Enum.Font.GothamBold
hitmark.Text = "+"
hitmark.TextSize = 26
hitmark.TextColor3 = RED_TEXT
hitmark.TextStrokeTransparency = 0.3
hitmark.ZIndex = 6
hitmark.Visible = false

local entries, npcEntries = {}, {}

local function newFrame(parent, name, z, color)
	local f = Instance.new("Frame")
	f.Name = name
	f.Parent = parent
	f.BackgroundColor3 = color or RED_SOFT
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

local function makeEntry()
	local e = {bones = {}}
	e.box = newFrame(container, "FilledBox", 2, C3("box"))
	e.box.BackgroundTransparency = 1
	e.stroke = Instance.new("UIStroke")
	e.stroke.Parent = e.box
	e.stroke.Color = C3("box")
	e.stroke.Thickness = 1.5
	e.stroke.Transparency = 0.08
	e.stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	e.fill = newFrame(container, "Fill", 1, C3("fill"))
	e.fill.BackgroundTransparency = 0.74
	e.name = newLabel(container, "Name", 12)
	e.dist = newLabel(container, "Distance", 11, Enum.TextXAlignment.Right)
	e.back = newFrame(container, "HealthBack", 3, Color3.fromRGB(20, 14, 15))
	e.back.BackgroundTransparency = 0.2
	e.bar = newFrame(container, "Health", 4, C3("health"))
	e.snap = newFrame(container, "SnapLine", 1, C3("snapline"))
	e.snap.BackgroundTransparency = 0.12
	e.head = newFrame(container, "Head", 5, C3("head"))
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(1, 0)
	hc.Parent = e.head
	e.off = newFrame(container, "OffScreen", 4, C3("offscreen"))
	e.off.Rotation = 45
	return e
end

local function getEntry(key, store)
	local e = store[key]
	if not e then e = makeEntry(); store[key] = e end
	return e
end

local function hide(e)
	e.box.Visible = false
	e.fill.Visible = false
	e.name.Visible = false
	e.dist.Visible = false
	e.back.Visible = false
	e.bar.Visible = false
	e.snap.Visible = false
	e.head.Visible = false
	e.off.Visible = false
	for _, b in e.bones do b.Visible = false end
end

local function project(cam, pos)
	local ok, p, on = pcall(function() return cam:WorldToViewportPoint(pos) end)
	if not ok then return nil, false end
	return p, on
end

local function rootOf(char, humanoid)
	local root = humanoid and humanoid.RootPart or nil
	if root and root.Parent then return root end
	root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	if root and root.Parent then return root end
	return char and char:FindFirstChildWhichIsA("BasePart") or nil
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local lastRayChar
local function visible(cam, head, char)
	local origin = cam.CFrame.Position
	local delta = head.Position - origin
	if delta.Magnitude <= 0.1 then return true end
	local mine = lp and lp.Character or nil
	if lastRayChar ~= mine then lastRayChar = mine; rayParams.FilterDescendantsInstances = mine and {mine} or {} end
	local ok, hit = pcall(function() return workspace:Raycast(origin, delta, rayParams) end)
	if not ok or not hit then return true end
	return hit.Instance and hit.Instance:IsDescendantOf(char) or false
end

local R15 = {{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},{"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},{"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},{"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},{"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"}}
local R6 = {{"Head","Torso"},{"Torso","LeftArm"},{"Torso","RightArm"},{"Torso","LeftLeg"},{"Torso","RightLeg"}}

local function paintSkeleton(e, char, humanoid, cam)
	local list = humanoid and humanoid.RigType == Enum.HumanoidRigType.R15 and R15 or R6
	for i = 1, #list do
		local bone = e.bones[i]
		if not bone then bone = newFrame(container, "Bone" .. i, 2, C3("skeleton")); e.bones[i] = bone end
		local a = char:FindFirstChild(list[i][1])
		local b = char:FindFirstChild(list[i][2])
		if not (a and b and a.Parent and b.Parent) then bone.Visible = false continue end
		local p1, p2 = project(cam, a.Position), project(cam, b.Position)
		if not (p1 and p2) or p1.Z <= 0 or p2.Z <= 0 then bone.Visible = false continue end
		local dx, dy = p2.X - p1.X, p2.Y - p1.Y
		local len = math.sqrt(dx * dx + dy * dy)
		if len < 1 then bone.Visible = false continue end
		bone.Visible = true
		bone.BackgroundColor3 = C3("skeleton")
		bone.Position = UDim2.fromOffset((p1.X + p2.X) / 2, (p1.Y + p2.Y) / 2)
		bone.Size = UDim2.fromOffset(len, 1.5)
		bone.Rotation = math.deg(math.atan2(dy, dx))
	end
	for i = #list + 1, #e.bones do e.bones[i].Visible = false end
end

local function draw(e, cam, root, headPart, humanoid, char, text, fallbackColor, origin, vp, distance, npc)
	local center = project(cam, root.Position)
	if not center or center.Z <= 0 then hide(e) return center end

	if center.X < 0 or center.X > vp.X or center.Y < 0 or center.Y > vp.Y then
		for _, key in {"box","fill","name","dist","back","bar","snap","head"} do e[key].Visible = false end
		for _, b in e.bones do b.Visible = false end
		e.off.Visible = state.offscreen
		if state.offscreen then
			local x = math.clamp(center.X, 18, vp.X - 18)
			local y = math.clamp(center.Y, 40, vp.Y - 18)
			e.off.Position = UDim2.fromOffset(x, y)
			e.off.Size = UDim2.fromOffset(9, 9)
			e.off.BackgroundColor3 = C3(npc and "npc" or "offscreen")
		end
		return center
	end
	e.off.Visible = false

	if state.visibleOnly and headPart and not visible(cam, headPart, char) then hide(e) return center end

	local top = project(cam, (headPart or root).Position + Vector3.new(0, 0.45, 0))
	local bottom = project(cam, root.Position - Vector3.new(0, 0.95, 0))
	local minY, maxY
	if top and bottom and top.Z > 0 and bottom.Z > 0 then
		minY, maxY = math.min(top.Y, bottom.Y), math.max(top.Y, bottom.Y)
	else minY, maxY = center.Y - 42, center.Y + 42 end
	if maxY - minY < 6 then local mid = (minY + maxY) / 2; minY, maxY = mid - 24, mid + 24 end
	local halfW = math.clamp((maxY - minY) * 0.3, 10, 72)
	local minX, maxX = center.X - halfW, center.X + halfW
	local width, height = math.max(2, maxX - minX), math.max(2, maxY - minY)
	local color = fallbackColor or C3(npc and "npc" or "box")

	e.box.Visible = state.boxes
	if state.boxes then
		e.box.Position = UDim2.fromOffset(minX, minY)
		e.box.Size = UDim2.fromOffset(width, height)
		e.stroke.Color = color
	end
	e.fill.Visible = state.boxes and state.filledBox
	if e.fill.Visible then
		e.fill.Position = e.box.Position
		e.fill.Size = e.box.Size
		e.fill.BackgroundColor3 = C3(npc and "npc" or "fill")
	end
	local ly = math.max(0, minY - 18)
	e.name.Visible = state.names
	if state.names then
		e.name.Position = UDim2.fromOffset(minX, ly)
		e.name.Size = UDim2.fromOffset(math.max(90, width), 16)
		e.name.TextColor3 = C3(npc and "npc" or "name")
		e.name.Text = text
	end
	e.dist.Visible = state.distance
	if state.distance then
		e.dist.Position = UDim2.fromOffset(math.max(0, maxX - 96), ly)
		e.dist.Size = UDim2.fromOffset(96, 16)
		e.dist.TextColor3 = C3("distance")
		e.dist.Text = math.floor((distance or 0) + 0.5) .. "m"
	end
	local hp = humanoid and humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
	e.back.Visible = state.health
	e.bar.Visible = state.health
	if state.health then
		e.back.Position = UDim2.fromOffset(minX, math.max(0, minY - 4))
		e.back.Size = UDim2.fromOffset(width, 4)
		e.bar.Position = e.back.Position
		e.bar.Size = UDim2.fromOffset(math.max(1, width * hp), 4)
		local hc = C3("health")
		e.bar.BackgroundColor3 = hp < 0.35 and hc:Lerp(Color3.fromRGB(255, 60, 60), 0.6) or hc
	end
	e.snap.Visible = state.snaplines
	if state.snaplines then
		local delta = Vector2.new(center.X, center.Y) - origin
		local len = delta.Magnitude
		if len > 2 then
			e.snap.Position = UDim2.fromOffset(origin.X + delta.X / 2, origin.Y + delta.Y / 2)
			e.snap.Size = UDim2.fromOffset(len, 1.5)
			e.snap.Rotation = math.deg(math.atan2(delta.Y, delta.X))
			e.snap.BackgroundColor3 = C3(npc and "npc" or "snapline")
		else e.snap.Visible = false end
	end
	e.head.Visible = state.head
	if state.head and headPart then
		local hp2 = project(cam, headPart.Position)
		if hp2 and hp2.Z > 0 then
			e.head.Position = UDim2.fromOffset(hp2.X - 3, hp2.Y - 3)
			e.head.Size = UDim2.fromOffset(6, 6)
			e.head.BackgroundColor3 = C3(npc and "npc" or "head")
		else e.head.Visible = false end
	end
	if state.skeleton then paintSkeleton(e, char, humanoid, cam) else
		for _, b in e.bones do b.Visible = false end
	end
	return center
end

local acc, npcAcc = 0, 0
local function update(dt)
	if not state.enabled then return end
	acc += dt
	if acc < 1 / 24 then return end
	acc = 0
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local origin = Vector2.new(vp.X / 2, vp.Y)
	local myChar = lp and lp.Character or nil
	local myRoot = rootOf(myChar, myChar and myChar:FindFirstChildOfClass("Humanoid") or nil)
	local myTeam = lp and lp.Team or nil
	local alive, closest = {}, 1e9
	for _, p in Players:GetPlayers() do
		if p ~= lp then
			local char, humanoid = p.Character, p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 and not (state.teamCheck and myTeam and p.Team and p.Team == myTeam) then
				alive[p] = true
				local e = getEntry(p, entries)
				local root, head = rootOf(char, humanoid), char:FindFirstChild("Head")
				if root then
					local color = C3("box")
					if state.teamColors then pcall(function() local c = p.TeamColor.Color; if typeof(c) == "Color3" then color = c end end) end
					local dist = myRoot and (myRoot.Position - root.Position).Magnitude or 0
					if state.maxDistance and state.maxDistance > 0 and dist > state.maxDistance then hide(e)
					else
						local c = draw(e, cam, root, head, humanoid, char, p.DisplayName ~= "" and p.DisplayName or p.Name, color, origin, vp, dist, false)
						if c then closest = math.min(closest, (Vector2.new(c.X, c.Y) - origin).Magnitude) end
					end
				end
			end
		end
	end
	npcAcc += 1 / 24
	if state.npcs and npcAcc >= 0.6 then
		npcAcc = 0
		for _, e in npcEntries do hide(e) end
		for _, obj in workspace:GetDescendants() do
			if obj:IsA("Humanoid") and obj.Health > 0 then
				local char = obj.Parent
				if char and char:IsA("Model") then
					local e = getEntry(obj, npcEntries)
					local root = rootOf(char, obj)
					if root then draw(e, cam, root, char:FindFirstChild("Head"), obj, char, char.Name, C3("npc"), origin, vp, 0, true) end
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
				e.box:Destroy(); e.stroke:Destroy(); e.fill:Destroy(); e.name:Destroy(); e.dist:Destroy()
				e.back:Destroy(); e.bar:Destroy(); e.snap:Destroy(); e.head:Destroy(); e.off:Destroy()
				for _, b in e.bones do b:Destroy() end
			end)
		end
	end
	hitmark.Visible = state.hitmarker and closest < 70
	if hitmark.Visible then hitmark.TextColor3 = C3("head") end
end

local conn = RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(update, dt)
	if not ok then warn("Kokugan ESP stopped: " .. tostring(err)); pcall(function() conn:Disconnect() end) end
end)

-- ---------- Kokugan Menu ----------
local panel = Instance.new("Frame")
panel.Name = "KokuganMenuPanel"
panel.Parent = screen
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.Position = UDim2.new(1, -18, 0.5, 0)
panel.Size = UDim2.fromOffset(500, 540)
panel.BackgroundColor3 = GLASS
panel.BackgroundTransparency = 0.55
panel.BorderSizePixel = 0
panel.ZIndex = 20
panel.Visible = false
local ps = Instance.new("UIStroke")
ps.Color = RED_SOFT
ps.Transparency = 0.45
ps.Thickness = 1
ps.Parent = panel
local pc = Instance.new("UICorner")
pc.CornerRadius = UDim.new(0, 14)
pc.Parent = panel
local shine = Instance.new("Frame")
shine.Parent = panel
shine.Size = UDim2.new(1, 0, 0, 60)
shine.BackgroundTransparency = 1
shine.BorderSizePixel = 0
shine.ZIndex = 20
local sg = Instance.new("UIGradient")
sg.Color = ColorSequence.new(Color3.fromRGB(255, 80, 80), Color3.fromRGB(30, 20, 24))
sg.Transparency = NumberSequence.new(NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1))
sg.Parent = shine

local function txt(parent, text, x, y, w, h, size, color, font)
	local l = Instance.new("TextLabel")
	l.Parent = parent
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.Font = font or Enum.Font.GothamBold
	l.TextSize = size or 12
	l.TextColor3 = color or RED_TEXT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.ZIndex = 21
	return l
end

txt(panel, "KOKUGAN MENU", 14, 12, 250, 26, 16, RED_SOFT)
local close = Instance.new("TextButton")
close.Parent = panel
close.Position = UDim2.fromOffset(466, 10)
close.Size = UDim2.fromOffset(24, 24)
close.BackgroundColor3 = CARD
close.BackgroundTransparency = 0.4
close.BorderSizePixel = 0
close.Font = Enum.Font.GothamBold
close.TextSize = 14
close.TextColor3 = RED_SOFT
close.Text = "x"
close.ZIndex = 22
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = close
close.MouseButton1Click:Connect(function() panel.Visible = false end)

local function button(parent, text, x, y, w, h, onClick, bg)
	local b = Instance.new("TextButton")
	b.Parent = parent
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(w, h)
	b.BackgroundColor3 = bg or CARD
	b.BackgroundTransparency = 0.42
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.TextColor3 = RED_TEXT
	b.Text = text
	b.ZIndex = 22
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 7)
	c.Parent = b
	b.MouseButton1Click:Connect(onClick)
	return b
end

local sidebar = Instance.new("Frame")
sidebar.Parent = panel
sidebar.Position = UDim2.fromOffset(10, 46)
sidebar.Size = UDim2.fromOffset(138, 440)
sidebar.BackgroundColor3 = Color3.fromRGB(20, 14, 16)
sidebar.BackgroundTransparency = 0.35
sidebar.BorderSizePixel = 0
sidebar.ZIndex = 21
local sideCorner = Instance.new("UICorner")
sideCorner.CornerRadius = UDim.new(0, 10)
sideCorner.Parent = sidebar

local content = Instance.new("Frame")
content.Parent = panel
content.Position = UDim2.fromOffset(158, 46)
content.Size = UDim2.fromOffset(332, 440)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ZIndex = 21

local categories = {"Players", "ESP", "Settings", "Vehicles", "Radar", "Preview", "Crosshair", "Bullet-impact", "Self View", "Combat", "Online", "Spawner", "Script", "Misc", "Config"}
local sectionLabel = txt(content, "ESP", 6, 4, 200, 20, 14, RED_SOFT)
local note = txt(content, "", 6, 30, 310, 18, 10, Color3.fromRGB(175, 62, 62), Enum.Font.Gotham)
local espRows = Instance.new("Frame")
espRows.Parent = content
espRows.Position = UDim2.fromOffset(0, 50)
espRows.Size = UDim2.fromOffset(332, 350)
espRows.BackgroundTransparency = 1
espRows.BorderSizePixel = 0
espRows.ZIndex = 21

local toggleUi = {}
local toggleList = {
	{"Filled Box", "filledBox"}, {"Boxes", "boxes"}, {"Names", "names"}, {"Distance", "distance"},
	{"Health", "health"}, {"Hitmarker", "hitmarker"}, {"Off Screen Indicator", "offscreen"},
	{"Skeleton", "skeleton"}, {"Head", "head"}, {"SnapLines", "snaplines"},
	{"Team check", "teamCheck"}, {"Team colors", "teamColors"}, {"Visible only", "visibleOnly"},
	{"NPC ESP", "npcs"},
}
local function refreshToggles()
	for key, ui in toggleUi do
		local on = state[key]
		ui.box.BackgroundColor3 = on and RED or Color3.fromRGB(60, 40, 44)
		ui.box.Text = on and "x" or ""
		ui.row.BackgroundTransparency = on and 0.72 or 0.88
	end
end
for i, row in toggleList do
	local y = (i - 1) * 22
	local b = button(espRows, row[1], 0, y, 320, 20, function()
		state[row[2]] = not state[row[2]]
		refreshToggles()
		saveConfig()
	end, Color3.fromRGB(42, 26, 30))
	b.TextXAlignment = Enum.TextXAlignment.Left
	local box = Instance.new("TextButton")
	box.Parent = b
	box.Position = UDim2.fromOffset(296, 2)
	box.Size = UDim2.fromOffset(16, 16)
	box.BackgroundColor3 = RED
	box.BackgroundTransparency = 0
	box.BorderSizePixel = 0
	box.Font = Enum.Font.GothamBold
	box.TextSize = 12
	box.TextColor3 = Color3.fromRGB(20, 10, 12)
	box.Text = "x"
	box.ZIndex = 23
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 4)
	bc.Parent = box
	box.MouseButton1Click:Connect(function()
		state[row[2]] = not state[row[2]]
		refreshToggles()
		saveConfig()
	end)
	toggleUi[row[2]] = {row = b, box = box}
end
refreshToggles()

local categoryBtns = {}
local function refreshCategories()
	for key, b in categoryBtns do
		b.BackgroundTransparency = key == "ESP" and 0.55 or 0.9
		b.TextColor3 = key == "ESP" and Color3.fromRGB(255, 190, 190) or Color3.fromRGB(175, 62, 62)
	end
end
for i, name in categories do
	local y = 8 + (i - 1) * 27
	local b = button(sidebar, name, 6, y, 126, 23, function()
		sectionLabel.Text = name
		espRows.Visible = name == "ESP"
		note.Text = name == "ESP" and "Universal ESP / Kokugan" or ("Kokugan Menu  //  " .. name)
		refreshCategories()
	end, Color3.fromRGB(42, 26, 30))
	b.TextXAlignment = Enum.TextXAlignment.Left
	categoryBtns[name] = b
end
refreshCategories()
note.Text = "Universal ESP / Kokugan"

local swatches = {}
local openPicker
local colorKeys = {"box", "fill", "name", "distance", "health", "snapline", "skeleton", "head", "offscreen", "npc"}
local colorNames = {
	box = "Box", fill = "Fill", name = "Name", distance = "Distance", health = "Health",
	snapline = "SnapLines", skeleton = "Skeleton", head = "Head", offscreen = "OffScreen", npc = "NPC",
}
local colorCaption = txt(content, "COLORS", 6, 402, 100, 16, 10, RED_SOFT)
colorCaption.Visible = false
local function refreshSwatches()
	for key, b in swatches do
		b.BackgroundColor3 = C3(key)
		b.BackgroundTransparency = 0.05
	end
end
for i, key in colorKeys do
	local col = (i - 1) % 5
	local row = math.floor((i - 1) / 5)
	local b = button(content, colorNames[key], 6 + col * 64, 424 + row * 24, 60, 20, function() openPicker(key) end, C3(key))
	swatches[key] = b
end
refreshSwatches()
colorCaption.Visible = true

button(panel, "DISCORD  kokugan.wtf", 158, 496, 332, 28, function()
	pcall(function() if setclipboard then setclipboard(LINK) elseif toclipboard then toclipboard(LINK) end end)
end, RED)
txt(panel, "RightShift: menu   |   colors apply live", 158, 518, 332, 16, 10, Color3.fromRGB(175, 62, 62), Enum.Font.Gotham)

-- Color picker
local picker = Instance.new("Frame")
picker.Parent = screen
picker.Size = UDim2.fromOffset(250, 250)
picker.Position = UDim2.fromScale(0.5, 0.5)
picker.AnchorPoint = Vector2.new(0.5, 0.5)
picker.BackgroundColor3 = GLASS
picker.BackgroundTransparency = 0.34
picker.BorderSizePixel = 0
picker.ZIndex = 20
picker.Visible = false
local pks = Instance.new("UIStroke")
pks.Color = RED_SOFT
pks.Transparency = 0.3
pks.Parent = picker
local pkc = Instance.new("UICorner")
pkc.CornerRadius = UDim.new(0, 14)
pkc.Parent = picker

local pickTitle = txt(picker, "COLOR", 14, 12, 180, 24, 14, RED_SOFT)
local preview = Instance.new("Frame")
preview.Parent = picker
preview.Position = UDim2.fromOffset(14, 42)
preview.Size = UDim2.fromOffset(222, 34)
preview.BackgroundColor3 = RED_SOFT
preview.BorderSizePixel = 0
preview.ZIndex = 21
local prevs = Instance.new("UIStroke")
prevs.Color = Color3.fromRGB(255, 255, 255)
prevs.Transparency = 0.7
prevs.Parent = preview
local prevc = Instance.new("UICorner")
prevc.CornerRadius = UDim.new(0, 7)
prevc.Parent = preview

local activeKey, hv = "box", {0, 100, 100}
local hLabel, sLabel, vLabel
local function applyPreview()
	state.colors[activeKey] = hsvToRgb(hv[1], hv[2], hv[3])
	colorCache[activeKey] = Color3.fromRGB(state.colors[activeKey][1], state.colors[activeKey][2], state.colors[activeKey][3])
	preview.BackgroundColor3 = C3(activeKey)
	if swatches[activeKey] then swatches[activeKey].BackgroundColor3 = C3(activeKey) end
	pcall(function()
		for _, e in entries do
			e.stroke.Color = C3("box")
			e.fill.BackgroundColor3 = C3("fill")
			e.snap.BackgroundColor3 = C3("snapline")
			e.head.BackgroundColor3 = C3("head")
			e.off.BackgroundColor3 = C3("offscreen")
			for _, b in e.bones do b.BackgroundColor3 = C3("skeleton") end
		end
		for _, e in npcEntries do if e.stroke then e.stroke.Color = C3("npc") end end
	end)
end
local function refreshHsv()
	hLabel.Text = "Hue       " .. hv[1]
	sLabel.Text = "Sat       " .. hv[2]
	vLabel.Text = "Val       " .. hv[3]
	applyPreview()
end
local function stepRow(name, index, max, y, step)
	txt(picker, name, 14, y, 80, 22, 11, RED_TEXT)
	local lab = txt(picker, "", 96, y, 70, 22, 11, RED_SOFT)
	button(picker, "-", 168, y, 26, 22, function() hv[index] = math.max(0, hv[index] - step); refreshHsv() end)
	button(picker, "+", 200, y, 26, 22, function() hv[index] = math.min(max, hv[index] + step); refreshHsv() end)
	return lab
end
hLabel = stepRow("Hue", 1, 360, 86, 5)
sLabel = stepRow("Sat", 2, 100, 114, 5)
vLabel = stepRow("Val", 3, 100, 142, 5)

local presets = {
	{255, 80, 80}, {255, 150, 60}, {255, 220, 80}, {90, 225, 130},
	{80, 220, 255}, {90, 130, 255}, {200, 100, 255}, {255, 255, 255},
}
for i, rgb in presets do
	local col = (i - 1) % 4
	local row = math.floor((i - 1) / 4)
	local b = button(picker, "", 14 + col * 56, 176 + row * 30, 48, 22, function()
		hv[1], hv[2], hv[3] = rgbToHsv(rgb)
		refreshHsv()
	end, Color3.fromRGB(rgb[1], rgb[2], rgb[3]))
	b.BackgroundTransparency = 0.05
end
button(picker, "SAVE", 14, 214, 110, 26, function() saveConfig(); picker.Visible = false end, RED)
button(picker, "CLOSE", 132, 214, 104, 26, function() picker.Visible = false end)

function openPicker(key)
	activeKey = key
	hv[1], hv[2], hv[3] = rgbToHsv(state.colors[key])
	pickTitle.Text = "COLOR  /  " .. (colorNames[key] or key)
	refreshHsv()
	picker.Visible = true
end

UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		if picker.Visible then picker.Visible = false
		else panel.Visible = not panel.Visible end
	end
end)

return _G._KokuganEspStudio
