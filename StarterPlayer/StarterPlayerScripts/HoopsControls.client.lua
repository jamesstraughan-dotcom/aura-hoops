-- Aura Hoops: player controls for keyboard, phone (on-screen buttons) and controller.
--   Shoot / Block: HOLD E or left click | phone: SHOOT button | controller: RT
--   Pass: Q | PASS button | X      Steal: F | STEAL button | B      Crossover: R | MOVE button | Y
-- Also: the shot meter, "your hoop" arrow, pass target ring, match intro and camera.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local Shoot = remotes:WaitForChild("Shoot")
local Tackle = remotes:WaitForChild("Tackle")
local Knocked = remotes:WaitForChild("Knocked")
local Scored = remotes:WaitForChild("Scored")
local Pass = remotes:WaitForChild("Pass")
local Block = remotes:WaitForChild("Block", 30)
local GameFx = remotes:WaitForChild("GameFx")
local CrossoverRemote = remotes:WaitForChild("Crossover")
local MoveRemote = remotes:WaitForChild("Move", 30)
local TauntRemote = remotes:WaitForChild("Taunt", 30)
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))

local PURPLE = Color3.fromRGB(150, 60, 230)
local GOLD = Color3.fromRGB(255, 200, 40)
local TEAM_COLOR = {Purple = Color3.fromRGB(170, 90, 255), Gold = GOLD}
local TEAM_HOOP = {Purple = "HoopSouth", Gold = "HoopNorth"}

------------------------------------------------------------------
-- ON-SCREEN HUD
------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "HoopsHUD"
gui.ResetOnSpawn = false

local HELP_KEYS = "HOLD E/CLICK: Shoot  |  E at rim: Dunk  |  E on D: Block  |  Q: Pass  |  R: Crossover  |  T: Step-back  |  G: Spin  |  F: Steal  |  V: Aura  |  SHIFT: Sprint"
local HELP_PAD = "RT: Shoot / Block  |  X: Pass  |  Y: Crossover  |  LB: Step-back  |  RB: Spin  |  B: Steal  |  D-pad DOWN: Aura  |  LT: Sprint"
local help = Instance.new("TextLabel")
help.Size = UDim2.new(0, 900, 0, 30)
help.AnchorPoint = Vector2.new(0.5, 1)
help.Position = UDim2.new(0.5, 0, 1, -16)
help.BackgroundColor3 = Color3.new(0, 0, 0)
help.BackgroundTransparency = 0.4
help.TextColor3 = Color3.new(1, 1, 1)
help.TextScaled = true
help.Font = Enum.Font.GothamBold
help.Text = HELP_KEYS
help.Parent = gui
Instance.new("UICorner", help).CornerRadius = UDim.new(0, 6)
Config.fitToScreen(help, 920, 30, 20)

local message = Instance.new("TextLabel")
message.Size = UDim2.new(0, 240, 0, 28)
message.Position = UDim2.new(0.5, -120, 0.22, 0)
message.BackgroundTransparency = 1
message.TextColor3 = GOLD
message.TextStrokeTransparency = 0
message.TextScaled = true
message.Font = Enum.Font.GothamBlack
message.Text = ""
message.Parent = gui

-- team score at the top of the screen ("PRACTICE" when you're shooting around alone)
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
	if ReplicatedStorage:GetAttribute("Practice") then
		scoreLabel.Text = "PRACTICE (no XP)"
		return
	end
	local p, g = teamScores:FindFirstChild("Purple"), teamScores:FindFirstChild("Gold")
	scoreLabel.Text = string.format("PURPLE %d  -  %d GOLD", p and p.Value or 0, g and g.Value or 0)
end
for _, v in ipairs(teamScores:GetChildren()) do v.Changed:Connect(updateScore) end
teamScores.ChildAdded:Connect(function(v) v.Changed:Connect(updateScore) updateScore() end)
ReplicatedStorage:GetAttributeChangedSignal("Practice"):Connect(updateScore)
updateScore()

gui.Parent = player:WaitForChild("PlayerGui")

local flashId = 0
local function flash(text, color)
	flashId += 1
	local myId = flashId
	message.Text = text
	message.TextColor3 = color or GOLD
	task.delay(1.5, function()
		if flashId == myId then message.Text = "" end
	end)
end

local ball = workspace:WaitForChild("Basketball")
local hoops = workspace:WaitForChild("AuraHoopsCourt"):WaitForChild("Hoops")
local function onCourt()
	return player:GetAttribute("InMenu") ~= true and player.Team ~= nil
end
local function myRoot()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function myHumanoid()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function iHaveBall() return ball:GetAttribute("Holder") == player.Name end

------------------------------------------------------------------
-- TACKLING: lunge at the ball carrier if they're in range (the red ring shows when they are)
------------------------------------------------------------------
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
local function tackleCooldown()
	return math.max(0.6, Config.TACKLE_COOLDOWN - Config.Effects.tackleCooldown(Config.perk(player.Character, "Tackling")) * 0.5)
end
local function tackleReady() return os.clock() - lastTackle >= tackleCooldown() end
local function tackle()
	if not onCourt() or not tackleReady() then return end
	local root = myRoot()
	if not root then return end
	lastTackle = os.clock()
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

local function makeRing(name)
	local ring = Instance.new("Part")
	ring.Name = name
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.15, 6, 6)
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Transparency = 1
	ring.Parent = workspace
	return ring
end
local function ringUnder(ring, model)
	local root = model:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	local floorY = root.Position.Y - (hum and hum.HipHeight or 2) - root.Size.Y / 2 + 0.1
	ring.CFrame = CFrame.new(root.Position.X, floorY, root.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
end
local tackleRingPart = makeRing("TackleRing")
local passRingPart = makeRing("PassRing")
passRingPart.Color = Color3.fromRGB(60, 200, 255)
passRingPart.Size = Vector3.new(0.15, 5, 5)

-- who would a pass go to right now? (same rule as the server, so the blue ring is honest)
local function passTarget()
	local character = player.Character
	local root = myRoot()
	if not root or not player.Team then return nil end
	local best, bestScore = nil, -math.huge
	local range = 70 + Config.Effects.passRange(Config.perk(character, "Passing"))
	for _, other in ipairs(CollectionService:GetTagged("HoopsActor")) do
		if other ~= character and other:GetAttribute("Team") == player.Team.Name and not other:GetAttribute("Knocked") then
			local r = other:FindFirstChild("HumanoidRootPart")
			if r then
				local offset = (r.Position - root.Position) * Vector3.new(1, 0, 1)
				local d = offset.Magnitude
				if d > 3 and d < range then
					local score = root.CFrame.LookVector:Dot(offset.Unit) * 2 - d / 70
					if score > bestScore then best, bestScore = other, score end
				end
			end
		end
	end
	return best
end

------------------------------------------------------------------
-- YOUR HOOP: a bouncing arrow over the hoop your team attacks
------------------------------------------------------------------
local arrow = Instance.new("BillboardGui")
arrow.Name = "YourHoopArrow"
arrow.Size = UDim2.new(0, 120, 0, 56)
arrow.StudsOffset = Vector3.new(0, 4, 0)
arrow.AlwaysOnTop = true
arrow.LightInfluence = 0
arrow.Enabled = false
local arrowText = Instance.new("TextLabel")
arrowText.Size = UDim2.new(1, 0, 1, 0)
arrowText.BackgroundTransparency = 1
arrowText.Font = Enum.Font.GothamBlack
arrowText.TextScaled = true
arrowText.TextStrokeTransparency = 0
arrowText.Text = "YOUR HOOP\n▼"
arrowText.Parent = arrow
arrow.Parent = gui

local function attackHoop()
	local name = player.Team and TEAM_HOOP[player.Team.Name]
	local hoop = name and hoops:FindFirstChild(name)
	return hoop and hoop:FindFirstChild("RimCenter")
end
local arrowWanted = false
local function updateArrow()
	local rim = attackHoop()
	arrow.Adornee = rim
	arrowWanted = rim ~= nil and onCourt()
	arrow.Enabled = arrowWanted
	if player.Team then arrowText.TextColor3 = TEAM_COLOR[player.Team.Name] or Color3.new(1, 1, 1) end
end
-- hide the arrow when you're right under the hoop (it would be off the top of the screen)
-- or when it would sit behind the score bar at the top
RunService.RenderStepped:Connect(function()
	if not arrowWanted then return end
	local rim = arrow.Adornee
	local root = myRoot()
	local cam = workspace.CurrentCamera
	if not rim or not root or not cam then arrow.Enabled = false return end
	local near = ((rim.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude < 18
	local screen = cam:WorldToViewportPoint(rim.Position + Vector3.new(0, 4, 0))
	arrow.Enabled = not near and screen.Y > 120
end)
player:GetPropertyChangedSignal("Team"):Connect(updateArrow)
player:GetAttributeChangedSignal("InMenu"):Connect(updateArrow)
updateArrow()

-- point the camera from behind you towards the hoop you attack
local function faceAttack()
	local rim = attackHoop()
	local root = myRoot()
	if not rim or not root or not onCourt() then return end
	local flat = (rim.Position - root.Position) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 1 then return end
	local dir = flat.Unit
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.CFrame = CFrame.lookAt(root.Position - dir * 14 + Vector3.new(0, 7, 0), root.Position + dir * 10 + Vector3.new(0, 2, 0))
end

------------------------------------------------------------------
-- MATCH INTRO: countdown, which team you're on, which way to attack
------------------------------------------------------------------
local intro = Instance.new("Frame")
intro.Size = UDim2.new(0, 700, 0, 170)
intro.AnchorPoint = Vector2.new(0.5, 0.5)
intro.Position = UDim2.new(0.5, 0, 0.38, 0)
intro.BackgroundTransparency = 1
intro.Visible = false
intro.Parent = gui
Config.fitToScreen(intro, 720, 180)
local introBig = Instance.new("TextLabel")
introBig.Size = UDim2.new(1, 0, 0, 100)
introBig.BackgroundTransparency = 1
introBig.Font = Enum.Font.GothamBlack
introBig.TextScaled = true
introBig.TextColor3 = Color3.new(1, 1, 1)
introBig.TextStrokeTransparency = 0
introBig.Parent = intro
local introSub = Instance.new("TextLabel")
introSub.Size = UDim2.new(1, 0, 0, 40)
introSub.Position = UDim2.new(0, 0, 0, 110)
introSub.BackgroundTransparency = 1
introSub.Font = Enum.Font.GothamBold
introSub.TextScaled = true
introSub.TextColor3 = GOLD
introSub.TextStrokeTransparency = 0
introSub.Parent = intro
local introId = 0
local function showIntro(big, sub, color, seconds)
	introId += 1
	local id = introId
	introBig.Text = big
	introBig.TextColor3 = color or Color3.new(1, 1, 1)
	introSub.Text = sub or ""
	intro.Visible = true
	local s = introBig:FindFirstChild("Pop") or Instance.new("UIScale")
	s.Name = "Pop"
	s.Parent = introBig
	s.Scale = 1.4
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	task.delay(seconds or 1.5, function() if id == introId then intro.Visible = false end end)
end
local function teamLine()
	if not player.Team then return "" end
	return "You're " .. string.upper(player.Team.Name) .. ": score in the hoop with the ▼ arrow"
end
local function onMatchState()
	local state = ReplicatedStorage:GetAttribute("MatchState") or ""
	if not onCourt() then return end
	local n = state:match("^Countdown (%d)")
	if n then
		if n == "3" then faceAttack() end
		showIntro(n, teamLine(), TEAM_COLOR[player.Team and player.Team.Name or ""] , 1.1)
	elseif state == "Playing" and ReplicatedStorage:GetAttribute("MatchMode") ~= "Free Play" then
		showIntro("TIP-OFF!", teamLine(), GOLD, 1.6)
	elseif state == "Overtime" then
		showIntro("OVERTIME", "Next basket wins!", GOLD, 2)
	end
end
ReplicatedStorage:GetAttributeChangedSignal("MatchState"):Connect(onMatchState)
-- walking onto the court (Free Play): say what's going on and face the right way
player:GetAttributeChangedSignal("InMenu"):Connect(function()
	if player:GetAttribute("InMenu") then return end
	task.wait(0.4)
	faceAttack()
	if ReplicatedStorage:GetAttribute("MatchMode") == "Free Play" then
		if ReplicatedStorage:GetAttribute("Practice") then
			showIntro("FREE PLAY", "Practice! Shoot around. Play a match to earn XP and cash.", GOLD, 3)
		else
			showIntro("FREE PLAY", teamLine(), GOLD, 3)
		end
	end
end)

------------------------------------------------------------------
-- SHOT METER: hold to fill the bar, let go in the green (timed here, on your device)
------------------------------------------------------------------
local METER_TIME = Config.METER_TIME
local GREEN_CENTER = Config.GREEN_CENTER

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

local charging = false
local chargeStart = 0
local savedSpeed = 16

local function distanceToHoop()
	local root = myRoot()
	if not root then return 20 end
	local rim = attackHoop()
	if rim then return ((rim.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude end
	local best, bestDot = 20, -math.huge
	for _, hoop in ipairs(hoops:GetChildren()) do
		local flat = (hoop.RimCenter.Position - root.Position) * Vector3.new(1, 0, 1)
		local dot = root.CFrame.LookVector:Dot(flat.Unit)
		if dot > bestDot then best, bestDot = flat.Magnitude, dot end
	end
	return best
end

local lastBlock = 0
local function tryBlock()
	if not onCourt() or os.clock() - lastBlock < Config.BLOCK_COOLDOWN then return end
	lastBlock = os.clock()
	local hum = myHumanoid()
	if hum and hum.FloorMaterial ~= Enum.Material.Air then hum.Jump = true end
	if Block then Block:FireServer() end
end

local function startShot()
	if charging then return end
	if not iHaveBall() then
		tryBlock() -- on defence the same button jumps to block
		return
	end
	-- close to the hoop: dunk it (no meter). We tell the server what we showed so it matches.
	if distanceToHoop() <= Config.dunkRange(player.Character) then
		Shoot:FireServer("start", "dunk")
		return
	end
	charging = true
	chargeStart = os.clock()
	local level = player:GetAttribute("Level") or 1
	local half = Config.greenHalfWidth(distanceToHoop()) * Config.Effects.greenMultiplier(Config.perk(player.Character, "Accuracy")) * Config.rookieAssist(level) * Config.abilityGreen(player.Character)
	greenZone.Position = UDim2.new(0, 0, 1 - GREEN_CENTER, 0)
	greenZone.Size = UDim2.new(1, 0, half * 2, 0)
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	meter.Visible = true
	local humanoid = myHumanoid()
	if humanoid then
		savedSpeed = humanoid.WalkSpeed > 0 and humanoid.WalkSpeed or 16
		humanoid.WalkSpeed = 0
		humanoid.Jump = true -- jump shot
	end
	Shoot:FireServer("start", "shot")
end

local function releaseShot()
	if not charging then return end
	charging = false
	Shoot:FireServer("release", os.clock() - chargeStart)
	local humanoid = myHumanoid()
	if humanoid then humanoid.WalkSpeed = savedSpeed end
	task.delay(0.8, function()
		if not charging then meter.Visible = false end
	end)
end

RunService.RenderStepped:Connect(function()
	-- shot meter
	if charging then
		if not iHaveBall() then
			-- lost the ball (stolen or blocked) while shooting
			charging = false
			meter.Visible = false
			local humanoid = myHumanoid()
			if humanoid then humanoid.WalkSpeed = savedSpeed end
		else
			local elapsed = os.clock() - chargeStart
			fill.Size = UDim2.new(1, 0, math.min(elapsed / METER_TIME, 1), 0)
			-- the server shoots for you if you hold far too long; match it here
			if elapsed > METER_TIME * 1.6 then releaseShot() end
		end
	end
	-- red ring under the ball carrier when you're close enough to tackle
	local target = ballCarrier()
	local tRoot = target and target:FindFirstChild("HumanoidRootPart")
	local root = myRoot()
	tackleRingPart.Transparency = 1
	if tRoot and root and onCourt() then
		local d = ((tRoot.Position - root.Position) * Vector3.new(1, 0, 1)).Magnitude
		if d <= Config.TACKLE_LUNGE_RANGE then
			tackleRingPart.Transparency = 0.25
			tackleRingPart.Color = tackleReady() and Color3.fromRGB(255, 50, 50) or Color3.fromRGB(120, 120, 130)
			ringUnder(tackleRingPart, target)
		end
	end
	-- blue ring under the teammate your pass would go to
	passRingPart.Transparency = 1
	if iHaveBall() and onCourt() and not charging then
		local mate = passTarget()
		if mate and mate:FindFirstChild("HumanoidRootPart") then
			passRingPart.Transparency = 0.3
			ringUnder(passRingPart, mate)
		end
	end
end)

------------------------------------------------------------------
-- PASS + CROSSOVER
------------------------------------------------------------------
local function doPass()
	if not onCourt() or not iHaveBall() or charging then return end
	if not passTarget() then
		flash("No open teammate to pass to", Color3.fromRGB(255, 120, 90))
		return
	end
	Pass:FireServer()
end

local function spendStamina(amount, what)
	-- moves cost stamina (the bar under the help text)
	local useStamina = player:FindFirstChild("UseStamina")
	if useStamina and not useStamina:Invoke(amount) then
		flash("Too tired to " .. what .. "!", Color3.fromRGB(255, 120, 90))
		return false
	end
	return true
end

local crossSide = 1
local crossReady = 0
local function crossover()
	if charging or not iHaveBall() or os.clock() < crossReady then return end
	local root = myRoot()
	if not root then return end
	if not spendStamina(Config.CROSSOVER_STAMINA, "cross") then return end
	crossReady = os.clock() + Config.CROSSOVER_COOLDOWN
	crossSide = -crossSide
	if distanceToHoop() <= Config.EURO_RANGE then
		-- EURO STEP near the rim: one step left, one step right, towards the hoop
		local rim = attackHoop()
		local toRim = rim and ((rim.Position - root.Position) * Vector3.new(1, 0, 1)) or root.CFrame.LookVector
		toRim = toRim.Magnitude > 0.1 and toRim.Unit or root.CFrame.LookVector
		local side = Vector3.new(-toRim.Z, 0, toRim.X)
		root.AssemblyLinearVelocity = side * crossSide * 40 + toRim * 22
		task.delay(0.18, function()
			local r = myRoot()
			if r then r.AssemblyLinearVelocity = -side * crossSide * 40 + toRim * 26 end
		end)
	else
		root.AssemblyLinearVelocity = root.CFrame.RightVector * crossSide * 55 + root.CFrame.LookVector * 12
	end
	CrossoverRemote:FireServer()
end

local moveReady = 0
local function stepBack()
	if charging or not iHaveBall() or not MoveRemote then return end
	if os.clock() < moveReady then
		-- step back and spin share one recharge: say so instead of silently doing nothing
		flash(string.format("Move recharging... %.1fs", moveReady - os.clock()), Color3.fromRGB(190, 180, 215))
		return
	end
	local root = myRoot()
	if not root or not spendStamina(Config.MOVE_STAMINA, "step back") then return end
	moveReady = os.clock() + Config.MOVE_COOLDOWN
	local rim = attackHoop()
	local away = rim and ((root.Position - rim.Position) * Vector3.new(1, 0, 1)) or -root.CFrame.LookVector
	away = away.Magnitude > 0.1 and away.Unit or -root.CFrame.LookVector
	root.AssemblyLinearVelocity = away * 40 + Vector3.new(0, 8, 0)
	MoveRemote:FireServer("stepback")
	flash("STEP-BACK: shoot now!", Color3.fromRGB(80, 210, 255))
end

local function spinMove()
	if charging or not iHaveBall() or not MoveRemote then return end
	if os.clock() < moveReady then
		-- step back and spin share one recharge: say so instead of silently doing nothing
		flash(string.format("Move recharging... %.1fs", moveReady - os.clock()), Color3.fromRGB(190, 180, 215))
		return
	end
	local root = myRoot()
	local hum = myHumanoid()
	if not root or not hum or not spendStamina(Config.MOVE_STAMINA, "spin") then return end
	moveReady = os.clock() + Config.MOVE_COOLDOWN
	local rim = attackHoop()
	local toRim = rim and ((rim.Position - root.Position) * Vector3.new(1, 0, 1)) or root.CFrame.LookVector
	toRim = toRim.Magnitude > 0.1 and toRim.Unit or root.CFrame.LookVector
	MoveRemote:FireServer("spin")
	hum.AutoRotate = false
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local r = myRoot()
		local a = (os.clock() - t0) / 0.35
		if not r or a >= 1 then
			conn:Disconnect()
			if r then r.CFrame = CFrame.lookAt(r.Position, r.Position + toRim) end
			hum.AutoRotate = true
			return
		end
		r.CFrame = CFrame.new(r.Position) * CFrame.fromAxisAngle(Vector3.yAxis, math.atan2(-toRim.X, -toRim.Z) + a * math.pi * 2)
		r.AssemblyLinearVelocity = toRim * 34 + Vector3.new(0, r.AssemblyLinearVelocity.Y, 0)
	end)
end

-- TAUNTS: for a few seconds after you score, 1-4 (or the 🔥 button / D-pad up) shows off over your head
local lastMyScore = -100
local function taunt(index)
	if not TauntRemote or os.clock() - lastMyScore > Config.TAUNT_WINDOW then return end
	TauntRemote:FireServer(index or math.random(1, #Config.TAUNTS))
end

-- AURA ABILITY: V / AURA button / D-pad down
local function useAbility()
	local UseAbility = remotes:FindFirstChild("UseAbility") -- made by AbilityServer
	-- not onCourt(): a solo player in Free Play has no team but can still use it
	if player:GetAttribute("InMenu") == true or not UseAbility then return end
	UseAbility:FireServer()
end

------------------------------------------------------------------
-- KEYBOARD, MOUSE AND CONTROLLER
------------------------------------------------------------------
local SHOOT_KEYS = {[Enum.KeyCode.E] = true, [Enum.KeyCode.ButtonR2] = true}
local function isShootInput(input)
	return SHOOT_KEYS[input.KeyCode] or input.UserInputType == Enum.UserInputType.MouseButton1
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if isShootInput(input) then
		if onCourt() then startShot() end
	elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonB then
		tackle()
	elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonX then
		doPass()
	elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonY then
		crossover()
	elseif input.KeyCode == Enum.KeyCode.T or input.KeyCode == Enum.KeyCode.ButtonL1 then
		stepBack()
	elseif input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.ButtonR1 then
		spinMove()
	elseif input.KeyCode == Enum.KeyCode.DPadUp then
		taunt()
	elseif input.KeyCode == Enum.KeyCode.V or input.KeyCode == Enum.KeyCode.DPadDown then
		useAbility()
	else
		local n = ({[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4})[input.KeyCode]
		if n and os.clock() - lastMyScore <= Config.TAUNT_WINDOW then taunt(n) end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if isShootInput(input) then releaseShot() end
end)

------------------------------------------------------------------
-- PHONE / TABLET BUTTONS (bottom right, next to the jump button)
------------------------------------------------------------------
local touchGui = Instance.new("ScreenGui")
touchGui.Name = "HoopsTouch"
touchGui.ResetOnSpawn = false
touchGui.DisplayOrder = 5
touchGui.Enabled = false
touchGui.Parent = player:WaitForChild("PlayerGui")

local function touchButton(name, label, size, position, color)
	local b = Instance.new("TextButton")
	b.Name = name
	b.Size = UDim2.new(0, size, 0, size)
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = position
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.15
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Text = label
	b.Parent = touchGui
	Instance.new("UICorner", b).CornerRadius = UDim.new(1, 0)
	local st = Instance.new("UIStroke", b)
	st.Color = Color3.new(1, 1, 1)
	st.Thickness = 2
	st.Transparency = 0.3
	local pad = Instance.new("UIPadding", b)
	pad.PaddingLeft = UDim.new(0, 8) pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 8) pad.PaddingBottom = UDim.new(0, 8)
	return b
end
local shootB = touchButton("Shoot", "SHOOT", 100, UDim2.new(1, -200, 1, -24), Color3.fromRGB(40, 170, 80))
local passB = touchButton("Pass", "PASS", 68, UDim2.new(1, -312, 1, -30), Color3.fromRGB(40, 120, 220))
local stealB = touchButton("Steal", "STEAL", 68, UDim2.new(1, -206, 1, -136), Color3.fromRGB(210, 60, 60))
local moveB = touchButton("Move", "CROSS", 64, UDim2.new(1, -306, 1, -112), PURPLE)
local stepB = touchButton("StepBack", "STEP BACK", 56, UDim2.new(1, -384, 1, -96), Color3.fromRGB(40, 150, 200))
local spinB = touchButton("Spin", "SPIN", 56, UDim2.new(1, -290, 1, -186), Color3.fromRGB(200, 90, 200))
local tauntB = touchButton("Taunt", "🔥", 56, UDim2.new(1, -208, 1, -236), Color3.fromRGB(255, 120, 30))
local auraB = touchButton("Aura", "AURA", 60, UDim2.new(1, -300, 1, -256), Color3.fromRGB(255, 160, 30))

-- hold-to-shoot: track the finger that pressed SHOOT until it lifts (even if it slides off)
local shootInput = nil
shootB.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		if shootInput then return end
		shootInput = input
		startShot()
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if shootInput and input == shootInput then
		shootInput = nil
		releaseShot()
	end
end)
passB.Activated:Connect(doPass)
stealB.Activated:Connect(tackle)
moveB.Activated:Connect(crossover)
stepB.Activated:Connect(stepBack)
spinB.Activated:Connect(spinMove)
tauntB.Activated:Connect(function() taunt() end)
auraB.Activated:Connect(useAbility)

------------------------------------------------------------------
-- AURA ABILITY BADGE (bottom left): what you have on, and when it's ready
------------------------------------------------------------------
local auraBox = Instance.new("Frame")
auraBox.Size = UDim2.new(0, 190, 0, 46)
auraBox.Position = UDim2.new(0, 12, 0, 274) -- under the SHOP / PASS buttons
auraBox.BackgroundColor3 = Color3.fromRGB(15, 10, 30)
auraBox.BackgroundTransparency = 0.2
auraBox.Visible = false
auraBox.Parent = gui
Instance.new("UICorner", auraBox).CornerRadius = UDim.new(0, 8)
local auraStroke = Instance.new("UIStroke", auraBox)
auraStroke.Thickness = 2
local auraFill = Instance.new("Frame")
auraFill.BorderSizePixel = 0
auraFill.BackgroundTransparency = 0.55
auraFill.Size = UDim2.new(0, 0, 1, 0)
auraFill.Parent = auraBox
Instance.new("UICorner", auraFill).CornerRadius = UDim.new(0, 8)
local auraName = Instance.new("TextLabel")
auraName.BackgroundTransparency = 1
auraName.Size = UDim2.new(1, -12, 0, 22)
auraName.Position = UDim2.new(0, 6, 0, 3)
auraName.Font = Enum.Font.GothamBlack
auraName.TextScaled = true
auraName.TextXAlignment = Enum.TextXAlignment.Left
auraName.TextColor3 = Color3.new(1, 1, 1)
auraName.Parent = auraBox
local auraState = Instance.new("TextLabel")
auraState.BackgroundTransparency = 1
auraState.Size = UDim2.new(1, -12, 0, 16)
auraState.Position = UDim2.new(0, 6, 0, 26)
auraState.Font = Enum.Font.GothamBold
auraState.TextScaled = true
auraState.TextXAlignment = Enum.TextXAlignment.Left
auraState.Parent = auraBox
RunService.Heartbeat:Connect(function()
	local id = player:GetAttribute("Equipped_Ability")
	local item = id and Config.ITEM_BY_ID[id]
	local def = item and Config.ABILITIES[item.ability]
	local c = player.Character
	local show = def ~= nil and player:GetAttribute("InMenu") ~= true and c ~= nil
	auraBox.Visible = show
	auraB.Visible = show and touchGui.Enabled
	if not show then return end
	local t = workspace:GetServerTimeNow()
	local untilT = (c and c:GetAttribute("AuraAbility") == item.ability) and (c:GetAttribute("AuraUntil") or 0) or 0
	local readyAt = player:GetAttribute("AuraReadyAt") or 0
	auraStroke.Color = def.color
	auraFill.BackgroundColor3 = def.color
	auraName.Text = (item.icon or "") .. " " .. string.upper(def.name)
	local key = Config.isTouch() and "AURA" or (Config.isGamepad() and "D-pad DOWN" or "V")
	if Config.isRanked() and not Config.ABILITIES_IN_RANKED then
		auraState.Text = "Off in Ranked"
		auraState.TextColor3 = Color3.fromRGB(190, 180, 210)
		auraFill.Size = UDim2.new(0, 0, 1, 0)
	elseif untilT > t then
		auraState.Text = string.format("ACTIVE  %.1fs", untilT - t)
		auraState.TextColor3 = def.color
		auraFill.Size = UDim2.new((untilT - t) / def.duration, 0, 1, 0)
	elseif readyAt > t then
		auraState.Text = string.format("Recharging  %ds", math.ceil(readyAt - t))
		auraState.TextColor3 = Color3.fromRGB(190, 180, 210)
		auraFill.Size = UDim2.new(1 - (readyAt - t) / def.cooldown, 0, 1, 0)
	elseif def.needMakes and (c:GetAttribute("HeatMakes") or 0) < def.needMakes then
		local n = c:GetAttribute("HeatMakes") or 0
		auraState.Text = "Score to charge  " .. n .. "/" .. def.needMakes
		auraState.TextColor3 = Color3.fromRGB(190, 180, 210)
		auraFill.Size = UDim2.new(n / def.needMakes, 0, 1, 0)
	else
		auraState.Text = "READY!  Press " .. key
		auraState.TextColor3 = Color3.fromRGB(90, 230, 120)
		auraFill.Size = UDim2.new(1, 0, 1, 0)
	end
	auraB.BackgroundTransparency = auraState.TextColor3 == Color3.fromRGB(90, 230, 120) and 0.1 or 0.6
end)

-- the SHOOT button says what it will do
RunService.Heartbeat:Connect(function()
	if not touchGui.Enabled then return end
	if iHaveBall() then
		shootB.Text = distanceToHoop() <= Config.dunkRange(player.Character) and "DUNK" or "SHOOT"
		shootB.BackgroundColor3 = Color3.fromRGB(40, 170, 80)
	else
		shootB.Text = "BLOCK"
		shootB.BackgroundColor3 = Color3.fromRGB(230, 140, 30)
	end
	moveB.Visible = iHaveBall()
	moveB.Text = (iHaveBall() and distanceToHoop() <= Config.EURO_RANGE) and "EURO" or "CROSS"
	stepB.Visible = iHaveBall()
	spinB.Visible = iHaveBall()
	passB.Visible = iHaveBall()
	stealB.Visible = not iHaveBall()
	tauntB.Visible = os.clock() - lastMyScore <= Config.TAUNT_WINDOW
end)

-- show the right buttons and help for the device being used (it can change, e.g. plugging in a controller)
local function updateDevice()
	local touch = Config.isTouch()
	local pad = Config.isGamepad()
	touchGui.Enabled = touch and onCourt()
	help.Visible = not touch
	help.Text = pad and HELP_PAD or HELP_KEYS
end
pcall(function() UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateDevice) end)
UserInputService.LastInputTypeChanged:Connect(updateDevice)
player:GetAttributeChangedSignal("InMenu"):Connect(updateDevice)
player:GetPropertyChangedSignal("Team"):Connect(updateDevice)
updateDevice()

------------------------------------------------------------------
-- SERVER MESSAGES
------------------------------------------------------------------
remotes:WaitForChild("ShotResult").OnClientEvent:Connect(function(grade, timing, half)
	fill.Size = UDim2.new(1, 0, math.min(timing, 1), 0)
	if grade == "GREEN!" or grade == "DUNK!" then
		fill.BackgroundColor3 = Color3.fromRGB(40, 230, 80)
		flash(grade, Color3.fromRGB(40, 230, 80))
	else
		fill.BackgroundColor3 = Color3.fromRGB(255, 90, 60)
		flash(grade, GOLD)
	end
	if grade == "BLOCKED!" then meter.Visible = false end
end)

-- push: which way you fall; kind = "miss" when it was YOUR tackle that missed
local knockedUntil = 0
Knocked.OnClientEvent:Connect(function(push, duration, kind)
	local humanoid = myHumanoid()
	local root = myRoot()
	if not humanoid or not root then return end
	flash(kind == "miss" and "Missed the tackle!" or (kind == "ankles" and "Ankles broken!" or "You got tackled!"), Color3.fromRGB(255, 120, 90))
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = push * 30 + Vector3.new(0, 15, 0)
	root.AssemblyAngularVelocity = Vector3.new(push.Z, 0, -push.X) * 8
	knockedUntil = math.max(knockedUntil, os.clock() + (duration or 1.5))
	task.delay(duration or 1.5, function()
		-- a second knockdown while you're down keeps you down until IT ends
		if os.clock() < knockedUntil - 0.05 then return end
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end)
end)

Scored.OnClientEvent:Connect(function(name, points)
	flash(Config.displayNameOf(name) .. " scored " .. points .. "!")
	if name == player.Name then
		lastMyScore = os.clock()
		if not Config.isTouch() then
			task.delay(1.6, function()
				if os.clock() - lastMyScore < 2 then flash(Config.isGamepad() and "D-pad UP to taunt!" or "Press 1-4 to taunt!", GOLD) end
			end)
		end
	end
end)

GameFx.OnClientEvent:Connect(function(kind, data)
	if kind == "whistle" then
		-- restart after a basket: everyone was moved, so turn the camera towards your hoop
		task.wait(0.1)
		faceAttack()
	elseif kind == "toast" and data and data.text then
		flash(data.text, Color3.fromRGB(255, 120, 90))
	end
end)
