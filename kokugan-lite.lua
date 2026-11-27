-- Kokugan Lite - 67 LARP CLIENT  (full-body ESP)
-- F1 ESP | F2 AIMBOT | F3 TEAM/ENEMIES/BOTH | F4 UNLOAD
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
local MAX_DRAWN = 14
local MAX_BONES = 18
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
	e.head = newDraw("Circle"); set(e.head, "Thickness", 2); set(e.head, "Filled", false); set(e.head, "NumSides", 32); set(e.head, "ZIndex", 14); hide(e.head)
	e.hpBack = newDraw("Square"); set(e.hpBack, "Filled", true); set(e.hpBack, "Color", Color3.fromRGB(0, 0, 0)); set(e.hpBack, "ZIndex", 9); hide(e.hpBack)
	e.hpFill = newDraw("Square"); set(e.hpFill, "Filled", true); set(e.hpFill, "ZIndex", 11); hide(e.hpFill)
	e.label = newDraw("Text"); set(e.label, "Size", 12); set(e.label, "ZIndex", 13); set(e.label, "Outline", true); hide(e.label)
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
	hide(e.box); hide(e.head); hide(e.hpBack); hide(e.hpFill); hide(e.label)
	for _, l in e.bones do hide(l) end
end
local function destroyEntry(e)
	remove(e.box); remove(e.head); remove(e.hpBack); remove(e.hpFill); remove(e.label)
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

local SKIP = {Hat = true, Hair = true, Accessory = true, Cape = true, Backpack = true, Beard = true}
local function cacheParts(e, char, humanoid)
	if e.charRef == char and e.humanRef == humanoid and e.cache then return e.cache end
	e.charRef, e.humanRef = char, humanoid
	local c = {parts = {}}
	for _, o in char:GetDescendants() do
		if o:IsA("BasePart") then
			local s = o.Size
			local skip = false
			for k in pairs(SKIP) do if string.find(o.Name, k, 1, true) then skip = true break end end
			if not skip and s.X < 12 and s.Y < 12 and s.Z < 12 then c.parts[#c.parts + 1] = o end
		end
	end
	c.head = part(char, "Head")
	for _, p in c.parts do
		if not c.head or p.Position.Y > c.head.Position.Y then c.head = p end
	end
	c.root = humanoid and humanoid.RootPart or part(char, "HumanoidRootPart") or part(char, "Torso") or part(char, "UpperTorso") or c.head
	c.r15 = (humanoid and humanoid.RigType == Enum.HumanoidRigType.R15) or part(char, "UpperTorso") ~= nil
	local names = c.r15 and {
		"UpperTorso", "LowerTorso",
		"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
		"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
	} or {"Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg"}
	for _, n in names do c[n] = part(char, n) end
	e.cache = c
	return c
end

local function ctr(p) return p and p.Position or nil end
local function top(p) return p and p.CFrame:PointToWorldSpace(Vector3.new(0, p.Size.Y / 2, 0)) or nil end
local function bot(p) return p and p.CFrame:PointToWorldSpace(Vector3.new(0, -p.Size.Y / 2, 0)) or nil end
local function side(p, sx, sy) return p and p.CFrame:PointToWorldSpace(Vector3.new(sx * p.Size.X / 2, sy * p.Size.Y / 2, 0)) or nil end

local function worldBox(parts)
	local mnx, mny, mnz = math.huge, math.huge, math.huge
	local mxx, mxy, mxz = -math.huge, -math.huge, -math.huge
	for _, p in parts do
		local cf, s = p.CFrame, p.Size
		local hx, hy, hz = s.X / 2, s.Y / 2, s.Z / 2
		for sx = -1, 1, 2 do
			for sy = -1, 1, 2 do
				for sz = -1, 1, 2 do
					local v = cf:PointToWorldSpace(Vector3.new(sx * hx, sy * hy, sz * hz))
					mnx = math.min(mnx, v.X); mny = math.min(mny, v.Y); mnz = math.min(mnz, v.Z)
					mxx = math.max(mxx, v.X); mxy = math.max(mxy, v.Y); mxz = math.max(mxz, v.Z)
				end
			end
		end
	end
	if mnx == math.huge then return nil end
	return Vector3.new(mnx, mny, mnz), Vector3.new(mxx, mxy, mxz)
end

local function namedSkeleton(c)
	local seg = {}
	local function add(a, b) if a and b then seg[#seg + 1] = {a, b} end end
	if c.r15 then
		local ut, lt = c.UpperTorso, c.LowerTorso
		add(ctr(c.head), top(ut)); add(bot(ut), top(lt))
		add(side(ut, -1, 1), top(c.LeftUpperArm)); add(bot(c.LeftUpperArm), top(c.LeftLowerArm)); add(bot(c.LeftLowerArm), ctr(c.LeftHand))
		add(side(ut, 1, 1), top(c.RightUpperArm)); add(bot(c.RightUpperArm), top(c.RightLowerArm)); add(bot(c.RightLowerArm), ctr(c.RightHand))
		add(side(lt, -1, -1), top(c.LeftUpperLeg)); add(bot(c.LeftUpperLeg), top(c.LeftLowerLeg)); add(bot(c.LeftLowerLeg), ctr(c.LeftFoot))
		add(side(lt, 1, -1), top(c.RightUpperLeg)); add(bot(c.RightUpperLeg), top(c.RightLowerLeg)); add(bot(c.RightLowerLeg), ctr(c.RightFoot))
	else
		local t = c.Torso or c.UpperTorso
		add(ctr(c.head), top(t)); add(top(t), bot(t))
		add(side(t, -1, 1), top(c.LeftArm)); add(bot(c.LeftArm), ctr(c.LeftArm))
		add(side(t, 1, 1), top(c.RightArm)); add(bot(c.RightArm), ctr(c.RightArm))
		add(side(t, -1, -1), top(c.LeftLeg)); add(bot(c.LeftLeg), ctr(c.LeftLeg))
		add(side(t, 1, -1), top(c.RightLeg)); add(bot(c.RightLeg), ctr(c.RightLeg))
	end
	return seg
end

local function genericSkeleton(parts)
	local sorted = {}
	for _, p in parts do sorted[#sorted + 1] = p end
	table.sort(sorted, function(a, b) return a.Position.Y > b.Position.Y end)
	local seg = {}
	for i = 2, #sorted do
		local best, bestD = nil, math.huge
		for j = 1, i - 1 do
			local d = (sorted[i].Position - sorted[j].Position).Magnitude
			if d < bestD then bestD, best = d, sorted[j] end
		end
		if best and bestD < 6 then seg[#seg + 1] = {sorted[i].Position, best.Position} end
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
	local mn, mx = worldBox(c.parts)
	if not mn then return end
	local screenMinX, screenMinY = math.huge, math.huge
	local screenMaxX, screenMaxY = -math.huge, -math.huge
	local found = false
	for sx = 0, 1 do
		for sy = 0, 1 do
			for sz = 0, 1 do
				local v = Vector3.new(sx == 0 and mn.X or mx.X, sy == 0 and mn.Y or mx.Y, sz == 0 and mn.Z or mx.Z)
				local q = project(cam, v)
				if q and q.Z > 0 then
					screenMinX = math.min(screenMinX, q.X); screenMaxX = math.max(screenMaxX, q.X)
					screenMinY = math.min(screenMinY, q.Y); screenMaxY = math.max(screenMaxY, q.Y)
					found = true
				end
			end
		end
	end
	if not found then return end
	local pad = math.clamp((screenMaxY - screenMinY) * 0.05, 2, 6)
	local minX, maxX = screenMinX - pad, screenMaxX + pad
	local minY, maxY = screenMinY - pad, screenMaxY + pad
	local w, h = math.max(6, maxX - minX), math.max(10, maxY - minY)

	set(e.box, "Visible", true); set(e.box, "Position", Vector2.new(minX, minY)); set(e.box, "Size", Vector2.new(w, h)); set(e.box, "Color", col)

	local seg = namedSkeleton(c)
	if #seg < 6 then seg = genericSkeleton(c.parts) end
	for i = 1, #seg do
		local l = e.bones[i]
		local a = project(cam, seg[i][1]); local b = project(cam, seg[i][2])
		if l and a and b and a.Z > 0 and b.Z > 0 then
			set(l, "Visible", true); set(l, "Color", col)
			set(l, "From", Vector2.new(a.X, a.Y)); set(l, "To", Vector2.new(b.X, b.Y))
		else
			hide(l)
		end
	end
	for i = #seg + 1, MAX_BONES do hide(e.bones[i]) end

	if c.head then
		local hc = project(cam, c.head.Position)
		local q2 = project(cam, c.head.Position + Vector3.new(c.head.Size.X / 2, 0, 0))
		if hc and hc.Z > 0 then
			local r = q2 and math.abs(q2.X - hc.X) * 1.05 or 5
			set(e.head, "Visible", true); set(e.head, "Position", Vector2.new(hc.X, hc.Y)); set(e.head, "Radius", math.clamp(r, 4, 14)); set(e.head, "Color", col)
		else
			hide(e.head)
		end
	else
		hide(e.head)
	end

	local barY = math.min(vp.Y - 7, maxY + 4)
	local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
	set(e.hpBack, "Visible", true); set(e.hpBack, "Position", Vector2.new(minX - 1, barY - 1)); set(e.hpBack, "Size", Vector2.new(w + 2, 6))
	set(e.hpFill, "Visible", true); set(e.hpFill, "Position", Vector2.new(minX, barY)); set(e.hpFill, "Size", Vector2.new(math.max(2, w * hp), 4)); set(e.hpFill, "Color", col)

	local name = player and (player.DisplayName ~= "" and player.DisplayName or player.Name) or "?"
	set(e.label, "Visible", true); set(e.label, "Position", Vector2.new(minX, math.max(0, minY - 16))); set(e.label, "Color", col)
	setText(e.label, name .. "  [" .. math.floor(dist + 0.5) .. "m]")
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
