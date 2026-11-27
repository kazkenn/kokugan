-- Kokugan Lite - minimal ESP + tiny Drawing-based control GUI. Xeno / Drawing API.
-- No Roblox GUI objects, no config files, no HTTP, no external API.
local G = type(getgenv) == "function" and getgenv() or _G
local old = G._KokuganLite
if type(old) == "table" and type(old.stop) == "function" then pcall(old.stop) end
G._KokuganLite = {stop = function() end}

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
			Title = "Kokugan Lite",
			Text = "Drawing API unavailable on this executor",
			Duration = 4,
		})
	end)
	return
end

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function enemyColor()
	return rgb(PALETTE[state.enemyIndex])
end

local function teamColor()
	return rgb(PALETTE[state.teamIndex])
end

local function alphaValue()
	return 1 - (math.clamp(state.opacity, 0, 10) / 10)
end

local function clearTable(t)
	for k in pairs(t) do t[k] = nil end
end

local entries = {}
local uiObjects = {}
local buttons = {}
local guiVisible = true
local currentEnemyColor = enemyColor()
local currentTeamColor = teamColor()
local refreshGui = function() end
local setGuiVisible = function() end

local function newDraw(kind)
	local ok, obj = pcall(function() return Drawing.new(kind) end)
	if ok then
		uiObjects[#uiObjects + 1] = obj
		return obj
	end
	return nil
end

local function newEspDraw(kind)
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
	local a = alphaValue()

	e.box = newEspDraw("Square")
	if e.box then
		pcall(function()
			e.box.Thickness = state.boxThickness
			e.box.Filled = false
			e.box.Transparency = a
			e.box.Visible = false
		end)
	end
	e.name = newEspDraw("Text")
	if e.name then
		pcall(function()
			e.name.Size = state.textSize
			e.name.Transparency = a
			e.name.Visible = false
		end)
	end
	e.dist = newEspDraw("Text")
	if e.dist then
		pcall(function()
			e.dist.Size = math.max(9, state.textSize - 1)
			e.dist.Transparency = a
			e.dist.Visible = false
		end)
	end
	e.back = newEspDraw("Square")
	if e.back then
		pcall(function()
			e.back.Filled = true
			e.back.Transparency = math.min(0.9, a + 0.15)
			e.back.Visible = false
		end)
	end
	e.bar = newEspDraw("Square")
	if e.bar then
		pcall(function()
			e.bar.Filled = true
			e.bar.Transparency = a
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
	local eColor, tColor = currentEnemyColor, currentTeamColor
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
								e.box.Transparency = a
							end
							if e.name then
								e.name.Visible = state.names
								if state.names then
									e.name.Position = Vector2.new(minX, math.max(0, minY - 15))
									e.name.Color = col
									e.name.Transparency = a
									setText(e.name, player.DisplayName ~= "" and player.DisplayName or player.Name)
								end
							end
							if e.dist then
								e.dist.Visible = state.distance
								if state.distance then
									e.dist.Position = Vector2.new(maxX - 52, math.max(0, minY - 15))
									e.dist.Color = col
									e.dist.Transparency = a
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
									e.bar.Color = col
									e.bar.Transparency = a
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

-- ---------- Aimbot ----------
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

	if best then
		cam.CFrame = CFrame.new(cam.CFrame.Position, best.Position)
	end
end

-- ---------- Tiny Drawing GUI ----------
local PANEL_X, PANEL_Y = 12, 12
local WHITE = Color3.fromRGB(255, 255, 255)
local DIM = Color3.fromRGB(255, 170, 170)
local BG = Color3.fromRGB(12, 9, 11)
local BTN = Color3.fromRGB(44, 24, 28)
local BTN_ON = Color3.fromRGB(86, 28, 32)
local RED = Color3.fromRGB(235, 60, 60)

local function addRect(x, y, w, h, color, filled, thickness)
	local o = newDraw("Square")
	if o then
		pcall(function()
			o.Position = Vector2.new(x, y)
			o.Size = Vector2.new(w, h)
			o.Color = color
			o.Transparency = 0
			o.Filled = filled
			o.Thickness = thickness or 1
			o.Visible = true
		end)
	end
	return o
end

local function addText(text, x, y, size, color)
	local o = newDraw("Text")
	if o then
		pcall(function()
			o.Text = text
			o.Position = Vector2.new(x, y)
			o.Size = size
			o.Color = color or WHITE
			o.Transparency = 0
			o.Visible = true
		end)
	end
	return o
end

-- Opaque shell so the HUD is always visible.
addRect(PANEL_X, PANEL_Y, 252, 362, BG, true, 1)
addRect(PANEL_X, PANEL_Y + 24, 252, 338, Color3.fromRGB(20, 14, 17), true, 1)
addRect(PANEL_X, PANEL_Y, 252, 24, RED, true, 1)
addRect(PANEL_X, PANEL_Y, 252, 362, Color3.fromRGB(120, 30, 30), false, 1)
addText("KOKUGAN LITE", PANEL_X + 10, PANEL_Y + 5, 14, WHITE)

local function addButton(id, text, x, y, w, h, action, color)
	local b = {id = id, x = x, y = y, w = w, h = h, action = action}
	b.bg = addRect(x, y, w, h, color or BTN, true, 1)
	b.label = addText(text, x + 8, y + 4, 11, WHITE)
	buttons[#buttons + 1] = b
	return b
end

local function cycleMode()
	local index = 1
	for i = 1, #MODES do if MODES[i] == state.mode then index = i break end end
	state.mode = MODES[index % #MODES + 1]
	refreshGui()
end

local function cycleColor(which)
	local key = which == "enemy" and "enemyIndex" or "teamIndex"
	state[key] = state[key] % #PALETTE + 1
	currentEnemyColor = enemyColor()
	currentTeamColor = teamColor()
	refreshGui()
end

local function stepValue(key, step, min, max)
	state[key] = math.clamp(state[key] + step, min, max)
	refreshGui()
end

local function toggleEnabled()
	state.enabled = not state.enabled
	if not state.enabled then for _, e in pairs(entries) do hideEntry(e) end end
	refreshGui()
end

local function resetDefaults()
	state.enabled = true
	state.mode = "Both"
	state.names = true
	state.distance = true
	state.health = true
	state.opacity = 5
	state.boxThickness = 1
	state.textSize = 12
	state.enemyIndex = 1
	state.teamIndex = 4
	state.aimEnabled = false
	state.aimFov = 35
	currentEnemyColor = enemyColor()
	currentTeamColor = teamColor()
	for _, e in pairs(entries) do destroyEntry(e) end
	clearTable(entries)
	refreshGui()
end

addButton("close", "x", PANEL_X + 228, PANEL_Y + 3, 16, 18, function() setGuiVisible(false) end, Color3.fromRGB(110, 20, 20))
addButton("esp", "", PANEL_X + 10, PANEL_Y + 34, 232, 24, toggleEnabled, BTN_ON)
addButton("mode", "", PANEL_X + 10, PANEL_Y + 66, 232, 24, cycleMode)
addButton("names", "", PANEL_X + 10, PANEL_Y + 98, 112, 22, function() state.names = not state.names refreshGui() end)
addButton("distance", "", PANEL_X + 130, PANEL_Y + 98, 112, 22, function() state.distance = not state.distance refreshGui() end)
addButton("health", "", PANEL_X + 10, PANEL_Y + 128, 232, 22, function() state.health = not state.health refreshGui() end)

addText("ENEMY", PANEL_X + 10, PANEL_Y + 160, 11, DIM)
addButton("enemy", "", PANEL_X + 72, PANEL_Y + 158, 58, 22, function() cycleColor("enemy") end)
addText("TEAM", PANEL_X + 140, PANEL_Y + 160, 11, DIM)
addButton("team", "", PANEL_X + 186, PANEL_Y + 158, 56, 22, function() cycleColor("team") end)

addText("OPACITY", PANEL_X + 10, PANEL_Y + 190, 11, DIM)
local opacityValue = addText("5", PANEL_X + 122, PANEL_Y + 190, 11, WHITE)
addButton("opdown", "-", PANEL_X + 86, PANEL_Y + 187, 26, 22, function() stepValue("opacity", -1, 0, 10) end)
addButton("opup", "+", PANEL_X + 164, PANEL_Y + 187, 26, 22, function() stepValue("opacity", 1, 0, 10) end)

addText("THICK", PANEL_X + 10, PANEL_Y + 218, 11, DIM)
local thickValue = addText("1", PANEL_X + 122, PANEL_Y + 218, 11, WHITE)
addButton("thdown", "-", PANEL_X + 86, PANEL_Y + 215, 26, 22, function() stepValue("boxThickness", -1, 1, 3) end)
addButton("thup", "+", PANEL_X + 164, PANEL_Y + 215, 26, 22, function() stepValue("boxThickness", 1, 1, 3) end)

addText("TEXT", PANEL_X + 10, PANEL_Y + 246, 11, DIM)
local textValue = addText("12", PANEL_X + 122, PANEL_Y + 246, 11, WHITE)
addButton("txdown", "-", PANEL_X + 86, PANEL_Y + 243, 26, 22, function() stepValue("textSize", -1, 9, 16) end)
addButton("txup", "+", PANEL_X + 164, PANEL_Y + 243, 26, 22, function() stepValue("textSize", 1, 9, 16) end)

addButton("aim", "", PANEL_X + 10, PANEL_Y + 276, 232, 24, function() state.aimEnabled = not state.aimEnabled refreshGui() end, Color3.fromRGB(70, 20, 24))
addText("FOV", PANEL_X + 10, PANEL_Y + 308, 11, DIM)
local fovValue = addText("35", PANEL_X + 122, PANEL_Y + 308, 11, WHITE)
addButton("fovdown", "-", PANEL_X + 86, PANEL_Y + 305, 26, 22, function() stepValue("aimFov", -5, 10, 120) end)
addButton("fovup", "+", PANEL_X + 164, PANEL_Y + 305, 26, 22, function() stepValue("aimFov", 5, 10, 120) end)

addButton("reset", "RESET", PANEL_X + 10, PANEL_Y + 338, 66, 20, resetDefaults, Color3.fromRGB(60, 24, 28))
addText("RShift GUI  RCtrl ESP  RAlt AIM", PANEL_X + 84, PANEL_Y + 339, 9, DIM)

setGuiVisible = function(v)
	guiVisible = v
	for _, obj in ipairs(uiObjects) do hideDraw(obj) end
	if not v then return end
	refreshGui()
	for _, obj in ipairs(uiObjects) do pcall(function() obj.Visible = true end) end
end

refreshGui = function()
	if not guiVisible then return end
	for _, b in ipairs(buttons) do
		if b.id == "esp" then
			setText(b.label, state.enabled and "ESP  ON" or "ESP  OFF")
			if b.bg then pcall(function() b.bg.Color = state.enabled and BTN_ON or Color3.fromRGB(38, 20, 22) end) end
		elseif b.id == "mode" then setText(b.label, "MODE   " .. state.mode)
		elseif b.id == "names" then setText(b.label, "Names   " .. (state.names and "ON" or "OFF"))
		elseif b.id == "distance" then setText(b.label, "Distance   " .. (state.distance and "ON" or "OFF"))
		elseif b.id == "health" then setText(b.label, "Health   " .. (state.health and "ON" or "OFF"))
		elseif b.id == "aim" then
			setText(b.label, "AIMBOT   " .. (state.aimEnabled and "ON" or "OFF"))
			if b.bg then pcall(function() b.bg.Color = state.aimEnabled and Color3.fromRGB(120, 30, 34) or Color3.fromRGB(70, 20, 24) end) end
		elseif b.id == "enemy" then
			setText(b.label, "")
			if b.bg then pcall(function() b.bg.Color = enemyColor() end) end
		elseif b.id == "team" then
			setText(b.label, "")
			if b.bg then pcall(function() b.bg.Color = teamColor() end) end
		end
	end
	setText(opacityValue, tostring(state.opacity))
	setText(thickValue, tostring(state.boxThickness))
	setText(textValue, tostring(state.textSize))
	setText(fovValue, tostring(state.aimFov))
	for _, e in pairs(entries) do
		if e.box then pcall(function() e.box.Thickness = state.boxThickness end) end
		if e.name then pcall(function() e.name.Size = state.textSize end) end
		if e.dist then pcall(function() e.dist.Size = math.max(9, state.textSize - 1) end) end
	end
end
refreshGui()

local inputConn
local lastShift, lastRCtrl, lastRAlt = 0, 0, 0
inputConn = UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	local now = tick()
	if input.KeyCode == Enum.KeyCode.RightShift or input.KeyCode == Enum.KeyCode.LeftShift then
		if now - lastShift > 0.25 then lastShift = now; setGuiVisible(not guiVisible) end
		return
	end
	if input.KeyCode == Enum.KeyCode.RightControl then
		if now - lastRCtrl > 0.25 then lastRCtrl = now; toggleEnabled() end
		return
	end
	if input.KeyCode == Enum.KeyCode.RightAlt then
		if now - lastRAlt > 0.25 then
			lastRAlt = now
			state.aimEnabled = not state.aimEnabled
			refreshGui()
		end
		return
	end
	if not guiVisible then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	local p = input.Position
	if type(p) ~= "Vector3" then return end
	for _, b in ipairs(buttons) do
		if p.X >= b.x and p.X <= b.x + b.w and p.Y >= b.y and p.Y <= b.y + b.h then
			pcall(b.action)
			return
		end
	end
end)

-- Real-time ESP: follows player position every rendered frame.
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
	for _, obj in ipairs(uiObjects) do removeDraw(obj) end
	clearTable(uiObjects)
	clearTable(buttons)
	G._KokuganLite = nil
end
