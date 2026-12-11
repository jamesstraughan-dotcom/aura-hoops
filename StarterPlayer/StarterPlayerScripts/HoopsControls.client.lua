-- Aura Hoops: player controls (E or click = shoot, F = tackle)
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local Shoot = remotes:WaitForChild("Shoot")
local Tackle = remotes:WaitForChild("Tackle")
local Knocked = remotes:WaitForChild("Knocked")
local Scored = remotes:WaitForChild("Scored")
local Pass = remotes:WaitForChild("Pass")
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))

-- on-screen help and messages
local gui = Instance.new("ScreenGui")
gui.Name = "HoopsHUD"
gui.ResetOnSpawn = false

local help = Instance.new("TextLabel")
help.Size = UDim2.new(0, 660, 0, 34)
help.Position = UDim2.new(0.5, -330, 1, -50)
help.BackgroundColor3 = Color3.new(0, 0, 0)
help.BackgroundTransparency = 0.4
help.TextColor3 = Color3.new(1, 1, 1)
help.TextScaled = true
help.Font = Enum.Font.GothamBold
help.Text = "HOLD E: Shoot (green!)  |  E at the rim: DUNK  |  R: Crossover  |  Q: Pass  |  F: Tackle"
help.Parent = gui

local message = Instance.new("TextLabel")
message.Size = UDim2.new(0, 340, 0, 38)
message.Position = UDim2.new(0.5, -170, 0.22, 0)
message.BackgroundTransparency = 1
message.TextColor3 = Color3.fromRGB(255, 200, 40)
message.TextStrokeTransparency = 0
message.TextScaled = true
message.Font = Enum.Font.GothamBlack
message.Text = ""
message.Parent = gui

-- team score at the top of the screen
local scoreLabel = Instance.new("TextLabel")
scoreLabel.Size = UDim2.new(0, 360, 0, 40)
scoreLabel.Position = UDim2.new(0.5, -180, 0, 8)
scoreLabel.BackgroundColor3 = Color3.fromRGB(15, 10, 30)
scoreLabel.BackgroundTransparency = 0.2
scoreLabel.TextColor3 = Color3.new(1, 1, 1)
scoreLabel.TextScaled = true
scoreLabel.Font = Enum.Font.GothamBlack
scoreLabel.Parent = gui
Instance.new("UICorner", scoreLabel).CornerRadius = UDim.new(0, 8)
local teamScores = ReplicatedStorage:WaitForChild("TeamScores")
local function updateScore()
	local p, g = teamScores:FindFirstChild("Purple"), teamScores:FindFirstChild("Gold")
	scoreLabel.Text = string.format("PURPLE %d  -  %d GOLD", p and p.Value or 0, g and g.Value or 0)
end
for _, v in ipairs(teamScores:GetChildren()) do v.Changed:Connect(updateScore) end
teamScores.ChildAdded:Connect(function(v) v.Changed:Connect(updateScore) updateScore() end)
updateScore()

gui.Parent = player:WaitForChild("PlayerGui")

local function flash(text)
	message.Text = text
	task.delay(1.5, function()
		if message.Text == text then message.Text = "" end
	end)
end

local ball = workspace:WaitForChild("Basketball")
-- TACKLING: lunge at the ball carrier if they're in range (the red ring shows when they are)
local CollectionService = game:GetService("CollectionService")
local lastTackle = 0
local function ballCarrier()
	local name = ball:GetAttribute("Holder")
	if not name or name == player.Name then return nil end
	if player.Team and ball:GetAttribute("HolderTeam") == player.Team.Name then return nil end
	for _, a in ipairs(CollectionService:GetTagged("HoopsActor")) do
		if a.Name == name then return a end
	end
	return nil
end
local function tackleReady() return os.clock() - lastTackle >= Config.TACKLE_COOLDOWN end
local function tackle()
	if not tackleReady() then return end
	lastTackle = os.clock()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local target = ballCarrier()
	local tRoot = target and target:FindFirstChild("HumanoidRootPart")
	local offset = tRoot and (tRoot.Position - root.Position) * Vector3.new(1, 0, 1)
	if offset and offset.Magnitude <= Config.TACKLE_LUNGE_RANGE and offset.Magnitude > 0.1 then
		-- dive straight at them, then the tackle lands
		local dir = offset.Unit
		root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)
		root.AssemblyLinearVelocity = dir * math.clamp(offset.Magnitude * 6, 40, 75) + Vector3.new(0, 4, 0)
		task.delay(0.12, function() Tackle:FireServer() end)
	else
		root.AssemblyLinearVelocity = root.CFrame.LookVector * 45 + Vector3.new(0, 5, 0)
		Tackle:FireServer()
	end
end

-- red ring under the ball carrier when you're close enough to tackle
local ring = Instance.new("Part")
ring.Name = "TackleRing"
ring.Shape = Enum.PartType.Cylinder
ring.Size = Vector3.new(0.15, 6, 6)
ring.Anchored = true
ring.CanCollide = false
ring.CanQuery = false
ring.CanTouch = false
ring.Material = Enum.Material.Neon
ring.Transparency = 1
ring.Parent = workspace
game:GetService("RunService").RenderStepped:Connect(function()
	local target = ballCarrier()
	local tRoot = target and target:FindFirstChild("HumanoidRootPart")
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if tRoot and myRoot and not player:GetAttribute("InMenu") then
		local d = ((tRoot.Position - myRoot.Position) * Vector3.new(1, 0, 1)).Magnitude
		if d <= Config.TACKLE_LUNGE_RANGE then
			ring.Transparency = 0.25
			ring.Color = tackleReady() and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(120, 120, 130)
			local hum = target:FindFirstChildOfClass("Humanoid")
			local floorY = tRoot.Position.Y - (hum and hum.HipHeight or 2) - tRoot.Size.Y / 2 + 0.1
			ring.CFrame = CFrame.new(tRoot.Position.X, floorY, tRoot.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
			return
		end
	end
	ring.Transparency = 1
end)

-- SHOT METER: hold to fill the bar, let go in the green
local METER_TIME = 0.7       -- must match BallServer
local GREEN_CENTER = 0.9
local function greenHalfWidth(distance)
	-- close shots get a big green window, long shots a tiny one
	if distance <= 10 then return 0.06 end
	if distance <= 25 then return 0.06 - (distance - 10) / 15 * 0.03 end
	return math.max(0.01, 0.03 - (distance - 25) * 0.001)
end

local meter = Instance.new("Frame")
meter.Name = "ShotMeter"
meter.Size = UDim2.new(0, 22, 0, 170)
meter.Position = UDim2.new(0.5, 70, 0.5, -110)
meter.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
meter.BorderSizePixel = 0
meter.Visible = false
meter.Parent = gui
Instance.new("UICorner", meter).CornerRadius = UDim.new(0, 6)
local stroke = Instance.new("UIStroke", meter)
stroke.Color = Color3.new(1, 1, 1)
stroke.Thickness = 2

local greenZone = Instance.new("Frame")
greenZone.BackgroundColor3 = Color3.fromRGB(40, 230, 80)
greenZone.BorderSizePixel = 0
greenZone.AnchorPoint = Vector2.new(0, 0.5)
greenZone.ZIndex = 2
greenZone.Parent = meter

local fill = Instance.new("Frame")
fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
fill.BackgroundTransparency = 0.25
fill.BorderSizePixel = 0
fill.AnchorPoint = Vector2.new(0, 1)
fill.Position = UDim2.new(0, 0, 1, 0)
fill.Size = UDim2.new(1, 0, 0, 0)
fill.ZIndex = 3
fill.Parent = meter

local ball = workspace:WaitForChild("Basketball")
local charging = false
local chargeStart = 0
local savedSpeed = 16

local function distanceToHoop()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return 20 end
	local teamHoop = ({Purple = "HoopSouth", Gold = "HoopNorth"})[player.Team and player.Team.Name or ""]
	if teamHoop then
		local rim = workspace.AuraHoopsCourt.Hoops[teamHoop].RimCenter.Position
		return ((rim - root.Position) * Vector3.new(1, 0, 1)).Magnitude
	end
	local best, bestDot = 20, -math.huge
	for _, hoop in ipairs(workspace.AuraHoopsCourt.Hoops:GetChildren()) do
		local flat = (hoop.RimCenter.Position - root.Position) * Vector3.new(1, 0, 1)
		local dot = root.CFrame.LookVector:Dot(flat.Unit)
		if dot > bestDot then best, bestDot = flat.Magnitude, dot end
	end
	return best
end

local function startShot()
	if charging or ball:GetAttribute("Holder") ~= player.Name then return end
	-- close to the hoop: dunk it (no meter)
	if distanceToHoop() <= Config.DUNK_RANGE then
		Shoot:FireServer("start")
		return
	end
	charging = true
	chargeStart = os.clock()
	local half = greenHalfWidth(distanceToHoop()) * Config.Effects.greenMultiplier(Config.perk(player.Character, "Accuracy"))
	greenZone.Position = UDim2.new(0, 0, 1 - GREEN_CENTER, 0)
	greenZone.Size = UDim2.new(1, 0, half * 2, 0)
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	meter.Visible = true
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		savedSpeed = humanoid.WalkSpeed
		humanoid.WalkSpeed = 0
		humanoid.Jump = true -- jump shot
	end
	Shoot:FireServer("start")
end

local function releaseShot()
	if not charging then return end
	charging = false
	Shoot:FireServer("release")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then humanoid.WalkSpeed = savedSpeed end
	task.delay(0.8, function()
		if not charging then meter.Visible = false end
	end)
end

game:GetService("RunService").RenderStepped:Connect(function()
	if charging then
		if ball:GetAttribute("Holder") ~= player.Name then
			-- lost the ball (tackled) while shooting
			charging = false
			meter.Visible = false
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid then humanoid.WalkSpeed = savedSpeed end
			return
		end
		local t = math.min((os.clock() - chargeStart) / METER_TIME, 1)
		fill.Size = UDim2.new(1, 0, t, 0)
	end
end)

-- CROSSOVER: quick side-step, alternating left and right
local crossSide = 1
local crossReady = 0
local CrossoverRemote = remotes:WaitForChild("Crossover")
local function crossover()
	if charging or ball:GetAttribute("Holder") ~= player.Name or os.clock() < crossReady then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	crossReady = os.clock() + Config.CROSSOVER_COOLDOWN
	crossSide = -crossSide
	root.AssemblyLinearVelocity = root.CFrame.RightVector * crossSide * 55 + root.CFrame.LookVector * 12
	CrossoverRemote:FireServer()
end

local function isShootInput(input)
	return input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if isShootInput(input) then
		startShot()
	elseif input.KeyCode == Enum.KeyCode.F then
		tackle()
	elseif input.KeyCode == Enum.KeyCode.Q then
		Pass:FireServer()
	elseif input.KeyCode == Enum.KeyCode.R then
		crossover()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if isShootInput(input) then releaseShot() end
end)

remotes:WaitForChild("ShotResult").OnClientEvent:Connect(function(grade, timing, half)
	fill.Size = UDim2.new(1, 0, math.min(timing, 1), 0)
	if grade == "GREEN!" or grade == "DUNK!" then
		fill.BackgroundColor3 = Color3.fromRGB(40, 230, 80)
		message.TextColor3 = Color3.fromRGB(40, 230, 80)
	else
		fill.BackgroundColor3 = Color3.fromRGB(255, 90, 60)
		message.TextColor3 = Color3.fromRGB(255, 200, 40)
	end
	flash(grade)
end)

Knocked.OnClientEvent:Connect(function(push, duration)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then return end
	flash("You got tackled!")
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = push * 30 + Vector3.new(0, 15, 0)
	root.AssemblyAngularVelocity = Vector3.new(push.Z, 0, -push.X) * 8
	task.delay(duration or 1.5, function()
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)
end)

Scored.OnClientEvent:Connect(function(name, points)
	flash(name .. " scored " .. points .. "!")
end)
