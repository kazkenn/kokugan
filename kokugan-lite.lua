-- Kokugan Lite - full-body ESP + rotating blue hexagram crosshair + cursor aimbot.
-- No menu. No config. No HTTP. Everyone visible by default.
local G = type(getgenv) == "function" and getgenv() or _G
local old = G._KokuganLite
if type(old) == "table" and type(old.stop) == "function" then pcall(old.stop) end
G._KokuganLite = {stop = function() end}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

local TEAM_COLOR = Color3.fromRGB(40, 255, 110)
local ENEMY_COLOR = Color3.fromRGB(255, 45, 45)
local CROSS_COLOR = Color3.fromRGB(90, 200, 255)
local AIM_FOV = 35
local AIM_PART = "Head"

if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "Kokugan", Text = "Drawing API unavailable", Duration = 5,
		})
	end)
	return
end

-- Safe Drawing setter: an unsupported property never kills the render loop.
local function set(o, prop, value)
	if not o then return end
	pcall(function() o[prop] = value end)
end
local function newDraw(kind)
	local ok, obj = pcall(function() return Drawing.new(kind) end)
	if ok then return obj end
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

local entries = {}
local KEYS = {"box", "fill", "name", "dist", "back", "bar", "head", "off"}
local function makeEntry(store, key)
	local e = {bones = {}, joints = {}}

	e.box = newDraw("Square")
	set(e.box, "Thickness", 1); set(e.box, "Filled", false); set(e.box, "Transparency", 0); set(e.box, "ZIndex", 10); hide(e.box)

	e.fill = newDraw("Square")
	set(e.fill, "Filled", true); set(e.fill, "Transparency", 0); set(e.fill, "ZIndex", 9); hide(e.fill)

	e.name = newDraw("Text")
	set(e.name, "Size", 12); set(e.name, "Transparency", 0); set(e.name, "ZIndex", 12); hide(e.name)

	e.dist = newDraw("Text")
	set(e.dist, "Size", 11); set(e.dist, "Transparency", 0); set(e.dist, "ZIndex", 12); hide(e.dist)

	e.back = newDraw("Square")
	set(e.back, "Filled", true); set(e.back, "Color", Color3.fromRGB(0, 0, 0)); set(e.back, "Transparency", 0); set(e.back, "ZIndex", 10); hide(e.back)

	e.bar = newDraw("Square")
	set(e.bar, "Filled", true); set(e.bar, "Transparency", 0); set(e.bar, "ZIndex", 11); hide(e.bar)

	e.head = newDraw("Circle")
	set(e.head, "Radius", 5); set(e.head, "Filled", false); set(e.head, "Thickness", 2); set(e.head, "Transparency", 0); set(e.head, "ZIndex", 13); hide(e.head)

	e.off = newDraw("Circle")
	set(e.off, "Radius", 4); set(e.off, "Filled", true); set(e.off, "Transparency", 0); set(e.off, "ZIndex", 12); hide(e.off)

	store[key] = e
	return e
end

local function hideEntry(e)
	for _, k in KEYS do hide(e[k]) end
	for _, b in e.bones do hide(b) end
	for _, j in e.joints do hide(j) end
end
local function destroyEntry(e)
	for _, k in KEYS do remove(e[k]) end
	for _, b in e.bones do remove(b) end
	for _, j in e.joints do remove(j) end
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
	if c.X < -300 or c.X > vp.X + 300 or c.Y < -300 or c.Y > vp.Y + 300 then return nil end
	local top = head and project(cam, head.Position + Vector3.new(0, 0.4, 0)) or nil
	local bottom = project(cam, root.Position - Vector3.new(0, 0.9, 0))
	local minY, maxY
	if top and bottom and top.Z > 0 and bottom.Z > 0 then
		minY, maxY = math.min(top.Y, bottom.Y), math.max(top.Y, bottom.Y)
	else
		minY, maxY = c.Y - 40, c.Y + 40
	end
	if maxY - minY < 6 then
		local mid = (minY + maxY) / 2
		minY, maxY = mid - 22, mid + 22
	end
	local half = math.clamp((maxY - minY) * 0.28, 9, 60)
	return c, c.X - half, minY, c.X + half, maxY
end

local R15 = {
	{"Head", "UpperTorso"}, {"UpperTorso", "LowerTorso"},
	{"UpperTorso", "LeftUpperArm"}, {"LeftUpperArm", "LeftLowerArm"}, {"LeftLowerArm", "LeftHand"},
	{"UpperTorso", "RightUpperArm"}, {"RightUpperArm", "RightLowerArm"}, {"RightLowerArm", "RightHand"},
	{"LowerTorso", "LeftUpperLeg"}, {"LeftUpperLeg", "LeftLowerLeg"}, {"LeftLowerLeg", "LeftFoot"},
	{"LowerTorso", "RightUpperLeg"}, {"RightUpperLeg", "RightLowerLeg"}, {"RightLowerLeg", "RightFoot"},
}
local R6 = {
	{"Head", "Torso"}, {"Torso", "LeftArm"}, {"Torso", "RightArm"},
	{"Torso", "LeftLeg"}, {"Torso", "RightLeg"},
}
local JOINT_PARTS = {
	"UpperTorso", "LowerTorso", "LeftHand", "RightHand", "LeftFoot", "RightFoot",
	"LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
	"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
	"Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg",
}

local function paintSkeleton(e, char, humanoid, cam, col)
	local list = humanoid.RigType == Enum.HumanoidRigType.R15 and R15 or R6

	for i = 1, #list do
		local line = e.bones[i]
		if not line then
			line = newDraw("Line")
			set(line, "Thickness", 2)
			set(line, "ZIndex", 11)
			e.bones[i] = line
		end

		local a = char:FindFirstChild(list[i][1])
		local b = char:FindFirstChild(list[i][2])
		if line and a and b then
			local p1, p2 = project(cam, a.Position), project(cam, b.Position)
			if p1 and p2 and p1.Z > 0 and p2.Z > 0 then
				set(line, "Visible", true)
				set(line, "Color", col)
				set(line, "Transparency", 0)
				set(line, "From", Vector2.new(p1.X, p1.Y))
				set(line, "To", Vector2.new(p2.X, p2.Y))
			else
				hide(line)
			end
		else
			hide(line)
		end
	end
	for i = #list + 1, #e.bones do hide(e.bones[i]) end

	for i = 1, #JOINT_PARTS do
		local dot = e.joints[i]
		if not dot then
			dot = newDraw("Circle")
			set(dot, "Radius", 2)
			set(dot, "Filled", true)
			set(dot, "Transparency", 0)
			set(dot, "ZIndex", 12)
			e.joints[i] = dot
		end

		local part = char:FindFirstChild(JOINT_PARTS[i])
		if dot and part then
			local p = project(cam, part.Position)
			if p and p.Z > 0 then
				set(dot, "Visible", true)
				set(dot, "Position", Vector2.new(p.X, p.Y))
				set(dot, "Color", col)
			else
				hide(dot)
			end
		else
			hide(dot)
		end
	end
end

local function updateEsp()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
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
				local root = rootOf(char, humanoid)
				local head = char:FindFirstChild("Head")
				if root then
					local e = getEntry(entries, p)
					local center, minX, minY, maxX, maxY = bounds(cam, root, head)
					if not center then
						hideEntry(e)
					else
						local col = (myTeam and p.Team and p.Team == myTeam) and TEAM_COLOR or ENEMY_COLOR
						local dist = myRoot and (myRoot.Position - root.Position).Magnitude or 0
						local w = math.max(2, maxX - minX)
						local h = math.max(2, maxY - minY)
						local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0

						if center.X < 0 or center.X > vp.X or center.Y < 0 or center.Y > vp.Y then
							hideEntry(e)
							set(e.off, "Visible", true)
							set(e.off, "Position", Vector2.new(math.clamp(center.X, 10, vp.X - 10), math.clamp(center.Y, 30, vp.Y - 10)))
							set(e.off, "Color", col)
							set(e.off, "Transparency", 0)
						else
							set(e.box, "Visible", true)
							set(e.box, "Position", Vector2.new(minX, minY))
							set(e.box, "Size", Vector2.new(w, h))
							set(e.box, "Color", col)
							set(e.box, "Transparency", 0)

							hide(e.fill)

							set(e.name, "Visible", true)
							set(e.name, "Position", Vector2.new(minX, math.max(0, minY - 15)))
							set(e.name, "Color", col)
							set(e.name, "Transparency", 0)
							setText(e.name, p.DisplayName ~= "" and p.DisplayName or p.Name)

							set(e.dist, "Visible", true)
							set(e.dist, "Position", Vector2.new(maxX - 52, math.max(0, minY - 15)))
							set(e.dist, "Color", col)
							set(e.dist, "Transparency", 0)
							setText(e.dist, math.floor(dist + 0.5) .. "m")

							set(e.back, "Visible", true)
							set(e.back, "Position", Vector2.new(minX, math.max(0, minY - 3)))
							set(e.back, "Size", Vector2.new(w, 2))
							set(e.back, "Transparency", 0)

							set(e.bar, "Visible", true)
							set(e.bar, "Position", Vector2.new(minX, math.max(0, minY - 3)))
							set(e.bar, "Size", Vector2.new(math.max(1, w * hp), 2))
							set(e.bar, "Color", col)
							set(e.bar, "Transparency", 0)

							if head then
								local hp2 = project(cam, head.Position)
								if hp2 and hp2.Z > 0 then
									set(e.head, "Visible", true)
									set(e.head, "Position", Vector2.new(hp2.X, hp2.Y))
									set(e.head, "Color", col)
									set(e.head, "Transparency", 0)
									set(e.head, "Radius", 5)
									set(e.head, "Filled", false)
									set(e.head, "Thickness", 2)
								else
									hide(e.head)
								end
							else
								hide(e.head)
							end

							paintSkeleton(e, char, humanoid, cam, col)
						end
					end
				end
			end
		end
	end

	for p, e in entries do
		if not alive[p] then
			destroyEntry(e)
			entries[p] = nil
		end
	end
end

-- Rotating blue hexagram crosshair, always at screen center.
local crossLines = {}
for i = 1, 6 do
	local l = newDraw("Line")
	set(l, "Thickness", 3)
	set(l, "Color", CROSS_COLOR)
	set(l, "Transparency", 0)
	set(l, "ZIndex", 50)
	set(l, "Visible", true)
	crossLines[i] = l
end
local crossDot = newDraw("Circle")
set(crossDot, "Radius", 2.5)
set(crossDot, "Filled", true)
set(crossDot, "Color", CROSS_COLOR)
set(crossDot, "Transparency", 0)
set(crossDot, "ZIndex", 51)
set(crossDot, "Visible", true)

local function updateCrosshair()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local cx, cy = vp.X / 2, vp.Y / 2
	local radius = 22
	local rotation = tick() * 1.2

	for i = 1, 6 do
		local line = crossLines[i]
		if line then
			local tri = i <= 3 and 0 or 1
			local index = (i - 1) % 3
			local a1 = rotation + math.rad(90 + tri * 60 + index * 120)
			local a2 = rotation + math.rad(90 + tri * 60 + ((index + 1) % 3) * 120)
			set(line, "Visible", true)
			set(line, "Color", CROSS_COLOR)
			set(line, "Transparency", 0)
			set(line, "From", Vector2.new(cx + math.cos(a1) * radius, cy + math.sin(a1) * radius))
			set(line, "To", Vector2.new(cx + math.cos(a2) * radius, cy + math.sin(a2) * radius))
		end
	end

	set(crossDot, "Visible", true)
	set(crossDot, "Position", Vector2.new(cx, cy))
	set(crossDot, "Color", CROSS_COLOR)
	set(crossDot, "Transparency", 0)
end

-- Hold middle mouse button to aim. Target is chosen around the cursor, not screen center.
local aiming = false
local inputConn = UIS.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton3 then aiming = true end
end)
local inputEndConn = UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton3 then aiming = false end
end)

local function applyAim()
	if not aiming then return end
	local cam = workspace.CurrentCamera
	if not cam then return end

	local mouse = UIS:GetMouseLocation()
	local okRay, ray = pcall(function() return cam:ViewportPointToRay(mouse) end)
	local look = (okRay and ray) and ray.Direction or cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	local best, bestAngle = nil, AIM_FOV

	for _, p in Players:GetPlayers() do
		if p ~= lp then
			local char = p.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				local part = char:FindFirstChild(AIM_PART) or char:FindFirstChild("HumanoidRootPart")
				if part then
					local delta = part.Position - origin
					if delta.Magnitude > 0 then
						local angle = math.deg(math.acos(math.clamp(delta.Unit:Dot(look), -1, 1)))
						if angle < bestAngle then
							bestAngle = angle
							best = part
						end
					end
				end
			end
		end
	end

	if best then
		local targetCF = CFrame.new(cam.CFrame.Position, best.Position)
		cam.CFrame = cam.CFrame:Lerp(targetCF, 0.5)
	end
end

pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {
		Title = "Kokugan", Text = "ESP + crosshair loaded", Duration = 3,
	})
end)

-- Separate loops: an ESP error can never hide the crosshair.
local espConn, crossConn, aimConn
espConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(updateEsp)
	if not ok then
		warn("Kokugan ESP stopped: " .. tostring(err))
		for _, e in entries do hideEntry(e) end
		pcall(function() espConn:Disconnect() end)
	end
end)
crossConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(updateCrosshair)
	if not ok then warn("Kokugan crosshair error: " .. tostring(err)) end
end)
aimConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(applyAim)
	if not ok then
		warn("Kokugan aimbot stopped: " .. tostring(err))
		pcall(function() aimConn:Disconnect() end)
	end
end)

G._KokuganLite.stop = function()
	pcall(function() espConn:Disconnect() end)
	pcall(function() crossConn:Disconnect() end)
	pcall(function() aimConn:Disconnect() end)
	pcall(function() inputConn:Disconnect() end)
	pcall(function() inputEndConn:Disconnect() end)
	for _, e in entries do destroyEntry(e) end
	for _, l in crossLines do remove(l) end
	remove(crossDot)
	clearTable(entries)
	G._KokuganLite = nil
end
