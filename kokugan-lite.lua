-- Kokugan Lite - 67 LARP CLIENT  (stable build)
-- F1 ESP | F2 AIMBOT | F3 TEAM/ENEMIES/BOTH | F4 UNLOAD | F5 OUTLINE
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
local OUTLINE_COLOR = Color3.fromRGB(0, 0, 0)
local AIM_FOV = 35
local MAX_DISTANCE = 400
local MAX_DRAWN = 10
local MAX_BONES = 12
local CROSS_RADIUS = 16
local CROSS_THICKNESS = 1

local MODES = {"Enemies", "Team", "Both"}
local MODE_LABEL = {Enemies = "ENEMIES ONLY", Team = "TEAM ONLY", Both = "BOTH"}
local STATE = {esp = true, aim = true, mode = "Both", outline = false}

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
	local e = {bones = {}, boneOutline = {}}
	e.boxOutline = newDraw("Square"); set(e.boxOutline, "Thickness", 3); set(e.boxOutline, "Filled", false); set(e.boxOutline, "Color", OUTLINE_COLOR); set(e.boxOutline, "ZIndex", 8); hide(e.boxOutline)
	e.box = newDraw("Square"); set(e.box, "Thickness", 2); set(e.box, "Filled", false); set(e.box, "ZIndex", 10); hide(e.box)
	e.headOutline = newDraw("Circle"); set(e.headOutline, "Thickness", 3); set(e.headOutline, "Filled", false); set(e.headOutline, "Color", OUTLINE_COLOR); set(e.headOutline, "NumSides", 24); set(e.headOutline, "ZIndex", 13); hide(e.headOutline)
	e.head = newDraw("Circle"); set(e.head, "Thickness", 2); set(e.head, "Filled", false); set(e.head, "NumSides", 24); set(e.head, "ZIndex", 14); hide(e.head)
	e.hpBack = newDraw("Square"); set(e.hpBack, "Filled", true); set(e.hpBack, "Color", OUTLINE_COLOR); set(e.hpBack, "ZIndex", 9); hide(e.hpBack)
	e.hpFill = newDraw("Square"); set(e.hpFill, "Filled", true); set(e.hpFill, "ZIndex", 11); hide(e.hpFill)
	e.label = newDraw("Text"); set(e.label, "Size", 12); set(e.label, "ZIndex", 13); set(e.label, "Outline", false); hide(e.label)
	for i = 1, MAX_BONES do
		local o = newDraw("Line")
		set(o, "Thickness", 3); set(o, "Color", OUTLINE_COLOR); set(o, "ZIndex", 11); hide(o)
		e.boneOutline[i] = o
		local l = newDraw("Line")
		set(l, "Thickness", 1); set(l, "ZIndex", 12); hide(l)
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
	hide(e.boxOutline); hide(e.box); hide(e.headOutline); hide(e.head); hide(e.hpBack); hide(e.hpFill); hide(e.label)
	for _, l in e.boneOutline do hide(l) end
	for _, l in e.bones do hide(l) end
end
local function destroyEntry(e)
	remove(e.boxOutline); remove(e.box); remove(e.headOutline); remove(e.head); remove(e.hpBack); remove(e.hpFill); remove(e.label)
	for _, l in e.boneOutline do remove(l) end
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

local SKIP = {Hat = true, Hair = true, Accessory = true, Cape = true, Backpack = true, HumanoidRootPart = true}
local function cacheParts(e, char, humanoid)
	if e.charRef == char and e.humanRef == humanoid and e.cache then return e.cache end
	e.charRef, e.humanRef = char, humanoid
	local c = {parts = {}}
	for _, o in char:GetDescendants() do
		if o:IsA("BasePart") then
			local s = o.Size
			local skip = false
			for k in pairs(SKIP) do
				if string.find(o.Name, k, 1, true) then skip = true break end
			end
			if not skip and s.X < 12 and s.Y < 12 and s.Z < 12 then c.parts[#c.parts + 1] = o end
		end
	end
	c.head = part(char, "Head")
	for _, p in c.parts do
		if not c.head or p.Position.Y > c.head.Position.Y then c.head = p end
	end
	c.root = humanoid and humanoid.RootPart or part(char, "HumanoidRootPart") or part(char, "Torso") or part(char, "UpperTorso") or c.head
	e.cache = c
	return c
end

local function shouldShow(player, myTeam)
	local same = myTeam ~= nil and player.Team == myTeam
	if STATE.mode == "Enemies" then return not same end
	if STATE.mode == "Team" then return same end
	return true
end

-- Screen-space stick skeleton: always proportional, never deformed by odd rig names.
local function paintSkeleton(e, minX, minY, maxX, maxY, hc, col)
	local w, h = maxX - minX, maxY - minY
	local cx = (minX + maxX) / 2
	local neckY = hc and hc.Y or minY + h * 0.18
	local shoulderY = minY + h * 0.30
	local hipY = minY + h * 0.58
	local neck = Vector2.new(cx, neckY)
	local hip = Vector2.new(cx, hipY)
	local ls = Vector2.new(cx - w * 0.30, shoulderY)
	local rs = Vector2.new(cx + w * 0.30, shoulderY)
	local le = Vector2.new(cx - w * 0.42, shoulderY + h * 0.16)
	local re = Vector2.new(cx + w * 0.42, shoulderY + h * 0.16)
	local lh = Vector2.new(cx - w * 0.36, shoulderY + h * 0.32)
	local rh = Vector2.new(cx + w * 0.36, shoulderY + h * 0.32)
	local lhip = Vector2.new(cx - w * 0.14, hipY)
	local rhip = Vector2.new(cx + w * 0.14, hipY)
	local lk = Vector2.new(cx - w * 0.18, hipY + h * 0.20)
	local rk = Vector2.new(cx + w * 0.18, hipY + h * 0.20)
	local lf = Vector2.new(cx - w * 0.20, maxY)
	local rf = Vector2.new(cx + w * 0.20, maxY)
	local parts = {
		{hc or neck, neck}, {neck, hip},
		{ls, le}, {le, lh}, {rs, re}, {re, rh},
		{hip, lhip}, {lhip, lk}, {lk, lf},
		{hip, rhip}, {rhip, rk}, {rk, rf},
	}
	for i = 1, #parts do
		local o = e.boneOutline[i]
		if o then
			if STATE.outline then
				set(o, "Visible", true); set(o, "Color", OUTLINE_COLOR)
				set(o, "From", parts[i][1]); set(o, "To", parts[i][2])
			else
				hide(o)
			end
		end
		local l = e.bones[i]
		if l then
			set(l, "Visible", true); set(l, "Color", col)
			set(l, "From", parts[i][1]); set(l, "To", parts[i][2])
		end
	end
	for i = #parts + 1, MAX_BONES do hide(e.boneOutline[i]); hide(e.bones[i]) end
end

local function paintEsp(e, cam, player, humanoid, c, col, dist, vp)
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local count = 0
	for i = 1, #c.parts do
		local p = project(cam, c.parts[i].Position)
		if p and p.Z > 0 then
			minX = math.min(minX, p.X); maxX = math.max(maxX, p.X)
			minY = math.min(minY, p.Y); maxY = math.max(maxY, p.Y)
			count = count + 1
		end
	end
	if count == 0 then return end
	local headScreen = c.head and project(cam, c.head.Position) or nil
	if headScreen and headScreen.Z > 0 then
		minY = math.min(minY, headScreen.Y - 4)
		maxY = math.max(maxY, headScreen.Y + 4)
	end
	local h = maxY - minY
	local pad = math.clamp(h * 0.04, 1, 5)
	minX, maxX = minX - pad, maxX + pad
	minY, maxY = minY - pad, maxY + pad

	-- Distant players must not grow on screen: cap the projected body size by distance.
	local maxH = math.clamp(2.6 * vp.Y / math.max(dist, 10), 8, vp.Y * 0.75)
	local maxW = maxH * 0.55
	local cx0, cy0 = (minX + maxX) / 2, (minY + maxY) / 2
	local bw, bh = maxX - minX, maxY - minY
	if bh > maxH then
		local s = maxH / bh
		minY = cy0 - bh * s / 2; maxY = cy0 + bh * s / 2
		minX = cx0 - bw * s / 2; maxX = cx0 + bw * s / 2
		bw = maxX - minX
	end
	if bw > maxW then
		local s = maxW / bw
		minX = cx0 - bw * s / 2; maxX = cx0 + bw * s / 2
	end
	local w = math.max(1, maxX - minX)
	h = math.max(2, maxY - minY)

	set(e.box, "Visible", true); set(e.box, "Position", Vector2.new(minX, minY)); set(e.box, "Size", Vector2.new(w, h)); set(e.box, "Color", col)
	if STATE.outline then
		set(e.boxOutline, "Visible", true); set(e.boxOutline, "Position", Vector2.new(minX, minY)); set(e.boxOutline, "Size", Vector2.new(w, h))
	else
		hide(e.boxOutline)
	end

	local hc = headScreen and headScreen.Z > 0 and Vector2.new(headScreen.X, headScreen.Y) or nil
	if hc and c.head then
		local q2 = project(cam, c.head.Position + Vector3.new(c.head.Size.X / 2, 0, 0))
		local r = q2 and math.abs(q2.X - hc.X) * 1.05 or 2
		r = math.clamp(r, 1, math.min(12, math.max(2, maxH * 0.18)))
		set(e.head, "Visible", true); set(e.head, "Position", hc); set(e.head, "Radius", r); set(e.head, "Color", col)
		if STATE.outline then
			set(e.headOutline, "Visible", true); set(e.headOutline, "Position", hc); set(e.headOutline, "Radius", r)
		else
			hide(e.headOutline)
		end
	else
		hide(e.head); hide(e.headOutline)
	end

	paintSkeleton(e, minX, minY, maxX, maxY, hc, col)

	local barY = math.min(vp.Y - 4, maxY + 2)
	local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
	if STATE.outline then
		set(e.hpBack, "Visible", true); set(e.hpBack, "Position", Vector2.new(minX - 2, barY - 2)); set(e.hpBack, "Size", Vector2.new(w + 4, 7))
	else
		set(e.hpBack, "Visible", true); set(e.hpBack, "Position", Vector2.new(minX - 1, barY - 1)); set(e.hpBack, "Size", Vector2.new(w + 2, 6))
	end
	set(e.hpFill, "Visible", true); set(e.hpFill, "Position", Vector2.new(minX, barY)); set(e.hpFill, "Size", Vector2.new(math.max(1, w * hp), 4)); set(e.hpFill, "Color", col)

	local name = player and (player.DisplayName ~= "" and player.DisplayName or player.Name) or "?"
	set(e.label, "Visible", true); set(e.label, "Position", Vector2.new(minX, math.max(0, minY - 15))); set(e.label, "Color", col)
	set(e.label, "Size", math.clamp(math.floor(maxH * 0.22), 6, 12))
	set(e.label, "Outline", STATE.outline)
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
	elseif key == Enum.KeyCode.F5 then
		STATE.outline = not STATE.outline
		notify("OUTLINE " .. (STATE.outline and "ON" or "OFF"), 2)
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
