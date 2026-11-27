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
local CONFIG_VERSION = 2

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
	configVersion = CONFIG_VERSION,
	enabled = true,
	boxes = true,
	filledBox = false,
	names = true,
	distance = true,
	health = true,
	snaplines = false,
	skeleton = false,
	head = false,
	offscreen = false,
	hitmarker = false,
	teamCheck = true,
	teamColors = false,
	visibleOnly = false,
	npcs = false,
	maxDistance = 0,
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
	if data.configVersion ~= CONFIG_VERSION then
		state.filledBox = false
		state.snaplines = false
		state.head = false
		state.offscreen = false
		state.hitmarker = false
		state.npcs = false
		state.maxDistance = 0
	end
	state.configVersion = CONFIG_VERSION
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

local HAS_DRAWING = type(Drawing) == "table" and type(Drawing.new) == "function"
local drawingBroken = not HAS_DRAWING

local function newDraw(kind)
	if not HAS_DRAWING then return nil end
	local ok, obj = pcall(function() return Drawing.new(kind) end)
	if not ok then drawingBroken = true; return nil end
	return obj
end

local function hideDraw(obj)
	if obj then pcall(function() obj.Visible = false end) end
end

local function removeDraw(obj)
	if not obj then return end
	pcall(function() obj.Visible = false end)
	pcall(function() if obj.Remove then obj:Remove() end end)
end

local function setText(obj, text)
	if obj and obj.Text ~= text then obj.Text = text end
end

local hitmark = newDraw("Text")
if hitmark then
	hitmark.Text = "+"
	hitmark.Size = 22
	hitmark.Color = C3("head")
	hitmark.Outline = true
	hitmark.Transparency = 0.1
	hitmark.Visible = false
end

local entries, npcEntries = {}, {}

local function makeEntry()
	local e = {bones = {}}
	e.box = newDraw("Square")
	if e.box then e.box.Thickness = 1; e.box.Filled = false; e.box.Transparency = 0.08 end
	e.fill = newDraw("Square")
	if e.fill then e.fill.Filled = true; e.fill.Transparency = 0.8 end
	e.name = newDraw("Text")
	if e.name then e.name.Size = 12; e.name.Outline = true; e.name.Transparency = 0.12 end
	e.dist = newDraw("Text")
	if e.dist then e.dist.Size = 11; e.dist.Outline = true; e.dist.Transparency = 0.2 end
	e.back = newDraw("Square")
	if e.back then e.back.Filled = true; e.back.Transparency = 0.62 end
	e.bar = newDraw("Square")
	if e.bar then e.bar.Filled = true; e.bar.Transparency = 0.05 end
	e.snap = newDraw("Line")
	if e.snap then e.snap.Thickness = 1; e.snap.Transparency = 0.4 end
	e.head = newDraw("Circle")
	if e.head then e.head.Radius = 2.5; e.head.Filled = true; e.head.Transparency = 0.05 end
	e.off = newDraw("Circle")
	if e.off then e.off.Radius = 3; e.off.Filled = true; e.off.Transparency = 0.12 end
	return e
end

local function getEntry(key, store)
	local e = store[key]
	if not e then e = makeEntry(); store[key] = e end
	return e
end

local function hide(e)
	for _, key in {"box", "fill", "name", "dist", "back", "bar", "snap", "head", "off"} do hideDraw(e[key]) end
	for _, b in e.bones do hideDraw(b) end
end

local function project(cam, pos)
	local ok, p = pcall(function() return cam:WorldToViewportPoint(pos) end)
	if not ok then return nil end
	return p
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
		if not bone then bone = newDraw("Line"); if bone then bone.Thickness = 1; bone.Transparency = 0.25 end; e.bones[i] = bone end
		local a = char:FindFirstChild(list[i][1])
		local b = char:FindFirstChild(list[i][2])
		if not (a and b and a.Parent and b.Parent) then hideDraw(bone) continue end
		local p1, p2 = project(cam, a.Position), project(cam, b.Position)
		if not (p1 and p2) or p1.Z <= 0 or p2.Z <= 0 then hideDraw(bone) continue end
		bone.Visible = true
		bone.Color = C3("skeleton")
		bone.From = Vector2.new(p1.X, p1.Y)
		bone.To = Vector2.new(p2.X, p2.Y)
	end
	for i = #list + 1, #e.bones do hideDraw(e.bones[i]) end
end

local function draw(e, cam, root, headPart, humanoid, char, text, fallbackColor, origin, vp, distance, npc)
	local center = project(cam, root.Position)
	if not center or center.Z <= 0 then hide(e) return center end

	if center.X < 0 or center.X > vp.X or center.Y < 0 or center.Y > vp.Y then
		hide(e)
		if state.offscreen and e.off then
			e.off.Visible = true
			e.off.Position = Vector2.new(
				math.clamp(center.X, 12, vp.X - 12),
				math.clamp(center.Y, 36, vp.Y - 12)
			)
			e.off.Color = C3(npc and "npc" or "offscreen")
		end
		return center
	end

	if state.visibleOnly and headPart and not visible(cam, headPart, char) then hide(e) return center end

	local top = project(cam, (headPart or root).Position + Vector3.new(0, 0.4, 0))
	local bottom = project(cam, root.Position - Vector3.new(0, 0.9, 0))
	local minY, maxY
	if top and bottom and top.Z > 0 and bottom.Z > 0 then
		minY, maxY = math.min(top.Y, bottom.Y), math.max(top.Y, bottom.Y)
	else minY, maxY = center.Y - 40, center.Y + 40 end
	if maxY - minY < 6 then local mid = (minY + maxY) / 2; minY, maxY = mid - 22, mid + 22 end
	local halfW = math.clamp((maxY - minY) * 0.28, 9, 60)
	local position = Vector2.new(center.X - halfW, minY)
	local size = Vector2.new(math.max(2, halfW * 2), math.max(2, maxY - minY))
	local color = fallbackColor or C3(npc and "npc" or "box")

	if e.box then
		e.box.Visible = state.boxes
		if state.boxes then e.box.Position = position; e.box.Size = size; e.box.Color = color end
	end
	if e.fill then
		e.fill.Visible = state.boxes and state.filledBox
		if e.fill.Visible then e.fill.Position = position; e.fill.Size = size; e.fill.Color = C3(npc and "npc" or "fill") end
	end
	local labelY = math.max(0, minY - 15)
	if e.name then
		e.name.Visible = state.names
		if state.names then e.name.Position = Vector2.new(position.X, labelY); e.name.Color = C3(npc and "npc" or "name"); setText(e.name, text) end
	end
	if e.dist then
		e.dist.Visible = state.distance
		if state.distance then e.dist.Position = Vector2.new(position.X + size.X - 52, labelY); e.dist.Color = C3("distance"); setText(e.dist, math.floor((distance or 0) + 0.5) .. "m") end
	end
	local hp = humanoid and humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
	if e.back then
		e.back.Visible = state.health
		if state.health then e.back.Position = Vector2.new(position.X, math.max(0, minY - 3)); e.back.Size = Vector2.new(size.X, 2) end
	end
	if e.bar then
		e.bar.Visible = state.health
		if state.health then
			e.bar.Position = Vector2.new(position.X, math.max(0, minY - 3))
			e.bar.Size = Vector2.new(math.max(1, size.X * hp), 2)
			local hc = C3("health")
			e.bar.Color = hp < 0.35 and hc:Lerp(Color3.fromRGB(255, 60, 60), 0.55) or hc
		end
	end
	if e.snap then
		e.snap.Visible = state.snaplines
		if state.snaplines then
			local target = Vector2.new(center.X, center.Y)
			local delta = target - origin
			if delta.Magnitude > 2 then
				e.snap.From = origin
				e.snap.To = target
				e.snap.Color = C3(npc and "npc" or "snapline")
			else e.snap.Visible = false end
		end
	end
	if e.head then
		e.head.Visible = state.head
		if state.head and headPart then
			local hp2 = project(cam, headPart.Position)
			if hp2 and hp2.Z > 0 then e.head.Position = Vector2.new(hp2.X, hp2.Y); e.head.Color = C3(npc and "npc" or "head")
			else e.head.Visible = false end
		end
	end
	if state.skeleton then paintSkeleton(e, char, humanoid, cam) else
		for _, b in e.bones do hideDraw(b) end
	end
	return center
end

local STEP = 1 / 20
local acc, npcAcc = 0, 0
local function refreshDrawingColors()
	if hitmark then hitmark.Color = C3("head") end
	for _, e in entries do
		if e.box then e.box.Color = C3("box") end
		if e.fill then e.fill.Color = C3("fill") end
		if e.name then e.name.Color = C3("name") end
		if e.dist then e.dist.Color = C3("distance") end
		if e.bar then e.bar.Color = C3("health") end
		if e.snap then e.snap.Color = C3("snapline") end
		if e.head then e.head.Color = C3("head") end
		if e.off then e.off.Color = C3("offscreen") end
		for _, b in e.bones do if b then b.Color = C3("skeleton") end end
	end
	for _, e in npcEntries do
		if e.box then e.box.Color = C3("npc") end
		if e.fill then e.fill.Color = C3("npc") end
		if e.name then e.name.Color = C3("npc") end
		if e.snap then e.snap.Color = C3("npc") end
		if e.head then e.head.Color = C3("npc") end
		if e.off then e.off.Color = C3("npc") end
	end
end

local function update(dt)
	if not state.enabled or drawingBroken then return end
	acc += dt
	if acc < STEP then return end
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
				local root = rootOf(char, humanoid)
				if root then
					local e = getEntry(p, entries)
					local color = C3("box")
					if state.teamColors then pcall(function() local c = p.TeamColor.Color; if typeof(c) == "Color3" then color = c end end) end
					local dist = myRoot and (myRoot.Position - root.Position).Magnitude or 0
					if state.maxDistance and state.maxDistance > 0 and dist > state.maxDistance then hide(e)
					else
						local c = draw(e, cam, root, char:FindFirstChild("Head"), humanoid, char,
							p.DisplayName ~= "" and p.DisplayName or p.Name, color, origin, vp, dist, false)
						if c then closest = math.min(closest, (Vector2.new(c.X, c.Y) - origin).Magnitude) end
					end
				end
			end
		end
	end
	npcAcc += STEP
	if state.npcs and npcAcc >= 1 then
		npcAcc = 0
		for _, e in npcEntries do hide(e) end
		for _, obj in workspace:GetDescendants() do
			if obj:IsA("Humanoid") and obj.Health > 0 then
				local char = obj.Parent
				if char and char:IsA("Model") then
					local root = rootOf(char, obj)
					if root then
						local e = getEntry(obj, npcEntries)
						draw(e, cam, root, char:FindFirstChild("Head"), obj, char, char.Name, C3("npc"), origin, vp, 0, true)
					end
				end
			end
		end
	elseif not state.npcs then
		for _, e in npcEntries do hide(e) end
	end
	for key, e in entries do
		if not alive[key] then
			for _, objKey in {"box", "fill", "name", "dist", "back", "bar", "snap", "head", "off"} do removeDraw(e[objKey]) end
			for _, b in e.bones do removeDraw(b) end
			entries[key] = nil
		end
	end
	if hitmark then
		hitmark.Visible = state.hitmarker and closest < 55
		if hitmark.Visible then hitmark.Color = C3("head") end
	end
end

if drawingBroken then
	warn("Kokugan Menu: Drawing API unavailable on this executor")
else
	local conn = RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(update, dt)
		if not ok then warn("Kokugan ESP stopped: " .. tostring(err)); pcall(function() conn:Disconnect() end) end
	end)
end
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
	pcall(refreshDrawingColors)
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
