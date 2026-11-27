-- Kokugan Lite - full customizable menu, keybinds, full-body ESP and aimbot.
local G = type(getgenv) == "function" and getgenv() or _G
local old = G._KokuganLite
if type(old) == "table" and type(old.stop) == "function" then pcall(old.stop) end
G._KokuganLite = {stop = function() end}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

local PALETTE = {
	{230, 60, 60}, {255, 120, 60}, {255, 215, 80}, {90, 220, 140},
	{80, 220, 255}, {95, 135, 255}, {200, 100, 255}, {255, 255, 255},
}
local MODES = {"Enemies", "Team", "Both"}
local AIM_PARTS = {"Head", "Torso"}

local STATE = {
	enabled = true, boxes = true, filled = false, names = true, distance = true,
	health = true, skeleton = true, head = true, offscreen = false, snaplines = false,
	teamCheck = true, teamColors = true, visibleOnly = false, npcs = false,
	mode = "Both", maxDistance = 0, opacity = 5, thickness = 1, textSize = 12,
	aim = false, aimPart = "Head", aimFov = 35, aimSmooth = 0,
	accent = 1, guiOpacity = 3,
	menuPreset = "Center", menuW = 610, menuH = 440, corner = 8,
	headerH = 30, titleSize = 15, stroke = 1, sidebarW = 128,
	fontSize = 10, showSubtitle = true, bgTint = 1,
}
local MENU_PRESETS = {"Center", "Top Left", "Top Right", "Bottom Left", "Bottom Right"}

local COLORS = {
	enemy = {230, 60, 60}, team = {80, 220, 255}, fill = {230, 60, 60},
	name = {255, 255, 255}, distance = {200, 200, 200}, health = {90, 220, 140},
	skeleton = {255, 255, 255}, head = {230, 60, 60}, snapline = {230, 60, 60},
	offscreen = {230, 60, 60}, npc = {200, 100, 255},
}
local COLOR_INDEX = {
	enemy = 1, team = 5, fill = 1, name = 8, distance = 8, health = 4,
	skeleton = 8, head = 1, snapline = 1, offscreen = 1, npc = 7,
}

local BINDS = {
	menu = "RightShift", esp = "RightControl", aim = "RightAlt",
	skeleton = "K", filled = "B", snaplines = "L",
	offscreen = "O", teamCheck = "T", panic = "P",
}

if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "Kokugan Lite", Text = "Drawing API unavailable", Duration = 5,
		})
	end)
	return
end

local function rgb(t) return Color3.fromRGB(t[1], t[2], t[3]) end
local function accent() return rgb(PALETTE[STATE.accent]) end
local function alpha() return 1 - (math.clamp(STATE.opacity, 0, 10) / 10) end
local function clear(t) for k in pairs(t) do t[k] = nil end end
local function cl(v, a, b) return math.clamp(v, a, b) end

local function colorFor(key) return rgb(COLORS[key] or PALETTE[1]) end
local function refreshColorCache()
	for key, index in pairs(COLOR_INDEX) do COLORS[key] = PALETTE[index] end
end
refreshColorCache()

local entries, npcEntries = {}, {}
local cache = {}
local function cacheColors()
	for key in pairs(COLORS) do cache[key] = colorFor(key) end
end
cacheColors()

local function newDraw(kind)
	local ok, obj = pcall(function() return Drawing.new(kind) end)
	if ok then return obj end
	return nil
end
local function hide(o) if o then pcall(function() o.Visible = false end) end end
local function remove(o)
	if not o then return end
	pcall(function() o.Visible = false end)
	pcall(function() if o.Remove then o:Remove() end end)
end
local function setText(o, s) if o and o.Text ~= s then o.Text = s end end

local KEYS = {"box", "fill", "name", "dist", "back", "bar", "head", "off", "snap"}
local function makeEntry(store, key)
	local e = {bones = {}}
	e.box = newDraw("Square"); if e.box then pcall(function() e.box.Thickness = STATE.thickness; e.box.Filled = false; e.box.Transparency = alpha(); e.box.Visible = false end) end
	e.fill = newDraw("Square"); if e.fill then pcall(function() e.fill.Filled = true; e.fill.Transparency = 0.85; e.fill.Visible = false end) end
	e.name = newDraw("Text"); if e.name then pcall(function() e.name.Size = STATE.textSize; e.name.Transparency = alpha(); e.name.Visible = false end) end
	e.dist = newDraw("Text"); if e.dist then pcall(function() e.dist.Size = math.max(9, STATE.textSize - 1); e.dist.Transparency = alpha(); e.dist.Visible = false end) end
	e.back = newDraw("Square"); if e.back then pcall(function() e.back.Filled = true; e.back.Transparency = math.min(0.9, alpha() + 0.15); e.back.Visible = false end) end
	e.bar = newDraw("Square"); if e.bar then pcall(function() e.bar.Filled = true; e.bar.Transparency = alpha(); e.bar.Visible = false end) end
	e.head = newDraw("Circle"); if e.head then pcall(function() e.head.Radius = 2.5; e.head.Filled = true; e.head.Transparency = alpha(); e.head.Visible = false end) end
	e.off = newDraw("Circle"); if e.off then pcall(function() e.off.Radius = 3; e.off.Filled = true; e.off.Transparency = alpha(); e.off.Visible = false end) end
	e.snap = newDraw("Line"); if e.snap then pcall(function() e.snap.Thickness = 1; e.snap.Transparency = alpha() + 0.1; e.snap.Visible = false end) end
	store[key] = e
	return e
end

local function hideEntry(e)
	for _, k in KEYS do hide(e[k]) end
	for _, b in e.bones do hide(b) end
end
local function destroyEntry(e)
	for _, k in KEYS do remove(e[k]) end
	for _, b in e.bones do remove(b) end
end
local function getEntry(store, key)
	local e = store[key]
	if not e then e = makeEntry(store, key) end
	return e
end

local function project(cam, pos)
	local ok, p = pcall(function() return cam:WorldToViewportPoint(pos) end)
	if ok then return p end
	return nil
end
local function rootOf(char, humanoid)
	local r = humanoid and humanoid.RootPart or nil
	if r and r.Parent then return r end
	r = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	if r and r.Parent then return r end
	return char and char:FindFirstChildWhichIsA("BasePart") or nil
end
local function bounds(cam, root, head)
	local c = project(cam, root.Position)
	if not c or c.Z <= 0 then return nil end
	local vp = cam.ViewportSize
	if c.X < -400 or c.X > vp.X + 400 or c.Y < -400 or c.Y > vp.Y + 400 then return nil end
	local top = head and project(cam, head.Position + Vector3.new(0, 0.4, 0)) or nil
	local bottom = project(cam, root.Position - Vector3.new(0, 0.9, 0))
	local minY, maxY
	if top and bottom and top.Z > 0 and bottom.Z > 0 then
		minY, maxY = math.min(top.Y, bottom.Y), math.max(top.Y, bottom.Y)
	else minY, maxY = c.Y - 40, c.Y + 40 end
	if maxY - minY < 6 then local mid = (minY + maxY) / 2; minY, maxY = mid - 22, mid + 22 end
	local half = cl((maxY - minY) * 0.28, 9, 60)
	return c, c.X - half, minY, c.X + half, maxY
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local lastChar
local function visible(cam, head, char)
	local mine = lp and lp.Character or nil
	if lastChar ~= mine then lastChar = mine; rayParams.FilterDescendantsInstances = mine and {mine} or {} end
	local ok, hit = pcall(function() return workspace:Raycast(cam.CFrame.Position, head.Position - cam.CFrame.Position, rayParams) end)
	if not ok or not hit then return true end
	return hit.Instance and hit.Instance:IsDescendantOf(char) or false
end

local R15 = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"},
	{"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"},
	{"UpperTorso", "RightUpperArm"}, {"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"},
	{"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"},
	{"LowerTorso", "RightUpperLeg"}, {"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"},
}
local R6 = {{"Head", "Torso"}, {"Torso", "LeftArm"}, {"Torso", "RightArm"}, {"Torso", "LeftLeg"}, {"Torso", "RightLeg"}}

local function paintSkeleton(e, char, humanoid, cam, col, a)
	local list = humanoid.RigType == Enum.HumanoidRigType.R15 and R15 or R6
	for i = 1, #list do
		local line = e.bones[i]
		if not line then line = newDraw("Line"); if line then pcall(function() line.Thickness = 1 end) end; e.bones[i] = line end
		local a1 = char:FindFirstChild(list[i][1])
		local b1 = char:FindFirstChild(list[i][2])
		if line and a1 and b1 then
			local p1, p2 = project(cam, a1.Position), project(cam, b1.Position)
			if p1 and p2 and p1.Z > 0 and p2.Z > 0 then
				line.Visible = true; line.Color = col; line.Transparency = a
				line.From = Vector2.new(p1.X, p1.Y); line.To = Vector2.new(p2.X, p2.Y)
			else hide(line) end
		else hide(line) end
	end
	for i = #list + 1, #e.bones do hide(e.bones[i]) end
end

local function drawTarget(e, cam, root, head, humanoid, char, text, col, origin, vp, distance, isNpc)
	local center, minX, minY, maxX, maxY = bounds(cam, root, head)
	if not center then hideEntry(e); return nil end

	if center.X < 0 or center.X > vp.X or center.Y < 0 or center.Y > vp.Y then
		hideEntry(e)
		if STATE.offscreen and e.off then
			e.off.Visible = true
			e.off.Position = Vector2.new(cl(center.X, 10, vp.X - 10), cl(center.Y, 34, vp.Y - 10))
			e.off.Color = isNpc and cache.npc or cache.offscreen
		end
		return center
	end

	if STATE.visibleOnly and head and not visible(cam, head, char) then hideEntry(e); return center end

	local width = math.max(2, maxX - minX)
	local height = math.max(2, maxY - minY)
	local a = alpha()
	local hp = humanoid.MaxHealth > 0 and cl(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0

	if e.box then e.box.Visible = STATE.boxes; if STATE.boxes then e.box.Position = Vector2.new(minX, minY); e.box.Size = Vector2.new(width, height); e.box.Color = col; e.box.Transparency = a; e.box.Thickness = STATE.thickness end end
	if e.fill then e.fill.Visible = STATE.boxes and STATE.filled; if STATE.boxes and STATE.filled then e.fill.Position = Vector2.new(minX, minY); e.fill.Size = Vector2.new(width, height); e.fill.Color = isNpc and cache.npc or cache.fill end end
	if e.name then e.name.Visible = STATE.names; if STATE.names then e.name.Position = Vector2.new(minX, math.max(0, minY - 15)); e.name.Color = isNpc and cache.npc or cache.name; e.name.Transparency = a; e.name.Size = STATE.textSize; setText(e.name, text) end end
	if e.dist then e.dist.Visible = STATE.distance; if STATE.distance then e.dist.Position = Vector2.new(maxX - 52, math.max(0, minY - 15)); e.dist.Color = cache.distance; e.dist.Transparency = a; e.dist.Size = math.max(9, STATE.textSize - 1); setText(e.dist, math.floor(distance + 0.5) .. "m") end end
	if e.back then e.back.Visible = STATE.health; if STATE.health then e.back.Position = Vector2.new(minX, math.max(0, minY - 3)); e.back.Size = Vector2.new(width, 2) end end
	if e.bar then e.bar.Visible = STATE.health; if STATE.health then e.bar.Position = Vector2.new(minX, math.max(0, minY - 3)); e.bar.Size = Vector2.new(math.max(1, width * hp), 2); e.bar.Color = cache.health; e.bar.Transparency = a end end
	if e.head then e.head.Visible = STATE.head and head ~= nil; if STATE.head and head then local h = project(cam, head.Position); if h and h.Z > 0 then e.head.Position = Vector2.new(h.X, h.Y); e.head.Color = isNpc and cache.npc or cache.head; e.head.Transparency = a else e.head.Visible = false end end end
	if e.snap then e.snap.Visible = STATE.snaplines; if STATE.snaplines then local target = Vector2.new(center.X, center.Y); if (target - origin).Magnitude > 2 then e.snap.From = origin; e.snap.To = target; e.snap.Color = isNpc and cache.npc or cache.snapline; e.snap.Transparency = a + 0.1 else e.snap.Visible = false end end end
	if STATE.skeleton then paintSkeleton(e, char, humanoid, cam, isNpc and cache.npc or cache.skeleton, a) else for _, b in e.bones do hide(b) end end
	return center
end

local npcAcc = 0
local function update()
	if not STATE.enabled then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local origin = Vector2.new(vp.X / 2, vp.Y)
	local myChar = lp and lp.Character or nil
	local myHumanoid = myChar and myChar:FindFirstChildOfClass("Humanoid") or nil
	local myRoot = rootOf(myChar, myHumanoid)
	local myTeam = lp and lp.Team or nil
	local alive = {}

	for _, p in Players:GetPlayers() do
		if p ~= lp then
			local char = p.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				alive[p] = true
				local same = myTeam ~= nil and p.Team == myTeam
				if (STATE.mode == "Enemies" and same) or (STATE.mode == "Team" and not same) or (STATE.teamCheck and same and STATE.mode == "Enemies") then
					local e = entries[p]; if e then hideEntry(e) end
				else
					local root = rootOf(char, humanoid)
					if root then
						local e = getEntry(entries, p)
						local col = STATE.teamColors and same and rgb(p.TeamColor.Color) or cache.enemy
						local dist = myRoot and (myRoot.Position - root.Position).Magnitude or 0
						if STATE.maxDistance > 0 and dist > STATE.maxDistance then hideEntry(e)
						else drawTarget(e, cam, root, char:FindFirstChild("Head"), humanoid, char, p.DisplayName ~= "" and p.DisplayName or p.Name, col, origin, vp, dist, false) end
					end
				end
			end
		end
	end

	npcAcc += 1 / 60
	if STATE.npcs and npcAcc >= 0.5 then
		npcAcc = 0
		local liveNpc = {}
		for _, e in npcEntries do hideEntry(e) end
		for _, obj in workspace:GetDescendants() do
			if obj:IsA("Humanoid") and obj.Health > 0 then
				local char = obj.Parent
				if char and char:IsA("Model") then
					local root = rootOf(char, obj)
					if root then
						liveNpc[obj] = true
						local e = getEntry(npcEntries, obj)
						drawTarget(e, cam, root, char:FindFirstChild("Head"), obj, char, char.Name, cache.npc, origin, vp, 0, true)
					end
				end
			end
		end
		for obj, e in npcEntries do if not liveNpc[obj] then destroyEntry(e); npcEntries[obj] = nil end end
	elseif not STATE.npcs then
		for _, e in npcEntries do hideEntry(e) end
	end

	for p, e in entries do if not alive[p] then destroyEntry(e); entries[p] = nil end end
end

local function applyAim()
	if not STATE.aim then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local myTeam = lp and lp.Team or nil
	local look = cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	local best, bestAngle = nil, STATE.aimFov
	for _, p in Players:GetPlayers() do
		if p ~= lp then
			local char = p.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				local same = myTeam ~= nil and p.Team == myTeam
				if (STATE.mode == "Both") or (STATE.mode == "Enemies" and not same) or (STATE.mode == "Team" and same) then
					local part = char:FindFirstChild(STATE.aimPart) or char:FindFirstChild("Head")
					if part then
						local delta = part.Position - origin
						if delta.Magnitude > 0 then
							local angle = math.deg(math.acos(cl(delta.Unit:Dot(look), -1, 1)))
							if angle < bestAngle then bestAngle = angle; best = part end
						end
					end
				end
			end
		end
	end
	if best then
		local targetCF = CFrame.new(cam.CFrame.Position, best.Position)
		cam.CFrame = STATE.aimSmooth > 0 and cam.CFrame:Lerp(targetCF, 1 / (STATE.aimSmooth + 1)) or targetCF
	end
end

-- ---------- GUI ----------
local screen, panel, header, handleGui
local panelCorner, panelStroke, headerCorner, sidebar, sidebarCorner
local titleLabel, subtitleLabel
local pages = {}
local toggleUI, sliderUI, swatchUI, bindUI = {}, {}, {}, {}
local waitingBind = nil
local refreshGUI = function() end

local function inst(class, parent, props)
	local o = Instance.new(class)
	if props then for k, v in props do o[k] = v end end
	if parent then o.Parent = parent end
	return o
end

local function corner(parent, radius)
	local c = inst("UICorner", parent, {CornerRadius = UDim.new(0, radius or 6)})
	return c
end

local function textButton(parent, text, x, y, w, h, callback, bg)
	local b = inst("TextButton", parent, {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = bg or Color3.fromRGB(42, 24, 28), BackgroundTransparency = 0.05,
		BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 10,
		TextColor3 = Color3.fromRGB(255, 245, 245), Text = text,
	})
	corner(b, 5)
	b.MouseButton1Click:Connect(function() if callback then pcall(callback) end end)
	return b
end

local function label(parent, text, x, y, w, h, size, color)
	return inst("TextLabel", parent, {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h or 18),
		BackgroundTransparency = 1, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
		TextSize = size or 10, TextColor3 = color or Color3.fromRGB(255, 180, 180),
		TextXAlignment = Enum.TextXAlignment.Left, Text = text,
	})
end

local function newPage(name, canvas)
	local p = inst("ScrollingFrame", panel, {
		Name = name, Position = UDim2.fromOffset(140, 34), Size = UDim2.fromOffset(458, 392),
		BackgroundColor3 = Color3.fromRGB(18, 13, 16), BackgroundTransparency = 0.05,
		BorderSizePixel = 0, CanvasSize = UDim2.fromOffset(458, canvas or 700),
		ScrollBarThickness = 4, ScrollBarImageColor3 = Color3.fromRGB(180, 50, 50),
		Visible = false,
	})
	corner(p, 6)
	pages[name] = p
	return p
end

local function addToggle(page, key, text, y, width)
	local b = textButton(page, text, 8, y, width or 218, 22, function()
		STATE[key] = not STATE[key]
		if key == "enabled" and not STATE.enabled then for _, e in pairs(entries) do hideEntry(e) end end
		if key == "npcs" and not STATE.npcs then for _, e in pairs(npcEntries) do hideEntry(e) end end
		refreshGUI()
	end)
	toggleUI[key] = {button = b, text = text}
	return b
end

local function addSlider(page, key, text, y, min, max, step)
	label(page, text, 8, y + 3, 90)
	local down = textButton(page, "-", 100, y, 24, 22, function() STATE[key] = cl(STATE[key] - step, min, max); refreshGUI() end)
	local v = label(page, tostring(STATE[key]), 134, y + 3, 50, 18, 11, Color3.fromRGB(255, 255, 255))
	local up = textButton(page, "+", 194, y, 24, 22, function() STATE[key] = cl(STATE[key] + step, min, max); refreshGUI() end)
	sliderUI[key] = {label = v, down = down, up = up}
	return v
end

local function addSwatch(page, key, text, y, x)
	x = x or 8
	label(page, text, x, y + 3, 86)
	local b = textButton(page, "", x + 92, y, 46, 22, function()
		COLOR_INDEX[key] = COLOR_INDEX[key] % #PALETTE + 1
		refreshColorCache(); cacheColors(); refreshGUI()
	end)
	swatchUI[key] = b
	return b
end

local function addBind(page, id, text, y)
	label(page, text, 8, y + 3, 100)
	local b = textButton(page, BINDS[id], 112, y, 100, 22, function()
		waitingBind = id
		b.Text = "PRESS..."
	end)
	bindUI[id] = b
	return b
end

pcall(function()
	screen = inst("ScreenGui", nil, {Name = "KokuganLiteGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100, Enabled = true})
	local parent = lp and lp:FindFirstChild("PlayerGui") or game:GetService("CoreGui")
	screen.Parent = parent

	panel = inst("Frame", screen, {
		Name = "KokuganPanel", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(STATE.menuW, STATE.menuH),
		BackgroundColor3 = Color3.fromRGB(12, 9, 11), BackgroundTransparency = 0.08, BorderSizePixel = 0,
	})
	panelCorner = corner(panel, STATE.corner)
	panelStroke = inst("UIStroke", panel, {Color = accent(), Thickness = STATE.stroke, Transparency = 0.15})

	header = inst("Frame", panel, {Size = UDim2.new(1, 0, 0, STATE.headerH), BackgroundColor3 = accent(), BorderSizePixel = 0})
	headerCorner = corner(header, STATE.corner)
	titleLabel = label(header, "KOKUGAN  LITE", 12, 5, 220, 20, STATE.titleSize, Color3.fromRGB(255, 255, 255))
	subtitleLabel = label(header, "PREMIUM ESP  //  AIMBOT", 250, 8, 240, 16, 10, Color3.fromRGB(255, 235, 235))
	textButton(header, "x", STATE.menuW - 36, 6, 24, 18, function() screen.Enabled = false end, Color3.fromRGB(100, 18, 18))

	sidebar = inst("Frame", panel, {Position = UDim2.fromOffset(6, STATE.headerH + 4), Size = UDim2.fromOffset(STATE.sidebarW, STATE.menuH - STATE.headerH - 10), BackgroundColor3 = Color3.fromRGB(20, 14, 17), BackgroundTransparency = 0.05, BorderSizePixel = 0})
	sidebarCorner = corner(sidebar, 6)
	local tabs = {"ESP", "AIMBOT", "KEYBINDS", "THEME", "MISC"}
	for i, name in tabs do
		local b = textButton(sidebar, name, 6, 6 + (i - 1) * 32, 116, 26, function()
			for key, p in pages do p.Visible = key == name end
		end, Color3.fromRGB(46, 24, 28))
		b.Name = "Tab" .. name
	end

	local function addToggleX(page, key, text, y, x, w)
		local b = textButton(page, text, x, y, w or 104, 22, function()
			STATE[key] = not STATE[key]
			if key == "enabled" and not STATE.enabled then for _, e in pairs(entries) do hideEntry(e) end end
			if key == "npcs" and not STATE.npcs then for _, e in pairs(npcEntries) do hideEntry(e) end end
			refreshGUI()
		end)
		toggleUI[key] = {button = b, text = text}
		return b
	end

	local esp = newPage("ESP", 760)
	addToggle(esp, "enabled", "ESP MASTER", 6)
	addToggleX(esp, "boxes", "Boxes", 34, 8)
	addToggleX(esp, "filled", "Filled Box", 34, 120)
	addToggleX(esp, "names", "Names", 60, 8)
	addToggleX(esp, "distance", "Distance", 60, 120)
	addToggleX(esp, "health", "Health", 86, 8)
	addToggleX(esp, "skeleton", "Skeleton", 86, 120)
	addToggleX(esp, "head", "Head Marker", 112, 8)
	addToggleX(esp, "offscreen", "Off Screen", 112, 120)
	addToggleX(esp, "snaplines", "SnapLines", 138, 8)
	addToggleX(esp, "teamCheck", "Team Check", 138, 120)
	addToggleX(esp, "teamColors", "Team Colors", 164, 8)
	addToggleX(esp, "visibleOnly", "Visible Only", 164, 120)
	addToggleX(esp, "npcs", "NPC ESP", 190, 8)
	textButton(esp, "MODE", 120, 190, 104, 22, function()
		local idx = 1
		for i = 1, #MODES do if MODES[i] == STATE.mode then idx = i break end end
		STATE.mode = MODES[idx % #MODES + 1]; refreshGUI()
	end)
	sliderUI.modeLabel = label(esp, STATE.mode, 232, 193, 90, 18, 10, Color3.fromRGB(255, 255, 255))
	addSlider(esp, "opacity", "Opacity", 218, 0, 10, 1)
	addSlider(esp, "thickness", "Thickness", 246, 1, 3, 1)
	addSlider(esp, "textSize", "Text Size", 274, 9, 16, 1)
	addSlider(esp, "maxDistance", "Max Dist", 302, 0, 1000, 50)
	label(esp, "COLORS", 8, 338, 100)
	local swatchKeys = {"enemy", "team", "fill", "name", "distance", "health", "skeleton", "head", "snapline", "offscreen", "npc"}
	for i, key in swatchKeys do
		addSwatch(esp, key, key:upper(), 360 + math.floor((i - 1) / 2) * 28, 8 + ((i - 1) % 2) * 220)
	end

	local aim = newPage("AIMBOT", 420)
	addToggle(aim, "aim", "AIMBOT", 6, 218)
	textButton(aim, "TARGET", 8, 36, 104, 22, function()
		local idx = 1
		for i = 1, #AIM_PARTS do if AIM_PARTS[i] == STATE.aimPart then idx = i break end end
		STATE.aimPart = AIM_PARTS[idx % #AIM_PARTS + 1]; refreshGUI()
	end)
	sliderUI.aimPartLabel = label(aim, STATE.aimPart, 120, 39, 100, 18, 10, Color3.fromRGB(255, 255, 255))
	addSlider(aim, "aimFov", "FOV", 68, 10, 120, 5)
	addSlider(aim, "aimSmooth", "Smooth", 96, 0, 10, 1)
	label(aim, "Target follows MODE from ESP page.", 8, 132, 300)

	local keys = newPage("KEYBINDS", 420)
	label(keys, "Click a key, then press any key.", 8, 6, 300)
	addBind(keys, "menu", "Open / Close Menu", 32)
	addBind(keys, "esp", "Toggle ESP", 60)
	addBind(keys, "aim", "Toggle Aimbot", 88)
	addBind(keys, "skeleton", "Toggle Skeleton", 116)
	addBind(keys, "filled", "Toggle Filled", 144)
	addBind(keys, "snaplines", "Toggle SnapLines", 172)
	addBind(keys, "offscreen", "Toggle Off Screen", 200)
	addBind(keys, "teamCheck", "Toggle Team Check", 228)
	addBind(keys, "panic", "Panic (all off)", 256)

	local theme = newPage("THEME", 700)
	label(theme, "ACCENT", 8, 8, 100)
	local accentBtn = textButton(theme, "", 110, 6, 60, 22, function()
		STATE.accent = STATE.accent % #PALETTE + 1; refreshGUI()
	end)
	sliderUI.accentSwatch = accentBtn
	textButton(theme, "POSITION", 8, 36, 218, 22, function()
		local idx = 1
		for i = 1, #MENU_PRESETS do if MENU_PRESETS[i] == STATE.menuPreset then idx = i break end end
		STATE.menuPreset = MENU_PRESETS[idx % #MENU_PRESETS + 1]; refreshGUI()
	end)
	sliderUI.menuPresetLabel = label(theme, STATE.menuPreset, 234, 39, 120, 18, 10, Color3.fromRGB(255, 255, 255))
	addSlider(theme, "menuW", "Width", 64, 500, 760, 10)
	addSlider(theme, "menuH", "Height", 92, 360, 560, 10)
	addSlider(theme, "guiOpacity", "GUI Opacity", 120, 1, 10, 1)
	addSlider(theme, "corner", "Corner", 148, 0, 16, 1)
	addSlider(theme, "headerH", "Header", 176, 24, 44, 2)
	addSlider(theme, "titleSize", "Title Size", 204, 10, 20, 1)
	addSlider(theme, "stroke", "Outline", 232, 1, 4, 1)
	addSlider(theme, "sidebarW", "Sidebar", 260, 100, 180, 4)
	addSlider(theme, "fontSize", "Font Size", 288, 8, 14, 1)
	local subBtn = textButton(theme, "SUBTITLE", 8, 318, 104, 22, function() STATE.showSubtitle = not STATE.showSubtitle refreshGUI() end)
	toggleUI.showSubtitle = {button = subBtn, text = "SUBTITLE"}
	textButton(theme, "BG TINT", 120, 318, 104, 22, function() STATE.bgTint = STATE.bgTint % #PALETTE + 1; refreshGUI() end)
	sliderUI.bgTintLabel = label(theme, tostring(STATE.bgTint), 234, 321, 60, 18, 10, Color3.fromRGB(255, 255, 255))

	local misc = newPage("MISC", 420)
	textButton(misc, "RESET ALL", 8, 8, 218, 26, function()
		STATE.enabled, STATE.boxes, STATE.filled, STATE.names = true, true, false, true
		STATE.distance, STATE.health, STATE.skeleton, STATE.head = true, true, true, true
		STATE.offscreen, STATE.snaplines, STATE.teamCheck = false, false, true
		STATE.teamColors, STATE.visibleOnly, STATE.npcs = true, false, false
		STATE.mode, STATE.maxDistance, STATE.opacity = "Both", 0, 5
		STATE.thickness, STATE.textSize, STATE.aim, STATE.aimPart = 1, 12, false, "Head"
		STATE.aimFov, STATE.aimSmooth, STATE.accent, STATE.guiOpacity = 35, 0, 1, 3
		for k in pairs(COLOR_INDEX) do COLOR_INDEX[k] = 1 end
		refreshColorCache(); cacheColors()
		for _, e in pairs(entries) do destroyEntry(e) end; clear(entries)
		for _, e in pairs(npcEntries) do destroyEntry(e) end; clear(npcEntries)
		refreshGUI()
	end, Color3.fromRGB(90, 24, 28))
	textButton(misc, "PANIC", 8, 42, 218, 26, function()
		STATE.enabled = false; STATE.aim = false
		for _, e in pairs(entries) do hideEntry(e) end
		for _, e in pairs(npcEntries) do hideEntry(e) end
		refreshGUI()
	end, Color3.fromRGB(120, 20, 20))
	label(misc, "All settings are live. No config files.", 8, 84, 300)

	pages.ESP.Visible = true
end)

refreshGUI = function()
	if not panel then return end
	for key, item in pairs(toggleUI) do
		item.button.Text = item.text .. "   " .. (STATE[key] and "ON" or "OFF")
		item.button.BackgroundColor3 = STATE[key] and Color3.fromRGB(88, 26, 30) or Color3.fromRGB(42, 24, 28)
	end
	for key, item in pairs(sliderUI) do
		if item.label then item.label.Text = tostring(STATE[key] or "") end
	end
	if sliderUI.modeLabel then sliderUI.modeLabel.Text = STATE.mode end
	if sliderUI.aimPartLabel then sliderUI.aimPartLabel.Text = STATE.aimPart end
	for key, b in pairs(swatchUI) do b.BackgroundColor3 = colorFor(key) end
	for id, b in pairs(bindUI) do if waitingBind ~= id then b.Text = BINDS[id] end end
	if sliderUI.accentSwatch then sliderUI.accentSwatch.BackgroundColor3 = accent() end
	if sliderUI.menuPresetLabel then sliderUI.menuPresetLabel.Text = STATE.menuPreset end
	if sliderUI.bgTintLabel then sliderUI.bgTintLabel.Text = tostring(STATE.bgTint) end

	if panel then
		panel.Size = UDim2.fromOffset(STATE.menuW, STATE.menuH)
		panel.BackgroundTransparency = cl(1 - STATE.guiOpacity / 12, 0.05, 0.85)
		local tint = PALETTE[STATE.bgTint] or PALETTE[1]
		panel.BackgroundColor3 = Color3.fromRGB(cl(tint[1] * 0.08, 0, 255), cl(tint[2] * 0.08, 0, 255), cl(tint[3] * 0.08, 0, 255))
		if STATE.menuPreset == "Custom" then
			-- keep the dragged position
		elseif STATE.menuPreset == "Center" then
			panel.AnchorPoint = Vector2.new(0.5, 0.5); panel.Position = UDim2.new(0.5, 0, 0.5, 0)
		elseif STATE.menuPreset == "Top Left" then
			panel.AnchorPoint = Vector2.new(0, 0); panel.Position = UDim2.fromOffset(12, 12)
		elseif STATE.menuPreset == "Top Right" then
			panel.AnchorPoint = Vector2.new(1, 0); panel.Position = UDim2.new(1, -12, 0, 12)
		elseif STATE.menuPreset == "Bottom Left" then
			panel.AnchorPoint = Vector2.new(0, 1); panel.Position = UDim2.new(0, 12, 1, -12)
		else
			panel.AnchorPoint = Vector2.new(1, 1); panel.Position = UDim2.new(1, -12, 1, -12)
		end
		if panelCorner then panelCorner.CornerRadius = UDim.new(0, STATE.corner) end
		if panelStroke then panelStroke.Thickness = STATE.stroke; panelStroke.Color = accent() end
	end
	if header then header.Size = UDim2.new(1, 0, 0, STATE.headerH); header.BackgroundColor3 = accent() end
	if headerCorner then headerCorner.CornerRadius = UDim.new(0, STATE.corner) end
	if titleLabel then titleLabel.TextSize = STATE.titleSize end
	if subtitleLabel then subtitleLabel.Visible = STATE.showSubtitle end
	if sidebar then
		sidebar.Size = UDim2.fromOffset(STATE.sidebarW, math.max(120, STATE.menuH - STATE.headerH - 10))
		if sidebarCorner then sidebarCorner.CornerRadius = UDim.new(0, cl(STATE.corner - 2, 0, 16)) end
	end
	for _, p in pages do
		p.Position = UDim2.fromOffset(STATE.sidebarW + 12, STATE.headerH + 4)
		p.Size = UDim2.fromOffset(math.max(200, STATE.menuW - STATE.sidebarW - 18), math.max(160, STATE.menuH - STATE.headerH - 8))
	end
	if panel then
		for _, o in panel:GetDescendants() do
			if (o:IsA("TextButton") or o:IsA("TextLabel")) and o ~= titleLabel then o.TextSize = STATE.fontSize end
		end
	end
end
refreshGUI()

-- Always-visible reopen button, in case the menu was closed.
pcall(function()
	local guiParent = lp and lp:FindFirstChild("PlayerGui") or game:GetService("CoreGui")
	handleGui = inst("ScreenGui", nil, {Name = "KokuganLiteHandle", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 101})
	handleGui.Parent = guiParent
	local handle = inst("TextButton", handleGui, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6),
		Size = UDim2.fromOffset(34, 24), BackgroundColor3 = accent(),
		BackgroundTransparency = 0.1, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
		TextSize = 13, TextColor3 = Color3.fromRGB(255, 255, 255), Text = "K",
	})
	corner(handle, 6)
	handle.MouseButton1Click:Connect(function() if screen then screen.Enabled = not screen.Enabled end end)
end)

-- Drag the menu by its header.
local dragging, dragStart, panelStart = false, nil, nil
UIS.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 or not header or not panel then return end
	local p = input.Position
	local ap, as = header.AbsolutePosition, header.AbsoluteSize
	if p.X >= ap.X and p.X <= ap.X + as.X and p.Y >= ap.Y and p.Y <= ap.Y + as.Y then
		dragging = true
		dragStart = Vector2.new(p.X, p.Y)
		panelStart = panel.Position
		STATE.menuPreset = "Custom"
	end
end)
UIS.InputChanged:Connect(function(input)
	if not dragging or input.UserInputType ~= Enum.UserInputType.MouseMovement or not panel then return end
	local p = input.Position
	panel.Position = UDim2.new(panelStart.X.Scale, panelStart.X.Offset + (p.X - dragStart.X), panelStart.Y.Scale, panelStart.Y.Offset + (p.Y - dragStart.Y))
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false end
end)

pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {
		Title = "Kokugan Lite", Text = "Loaded - press your menu key or click K", Duration = 5,
	})
end)

local BIND_ACTION = {
	esp = function() STATE.enabled = not STATE.enabled; if not STATE.enabled then for _, e in pairs(entries) do hideEntry(e) end end; refreshGUI() end,
	aim = function() STATE.aim = not STATE.aim; refreshGUI() end,
	skeleton = function() STATE.skeleton = not STATE.skeleton; refreshGUI() end,
	filled = function() STATE.filled = not STATE.filled; refreshGUI() end,
	snaplines = function() STATE.snaplines = not STATE.snaplines; refreshGUI() end,
	offscreen = function() STATE.offscreen = not STATE.offscreen; refreshGUI() end,
	teamCheck = function() STATE.teamCheck = not STATE.teamCheck; refreshGUI() end,
	panic = function()
		STATE.enabled, STATE.aim = false, false
		for _, e in pairs(entries) do hideEntry(e) end
		for _, e in pairs(npcEntries) do hideEntry(e) end
		refreshGUI()
	end,
}

local inputConn
inputConn = UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local keyName = input.KeyCode.Name
	if waitingBind then
		BINDS[waitingBind] = keyName
		waitingBind = nil
		refreshGUI()
		return
	end
	if keyName == BINDS.menu then
		if screen then screen.Enabled = not screen.Enabled end
		return
	end
	for id, bind in pairs(BINDS) do
		if id ~= "menu" and keyName == bind and BIND_ACTION[id] then BIND_ACTION[id]() end
	end
end)

local renderConn
renderConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(function()
		update()
		applyAim()
	end)
	if not ok then
		warn("Kokugan Lite stopped: " .. tostring(err))
		pcall(function() renderConn:Disconnect() end)
		for _, e in pairs(entries) do destroyEntry(e) end
		for _, e in pairs(npcEntries) do destroyEntry(e) end
	end
end)

G._KokuganLite.stop = function()
	pcall(function() renderConn:Disconnect() end)
	pcall(function() inputConn:Disconnect() end)
	for _, e in pairs(entries) do destroyEntry(e) end
	for _, e in pairs(npcEntries) do destroyEntry(e) end
	if screen then pcall(function() screen:Destroy() end) end
	if handleGui then pcall(function() handleGui:Destroy() end) end
	G._KokuganLite = nil
end
