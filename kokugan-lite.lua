-- Kokugan Lite - 67 LARP CLIENT
-- F1 ESP | F2 AIMBOT | F3 TEAM/ENEMIES/BOTH | F4 UNLOAD
-- NOTE: shapes are drawn with Lines only. Xeno's Line rendering is confirmed working
-- (the crosshair uses it), while Square/Circle/Image behaviour varies by executor.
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
local IMAGE_URL = "https://raw.githubusercontent.com/kazkenn/kokugan/aea8a215c72311e5fb0ec582e50a2cd79babae81/67-larp-client.jpg"
local AIM_FOV = 35
local MAX_DISTANCE = 400
local MAX_DRAWN = 24
local CROSS_RADIUS = 16
local CROSS_THICKNESS = 1
local BOX_SEGMENTS = 4
local SKEL_SEGMENTS = 24
local HEAD_SEGMENTS = 16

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

local function later(fn, seconds)
	local ok = pcall(function() task.delay(seconds, fn) end)
	if not ok then pcall(function() spawn(function() wait(seconds); fn() end) end) end
end
local function notify(message, duration, withIcon)
	local config = {Title = "67 LARP CLIENT", Text = message, Duration = duration or 3}
	if withIcon then config.Icon = IMAGE_URL end
	local ok = pcall(function() StarterGui:SetCore("SendNotification", config) end)
	if not ok then later(function() pcall(function() StarterGui:SetCore("SendNotification", config) end) end, 0.5) end
end
local function fetchImage(url)
	local ok, body = pcall(function() return game:HttpGet(url, true) end)
	if ok and type(body) == "string" and #body > 1000 then return body end
	local ok2, res = pcall(function() return request({Url = url, Method = "GET"}) end)
	if ok2 and res and type(res.Body) == "string" and #res.Body > 1000 then return res.Body end
	return nil
end

local fallbackGui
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

if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
	notify("DRAWING API UNAVAILABLE", 5, true)
	return
end

local entries = {}
local function makeEntry(store, key)
	local e = {box = {}, skel = {}, head = {}}
	store[key] = e
	return e
end
local function hideEntry(e)
	for _, l in e.box do hide(l) end
	for _, l in e.skel do hide(l) end
	for _, l in e.head do hide(l) end
	hide(e.hpBack); hide(e.hpFill); hide(e.name); hide(e.dist)
end
local function destroyEntry(e)
	for _, l in e.box do remove(l) end
	for _, l in e.skel do remove(l) end
	for _, l in e.head do remove(l) end
	remove(e.hpBack); remove(e.hpFill); remove(e.name); remove(e.dist)
end
local function getEntry(store, key)
	local e = store[key]
	if not e then e = makeEntry(store, key) end
	return e
end
local function lineIn(pool, i, thickness, z)
	local l = pool[i]
	if not l then
		l = newDraw("Line")
		pool[i] = l
	end
	set(l, "Thickness", thickness)
	set(l, "ZIndex", z)
	return l
end
local function singleLine(obj, thickness, z)
	if not obj then obj = newDraw("Line") end
	set(obj, "Thickness", thickness)
	set(obj, "ZIndex", z)
	return obj
end
local function drawLine(l, p1, p2, col)
	if not l then return end
	set(l, "From", Vector2.new(p1.X, p1.Y))
	set(l, "To", Vector2.new(p2.X, p2.Y))
	set(l, "Color", col)
	set(l, "Visible", true)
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
local function part(c, name)
	return c and c:FindFirstChild(name) or nil
end
local function centerOf(p) return p and p.Position or nil end
local function topOf(p) return p and p.CFrame:PointToWorldSpace(Vector3.new(0, p.Size.Y / 2, 0)) or nil end
local function bottomOf(p) return p and p.CFrame:PointToWorldSpace(Vector3.new(0, -p.Size.Y / 2, 0)) or nil end
local function sideOf(p, sx, sy) return p and p.CFrame:PointToWorldSpace(Vector3.new(sx * p.Size.X / 2, sy * p.Size.Y / 2, 0)) or nil end

local function bodyBounds(cam, char, root)
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local found = false
	for _, p in char:GetDescendants() do
		if p:IsA("BasePart") then
			local cf, sz = p.CFrame, p.Size
			if sz.X < 12 and sz.Y < 12 and sz.Z < 12 then
				local hx, hy, hz = sz.X / 2, sz.Y / 2, sz.Z / 2
				for sx = -1, 1, 2 do
					for sy = -1, 1, 2 do
						for sz2 = -1, 1, 2 do
							local v = project(cam, cf:PointToWorldSpace(Vector3.new(sx * hx, sy * hy, sz2 * hz)))
							if v and v.Z > 0 then
								minX = math.min(minX, v.X); maxX = math.max(maxX, v.X)
								minY = math.min(minY, v.Y); maxY = math.max(maxY, v.Y)
								found = true
							end
						end
					end
				end
			end
		end
	end
	if not found then
		local c = root and project(cam, root.Position) or nil
		if not c or c.Z <= 0 then return nil end
		minX, maxX = c.X - 18, c.X + 18
		minY, maxY = c.Y - 45, c.Y + 45
	end
	if maxX - minX < 6 then local m = (minX + maxX) / 2; minX, maxX = m - 3, m + 3 end
	if maxY - minY < 6 then local m = (minY + maxY) / 2; minY, maxY = m - 3, m + 3 end
	return minX, minY, maxX, maxY
end

local function headBounds(cam, head)
	if not head then return nil end
	local cf, sz = head.CFrame, head.Size
	local hx, hy, hz = sz.X / 2, sz.Y / 2, sz.Z / 2
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			for sz2 = -1, 1, 2 do
				local v = project(cam, cf:PointToWorldSpace(Vector3.new(sx * hx, sy * hy, sz2 * hz)))
				if v and v.Z > 0 then
					minX = math.min(minX, v.X); maxX = math.max(maxX, v.X)
					minY = math.min(minY, v.Y); maxY = math.max(maxY, v.Y)
				end
			end
		end
	end
	if minX == math.huge then return nil end
	return (minX + maxX) / 2, (minY + maxY) / 2, math.max(3, (maxX - minX) / 2, (maxY - minY) / 2)
end

local function shouldShow(player, myTeam)
	local same = myTeam ~= nil and player.Team == myTeam
	if STATE.mode == "Enemies" then return not same end
	if STATE.mode == "Team" then return same end
	return true
end

local function skeletonWorld(char, humanoid)
	local seg = {}
	local function add(a, b) if a and b then seg[#seg + 1] = {a, b} end end
	local head = part(char, "Head")
	if humanoid.RigType == Enum.HumanoidRigType.R15 or part(char, "UpperTorso") then
		local ut, lt = part(char, "UpperTorso"), part(char, "LowerTorso")
		local lua, lla, lh = part(char, "LeftUpperArm"), part(char, "LeftLowerArm"), part(char, "LeftHand")
		local rua, rla, rh = part(char, "RightUpperArm"), part(char, "RightLowerArm"), part(char, "RightHand")
		local lul, lll, lf = part(char, "LeftUpperLeg"), part(char, "LeftLowerLeg"), part(char, "LeftFoot")
		local rul, rll, rf = part(char, "RightUpperLeg"), part(char, "RightLowerLeg"), part(char, "RightFoot")
		add(centerOf(head), topOf(ut)); add(bottomOf(ut), topOf(lt))
		add(sideOf(ut, -1, 1), topOf(lua)); add(bottomOf(lua), topOf(lla)); add(bottomOf(lla), centerOf(lh))
		add(sideOf(ut, 1, 1), topOf(rua)); add(bottomOf(rua), topOf(rla)); add(bottomOf(rla), centerOf(rh))
		add(sideOf(lt, -1, -1), topOf(lul)); add(bottomOf(lul), topOf(lll)); add(bottomOf(lll), centerOf(lf))
		add(sideOf(lt, 1, -1), topOf(rul)); add(bottomOf(rul), topOf(rll)); add(bottomOf(rll), centerOf(rf))
	else
		local torso = part(char, "Torso") or part(char, "UpperTorso")
		local la, ra = part(char, "LeftArm"), part(char, "RightArm")
		local ll, rl = part(char, "LeftLeg"), part(char, "RightLeg")
		add(centerOf(head), topOf(torso))
		add(sideOf(torso, -1, 1), topOf(la)); add(bottomOf(la), centerOf(la))
		add(sideOf(torso, 1, 1), topOf(ra)); add(bottomOf(ra), centerOf(ra))
		add(sideOf(torso, -1, -1), topOf(ll)); add(bottomOf(ll), centerOf(ll))
		add(sideOf(torso, 1, -1), topOf(rl)); add(bottomOf(rl), centerOf(rl))
	end
	return seg
end

local function paintEsp(e, cam, char, humanoid, player, col, minX, minY, maxX, maxY, hp, vp)
	local w, h = math.max(3, maxX - minX), math.max(3, maxY - minY)
	local tl, tr = Vector2.new(minX, minY), Vector2.new(maxX, minY)
	local bl, br = Vector2.new(minX, maxY), Vector2.new(maxX, maxY)
	local corners = {{tl, tr}, {tr, br}, {br, bl}, {bl, tl}}
	for i = 1, BOX_SEGMENTS do
		local l = lineIn(e.box, i, 2, 10)
		drawLine(l, corners[i][1], corners[i][2], col)
	end

	local seg = skeletonWorld(char, humanoid)
	for i = 1, #seg do
		local a, b = project(cam, seg[i][1]), project(cam, seg[i][2])
		local l = lineIn(e.skel, i, 2, 12)
		if a and b and a.Z > 0 and b.Z > 0 then drawLine(l, a, b, col) else hide(l) end
	end
	for i = #seg + 1, #e.skel do hide(e.skel[i]) end

	local hx, hy, hr = headBounds(cam, part(char, "Head"))
	if hx then
		local prev
		for i = 1, HEAD_SEGMENTS do
			local a = (i - 1) / HEAD_SEGMENTS * math.pi * 2
			local p = Vector2.new(hx + math.cos(a) * hr, hy + math.sin(a) * hr)
			local l = lineIn(e.head, i, 2, 14)
			if prev then drawLine(l, prev, p, col) else hide(l) end
			prev = p
		end
	else
		for _, l in e.head do hide(l) end
	end

	local barY = math.min(vp.Y - 6, maxY + 3)
	local fillW = math.max(2, w * hp)
	e.hpBack = singleLine(e.hpBack, 5, 9)
	drawLine(e.hpBack, Vector2.new(minX, barY), Vector2.new(maxX, barY), Color3.fromRGB(0, 0, 0))
	e.hpFill = singleLine(e.hpFill, 3, 11)
	drawLine(e.hpFill, Vector2.new(minX, barY), Vector2.new(minX + fillW, barY), col)

	if not e.name then
		e.name = newDraw("Text")
		set(e.name, "Size", 12)
		set(e.name, "ZIndex", 13)
		set(e.name, "Outline", true)
	end
	set(e.name, "Visible", true)
	set(e.name, "Position", Vector2.new(minX, math.max(0, minY - 16)))
	set(e.name, "Color", col)
	setText(e.name, player and (player.DisplayName ~= "" and player.DisplayName or player.Name) or "")

	if not e.dist then
		e.dist = newDraw("Text")
		set(e.dist, "Size", 11)
		set(e.dist, "ZIndex", 13)
	end
end

local function updateEsp()
	if not STATE.esp then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local myChar = lp and lp.Character or nil
	local myRoot = rootOf(myChar, myChar and myChar:FindFirstChildOfClass("Humanoid"))
	local myTeam = lp and lp.Team or nil
	local alive, visible = {}, 0

	local list = {}
	for _, p in Players:GetPlayers() do
		if p ~= lp then
			local char = p.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				alive[p] = true
				if shouldShow(p, myTeam) then
					local root = rootOf(char, humanoid)
					local dist = myRoot and root and (myRoot.Position - root.Position).Magnitude or 0
					if root and dist <= MAX_DISTANCE then list[#list + 1] = {p, char, humanoid, root, dist} end
				end
			end
		end
	end
	table.sort(list, function(a, b) return a[5] < b[5] end)

	for i = 1, math.min(#list, MAX_DRAWN) do
		local p, char, humanoid, root, dist = list[i][1], list[i][2], list[i][3], list[i][4], list[i][5]
		local minX, minY, maxX, maxY = bodyBounds(cam, char, root)
		local e = getEntry(entries, p)
		if not minX then
			hideEntry(e)
		else
			local col = (myTeam and p.Team and p.Team == myTeam) and TEAM_COLOR or ENEMY_COLOR
			local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0
			paintEsp(e, cam, char, humanoid, p, col, minX, minY, maxX, maxY, hp, vp)
			set(e.dist, "Visible", true)
			set(e.dist, "Position", Vector2.new(maxX - 48, math.max(0, minY - 16)))
			set(e.dist, "Color", col)
			setText(e.dist, math.floor(dist + 0.5) .. "m")
			visible = visible + 1
		end
	end
	for p, e in entries do
		if not alive[p] then destroyEntry(e); entries[p] = nil end
	end
	lastVisible = visible
end
lastVisible = 0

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
				local tpart = part(char, "Head") or rootOf(char, humanoid)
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

local logo = newDraw("Image")
local logoData = fetchImage(IMAGE_URL)
if logoData then set(logo, "Data", logoData) end
set(logo, "Position", Vector2.new(12, 12)); set(logo, "Size", Vector2.new(70, 76)); set(logo, "Color", Color3.fromRGB(255, 255, 255)); set(logo, "ZIndex", 40); set(logo, "Visible", true)
local logoLabel = newDraw("Text")
set(logoLabel, "Text", "67 LARP CLIENT // made by hawi"); set(logoLabel, "Size", 14); set(logoLabel, "Color", CROSS_COLOR); set(logoLabel, "Position", Vector2.new(90, 20)); set(logoLabel, "ZIndex", 41); set(logoLabel, "Visible", true)
local camNow = workspace.CurrentCamera
local vpNow = camNow and camNow.ViewportSize or Vector2.new(1920, 1080)
local bootText = newDraw("Text")
set(bootText, "Text", "67 LARP CLIENT // made by hawi"); set(bootText, "Size", 22); set(bootText, "Color", CROSS_COLOR); set(bootText, "Center", true); set(bootText, "Position", Vector2.new(vpNow.X / 2, 70)); set(bootText, "ZIndex", 60); set(bootText, "Visible", true)
later(function() remove(bootText) end, 3)
notify("made by hawi", 5, true)
warn("67 LARP CLIENT loaded")

local debugText = newDraw("Text")
set(debugText, "Size", 12); set(debugText, "Color", Color3.fromRGB(255, 80, 80)); set(debugText, "ZIndex", 70); hide(debugText)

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

local espConn, crossConn, aimConn
espConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(updateEsp)
	if ok then
		hide(debugText)
	else
		warn("Kokugan ESP: " .. tostring(err))
		for _, e in entries do hideEntry(e) end
		set(debugText, "Visible", true)
		set(debugText, "Position", Vector2.new(10, workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize.Y - 26 or 700))
		setText(debugText, "ESP ERR: " .. string.sub(tostring(err), 1, 90))
	end
end)
crossConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(updateCrosshair)
	if not ok then warn("Kokugan crosshair: " .. tostring(err)) end
end)
aimConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(applyAim)
	if not ok then warn("Kokugan aim: " .. tostring(err)) end
end)

G._KokuganLite.stop = function()
	pcall(function() espConn:Disconnect() end)
	pcall(function() crossConn:Disconnect() end)
	pcall(function() aimConn:Disconnect() end)
	pcall(function() inputConn:Disconnect() end)
	pcall(function() inputEndConn:Disconnect() end)
	for _, e in entries do destroyEntry(e) end
	for _, l in crossLines do remove(l) end
	remove(logo); remove(logoLabel); remove(bootText); remove(debugText)
	if fallbackGui then pcall(function() fallbackGui:Destroy() end) end
	clearTable(entries)
	G._KokuganLite = nil
end
