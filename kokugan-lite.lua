-- Kokugan Lite - full-body ESP + tiny visible menu + aimbot. Xeno / Drawing API.
local G = type(getgenv) == "function" and getgenv() or _G
local old = G._KokuganLite
if type(old) == "table" and type(old.stop) == "function" then pcall(old.stop) end
G._KokuganLite = {stop = function() end}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

local PALETTE = {
	{230, 60, 60}, {255, 150, 60}, {255, 220, 80}, {90, 220, 140},
	{80, 220, 255}, {90, 130, 255}, {200, 100, 255}, {255, 255, 255},
}
local MODES = {"Enemies", "Team", "Both"}

local state = {
	enabled = true,
	mode = "Both",
	names = true,
	distance = true,
	health = true,
	skeleton = true,
	head = true,
	opacity = 5,
	boxThickness = 1,
	textSize = 12,
	enemyIndex = 1,
	teamIndex = 4,
	aimEnabled = false,
	aimFov = 35,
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
local function enemyColor() return rgb(PALETTE[state.enemyIndex]) end
local function teamColor() return rgb(PALETTE[state.teamIndex]) end
local function alphaValue() return 1 - (math.clamp(state.opacity, 0, 10) / 10) end
local function clearTable(t) for k in pairs(t) do t[k] = nil end end

local entries = {}
local currentEnemyColor = enemyColor()
local currentTeamColor = teamColor()
local refreshGui = function() end

local function newEsp(kind)
	local ok, obj = pcall(function() return Drawing.new(kind) end)
	if ok then return obj end
	return nil
end

local function hideDraw(obj) if obj then pcall(function() obj.Visible = false end) end end
local function removeDraw(obj)
	if not obj then return end
	pcall(function() obj.Visible = false end)
	pcall(function() if obj.Remove then obj:Remove() end end)
end
local function setText(obj, text) if obj and obj.Text ~= text then obj.Text = text end end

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
local ESP_KEYS = {"box", "name", "dist", "back", "bar", "head"}

local function makeEntry()
	local e = {bones = {}}
	local a = alphaValue()
	e.box = newEsp("Square")
	if e.box then pcall(function()
		e.box.Thickness = state.boxThickness; e.box.Filled = false; e.box.Transparency = a; e.box.Visible = false
	end) end
	e.name = newEsp("Text")
	if e.name then pcall(function()
		e.name.Size = state.textSize; e.name.Transparency = a; e.name.Visible = false
	end) end
	e.dist = newEsp("Text")
	if e.dist then pcall(function()
		e.dist.Size = math.max(9, state.textSize - 1); e.dist.Transparency = a; e.dist.Visible = false
	end) end
	e.back = newEsp("Square")
	if e.back then pcall(function()
		e.back.Filled = true; e.back.Transparency = math.min(0.9, a + 0.15); e.back.Visible = false
	end) end
	e.bar = newEsp("Square")
	if e.bar then pcall(function()
		e.bar.Filled = true; e.bar.Transparency = a; e.bar.Visible = false
	end) end
	e.head = newEsp("Circle")
	if e.head then pcall(function()
		e.head.Radius = 2.5; e.head.Filled = true; e.head.Transparency = a; e.head.Visible = false
	end) end
	return e
end

local function hideEntry(e)
	for _, k in ESP_KEYS do hideDraw(e[k]) end
	for _, b in e.bones do hideDraw(b) end
end

local function destroyEntry(e)
	for _, k in ESP_KEYS do removeDraw(e[k]) end
	for _, b in e.bones do removeDraw(b) end
end

local function getEntry(player)
	local e = entries[player]
	if not e then e = makeEntry(); entries[player] = e end
	return e
end

local function project(cam, pos)
	local ok, point = pcall(function() return cam:WorldToViewportPoint(pos) end)
	if ok then return point end
	return nil
end

local function rootOf(char, humanoid)
	local root = humanoid and humanoid.RootPart or nil
	if root and root.Parent then return root end
	root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root.Parent then return root end
	root = char and (char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso"))
	if root and root.Parent then return root end
	return char and char:FindFirstChildWhichIsA("BasePart") or nil
end

local function getBounds(cam, root, head)
	local center = project(cam, root.Position)
	if not center or center.Z <= 0 then return nil end
	if center.X < 0 or center.X > cam.ViewportSize.X or center.Y < 0 or center.Y > cam.ViewportSize.Y then return nil end
	local top = project(cam, (head or root).Position + Vector3.new(0, 0.4, 0))
	local bottom = project(cam, root.Position - Vector3.new(0, 0.9, 0))
	local minY, maxY
	if top and bottom and top.Z > 0 and bottom.Z > 0 then
		minY, maxY = math.min(top.Y, bottom.Y), math.max(top.Y, bottom.Y)
	else
		minY, maxY = center.Y - 40, center.Y + 40
	end
	if maxY - minY < 6 then
		local mid = (minY + maxY) / 2
		minY, maxY = mid - 22, mid + 22
	end
	local half = math.clamp((maxY - minY) * 0.28, 9, 60)
	return center, center.X - half, minY, center.X + half, maxY
end

local function paintSkeleton(e, char, humanoid, cam, col, a)
	local list = humanoid.RigType == Enum.HumanoidRigType.R15 and R15 or R6
	for i = 1, #list do
		local line = e.bones[i]
		if not line then
			line = newEsp("Line")
			if line then pcall(function() line.Thickness = 1; line.Transparency = a end) end
			e.bones[i] = line
		end
		local partA = char:FindFirstChild(list[i][1])
		local partB = char:FindFirstChild(list[i][2])
		if line and partA and partB then
			local p1 = project(cam, partA.Position)
			local p2 = project(cam, partB.Position)
			if p1 and p2 and p1.Z > 0 and p2.Z > 0 then
				line.Visible = true
				line.Color = col
				line.Transparency = a
				line.From = Vector2.new(p1.X, p1.Y)
				line.To = Vector2.new(p2.X, p2.Y)
			else hideDraw(line) end
		else hideDraw(line) end
	end
	for i = #list + 1, #e.bones do hideDraw(e.bones[i]) end
end

local function update()
	if not state.enabled then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local myChar = lp and lp.Character or nil
	local myHumanoid = myChar and myChar:FindFirstChildOfClass("Humanoid") or nil
	local myRoot = rootOf(myChar, myHumanoid)
	local myTeam = lp and lp.Team or nil
	local a = alphaValue()
	local alive = {}

	for _, player in Players:GetPlayers() do
		if player ~= lp then
			local char = player.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				alive[player] = true
				local sameTeam = myTeam ~= nil and player.Team == myTeam
				if (state.mode == "Enemies" and sameTeam) or (state.mode == "Team" and not sameTeam) then
					local e = entries[player]
					if e then hideEntry(e) end
				else
					local root = rootOf(char, humanoid)
					local headPart = char:FindFirstChild("Head")
					if root then
						local e = getEntry(player)
						local center, minX, minY, maxX, maxY = getBounds(cam, root, headPart)
						if not center then
							hideEntry(e)
						else
							local distance = myRoot and (myRoot.Position - root.Position).Magnitude or 0
							local col = sameTeam and currentTeamColor or currentEnemyColor
							local width = math.max(2, maxX - minX)
							local height = math.max(2, maxY - minY)
							local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0

							if e.box then
								e.box.Visible = true; e.box.Position = Vector2.new(minX, minY)
								e.box.Size = Vector2.new(width, height); e.box.Color = col
								e.box.Transparency = a; e.box.Thickness = state.boxThickness
							end
							if e.name then
								e.name.Visible = state.names
								if state.names then
									e.name.Position = Vector2.new(minX, math.max(0, minY - 15))
									e.name.Color = col; e.name.Transparency = a; e.name.Size = state.textSize
									setText(e.name, player.DisplayName ~= "" and player.DisplayName or player.Name)
								end
							end
							if e.dist then
								e.dist.Visible = state.distance
								if state.distance then
									e.dist.Position = Vector2.new(maxX - 52, math.max(0, minY - 15))
									e.dist.Color = col; e.dist.Transparency = a
									e.dist.Size = math.max(9, state.textSize - 1)
									setText(e.dist, math.floor(distance + 0.5) .. "m")
								end
							end
							if e.back then
								e.back.Visible = state.health
								if state.health then
									e.back.Position = Vector2.new(minX, math.max(0, minY - 3))
									e.back.Size = Vector2.new(width, 2)
									e.back.Transparency = math.min(0.9, a + 0.15)
								end
							end
							if e.bar then
								e.bar.Visible = state.health
								if state.health then
									e.bar.Position = Vector2.new(minX, math.max(0, minY - 3))
									e.bar.Size = Vector2.new(math.max(1, width * hp), 2)
									e.bar.Color = col; e.bar.Transparency = a
								end
							end
							if e.head then
								e.head.Visible = state.head and headPart ~= nil
								if state.head and headPart then
									local hp2 = project(cam, headPart.Position)
									if hp2 and hp2.Z > 0 then
										e.head.Position = Vector2.new(hp2.X, hp2.Y)
										e.head.Color = col; e.head.Transparency = a
									else e.head.Visible = false end
								end
							end
							if state.skeleton then paintSkeleton(e, char, humanoid, cam, col, a)
							else for _, b in e.bones do hideDraw(b) end end
						end
					end
				end
			end
		end
	end

	for player, e in pairs(entries) do
		if not alive[player] then destroyEntry(e); entries[player] = nil end
	end
end

local function applyAim()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local myTeam = lp and lp.Team or nil
	local look = cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	local best, bestAngle = nil, state.aimFov
	for _, player in Players:GetPlayers() do
		if player ~= lp then
			local char = player.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				local sameTeam = myTeam ~= nil and player.Team == myTeam
				local valid = state.mode == "Both"
					or (state.mode == "Enemies" and not sameTeam)
					or (state.mode == "Team" and sameTeam)
				if valid then
					local head = char:FindFirstChild("Head")
					if head then
						local delta = head.Position - origin
						local dist = delta.Magnitude
						if dist > 0 then
							local angle = math.deg(math.acos(math.clamp(delta.Unit:Dot(look), -1, 1)))
							if angle < bestAngle then bestAngle = angle; best = head end
						end
					end
				end
			end
		end
	end
	if best then cam.CFrame = CFrame.new(cam.CFrame.Position, best.Position) end
end

-- ---------- Visible Roblox GUI ----------
local screen
local valueOpacity, valueThick, valueText, valueFov
local enemySwatch, teamSwatch
local buttons = {}

local function makeButton(id, text, x, y, w, h, callback, bg)
	local b = Instance.new("TextButton")
	b.Name = id
	b.Parent = screen.KokuganPanel
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(w, h)
	b.BackgroundColor3 = bg or Color3.fromRGB(48, 26, 30)
	b.BackgroundTransparency = 0.05
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.TextColor3 = Color3.fromRGB(255, 245, 245)
	b.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = b
	b.MouseButton1Click:Connect(function() pcall(callback) end)
	buttons[id] = b
	return b
end

local function makeLabel(text, x, y, w, size, color)
	local l = Instance.new("TextLabel")
	l.Parent = screen.KokuganPanel
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, 18)
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Font = Enum.Font.GothamBold
	l.TextSize = size or 10
	l.TextColor3 = color or Color3.fromRGB(255, 170, 170)
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	return l
end

pcall(function()
	screen = Instance.new("ScreenGui")
	screen.Name = "KokuganLiteGui"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 100
	screen.Enabled = true
	local parent = lp and lp:FindFirstChild("PlayerGui") or game:GetService("CoreGui")
	screen.Parent = parent

	local panel = Instance.new("Frame")
	panel.Name = "KokuganPanel"
	panel.Parent = screen
	panel.Position = UDim2.fromOffset(12, 12)
	panel.Size = UDim2.fromOffset(252, 386)
	panel.BackgroundColor3 = Color3.fromRGB(14, 10, 12)
	panel.BackgroundTransparency = 0.03
	panel.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(230, 60, 60)
	stroke.Thickness = 1
	stroke.Transparency = 0.1
	stroke.Parent = panel

	local header = Instance.new("Frame")
	header.Parent = panel
	header.Size = UDim2.new(1, 0, 0, 26)
	header.BackgroundColor3 = Color3.fromRGB(210, 45, 48)
	header.BorderSizePixel = 0
	local hcorner = Instance.new("UICorner")
	hcorner.CornerRadius = UDim.new(0, 8)
	hcorner.Parent = header

	local title = Instance.new("TextLabel")
	title.Parent = header
	title.Position = UDim2.fromOffset(10, 0)
	title.Size = UDim2.fromOffset(180, 26)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 14
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "KOKUGAN LITE"

	makeButton("close", "x", 226, 4, 18, 18, function() screen.Enabled = false end, Color3.fromRGB(120, 20, 20))
	makeButton("esp", "", 10, 34, 232, 24, function() state.enabled = not state.enabled; if not state.enabled then for _, e in pairs(entries) do hideEntry(e) end end; refreshGui() end, Color3.fromRGB(92, 26, 30))
	makeButton("mode", "", 10, 64, 232, 24, function()
		local index = 1
		for i = 1, #MODES do if MODES[i] == state.mode then index = i break end end
		state.mode = MODES[index % #MODES + 1]; refreshGui()
	end)
	makeButton("names", "", 10, 96, 112, 22, function() state.names = not state.names refreshGui() end)
	makeButton("distance", "", 130, 96, 112, 22, function() state.distance = not state.distance refreshGui() end)
	makeButton("health", "", 10, 124, 112, 22, function() state.health = not state.health refreshGui() end)
	makeButton("skeleton", "", 130, 124, 112, 22, function() state.skeleton = not state.skeleton refreshGui() end)
	makeButton("head", "", 10, 152, 232, 22, function() state.head = not state.head refreshGui() end)

	makeLabel("ENEMY", 10, 183, 60)
	enemySwatch = makeButton("enemy", "", 70, 180, 60, 22, function()
		state.enemyIndex = state.enemyIndex % #PALETTE + 1
		currentEnemyColor = enemyColor(); refreshGui()
	end)
	makeLabel("TEAM", 140, 183, 42)
	teamSwatch = makeButton("team", "", 184, 180, 58, 22, function()
		state.teamIndex = state.teamIndex % #PALETTE + 1
		currentTeamColor = teamColor(); refreshGui()
	end)

	makeLabel("OPACITY", 10, 211, 70)
	valueOpacity = makeLabel("5", 122, 211, 40, 11, Color3.fromRGB(255, 255, 255))
	makeButton("opdown", "-", 86, 208, 26, 22, function() state.opacity = math.clamp(state.opacity - 1, 0, 10) refreshGui() end)
	makeButton("opup", "+", 164, 208, 26, 22, function() state.opacity = math.clamp(state.opacity + 1, 0, 10) refreshGui() end)

	makeLabel("THICK", 10, 239, 70)
	valueThick = makeLabel("1", 122, 239, 40, 11, Color3.fromRGB(255, 255, 255))
	makeButton("thdown", "-", 86, 236, 26, 22, function() state.boxThickness = math.clamp(state.boxThickness - 1, 1, 3) refreshGui() end)
	makeButton("thup", "+", 164, 236, 26, 22, function() state.boxThickness = math.clamp(state.boxThickness + 1, 1, 3) refreshGui() end)

	makeLabel("TEXT", 10, 267, 70)
	valueText = makeLabel("12", 122, 267, 40, 11, Color3.fromRGB(255, 255, 255))
	makeButton("txdown", "-", 86, 264, 26, 22, function() state.textSize = math.clamp(state.textSize - 1, 9, 16) refreshGui() end)
	makeButton("txup", "+", 164, 264, 26, 22, function() state.textSize = math.clamp(state.textSize + 1, 9, 16) refreshGui() end)

	makeButton("aim", "", 10, 294, 232, 24, function() state.aimEnabled = not state.aimEnabled refreshGui() end, Color3.fromRGB(72, 22, 26))
	makeLabel("FOV", 10, 326, 60)
	valueFov = makeLabel("35", 122, 326, 40, 11, Color3.fromRGB(255, 255, 255))
	makeButton("fovdown", "-", 86, 323, 26, 22, function() state.aimFov = math.clamp(state.aimFov - 5, 10, 120) refreshGui() end)
	makeButton("fovup", "+", 164, 323, 26, 22, function() state.aimFov = math.clamp(state.aimFov + 5, 10, 120) refreshGui() end)

	makeButton("reset", "RESET", 10, 355, 70, 20, function()
		state.enabled, state.mode, state.names, state.distance = true, "Both", true, true
		state.health, state.skeleton, state.head = true, true, true
		state.opacity, state.boxThickness, state.textSize = 5, 1, 12
		state.enemyIndex, state.teamIndex = 1, 4
		state.aimEnabled, state.aimFov = false, 35
		currentEnemyColor, currentTeamColor = enemyColor(), teamColor()
		for _, e in pairs(entries) do destroyEntry(e) end
		clearTable(entries)
		refreshGui()
	end, Color3.fromRGB(64, 24, 28))
	makeLabel("Shift GUI   RCtrl ESP   RAlt AIM", 88, 356, 154, 9)
end)

refreshGui = function()
	if not buttons.esp then return end
	buttons.esp.Text = state.enabled and "ESP  ON" or "ESP  OFF"
	buttons.esp.BackgroundColor3 = state.enabled and Color3.fromRGB(92, 26, 30) or Color3.fromRGB(40, 20, 22)
	buttons.mode.Text = "MODE   " .. state.mode
	buttons.names.Text = "Names   " .. (state.names and "ON" or "OFF")
	buttons.distance.Text = "Distance   " .. (state.distance and "ON" or "OFF")
	buttons.health.Text = "Health   " .. (state.health and "ON" or "OFF")
	buttons.skeleton.Text = "Skeleton   " .. (state.skeleton and "ON" or "OFF")
	buttons.head.Text = "Head   " .. (state.head and "ON" or "OFF")
	buttons.aim.Text = "AIMBOT   " .. (state.aimEnabled and "ON" or "OFF")
	buttons.aim.BackgroundColor3 = state.aimEnabled and Color3.fromRGB(130, 30, 34) or Color3.fromRGB(72, 22, 26)
	if enemySwatch then enemySwatch.BackgroundColor3 = currentEnemyColor end
	if teamSwatch then teamSwatch.BackgroundColor3 = currentTeamColor end
	if valueOpacity then valueOpacity.Text = tostring(state.opacity) end
	if valueThick then valueThick.Text = tostring(state.boxThickness) end
	if valueText then valueText.Text = tostring(state.textSize) end
	if valueFov then valueFov.Text = tostring(state.aimFov) end
end
refreshGui()

local inputConn
local lastShift, lastRCtrl, lastRAlt = 0, 0, 0
inputConn = UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	local now = tick()
	if input.KeyCode == Enum.KeyCode.RightShift or input.KeyCode == Enum.KeyCode.LeftShift then
		if now - lastShift > 0.25 then
			lastShift = now
			if screen then screen.Enabled = not screen.Enabled end
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.RightControl then
		if now - lastRCtrl > 0.25 then
			lastRCtrl = now
			state.enabled = not state.enabled
			if not state.enabled then for _, e in pairs(entries) do hideEntry(e) end end
			refreshGui()
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.RightAlt then
		if now - lastRAlt > 0.25 then
			lastRAlt = now
			state.aimEnabled = not state.aimEnabled
			refreshGui()
		end
	end
end)

-- Real-time ESP and aimbot, every rendered frame.
local renderConn
renderConn = RunService.RenderStepped:Connect(function()
	local ok, err = pcall(function()
		update()
		if state.aimEnabled then applyAim() end
	end)
	if not ok then
		warn("Kokugan Lite stopped: " .. tostring(err))
		pcall(function() renderConn:Disconnect() end)
		for _, e in pairs(entries) do destroyEntry(e) end
		clearTable(entries)
	end
end)

G._KokuganLite.stop = function()
	pcall(function() renderConn:Disconnect() end)
	pcall(function() inputConn:Disconnect() end)
	for _, e in pairs(entries) do destroyEntry(e) end
	clearTable(entries)
	if screen then pcall(function() screen:Destroy() end) end
	G._KokuganLite = nil
end
