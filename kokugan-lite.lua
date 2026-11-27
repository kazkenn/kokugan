-- Kokugan Lite - 67 LARP CLIENT  (safe build)
-- F1 ESP | F2 AIMBOT | F3 TEAM/ENEMIES/BOTH | F4 UNLOAD
-- Low object count on purpose: no Drawing.Image, no HTTP fetch, no fallback UI.
local G = type(getgenv) == "function" and getgenv() or _G
local old = G._KokuganLite
if type(old) == "table" and type(old.stop) == "function" then pcall(old.stop) end
G._KokuganLite = {stop = function() end}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local lp = Players.LocalPlayer

local TEAM_COLOR = Color3.fromRGB(40, 255, 110)
local ENEMY_COLOR = Color3.fromRGB(255, 45, 45)
local CROSS_COLOR = Color3.fromRGB(120, 220, 255)
local AIM_FOV = 35
local MAX_DISTANCE = 400
local MAX_DRAWN = 12
local MAX_BONES = 14
local CROSS_RADIUS = 16
local CROSS_THICKNESS = 1

local MODES = {"Enemies", "Team", "Both"}
local MODE_LABEL = {Enemies = "ENEMIES ONLY", Team = "TEAM ONLY", Both = "BOTH"}
local STATE = {esp = true, aim = true, mode = "Both"}

local function set(o, prop, value)
	if not o then return end
	pcall(function() o[prop] = value end)
end
local function newDraw(kind)
	local ok, obj = pcall(function() return Drawing.new(kind) end)
	if ok and obj then return obj end
	return nil
end
local function hide(o) set(o, "Visible", false) end
local function remove(o)
	if not o then return end
	hide(o)
	pcall(function() if o.Remove then o:Remove() end end)
end
local function setText(o, s)
	if not o then return end
	pcall(function() if o.Text ~= s then o.Text = s end end)
end
local function clearTable(t) for k in pairs(t) do t[k] = nil end end
local function notify(message, duration)
	pcall(function()
		StarterGui:SetCore("SendNotification", {Title = "67 LARP CLIENT", Text = message, Duration = duration or 3})
	end)
end

if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
	notify("DRAWING API UNAVAILABLE", 5)
	return
end

local entries = {}
local function makeEntry(store, key)
	local e = {bones = {}}
	e.box = newDraw("Square"); set(e.box, "Thickness", 2); set(e.box, "Filled", false); set(e.box, "ZIndex", 10); hide(e.box)
	e.head = newDraw("Circle"); set(e.head, "Thickness", 2); set(e.head, "Filled", false); set(e.head, "NumSides", 24); set(e.head, "ZIndex", 14); hide(e.head)
	e.hpBack = newDraw("Square"); set(e.hpBack, "Filled", true); set(e.hpBack, "Color", Color3.fromRGB(0, 0, 0)); set(e.hpBack, "ZIndex", 9); hide(e.hpBack)
	e.hpFill = newDraw("Square"); set(e.hpFill, "Filled", true); set(e.hpFill, "ZIndex", 11); hide(e.hpFill)
	e.name = newDraw("Text"); set(e.name, "Size", 12); set(e.name, "ZIndex", 13); set(e.name, "Outline", true); hide(e.name)
	e.dist = newDraw("Text"); set(e.dist, "Size", 11); set(e.dist, "ZIndex", 13); hide(e.dist)
	for i = 1, MAX_BONES do
		local l = newDraw("Line")
		set(l, "Thickness", 2); set(l, "ZIndex", 12); hide(l)
		e.bones[i] = l
	end
	store[key] = e
	return e
end
local function getEntry(store, key)
	local e = store[key]
	if not e then e = makeEntry(store, key) end
	return e
end
local function hideEntry(e)
	hide(e.box); hide(e.head); hide(e.hpBack); hide(e.hpFill); hide(e.name); hide(e.dist)
	for _, l in e.bones do hide(l) end
end
local function destroyEntry(e)
	remove(e.box); remove(e.head); remove(e.hpBack); remove(e.hpFill); remove(e.name); remove(e.dist)
	for _, l in e.bones do remove(l) end
	clearTable(e)
end

local function project(cam, pos)
	local ok, p = pcall(function() return cam:WorldToViewportPoint(pos) end)
	if ok then return p end
	return nil
end
local function part(c, name)
	local p = c and c:FindFirstChild(name) or nil
	if p and p:IsA("BasePart") then return p end
	return nil
end
local function topOf(p) return p and p.CFrame:PointToWorldSpace(Vector3.new(0, p.Size.Y / 2, 0)) or nil end
local function bottomOf(p) return p and p.CFrame:PointToWorldSpace(Vector3.new(0, -p.Size.Y / 2, 0)) or nil end
local function sideOf(p, sx, sy) return p and p.CFrame:PointToWorldSpace(Vector3.new(sx * p.Size.X / 2, sy * p.Size.Y / 2, 0)) or nil end

-- Cache parts only when the character changes (one FindFirstChild pass).
local function cacheParts(e, char, humanoid)
	if e.charRef == char and e.humanRef == humanoid and e.cache then return e.cache end
	e.charRef, e.humanRef = char, humanoid
	local c = {}
	c.head = part(char, "Head")
	c.root = humanoid and humanoid.RootPart or part(char, "HumanoidRootPart") or part(char, "Torso") or part(char, "UpperTorso")
	c.r15 = (humanoid and humanoid.RigType == Enum.HumanoidRigType.R15) or part(char, "UpperTorso") ~= nil
	if c.r15 then
		c.UpperTorso = part(char, "UpperTorso"); c.LowerTorso = part(char, "LowerTorso")
		c.LeftUpperArm = part(char, "LeftUpperArm"); c.LeftLowerArm = part(char, "LeftLowerArm"); c.LeftHand = part(char, "LeftHand")
		c.RightUpperArm = part(char, "RightUpperArm"); c.RightLowerArm = part(char, "RightLowerArm"); c.RightHand = part(char, "RightHand")
		c.LeftUpperLeg = part(char, "LeftUpperLeg"); c.LeftLowerLeg = part(char, "LeftLowerLeg"); c.LeftFoot = part(char, "LeftFoot")
		c.RightUpperLeg = part(char, "RightUpperLeg"); c.RightLowerLeg = part(char, "RightLowerLeg"); c.RightFoot = part(char, "RightFoot")
	else
		c.Torso = part(char, "Torso") or part(char, "UpperTorso")
		c.LeftArm = part(char, "LeftArm"); c.RightArm = part(char, "RightArm")
		c.LeftLeg = part(char, "LeftLeg"); c.RightLeg = part(char, "RightLeg")
	end
	e.cache = c
	return c
end

local function skeletonWorld(c)
	local seg = {}
	local function add(a, b) if a and b then seg[#seg + 1] = {a, b} end end
	if c.r15 then
		local ut, lt = c.UpperTorso, c.LowerTorso
		add(c.head and c.head.Position, ut and topOf(ut))
		add(ut and bottomOf(ut), lt and topOf(lt))
		add(sideOf(ut, -1, 1), topOf(c.LeftUpperArm)); add(bottomOf(c.LeftUpperArm), topOf(c.LeftLowerArm)); add(bottomOf(c.LeftLowerArm), c.LeftHand and c.LeftHand.Position)
		add(sideOf(ut, 1, 1), topOf(c.RightUpperArm)); add(bottomOf(c.RightUpperArm), topOf(c.RightLowerArm)); add(bottomOf(c.RightLowerArm), c.RightHand and c.RightHand.Position)
		add(sideOf(lt, -1, -1), topOf(c.LeftUpperLeg)); add(bottomOf(c.LeftUpperLeg), topOf(c.LeftLowerLeg)); add(bottomOf(c.LeftLowerLeg), c.LeftFoot and c.LeftFoot.Position)
		add(sideOf(lt, 1, -1), topOf(c.RightUpperLeg)); add(bottomOf(c.RightUpperLeg), topOf(c.RightLowerLeg)); add(bottomOf(c.RightLowerLeg), c.RightFoot and c.RightFoot.Position)
	else
		add(c.head and c.head.Position, topOf(c.Torso))
		add(sideOf(c.Torso, -1, 1), topOf(c.LeftArm)); add(bottomOf(c.LeftArm), c.LeftArm and c.LeftArm.Position)
		add(sideOf(c.Torso, 1, 1), topOf(c.RightArm)); add(bottomOf(c.RightArm), c.RightArm and c.RightArm.Position)
		add(sideOf(c.Torso, -1, -1), topOf(c.LeftLeg)); add(bottomOf(c.LeftLeg), c.LeftLeg and c.LeftLeg.Position)
		add(sideOf(c.Torso, 1, -1), topOf(c.RightLeg)); add(bottomOf(c.RightLeg), c.RightLeg and c.RightLeg.Position)
	end
	return seg
end

local function shouldShow(player, myTeam)
	local same = myTeam ~= nil and player.Team == myTeam
	if STATE.mode == "Enemies" then return not same end
	if STATE.mode == "Team" then return same end
	return true
end

local function paintEsp(e, cam, player, humanoid, c, col, dist, vp)
	local rootScreen = c.root and project(cam, c.root.Position) or nil
	local headScreen = c.head and project(cam, c.head.Position) or nil
	if not rootScreen or rootScreen.Z <= 0 then return end

	local topY = headScreen and headScreen.Y - 8 or rootScreen.Y - 42
	local bottomY = rootScreen.Y + 26
	local hpx = math.clamp(bottomY - topY, math.clamp(500 / math.max(dist, 8), 12, 32), 150)
	local wpx = math.clamp(hpx * 0.42, 10, 68)
	local cx = headScreen and (headScreen.X + rootScreen.X) / 2 or rootScreen.X
	local minX, maxX = cx - wpx / 2, cx + wpx / 2
	local minY, maxY = topY, topY + hpx

	set(e.box, "Visible", true); set(e.box, "Position", Vector2.new(minX, minY)); set(e.box, "Size", Vector2.new(wpx, hpx)); set(e.box, "Color", col)

	local hr = math.clamp(420 / math.max(dist, 8), 3, 10)
	if headScreen and headScreen.Z > 0 then
		set(e.head, "Visible", true); set(e.head, "Position", Vector2.new(headScreen.X, headScreen.Y)); set(e.head, "Radius", hr); set(e.head, "Color", col)
	else
		hide(e.head)
	end

	local seg = skeletonWorld(c)
	for i = 1, #seg do
		local l = e.bones[i]
		local a, b = project(cam, seg[i][1]), project(cam, seg[i][2])
		if l and a and b and a.Z > 0 and b.Z > 0 then
			set(l, "Visible", true); set(l, "Color", col)
			set(l, "From", Vector2.new(a.X, a.Y)); set(l, "To", Vector2.new(b.X, b.Y))
		else
			hide(l)
		end
	end
	for i = #seg + 1, MAX_BONES do hide(e.bones[i]) end

	local barY = math.min(vp.Y - 5, maxY + 2)
	local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
	set(e.hpBack, "Visible", true); set(e.hpBack, "Position", Vector2.new(minX, barY)); set(e.hpBack, "Size", Vector2.new(wpx, 3))
	set(e.hpFill, "Visible", true); set(e.hpFill, "Position", Vector2.new(minX, barY)); set(e.hpFill, "Size", Vector2.new(math.max(2, wpx * hp), 3)); set(e.hpFill, "Color", col)

	set(e.name, "Visible", true); set(e.name, "Position", Vector2.new(minX, math.max(0, minY - 15))); set(e.name, "Color", col)
	setText(e.name, player and (player.DisplayName ~= "" and player.DisplayName or player.Name) or "")
	set(e.dist, "Visible", true); set(e.dist, "Position", Vector2.new(maxX - 48, math.max(0, minY - 15))); set(e.dist, "Color", col)
	setText(e.dist, math.floor(dist + 0.5) .. "m")
end

local function updateEsp()
	if not STATE.esp then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local myChar = lp and lp.Character or nil
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid") or nil
	local myRoot = myHum and myHum.RootPart or (myChar and myChar:FindFirstChild("HumanoidRootPart"))
	local myTeam = lp and lp.Team or nil

	for _, e in entries do hideEntry(e) end

	local list, alive = {}, {}
	for _, p in Players:GetPlayers() do
		if p ~= lp then
			local char = p.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				alive[p] = true
				if shouldShow(p, myTeam) then
					local c = cacheParts(getEntry(entries, p), char, humanoid)
					if c.root then
						local dist = myRoot and (myRoot.Position - c.root.Position).Magnitude or 0
						if dist <= MAX_DISTANCE then list[#list + 1] = {p, humanoid, c, dist} end
					end
				end
			end
		end
	end
	table.sort(list, function(a, b) return a[4] < b[4] end)
	for i = 1, math.min(#list, MAX_DRAWN) do
		local item = list[i]
		pcall(paintEsp, getEntry(entries, item[1]), cam, item[1], item[2], item[3], ((myTeam and item[1].Team and item[1].Team == myTeam) and TEAM_COLOR or ENEMY_COLOR), item[4], vp)
	end
	for p, e in entries do
		if not alive[p] then destroyEntry(e); entries[p] = nil end
	end
end

local crossLines = {}
for i = 1, 6 do
	local l = newDraw("Line")
	set(l, "Thickness", CROSS_THICKNESS); set(l, "Color", CROSS_COLOR); set(l, "ZIndex", 50); set(l, "Visible", true)
	crossLines[i] = l
end
local function updateCrosshair()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local cx, cy = vp.X / 2, vp.Y / 2
	local rotation = tick() * 1.2
	for i = 1, 6 do
		local line = crossLines[i]
		if line then
			local tri = i <= 3 and 0 or 1
			local index = (i - 1) % 3
			local a1 = rotation + math.rad(90 + tri * 60 + index * 120)
			local a2 = rotation + math.rad(90 + tri * 60 + ((index + 1) % 3) * 120)
			set(line, "Visible", true); set(line, "Color", CROSS_COLOR)
			set(line, "From", Vector2.new(cx + math.cos(a1) * CROSS_RADIUS, cy + math.sin(a1) * CROSS_RADIUS))
			set(line, "To", Vector2.new(cx + math.cos(a2) * CROSS_RADIUS, cy + math.sin(a2) * CROSS_RADIUS))
		end
	end
end

local aiming = false
local function applyAim()
	if not STATE.aim or not aiming then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local mouse = UIS:GetMouseLocation()
	local okRay, ray = pcall(function() return cam:ViewportPointToRay(mouse) end)
	local look = (okRay and ray) and ray.Direction or cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	local myTeam = lp and lp.Team or nil
	local best, bestAngle = nil, AIM_FOV
	for _, p in Players:GetPlayers() do
		if p ~= lp and shouldShow(p, myTeam) then
			local char = p.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				local tpart = char:FindFirstChild("Head")
				if tpart then
					local delta = tpart.Position - origin
					if delta.Magnitude > 0 and delta.Magnitude <= MAX_DISTANCE then
						local angle = math.deg(math.acos(math.clamp(delta.Unit:Dot(look), -1, 1)))
						if angle < bestAngle then bestAngle = angle; best = tpart end
					end
				end
			end
		end
	end
	if best then
		local targetDir = (best.Position - origin).Unit
		local targetCF
		if okRay and ray then
			local localDir = cam.CFrame:VectorToObjectSpace(ray.Direction).Unit
			targetCF = CFrame.new(origin) * (CFrame.new(Vector3.new(), targetDir) * CFrame.new(Vector3.new(), localDir):inverse())
		else
			targetCF = CFrame.new(origin, best.Position)
		end
		cam.CFrame = cam.CFrame:Lerp(targetCF, 0.5)
		local screen = project(cam, best.Position)
		if screen then
			pcall(function() if type(Input) == "table" and type(Input.MoveMouse) == "function" then Input.MoveMouse(screen.X - mouse.X, screen.Y - mouse.Y) end end)
			pcall(function() if type(setmousepos) == "function" then setmousepos(screen.X, screen.Y) end end)
		end
	end
end

notify("made by hawi", 5)
warn("67 LARP CLIENT loaded")

local inputConn = UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	if input.UserInputType == Enum.UserInputType.MouseButton3 then aiming = true; return end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	local key = input.KeyCode
	if key == Enum.KeyCode.F1 then
		STATE.esp = not STATE.esp
		if not STATE.esp then for _, e in entries do hideEntry(e) end end
		notify("ESP " .. (STATE.esp and "ON" or "OFF"), 2)
	elseif key == Enum.KeyCode.F2 then
		STATE.aim = not STATE.aim
		if not STATE.aim then aiming = false end
		notify("AIMBOT " .. (STATE.aim and "ON (HOLD MMB)" or "OFF"), 2)
	elseif key == Enum.KeyCode.F3 then
		local index = 1
		for i = 1, #MODES do if MODES[i] == STATE.mode then index = i break end end
		STATE.mode = MODES[index % #MODES + 1]
		notify("ESP: " .. MODE_LABEL[STATE.mode], 2)
	elseif key == Enum.KeyCode.F4 then
		notify("UNLOADED", 2)
		pcall(function() G._KokuganLite.stop() end)
	end
end)
local inputEndConn = UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton3 then aiming = false end
end)

local espTick, warned = 0, false
local espConn, crossConn, aimConn
espConn = RunService.RenderStepped:Connect(function()
	espTick = espTick + 1
	if espTick % 2 ~= 0 then return end
	local ok, err = pcall(updateEsp)
	if not ok and not warned then
		warned = true
		warn("Kokugan ESP: " .. tostring(err))
		for _, e in entries do hideEntry(e) end
	end
end)
crossConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(updateCrosshair)
	if not ok and not warned then warned = true; warn("Kokugan crosshair: " .. tostring(err)) end
end)
aimConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(applyAim)
	if not ok and not warned then warned = true; warn("Kokugan aim: " .. tostring(err)) end
end)

G._KokuganLite.stop = function()
	pcall(function() espConn:Disconnect() end)
	pcall(function() crossConn:Disconnect() end)
	pcall(function() aimConn:Disconnect() end)
	pcall(function() inputConn:Disconnect() end)
	pcall(function() inputEndConn:Disconnect() end)
	for _, e in entries do destroyEntry(e) end
	for _, l in crossLines do remove(l) end
	clearTable(entries)
	G._KokuganLite = nil
end
