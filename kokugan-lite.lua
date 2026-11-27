-- Kokugan Lite - minimal ESP + tiny control GUI. Xeno / Drawing API.
-- No config files, no HTTP, no external API.
if type(getgenv) == "function" then
	if getgenv()._KokuganLite then return end
	getgenv()._KokuganLite = true
else
	if _G._KokuganLite then return end
	_G._KokuganLite = true
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

local PALETTE = {
	{230, 60, 60},
	{255, 150, 60},
	{255, 220, 80},
	{90, 220, 140},
	{80, 220, 255},
	{90, 130, 255},
	{200, 100, 255},
	{255, 255, 255},
}
local MODES = {"Enemies", "Team", "Both"}

local state = {
	enabled = true,
	mode = "Both",
	names = true,
	distance = true,
	health = true,
	opacity = 5,
	enemyIndex = 1,
	teamIndex = 4,
}
local STEP = 1 / 20

if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "Kokugan Lite",
			Text = "Drawing API unavailable on this executor",
			Duration = 4,
		})
	end)
	return
end

local function rgb(rgbTable)
	return Color3.fromRGB(rgbTable[1], rgbTable[2], rgbTable[3])
end

local function enemyColor()
	return rgb(PALETTE[state.enemyIndex])
end

local function teamColor()
	return rgb(PALETTE[state.teamIndex])
end

local function transparency()
	return 1 - (math.clamp(state.opacity, 0, 10) / 10)
end

local entries = {}
local refreshGui = function() end

local function newDraw(kind)
	local ok, obj = pcall(function() return Drawing.new(kind) end)
	if ok then return obj end
	return nil
end

local function hideDraw(obj)
	if obj then pcall(function() obj.Visible = false end) end
end

local function removeDraw(obj)
	if not obj then return end
	pcall(function() obj.Visible = false end)
	pcall(function() if obj.Remove then obj:Remove() end end)
end

local function setText(obj, text)
	if obj and obj.Text ~= text then obj.Text = text end
end

local function makeEntry()
	local e = {}
	local alpha = transparency()

	e.box = newDraw("Square")
	if e.box then
		pcall(function()
			e.box.Thickness = 1
			e.box.Filled = false
			e.box.Transparency = alpha
			e.box.Visible = false
		end)
	end
	e.name = newDraw("Text")
	if e.name then
		pcall(function()
			e.name.Size = 12
			e.name.Transparency = alpha
			e.name.Visible = false
		end)
	end
	e.dist = newDraw("Text")
	if e.dist then
		pcall(function()
			e.dist.Size = 11
			e.dist.Transparency = alpha
			e.dist.Visible = false
		end)
	end
	e.back = newDraw("Square")
	if e.back then
		pcall(function()
			e.back.Filled = true
			e.back.Transparency = math.min(0.9, alpha + 0.15)
			e.back.Visible = false
		end)
	end
	e.bar = newDraw("Square")
	if e.bar then
		pcall(function()
			e.bar.Filled = true
			e.bar.Transparency = alpha
			e.bar.Visible = false
		end)
	end
	return e
end

local function hideEntry(e)
	for _, obj in pairs(e) do hideDraw(obj) end
end

local function destroyEntry(e)
	for _, obj in pairs(e) do removeDraw(obj) end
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

local function update()
	if not state.enabled then return end
	local cam = workspace.CurrentCamera
	if not cam then return end

	local myChar = lp and lp.Character or nil
	local myHumanoid = myChar and myChar:FindFirstChildOfClass("Humanoid") or nil
	local myRoot = rootOf(myChar, myHumanoid)
	local myTeam = lp and lp.Team or nil
	local eColor, tColor = enemyColor(), teamColor()
	local alpha = transparency()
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
					if root then
						local e = getEntry(player)
						local center, minX, minY, maxX, maxY = getBounds(cam, root, char:FindFirstChild("Head"))
						if not center then
							hideEntry(e)
						else
							local distance = myRoot and (myRoot.Position - root.Position).Magnitude or 0
							local col = sameTeam and tColor or eColor
							local width = math.max(2, maxX - minX)
							local height = math.max(2, maxY - minY)
							local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0

							if e.box then
								e.box.Visible = true
								e.box.Position = Vector2.new(minX, minY)
								e.box.Size = Vector2.new(width, height)
								e.box.Color = col
								e.box.Transparency = alpha
							end
							if e.name then
								e.name.Visible = state.names
								if state.names then
									e.name.Position = Vector2.new(minX, math.max(0, minY - 15))
									e.name.Color = col
									e.name.Transparency = alpha
									setText(e.name, player.DisplayName ~= "" and player.DisplayName or player.Name)
								end
							end
							if e.dist then
								e.dist.Visible = state.distance
								if state.distance then
									e.dist.Position = Vector2.new(maxX - 52, math.max(0, minY - 15))
									e.dist.Color = col
									e.dist.Transparency = alpha
									setText(e.dist, math.floor(distance + 0.5) .. "m")
								end
							end
							if e.back then
								e.back.Visible = state.health
								if state.health then
									e.back.Position = Vector2.new(minX, math.max(0, minY - 3))
									e.back.Size = Vector2.new(width, 2)
									e.back.Transparency = math.min(0.9, alpha + 0.15)
								end
							end
							if e.bar then
								e.bar.Visible = state.health
								if state.health then
									e.bar.Position = Vector2.new(minX, math.max(0, minY - 3))
									e.bar.Size = Vector2.new(math.max(1, width * hp), 2)
									e.bar.Color = col
									e.bar.Transparency = alpha
								end
							end
						end
					end
				end
			end
		end
	end

	for player, e in pairs(entries) do
		if not alive[player] then
			destroyEntry(e)
			entries[player] = nil
		end
	end
end

-- ---------- Mini GUI ----------
local gui
local enableBtn, modeBtn, namesBtn, distBtn, healthBtn
local enemySwatch, teamSwatch, opacityLabel

local function cycleMode()
	local index = 1
	for i, value in MODES do if value == state.mode then index = i break end end
	state.mode = MODES[index % #MODES + 1]
	refreshGui()
end

local function cycleColor(which)
	local key = which == "enemy" and "enemyIndex" or "teamIndex"
	state[key] = state[key] % #PALETTE + 1
	refreshGui()
end

local function stepOpacity(step)
	state.opacity = math.clamp(state.opacity + step, 0, 10)
	refreshGui()
end

pcall(function()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "KokuganLiteGui"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 80
	screenGui.Parent = game:GetService("CoreGui")

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Parent = screenGui
	panel.Position = UDim2.fromOffset(14, 14)
	panel.Size = UDim2.fromOffset(240, 258)
	panel.BackgroundColor3 = Color3.fromRGB(18, 14, 16)
	panel.BackgroundTransparency = 0.42
	panel.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 80, 80)
	stroke.Transparency = 0.45
	stroke.Thickness = 1
	stroke.Parent = panel

	local function label(text, x, y, w, h, size, color)
		local l = Instance.new("TextLabel")
		l.Parent = panel
		l.Position = UDim2.fromOffset(x, y)
		l.Size = UDim2.fromOffset(w, h)
		l.BackgroundTransparency = 1
		l.BorderSizePixel = 0
		l.Font = Enum.Font.GothamBold
		l.TextSize = size or 11
		l.TextColor3 = color or Color3.fromRGB(255, 150, 150)
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Text = text
		l.ZIndex = 2
		return l
	end

	local function button(text, x, y, w, h, callback, bg)
		local b = Instance.new("TextButton")
		b.Parent = panel
		b.Position = UDim2.fromOffset(x, y)
		b.Size = UDim2.fromOffset(w, h)
		b.BackgroundColor3 = bg or Color3.fromRGB(42, 26, 30)
		b.BackgroundTransparency = 0.35
		b.BorderSizePixel = 0
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.TextColor3 = Color3.fromRGB(255, 175, 175)
		b.Text = text
		b.ZIndex = 2
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = b
		b.MouseButton1Click:Connect(callback)
		return b
	end

	label("KOKUGAN LITE", 12, 10, 170, 22, 15, Color3.fromRGB(255, 80, 80))
	button("x", 212, 10, 18, 20, function() screenGui.Enabled = false end)

	enableBtn = button("", 12, 40, 216, 26, function()
		state.enabled = not state.enabled
		if not state.enabled then for _, e in pairs(entries) do hideEntry(e) end end
		refreshGui()
	end, Color3.fromRGB(96, 24, 26))

	modeBtn = button("", 12, 74, 216, 26, cycleMode)
	namesBtn = button("", 12, 108, 104, 24, function() state.names = not state.names refreshGui() end)
	distBtn = button("", 124, 108, 104, 24, function() state.distance = not state.distance refreshGui() end)
	healthBtn = button("", 12, 140, 216, 24, function() state.health = not state.health refreshGui() end)

	label("ENEMY", 12, 174, 60, 20, 10)
	enemySwatch = button("", 70, 172, 70, 22, function() cycleColor("enemy") end)
	label("TEAM", 148, 174, 42, 20, 10)
	teamSwatch = button("", 190, 172, 38, 22, function() cycleColor("team") end)

	label("OPACITY", 12, 207, 76, 20, 10)
	button("-", 90, 204, 28, 24, function() stepOpacity(-1) end)
	opacityLabel = label("5", 124, 207, 52, 20, 11, Color3.fromRGB(255, 80, 80))
	button("+", 180, 204, 28, 24, function() stepOpacity(1) end)

	label("RightShift GUI  |  RightControl ESP", 12, 238, 216, 14, 9, Color3.fromRGB(150, 70, 70))

	gui = screenGui
end)

refreshGui = function()
	if not gui then return end
	if enableBtn then enableBtn.Text = state.enabled and "ESP  ON" or "ESP  OFF" end
	if modeBtn then modeBtn.Text = "MODE  " .. state.mode end
	if namesBtn then namesBtn.Text = "Names  " .. (state.names and "ON" or "OFF") end
	if distBtn then distBtn.Text = "Distance  " .. (state.distance and "ON" or "OFF") end
	if healthBtn then healthBtn.Text = "Health  " .. (state.health and "ON" or "OFF") end
	if enemySwatch then enemySwatch.BackgroundColor3 = enemyColor(); enemySwatch.BackgroundTransparency = 0.05 end
	if teamSwatch then teamSwatch.BackgroundColor3 = teamColor(); teamSwatch.BackgroundTransparency = 0.05 end
	if opacityLabel then opacityLabel.Text = tostring(state.opacity) end
end
refreshGui()

UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		if gui then gui.Enabled = not gui.Enabled end
	elseif input.KeyCode == Enum.KeyCode.RightControl then
		state.enabled = not state.enabled
		if not state.enabled then for _, e in pairs(entries) do hideEntry(e) end end
		refreshGui()
	end
end)

local acc = 0
local conn
conn = RunService.RenderStepped:Connect(function(dt)
	acc += dt
	if acc < STEP then return end
	acc = 0
	local ok, err = pcall(update)
	if not ok then
		warn("Kokugan Lite stopped: " .. tostring(err))
		pcall(function() conn:Disconnect() end)
		for _, e in pairs(entries) do destroyEntry(e) end
		table.clear(entries)
	end
end)
