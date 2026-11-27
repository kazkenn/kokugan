-- Kokugan Lite - ultra minimal universal ESP for Xeno.
-- No menu, no config files, no HTTP, no external API. RightShift toggles.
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

local BOX_COLOR = Color3.fromRGB(230, 60, 60)
local NAME_COLOR = Color3.fromRGB(255, 150, 150)
local DIST_COLOR = Color3.fromRGB(210, 120, 120)
local HEALTH_COLOR = Color3.fromRGB(90, 220, 140)
local LOW_HEALTH_COLOR = Color3.fromRGB(255, 70, 70)
local MAX_DISTANCE = 0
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

local enabled = true
local entries = {}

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
	e.box = newDraw("Square")
	if e.box then
		pcall(function()
			e.box.Thickness = 1
			e.box.Filled = false
			e.box.Transparency = 0.06
			e.box.Visible = false
		end)
	end
	e.name = newDraw("Text")
	if e.name then
		pcall(function()
			e.name.Size = 12
			e.name.Transparency = 0.12
			e.name.Visible = false
		end)
	end
	e.dist = newDraw("Text")
	if e.dist then
		pcall(function()
			e.dist.Size = 11
			e.dist.Transparency = 0.22
			e.dist.Visible = false
		end)
	end
	e.back = newDraw("Square")
	if e.back then
		pcall(function()
			e.back.Filled = true
			e.back.Transparency = 0.68
			e.back.Visible = false
		end)
	end
	e.bar = newDraw("Square")
	if e.bar then
		pcall(function()
			e.bar.Filled = true
			e.bar.Transparency = 0.04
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
	if not enabled then return end
	local cam = workspace.CurrentCamera
	if not cam then return end

	local myChar = lp and lp.Character or nil
	local myHumanoid = myChar and myChar:FindFirstChildOfClass("Humanoid") or nil
	local myRoot = rootOf(myChar, myHumanoid)
	local alive = {}

	for _, player in Players:GetPlayers() do
		if player ~= lp then
			local char = player.Character
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if char and humanoid and humanoid.Health > 0 then
				alive[player] = true
				local root = rootOf(char, humanoid)
				if root then
					local e = getEntry(player)
					local center, minX, minY, maxX, maxY = getBounds(cam, root, char:FindFirstChild("Head"))
					if not center then
						hideEntry(e)
					else
						local distance = myRoot and (myRoot.Position - root.Position).Magnitude or 0
						if MAX_DISTANCE > 0 and distance > MAX_DISTANCE then
							hideEntry(e)
						else
							local width = math.max(2, maxX - minX)
							local height = math.max(2, maxY - minY)
							local hp = humanoid.MaxHealth > 0 and math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1) or 0

							if e.box then
								e.box.Visible = true
								e.box.Position = Vector2.new(minX, minY)
								e.box.Size = Vector2.new(width, height)
								e.box.Color = BOX_COLOR
							end
							if e.name then
								e.name.Visible = true
								e.name.Position = Vector2.new(minX, math.max(0, minY - 15))
								e.name.Color = NAME_COLOR
								setText(e.name, player.DisplayName ~= "" and player.DisplayName or player.Name)
							end
							if e.dist then
								e.dist.Visible = true
								e.dist.Position = Vector2.new(maxX - 52, math.max(0, minY - 15))
								e.dist.Color = DIST_COLOR
								setText(e.dist, math.floor(distance + 0.5) .. "m")
							end
							if e.back then
								e.back.Visible = true
								e.back.Position = Vector2.new(minX, math.max(0, minY - 3))
								e.back.Size = Vector2.new(width, 2)
							end
							if e.bar then
								e.bar.Visible = true
								e.bar.Position = Vector2.new(minX, math.max(0, minY - 3))
								e.bar.Size = Vector2.new(math.max(1, width * hp), 2)
								e.bar.Color = hp < 0.35 and LOW_HEALTH_COLOR or HEALTH_COLOR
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

UIS.InputBegan:Connect(function(input, chatting)
	if chatting then return end
	if input.KeyCode == Enum.KeyCode.RightShift or input.KeyCode == Enum.KeyCode.RightControl then
		enabled = not enabled
		if not enabled then
			for _, e in pairs(entries) do hideEntry(e) end
		end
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
