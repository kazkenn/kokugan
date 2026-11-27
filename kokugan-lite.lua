-- Kokugan Lite - 67 LARP CLIENT
-- Full-body ESP + rotating blue hexagram crosshair + cursor aimbot.
-- F1: ESP ON/OFF | F2: AIMBOT ON/OFF | F3: TEAM / ENEMIES / BOTH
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
local CROSS_COLOR = Color3.fromRGB(90, 200, 255)
local IMAGE_URL = "https://raw.githubusercontent.com/kazkenn/kokugan/aea8a215c72311e5fb0ec582e50a2cd79babae81/67-larp-client.jpg"
local AIM_FOV = 35
local AIM_PART = "Head"

local MODES = {"Enemies", "Team", "Both"}
local MODE_LABEL = {Enemies = "ENEMIES ONLY", Team = "TEAM ONLY", Both = "BOTH"}
local STATE = {esp = true, aim = true, mode = "Both"}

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

local function later(fn, seconds)
	local ok = pcall(function() task.delay(seconds, fn) end)
	if not ok then
		pcall(function() spawn(function() wait(seconds); fn() end) end)
	end
end

local function notify(message, duration, withIcon)
	local config = {
		Title = "67 LARP CLIENT",
		Text = message,
		Duration = duration or 3,
	}
	if withIcon then config.Icon = IMAGE_URL end
	local ok = pcall(function() StarterGui:SetCore("SendNotification", config) end)
	if not ok then
		later(function()
			pcall(function() StarterGui:SetCore("SendNotification", config) end)
		end, 0.5)
	end
end

local function fetchImage(url)
	local ok, body = pcall(function() return game:HttpGet(url, true) end)
	if ok and type(body) == "string" and #body > 1000 then return body end
	local ok2, res = pcall(function() return request({Url = url, Method = "GET"}) end)
	if ok2 and res and type(res.Body) == "string" and #res.Body > 1000 then return res.Body end
	return nil
end

-- Short Roblox-GUI fallback so the brand and image appear even if Drawing overlays fail.
local fallbackGui
local function showFallbackUi()
	pcall(function()
		fallbackGui = Instance.new("ScreenGui")
		fallbackGui.Name = "KokuganBrand"
		fallbackGui.ResetOnSpawn = false
		fallbackGui.IgnoreGuiInset = true
		fallbackGui.DisplayOrder = 200
		fallbackGui.Parent = lp and lp:FindFirstChild("PlayerGui") or game:GetService("CoreGui")

		local holder = Instance.new("Frame", fallbackGui)
		holder.Size = UDim2.fromOffset(330, 92)
		holder.Position = UDim2.fromOffset(12, 12)
		holder.BackgroundTransparency = 1
		holder.BorderSizePixel = 0

		local image = Instance.new("ImageLabel", holder)
		image.Size = UDim2.fromOffset(70, 76)
		image.Position = UDim2.fromOffset(0, 0)
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.ScaleType = Enum.ScaleType.Fit
		pcall(function() image.Image = IMAGE_URL end)

		local text = Instance.new("TextLabel", holder)
		text.Size = UDim2.fromOffset(250, 60)
		text.Position = UDim2.fromOffset(80, 14)
		text.BackgroundTransparency = 1
		text.BorderSizePixel = 0
		text.Font = Enum.Font.GothamBold
		text.TextSize = 16
		text.TextColor3 = CROSS_COLOR
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.Text = "67 LARP CLIENT\nmade by hawi"

		later(function() if fallbackGui then fallbackGui:Destroy() end end, 6)
	end)
end
showFallbackUi()

if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
	notify("DRAWING API UNAVAILABLE", 5, true)
	return
end

local entries = {}
local KEYS = {"box", "fill", "name", "dist", "back", "bar", "head", "off"}
local function makeEntry(store, key)
	local e = {bones = {}, joints = {}}

	e.box = newDraw("Square")
	set(e.box, "Thickness", 1); set(e.box, "Filled", false);  set(e.box, "ZIndex", 10); hide(e.box)

	e.fill = newDraw("Square")
	set(e.fill, "Filled", true);  set(e.fill, "ZIndex", 9); hide(e.fill)

	e.name = newDraw("Text")
	set(e.name, "Size", 12);  set(e.name, "ZIndex", 12); hide(e.name)

	e.dist = newDraw("Text")
	set(e.dist, "Size", 11);  set(e.dist, "ZIndex", 12); hide(e.dist)

	e.back = newDraw("Square")
	set(e.back, "Filled", true); set(e.back, "Color", Color3.fromRGB(0, 0, 0));  set(e.back, "ZIndex", 10); hide(e.back)

	e.bar = newDraw("Square")
	set(e.bar, "Filled", true);  set(e.bar, "ZIndex", 11); hide(e.bar)

	e.head = newDraw("Circle")
	set(e.head, "Radius", 5); set(e.head, "Filled", false); set(e.head, "Thickness", 2);  set(e.head, "ZIndex", 13); hide(e.head)

	e.off = newDraw("Circle")
	set(e.off, "Radius", 4); set(e.off, "Filled", true);  set(e.off, "ZIndex", 12); hide(e.off)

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

local function shouldShow(player, myTeam)
	local same = myTeam ~= nil and player.Team == myTeam
	if STATE.mode == "Enemies" then return not same end
	if STATE.mode == "Team" then return same end
	return true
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
	if not STATE.esp then return end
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
				if shouldShow(p, myTeam) then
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
								
							else
								set(e.box, "Visible", true)
								set(e.box, "Position", Vector2.new(minX, minY))
								set(e.box, "Size", Vector2.new(w, h))
								set(e.box, "Color", col)
								

								hide(e.fill)

								set(e.name, "Visible", true)
								set(e.name, "Position", Vector2.new(minX, math.max(0, minY - 15)))
								set(e.name, "Color", col)
								
								setText(e.name, p.DisplayName ~= "" and p.DisplayName or p.Name)

								set(e.dist, "Visible", true)
								set(e.dist, "Position", Vector2.new(maxX - 52, math.max(0, minY - 15)))
								set(e.dist, "Color", col)
								
								setText(e.dist, math.floor(dist + 0.5) .. "m")

								set(e.back, "Visible", true)
								set(e.back, "Position", Vector2.new(minX, math.max(0, minY - 3)))
								set(e.back, "Size", Vector2.new(w, 2))
								

								set(e.bar, "Visible", true)
								set(e.bar, "Position", Vector2.new(minX, math.max(0, minY - 3)))
								set(e.bar, "Size", Vector2.new(math.max(1, w * hp), 2))
								set(e.bar, "Color", col)
								

								if head then
									local hp2 = project(cam, head.Position)
									if hp2 and hp2.Z > 0 then
										set(e.head, "Visible", true)
										set(e.head, "Position", Vector2.new(hp2.X, hp2.Y))
										set(e.head, "Color", col)
										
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
				else
					local e = entries[p]
					if e then hideEntry(e) end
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

-- Rotating blue hexagram crosshair, always visible at screen center.
local crossLines = {}
for i = 1, 6 do
	local l = newDraw("Line")
	set(l, "Thickness", 3)
	set(l, "Color", CROSS_COLOR)
	
	set(l, "ZIndex", 50)
	set(l, "Visible", true)
	crossLines[i] = l
end
local crossDot = newDraw("Circle")
set(crossDot, "Radius", 2.5)
set(crossDot, "Filled", true)
set(crossDot, "Color", CROSS_COLOR)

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
			
			set(line, "From", Vector2.new(cx + math.cos(a1) * radius, cy + math.sin(a1) * radius))
			set(line, "To", Vector2.new(cx + math.cos(a2) * radius, cy + math.sin(a2) * radius))
		end
	end

	set(crossDot, "Visible", true)
	set(crossDot, "Position", Vector2.new(cx, cy))
	set(crossDot, "Color", CROSS_COLOR)
	
end

-- Hold middle mouse button to aim. Target is chosen around the cursor, not screen center.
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
		local origin = cam.CFrame.Position
		local targetDir = (best.Position - origin).Unit
		local targetCF

		if okRay and ray then
			-- Keep the locked enemy under the cursor instead of dragging it to screen center.
			local localDir = cam.CFrame:VectorToObjectSpace(ray.Direction).Unit
			local fromMouse = CFrame.new(Vector3.new(), localDir)
			local toTarget = CFrame.new(Vector3.new(), targetDir)
			targetCF = CFrame.new(origin) * (toTarget * fromMouse:inverse())
		else
			targetCF = CFrame.new(origin, best.Position)
		end

		cam.CFrame = cam.CFrame:Lerp(targetCF, 0.5)

		-- Best-effort: supported executors also move the real cursor onto the target.
		local screen = project(cam, best.Position)
		if screen then
			local dx, dy = screen.X - mouse.X, screen.Y - mouse.Y
			pcall(function()
				if type(Input) == "table" and type(Input.MoveMouse) == "function" then
					Input.MoveMouse(dx, dy)
				end
			end)
			pcall(function()
				if type(setmousepos) == "function" then setmousepos(screen.X, screen.Y) end
			end)
		end
	end
end

-- Persistent brand image, drawn from the attached file bytes.
local logo = newDraw("Image")
local logoData = fetchImage(IMAGE_URL)
if logoData then set(logo, "Data", logoData) end
set(logo, "Position", Vector2.new(12, 12))
set(logo, "Size", Vector2.new(70, 76))
set(logo, "Color", Color3.fromRGB(255, 255, 255))

set(logo, "ZIndex", 40)
set(logo, "Visible", true)

local logoLabel = newDraw("Text")
set(logoLabel, "Text", "67 LARP CLIENT // made by hawi")
set(logoLabel, "Size", 14)
set(logoLabel, "Color", CROSS_COLOR)

set(logoLabel, "Position", Vector2.new(90, 20))
set(logoLabel, "ZIndex", 41)
set(logoLabel, "Visible", true)

-- Temporary proof-of-load text, then the requested notification with image.
local camNow = workspace.CurrentCamera
local vpNow = camNow and camNow.ViewportSize or Vector2.new(1920, 1080)
local bootText = newDraw("Text")
set(bootText, "Text", "67 LARP CLIENT // made by hawi")
set(bootText, "Size", 22)
set(bootText, "Color", CROSS_COLOR)

set(bootText, "Center", true)
set(bootText, "Position", Vector2.new(vpNow.X / 2, 70))
set(bootText, "ZIndex", 60)
set(bootText, "Visible", true)
later(function() remove(bootText) end, 3)
notify("made by hawi", 5, true)
warn("67 LARP CLIENT loaded")

-- F1 / F2 / F3 + hold middle mouse.
local inputConn = UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	if input.UserInputType == Enum.UserInputType.MouseButton3 then
		aiming = true
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

	local key = input.KeyCode
	if key == Enum.KeyCode.F1 then
		STATE.esp = not STATE.esp
		if not STATE.esp then
			for _, e in entries do hideEntry(e) end
		end
		notify("ESP " .. (STATE.esp and "ON" or "OFF"), 2)
	elseif key == Enum.KeyCode.F2 then
		STATE.aim = not STATE.aim
		if not STATE.aim then aiming = false end
		notify("AIMBOT " .. (STATE.aim and "ON (HOLD MMB)" or "OFF"), 2)
	elseif key == Enum.KeyCode.F3 then
		local index = 1
		for i = 1, #MODES do
			if MODES[i] == STATE.mode then index = i break end
		end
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
	remove(bootText)
	remove(logo)
	remove(logoLabel)
	if fallbackGui then pcall(function() fallbackGui:Destroy() end) end
	clearTable(entries)
	G._KokuganLite = nil
end
