-- Kokugan Lite - 67 LARP CLIENT  (clean full-body ESP)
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
local WALL_COLOR = Color3.fromRGB(255, 165, 0)
local CROSS_COLOR = Color3.fromRGB(120, 220, 255)
local BLACK = Color3.fromRGB(0, 0, 0)
local AIM_FOV = 35
local MAX_DISTANCE = 350
local MAX_DRAWN = 6
local MAX_BONES = 22
local CROSS_RADIUS = 16
local CROSS_THICKNESS = 1

local MODES = {"Enemies", "Team", "Both"}
local MODE_LABEL = {Enemies = "ENEMIES ONLY", Team = "TEAM ONLY", Both = "BOTH"}
local STATE = {esp = true, aim = true, mode = "Both", outline = true}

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
	e.boxOutline = newDraw("Square"); set(e.boxOutline, "Thickness", 3); set(e.boxOutline, "Filled", false); set(e.boxOutline, "Color", BLACK); set(e.boxOutline, "ZIndex", 8); hide(e.boxOutline)
	e.box = newDraw("Square"); set(e.box, "Thickness", 2); set(e.box, "Filled", false); set(e.box, "ZIndex", 10); hide(e.box)
	e.headOutline = newDraw("Circle"); set(e.headOutline, "Thickness", 3); set(e.headOutline, "Filled", false); set(e.headOutline, "Color", BLACK); set(e.headOutline, "NumSides", 28); set(e.headOutline, "ZIndex", 13); hide(e.headOutline)
	e.head = newDraw("Circle"); set(e.head, "Thickness", 2); set(e.head, "Filled", false); set(e.head, "NumSides", 28); set(e.head, "ZIndex", 14); hide(e.head)
	e.hpBack = newDraw("Square"); set(e.hpBack, "Filled", true); set(e.hpBack, "Color", BLACK); set(e.hpBack, "ZIndex", 9); hide(e.hpBack)
	e.hpFill = newDraw("Square"); set(e.hpFill, "Filled", true); set(e.hpFill, "ZIndex", 11); hide(e.hpFill)
	e.label = newDraw("Text"); set(e.label, "Size", 11); set(e.label, "ZIndex", 15); set(e.label, "Outline", true); hide(e.label)
	for i = 1, MAX_BONES do
		local o = newDraw("Line")
		set(o, "Thickness", 3); set(o, "Color", BLACK); set(o, "ZIndex", 11); hide(o)
		e.boneOutline[i] = o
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
local function top(p) return p and p.CFrame:PointToWorldSpace(Vector3.new(0, p.Size.Y / 2, 0)) or nil end
local function bot(p) return p and p.CFrame:PointToWorldSpace(Vector3.new(0, -p.Size.Y / 2, 0)) or nil end

local CANON = {
	"Head", "Torso", "UpperTorso", "LowerTorso",
	"LeftArm", "RightArm", "LeftLeg", "RightLeg",
	"LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot",
}
local SKIP = {Hat = true, Hair = true, Accessory = true, Cape = true, Backpack = true, HumanoidRootPart = true, Tool = true, Gun = true, Sword = true, Weapon = true}

local function cacheParts(e, char, humanoid)
	if e.charRef == char and e.humanRef == humanoid and e.cache then return e.cache end
	e.charRef, e.humanRef = char, humanoid
	local c = {char = char, map = {}, parts = {}}
	local seen = {}
	local function add(name)
		local p = char:FindFirstChild(name)
		if not p or not p:IsA("BasePart") or seen[p] then return end
		seen[p] = true
		c.map[name] = p
		if name ~= "HumanoidRootPart" then c.parts[#c.parts + 1] = p end
	end
	for _, n in ipairs(CANON) do add(n) end
	add("HumanoidRootPart")

	c.head = c.map.Head
	c.root = (humanoid and humanoid.RootPart) or c.map.HumanoidRootPart or c.map.Torso or c.map.UpperTorso or c.head

	if #c.parts < 5 then
		for _, o in char:GetDescendants() do
			if o:IsA("BasePart") and not seen[o] then
				local s = o.Size
				local skip = false
				for k in pairs(SKIP) do
					if string.find(o.Name, k, 1, true) then skip = true break end
				end
				if not skip and s.X < 12 and s.Y < 12 and s.Z < 12 and (not c.root or (o.Position - c.root.Position).Magnitude < 5) then
					seen[o] = true
					c.parts[#c.parts + 1] = o
					if o.Name == "Head" and not c.head then c.head = o end
				end
			end
		end
	end
	if not c.head then
		for _, p in c.parts do
			if not c.head or p.Position.Y > c.head.Position.Y then c.head = p end
		end
	end
	c.root = c.root or c.head
	c.r15 = c.map.UpperTorso ~= nil and c.map.LeftUpperArm ~= nil
	e.cache = c
	return c
end

-- Four screen-facing corners per part: half the projections of a full 3D box, same visual bounds.
local function corners(p)
	local cf, s = p.CFrame, p.Size
	local hx, hy = s.X / 2, s.Y / 2
	return {
		cf:PointToWorldSpace(Vector3.new(-hx, -hy, 0)),
		cf:PointToWorldSpace(Vector3.new(-hx, hy, 0)),
		cf:PointToWorldSpace(Vector3.new(hx, -hy, 0)),
		cf:PointToWorldSpace(Vector3.new(hx, hy, 0)),
	}
end

-- Screen bounds from the projected corners of every body part.
local function worldBounds(cam, parts, vp)
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local limitX, limitY = vp.X * 4, vp.Y * 4
	for _, p in parts do
		for _, v in corners(p) do
			local q = project(cam, v)
			if q and q.Z > 0 and math.abs(q.X) < limitX and math.abs(q.Y) < limitY then
				minX = math.min(minX, q.X); maxX = math.max(maxX, q.X)
				minY = math.min(minY, q.Y); maxY = math.max(maxY, q.Y)
			end
		end
	end
	if minX == math.huge then return nil end
	local pad = math.max(0.5, (maxY - minY) * 0.01)
	return minX - pad, minY - pad, maxX + pad, maxY + pad
end

-- Circle from the real projected head box, using the smaller radius so it never looks oversized.
local function headCircle(cam, head, vp)
	if not head then return nil, 0 end
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for _, v in corners(head) do
		local q = project(cam, v)
		if q and q.Z > 0 then
			minX = math.min(minX, q.X); maxX = math.max(maxX, q.X)
			minY = math.min(minY, q.Y); maxY = math.max(maxY, q.Y)
		end
	end
	if minX == math.huge then return nil, 0 end
	local rx, ry = (maxX - minX) / 2, (maxY - minY) / 2
	return Vector2.new((minX + maxX) / 2, (minY + maxY) / 2), math.max(0.25, math.min(rx, ry))
end

-- Fallback axis for unusual rigs.
local function axisEnds(p)
	local cf, s = p.CFrame, p.Size
	if s.Y >= s.X and s.Y >= s.Z then
		return cf:PointToWorldSpace(Vector3.new(0, s.Y / 2, 0)), cf:PointToWorldSpace(Vector3.new(0, -s.Y / 2, 0))
	elseif s.X >= s.Z then
		return cf:PointToWorldSpace(Vector3.new(s.X / 2, 0, 0)), cf:PointToWorldSpace(Vector3.new(-s.X / 2, 0, 0))
	end
	return cf:PointToWorldSpace(Vector3.new(0, 0, s.Z / 2)), cf:PointToWorldSpace(Vector3.new(0, 0, -s.Z / 2))
end

-- Connected skeleton: every part shares its end point with the next part.
local function weldedSegments(c)
	local seg = {}
	local function add(a, b)
		if a and b and (a - b).Magnitude > 0.05 and #seg < MAX_BONES then seg[#seg + 1] = {a, b} end
	end
	local function P(n) local p = c.map[n]; return p and p.Position or nil end
	local h = c.head
	if c.r15 then
		local ut, lt = c.map.UpperTorso, c.map.LowerTorso
		local neck, chest, hips = top(ut), bot(ut), bot(lt)
		add(top(h), bot(h)); add(bot(h), neck); add(neck, chest); add(chest, hips)
		for _, side in ipairs({"Left", "Right"}) do
			local ua, la = c.map[side .. "UpperArm"], c.map[side .. "LowerArm"]
			local shoulder, elbow, wrist = top(ua), bot(ua), bot(la)
			add(chest, shoulder); add(shoulder, elbow); add(elbow, wrist); add(wrist, P(side .. "Hand"))
			local ul, ll = c.map[side .. "UpperLeg"], c.map[side .. "LowerLeg"]
			local hip, knee, ankle = top(ul), bot(ul), bot(ll)
			add(hips, hip); add(hip, knee); add(knee, ankle); add(ankle, P(side .. "Foot"))
		end
	else
		local t = c.map.Torso or c.map.UpperTorso
		local neck, bottom = top(t), bot(t)
		add(top(h), bot(h)); add(bot(h), neck); add(neck, bottom)
		for _, side in ipairs({"Left", "Right"}) do
			local arm = c.map[side .. "Arm"]
			local shoulder, elbow, hand = top(arm), arm.Position, bot(arm)
			add(neck, shoulder); add(shoulder, elbow); add(elbow, hand)
			local leg = c.map[side .. "Leg"]
			local hip, knee, foot = top(leg), leg.Position, bot(leg)
			add(bottom, hip); add(hip, knee); add(knee, foot)
		end
	end
	return seg
end

local function skeletonScreen(cam, c)
	local world = weldedSegments(c)
	local seg = {}
	for i = 1, #world do
		local a, b = project(cam, world[i][1]), project(cam, world[i][2])
		if a and b and a.Z > 0 and b.Z > 0 then
			seg[#seg + 1] = {Vector2.new(a.X, a.Y), Vector2.new(b.X, b.Y)}
		end
	end
	if #seg < 6 then
		for _, p in c.parts do
			local a, b = axisEnds(p)
			local qa, qb = project(cam, a), project(cam, b)
			if qa and qb and qa.Z > 0 and qb.Z > 0 and #seg < MAX_BONES then
				seg[#seg + 1] = {Vector2.new(qa.X, qa.Y), Vector2.new(qb.X, qb.Y)}
			end
		end
	end
	return seg
end

local function shouldShow(player, myTeam)
	local same = myTeam ~= nil and player.Team == myTeam
	if STATE.mode == "Enemies" then return not same end
	if STATE.mode == "Team" then return same end
	return true
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local function isBehindSurface(cam, c, myChar)
	local target = c.head or c.root
	if not target then return false end
	local origin = cam.CFrame.Position
	local delta = target.Position - origin
	local distance = delta.Magnitude
	if distance < 2 then return false end
	rayParams.FilterDescendantsInstances = myChar and {myChar, c.char} or {c.char}
	local ok, result = pcall(function()
		return workspace:Raycast(origin, delta.Unit * distance, rayParams)
	end)
	if not ok or not result or not result.Instance then return false end
	if c.char and result.Instance:FindFirstAncestorOfClass("Model") == c.char then return false end
	return true
end

local function drawBones(e, segments, col, thickness)
	local drawn = 0
	local outlineThickness = thickness * 2.2
	for i = 1, math.min(#segments, MAX_BONES) do
		local a, b = segments[i][1], segments[i][2]
		if a and b then
			drawn = drawn + 1
			local o, l = e.boneOutline[drawn], e.bones[drawn]
			if o then
				if STATE.outline then
					set(o, "Visible", true); set(o, "Color", BLACK); set(o, "Thickness", outlineThickness)
					set(o, "From", a); set(o, "To", b)
				else
					hide(o)
				end
			end
			if l then
				set(l, "Visible", true); set(l, "Color", col); set(l, "Thickness", thickness)
				set(l, "From", a); set(l, "To", b)
			end
		end
	end
	for i = drawn + 1, MAX_BONES do hide(e.boneOutline[i]); hide(e.bones[i]) end
end

local function paintEsp(e, cam, player, humanoid, c, col, dist, vp)
	local minX, minY, maxX, maxY = worldBounds(cam, c.parts, vp)
	if not minX then return end
	local w, h = maxX - minX, maxY - minY
	if w < 0.5 or h < 0.5 then return end

	-- No size cap: world-space projection alone drives the scale, so distance shrinks everything.
	local boxThickness = math.clamp(h * 0.02, 0.25, 2.2)
	local boneThickness = math.clamp(h * 0.018, 0.25, 2.2)

	set(e.box, "Visible", true); set(e.box, "Thickness", boxThickness); set(e.box, "Position", Vector2.new(minX, minY)); set(e.box, "Size", Vector2.new(w, h)); set(e.box, "Color", col)
	if STATE.outline then
		set(e.boxOutline, "Visible", true); set(e.boxOutline, "Thickness", boxThickness * 2.2); set(e.boxOutline, "Position", Vector2.new(minX, minY)); set(e.boxOutline, "Size", Vector2.new(w, h))
	else
		hide(e.boxOutline)
	end

	local hc, headRadius = nil, 0
	if c.head then
		hc, headRadius = headCircle(cam, c.head, vp)
		headRadius = math.min(headRadius, 24)
	end
	if hc then
		local headThickness = math.clamp(headRadius * 0.22, 0.25, 2)
		set(e.head, "Visible", true); set(e.head, "Thickness", headThickness); set(e.head, "Position", hc); set(e.head, "Radius", headRadius); set(e.head, "Color", col)
		if STATE.outline then
			set(e.headOutline, "Visible", true); set(e.headOutline, "Thickness", headThickness * 2.2); set(e.headOutline, "Position", hc); set(e.headOutline, "Radius", headRadius)
		else
			hide(e.headOutline)
		end
	else
		hide(e.head); hide(e.headOutline)
	end

	drawBones(e, skeletonScreen(cam, c), col, boneThickness)

	local barH = math.clamp(h * 0.045, 0.4, 5)
	local border = math.max(0.25, barH * 0.4)
	local barY = math.min(vp.Y - 2, maxY + barH)
	local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
	if STATE.outline then
		set(e.hpBack, "Visible", true); set(e.hpBack, "Position", Vector2.new(minX - border, barY - border)); set(e.hpBack, "Size", Vector2.new(w + border * 2, barH + border * 2))
	else
		set(e.hpBack, "Visible", true); set(e.hpBack, "Position", Vector2.new(minX - border * 0.5, barY - border * 0.5)); set(e.hpBack, "Size", Vector2.new(w + border, barH + border))
	end
	set(e.hpFill, "Visible", true); set(e.hpFill, "Position", Vector2.new(minX, barY)); set(e.hpFill, "Size", Vector2.new(w * hp, barH)); set(e.hpFill, "Color", col)

	local name = player and (player.DisplayName ~= "" and player.DisplayName or player.Name) or "?"
	local labelSize = math.clamp(h * 0.16, 2, 14)
	set(e.label, "Visible", true); set(e.label, "Position", Vector2.new(minX, math.max(0, minY - labelSize - 2))); set(e.label, "Color", col)
	set(e.label, "Size", labelSize)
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
		local isTeam = myTeam ~= nil and item[1].Team == myTeam
		local color = isTeam and TEAM_COLOR or ENEMY_COLOR
		if not isTeam and isBehindSurface(cam, item[3], myChar) then color = WALL_COLOR end
		pcall(paintEsp, getEntry(entries, item[1]), cam, item[1], item[2], item[3], color, item[4], vp)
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
	if espTick % 3 ~= 0 then return end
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
