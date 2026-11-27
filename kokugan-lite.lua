-- Kokugan Lite - clean full-body ESP + rotating hexagram crosshair + hold-wheel aimbot.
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
local function clearTable(t) for k in pairs(t) do t[k] = nil end end

local entries = {}
local KEYS = {"box", "fill", "name", "dist", "back", "bar", "head", "off"}
local function makeEntry(store, key)
	local e = {bones = {}}
	e.box = newDraw("Square"); if e.box then pcall(function() e.box.Thickness = 1; e.box.Filled = false; e.box.Transparency = 0.08; e.box.Visible = false end) end
	e.fill = newDraw("Square"); if e.fill then pcall(function() e.fill.Filled = true; e.fill.Transparency = 0.88; e.fill.Visible = false end) end
	e.name = newDraw("Text"); if e.name then pcall(function() e.name.Size = 12; e.name.Transparency = 0.08; e.name.Visible = false end) end
	e.dist = newDraw("Text"); if e.dist then pcall(function() e.dist.Size = 11; e.dist.Transparency = 0.18; e.dist.Visible = false end) end
	e.back = newDraw("Square"); if e.back then pcall(function() e.back.Filled = true; e.back.Transparency = 0.62; e.back.Visible = false end) end
	e.bar = newDraw("Square"); if e.bar then pcall(function() e.bar.Filled = true; e.bar.Transparency = 0.06; e.bar.Visible = false end) end
	e.head = newDraw("Circle"); if e.head then pcall(function() e.head.Radius = 2.5; e.head.Filled = true; e.head.Transparency = 0.05; e.head.Visible = false end) end
	e.off = newDraw("Circle"); if e.off then pcall(function() e.off.Radius = 3; e.off.Filled = true; e.off.Transparency = 0.1; e.off.Visible = false end) end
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
	if c.X < -300 or c.X > vp.X + 300 or c.Y < -300 or c.Y > vp.Y + 300 then return nil end
	local top = head and project(cam, head.Position + Vector3.new(0, 0.4, 0)) or nil
	local bottom = project(cam, root.Position - Vector3.new(0, 0.9, 0))
	local minY, maxY
	if top and bottom and top.Z > 0 and bottom.Z > 0 then
		minY, maxY = math.min(top.Y, bottom.Y), math.max(top.Y, bottom.Y)
	else minY, maxY = c.Y - 40, c.Y + 40 end
	if maxY - minY < 6 then local mid = (minY + maxY) / 2; minY, maxY = mid - 22, mid + 22 end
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
local R6 = {{"Head", "Torso"}, {"Torso", "LeftArm"}, {"Torso", "RightArm"}, {"Torso", "LeftLeg"}, {"Torso", "RightLeg"}}

local function paintSkeleton(e, char, humanoid, cam, col)
	local list = humanoid.RigType == Enum.HumanoidRigType.R15 and R15 or R6
	for i = 1, #list do
		local line = e.bones[i]
		if not line then line = newDraw("Line"); if line then pcall(function() line.Thickness = 1 end) end; e.bones[i] = line end
		local a = char:FindFirstChild(list[i][1])
		local b = char:FindFirstChild(list[i][2])
		if line and a and b then
			local p1, p2 = project(cam, a.Position), project(cam, b.Position)
			if p1 and p2 and p1.Z > 0 and p2.Z > 0 then
				line.Visible = true; line.Color = col; line.Transparency = 0.12
				line.From = Vector2.new(p1.X, p1.Y); line.To = Vector2.new(p2.X, p2.Y)
			else hide(line) end
		else hide(line) end
	end
	for i = #list + 1, #e.bones do hide(e.bones[i]) end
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
							if e.off then
								e.off.Visible = true
								e.off.Position = Vector2.new(math.clamp(center.X, 10, vp.X - 10), math.clamp(center.Y, 30, vp.Y - 10))
								e.off.Color = col
							end
						else
							if e.box then e.box.Visible = true; e.box.Position = Vector2.new(minX, minY); e.box.Size = Vector2.new(w, h); e.box.Color = col end
							if e.fill then e.fill.Visible = false end
							if e.name then e.name.Visible = true; e.name.Position = Vector2.new(minX, math.max(0, minY - 15)); e.name.Color = col; setText(e.name, p.DisplayName ~= "" and p.DisplayName or p.Name) end
							if e.dist then e.dist.Visible = true; e.dist.Position = Vector2.new(maxX - 52, math.max(0, minY - 15)); e.dist.Color = col; setText(e.dist, math.floor(dist + 0.5) .. "m") end
							if e.back then e.back.Visible = true; e.back.Position = Vector2.new(minX, math.max(0, minY - 3)); e.back.Size = Vector2.new(w, 2) end
							if e.bar then e.bar.Visible = true; e.bar.Position = Vector2.new(minX, math.max(0, minY - 3)); e.bar.Size = Vector2.new(math.max(1, w * hp), 2); e.bar.Color = col end
							if e.head and head then local hp2 = project(cam, head.Position); if hp2 and hp2.Z > 0 then e.head.Visible = true; e.head.Position = Vector2.new(hp2.X, hp2.Y); e.head.Color = col else e.head.Visible = false end end
							paintSkeleton(e, char, humanoid, cam, col)
						end
					end
				end
			end
		end
	end

	for p, e in entries do if not alive[p] then destroyEntry(e); entries[p] = nil end end
end

-- Rotating hexagram crosshair (Star of David).
local crossLines = {}
for i = 1, 6 do
	local l = newDraw("Line")
	if l then
		pcall(function()
			l.Thickness = 2; l.Color = CROSS_COLOR; l.Transparency = 0; l.Visible = true
		end)
	end
	crossLines[i] = l
end
local crossDot = newDraw("Circle")
if crossDot then pcall(function() crossDot.Radius = 1.5; crossDot.Filled = true; crossDot.Color = CROSS_COLOR; crossDot.Transparency = 0; crossDot.Visible = true end) end
local function updateCrosshair()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local cx, cy = vp.X / 2, vp.Y / 2
	local radius = 20
	local rotation = tick() * 1.2
	for i = 1, 6 do
		local line = crossLines[i]
		if line then
			local tri = i <= 3 and 0 or 1
			local index = (i - 1) % 3
			local a1 = rotation + math.rad(90 + tri * 60 + index * 120)
			local a2 = rotation + math.rad(90 + tri * 60 + (index + 1) % 3 * 120)
			line.Visible = true
			line.Color = CROSS_COLOR
			line.From = Vector2.new(cx + math.cos(a1) * radius, cy + math.sin(a1) * radius)
			line.To = Vector2.new(cx + math.cos(a2) * radius, cy + math.sin(a2) * radius)
		end
	end
	if crossDot then
		crossDot.Visible = true
		crossDot.Position = Vector2.new(cx, cy)
	end
end

-- Hold middle mouse button to aim.
local aiming = false
local aimConn = UIS.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton3 then aiming = true end
end)
local aimEndConn = UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton3 then aiming = false end
end)

local function applyAim()
	if not aiming then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local mouse = UIS:GetMouseLocation()
	local okRay, ray = pcall(function() return cam:ViewportPointToRay(mouse.X, mouse.Y) end)
	local look = okRay and ray.Direction or cam.CFrame.LookVector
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
						if angle < bestAngle then bestAngle = angle; best = part end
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

local renderConn
renderConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(function()
		updateEsp()
		updateCrosshair()
		applyAim()
	end)
	if not ok then
		warn("Kokugan stopped: " .. tostring(err))
		pcall(function() renderConn:Disconnect() end)
	end
end)

G._KokuganLite.stop = function()
	pcall(function() renderConn:Disconnect() end)
	pcall(function() aimConn:Disconnect() end)
	pcall(function() aimEndConn:Disconnect() end)
	for _, e in entries do destroyEntry(e) end
	for _, l in crossLines do remove(l) end
	remove(crossDot)
	clearTable(entries)
	G._KokuganLite = nil
end
