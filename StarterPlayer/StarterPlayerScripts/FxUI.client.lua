-- Aura Hoops: sounds, big moments (green, dunk, ankle breakers), daily reward popup,
-- daily challenges tracker and win streak badge.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local GameFx = remotes:WaitForChild("GameFx")
local ShotResult = remotes:WaitForChild("ShotResult")
local ball = workspace:WaitForChild("Basketball")

local GOLD = Color3.fromRGB(255, 200, 40)
local GREEN = Color3.fromRGB(60, 235, 100)
local PURPLE = Color3.fromRGB(150, 60, 230)
local PANEL = Color3.fromRGB(24, 18, 42)
local WHITE = Color3.new(1, 1, 1)
local SOFT = Color3.fromRGB(190, 180, 215)

------------------------------------------------------------------
-- SOUNDS (Audio API: AudioPlayer -> Wire -> AudioDeviceOutput)
------------------------------------------------------------------
local SOUND_IDS = {
	swish = 9113343148, dribble = 9113329573, rim = 81912260477958, crowd = 9119562843,
	cheer = 9120974378, whistle = 9118113825, buzzer = 9113085438, levelup = 85188102085028,
	dunk = 18527842111, swish2 = 86727361356764,
}
local soundFolder = Instance.new("Folder")
soundFolder.Name = "HoopsSounds"
soundFolder.Parent = SoundService
local output = Instance.new("AudioDeviceOutput")
output.Parent = soundFolder

local pools = {}
local function makePlayer(id)
	local a = Instance.new("AudioPlayer")
	a.Asset = "rbxassetid://" .. id
	a.Parent = soundFolder
	local w = Instance.new("Wire")
	w.SourceInstance = a
	w.TargetInstance = output
	w.Parent = a
	return a
end
for name, id in pairs(SOUND_IDS) do
	pools[name] = {makePlayer(id), makePlayer(id), makePlayer(id)}
	pools[name].i = 0
end
local function play(name, volume, speed)
	local pool = pools[name]
	if not pool then return end
	pool.i = pool.i % #pool + 1
	local a = pool[pool.i]
	a:Stop()
	a.TimePosition = 0
	a.Volume = volume or 1
	a.PlaybackSpeed = speed or 1
	a:Play()
end

-- arena crowd, always humming in the background
local crowdLoop = makePlayer(SOUND_IDS.crowd)
crowdLoop.Looping = true
crowdLoop.Volume = 0.18
crowdLoop:Play()

-- dribbling: a bounce every time the ball hits the floor near you
local lastBounce = 0
RunService.Heartbeat:Connect(function()
	local holderName = ball:GetAttribute("Holder")
	if not holderName then return end
	local cam = workspace.CurrentCamera
	local d = (ball.Position - cam.CFrame.Position).Magnitude
	if d > 70 then return end
	-- the ball is near the floor at the bottom of each bounce
	local floorish = ball.Position.Y < 1.6
	if floorish and os.clock() - lastBounce > 0.25 then
		lastBounce = os.clock()
		play("dribble", math.clamp(1 - d / 70, 0.1, 0.8), 0.95 + math.random() * 0.1)
	end
end)

------------------------------------------------------------------
-- SCREEN
------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "FxHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 30
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(o, r) local c = Instance.new("UICorner") c.CornerRadius = UDim.new(0, r or 8) c.Parent = o end
local function label(parent, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = WHITE
	for k, v in pairs(props) do t[k] = v end
	t.Parent = parent
	return t
end

-- edge glow flash
local flash = Instance.new("Frame")
flash.Size = UDim2.new(1, 0, 1, 0)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.Parent = gui
local flashStroke = Instance.new("UIStroke")
flashStroke.Thickness = 40
flashStroke.Transparency = 1
flashStroke.Color = GREEN
flashStroke.Parent = flash

local function edgeFlash(color)
	flashStroke.Color = color
	flashStroke.Transparency = 0.15
	TweenService:Create(flashStroke, TweenInfo.new(0.7, Enum.EasingStyle.Quad), {Transparency = 1}):Play()
end

-- big centre word ("GREEN!", "POSTERIZED!")
local big = label(gui, {Size = UDim2.new(0, 240, 0, 36), Position = UDim2.new(0.5, 0, 0.62, 0), AnchorPoint = Vector2.new(0.5, 0.5),
	Text = "", TextTransparency = 1, TextStrokeTransparency = 1, TextStrokeColor3 = Color3.new(0, 0, 0)})
local bigScale = Instance.new("UIScale")
bigScale.Parent = big
local bigId = 0
local function bigText(text, color, sub)
	bigId += 1
	local id = bigId
	big.Text = text
	big.TextColor3 = color
	big.TextTransparency = 0
	big.TextStrokeTransparency = 0
	big.Rotation = math.random(-6, 6)
	bigScale.Scale = 1.2
	TweenService:Create(bigScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	task.delay(1.3, function()
		if id ~= bigId then return end
		TweenService:Create(big, TweenInfo.new(0.4), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
	end)
end

-- feed of what happened (top centre, under the score)
local feed = Instance.new("Frame")
feed.Size = UDim2.new(0, 420, 0, 110)
feed.Position = UDim2.new(0, 15, 0, 390)
feed.BackgroundTransparency = 1
feed.Parent = gui
local feedLayout = Instance.new("UIListLayout")
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
feedLayout.Padding = UDim.new(0, 4)
feedLayout.Parent = feed
local feedN = 0
local function feedLine(text, color)
	feedN += 1
	local t = label(feed, {Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, Text = text, TextColor3 = color or WHITE, TextStrokeTransparency = 0.3, LayoutOrder = feedN})
	task.delay(3.5, function()
		TweenService:Create(t, TweenInfo.new(0.4), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		task.wait(0.45)
		t:Destroy()
	end)
end

-- camera shake
local shakeUntil, shakePower = 0, 0
local function shake(power, time)
	-- a weaker shake never cuts a stronger one short
	if os.clock() < shakeUntil and power < shakePower then return end
	shakePower = power
	shakeUntil = os.clock() + time
end
RunService:BindToRenderStep("HoopsShake", Enum.RenderPriority.Camera.Value + 1, function()
	if os.clock() < shakeUntil then
		local left = (shakeUntil - os.clock())
		local p = shakePower * math.min(1, left * 3)
		local cam = workspace.CurrentCamera
		cam.CFrame = cam.CFrame * CFrame.Angles(math.rad((math.random() - 0.5) * p), math.rad((math.random() - 0.5) * p), 0)
	end
end)

-- sparks at the rim
local function burst(pos, color, amount)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = pos
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color, WHITE)
	e.LightEmission = 1
	e.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0)})
	e.Lifetime = NumberRange.new(0.5, 1)
	e.Speed = NumberRange.new(10, 22)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -25, 0)
	e.Rate = 0
	e.Parent = p
	e:Emit(amount or 60)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 6
	light.Range = 18
	light.Parent = p
	TweenService:Create(light, TweenInfo.new(0.8), {Brightness = 0}):Play()
	Debris:AddItem(p, 1.5)
end

------------------------------------------------------------------
-- DUNK + SCORE EFFECTS (from the Baller Pass / shop). Made only on this screen, then cleaned up.
------------------------------------------------------------------
local RAINBOW = {Color3.fromRGB(255, 50, 50), Color3.fromRGB(255, 160, 30), Color3.fromRGB(255, 230, 40), Color3.fromRGB(60, 255, 100), Color3.fromRGB(60, 140, 255), Color3.fromRGB(180, 60, 255)}
local function fxPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	for k, v in pairs(props) do p[k] = v end
	p.Parent = workspace
	return p
end
local function colorsOf(item)
	if item.rainbow then return RAINBOW end
	return {item.a or WHITE, item.b or item.a or WHITE}
end
-- where the floor is under a point (for shockwaves)
local function floorUnder(pos)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {ball}
	for _, a in ipairs(game:GetService("CollectionService"):GetTagged("HoopsActor")) do table.insert(ignore, a) end
	params.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.new(0, -1.5, 0), Vector3.new(0, -40, 0), params)
	return hit and hit.Position or pos - Vector3.new(0, 10, 0)
end
local function ring(center, color, maxSize, time)
	local r = fxPart({Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 2, 2), Color = color, Transparency = 0.1,
		CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))})
	TweenService:Create(r, TweenInfo.new(time or 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{Size = Vector3.new(0.3, maxSize, maxSize), Transparency = 1}):Play()
	Debris:AddItem(r, (time or 0.6) + 0.1)
end
-- a firework: a rocket flies up, then pops into sparks
local function firework(from, color, height, delay)
	task.delay(delay or 0, function()
		local rocket = fxPart({Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), Color = color, Position = from})
		local a0 = Instance.new("Attachment", rocket)
		a0.Position = Vector3.new(0, 0.25, 0)
		local a1 = Instance.new("Attachment", rocket)
		a1.Position = Vector3.new(0, -0.25, 0)
		local tr = Instance.new("Trail")
		tr.Attachment0, tr.Attachment1 = a0, a1
		tr.Color = ColorSequence.new(color, WHITE)
		tr.LightEmission = 1
		tr.Lifetime = 0.35
		tr.FaceCamera = true
		tr.Parent = rocket
		local top = from + Vector3.new((math.random() - 0.5) * 10, height or 22, (math.random() - 0.5) * 10)
		local tw = TweenService:Create(rocket, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = top})
		tw:Play()
		tw.Completed:Wait()
		rocket.Transparency = 1
		burst(top, color, 80)
		play("rim", 0.5, 0.5 + math.random() * 0.2) -- a pop
		Debris:AddItem(rocket, 0.4)
	end)
end
local function confetti(pos, colors, amount)
	for i = 1, amount or 40 do
		local c = colors[i % #colors + 1]
		local bit = fxPart({Anchored = false, Size = Vector3.new(0.35, 0.05, 0.25), Color = c, Material = Enum.Material.SmoothPlastic,
			CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)})
		bit.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 30, 18 + math.random() * 20, (math.random() - 0.5) * 30)
		bit.AssemblyAngularVelocity = Vector3.new(math.random() * 20, math.random() * 20, math.random() * 20)
		Debris:AddItem(bit, 2.5)
	end
end
local function fireAt(pos, time)
	local p = fxPart({Transparency = 1, Size = Vector3.new(2, 1, 2), Position = pos})
	local f = Instance.new("Fire")
	f.Size = 8
	f.Heat = 15
	f.Parent = p
	task.delay(time or 1.2, function() f.Enabled = false end)
	Debris:AddItem(p, (time or 1.2) + 1.5)
end

local SCORE_FX = {}
function SCORE_FX.ScoreConfetti(pos, item)
	confetti(pos, {Color3.fromRGB(255, 90, 190), Color3.fromRGB(60, 200, 255), Color3.fromRGB(255, 230, 40), Color3.fromRGB(90, 230, 120)}, 45)
end
function SCORE_FX.ScoreFireworks(pos, item)
	local colors = colorsOf(item)
	for i = 1, 4 do firework(pos, colors[i % #colors + 1], 10 + math.random() * 4, (i - 1) * 0.18) end
end
function SCORE_FX.ScoreFlames(pos, item)
	fireAt(pos, 1.3)
	burst(pos, item.a, 50)
	ring(pos, item.b, 12, 0.5)
end
function SCORE_FX.ScoreCoins(pos, item)
	for i = 1, 26 do
		task.delay(i * 0.03, function()
			local coin = fxPart({Anchored = false, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 0.8, 0.8), Color = item.a, Material = Enum.Material.Neon,
				CFrame = CFrame.new(pos + Vector3.new((math.random() - 0.5) * 10, 9 + math.random() * 4, (math.random() - 0.5) * 10)) * CFrame.Angles(0, math.random() * 6, math.rad(90))})
			coin.AssemblyAngularVelocity = Vector3.new(0, 20, 0)
			Debris:AddItem(coin, 2)
		end)
	end
	burst(pos, item.b, 40)
end
function SCORE_FX.ScoreSupernova(pos, item)
	local nova = fxPart({Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), Color = WHITE, Position = pos, Transparency = 0})
	TweenService:Create(nova, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = Vector3.new(16, 16, 16), Transparency = 1}):Play()
	Debris:AddItem(nova, 0.6)
	ring(pos, RAINBOW[math.random(#RAINBOW)], 30, 0.7)
	for i = 1, 6 do firework(pos, RAINBOW[i], 11 + math.random() * 4, 0.1 + (i - 1) * 0.12) end
	confetti(pos, RAINBOW, 30)
	edgeFlash(WHITE)
end

local DUNK_FX = {}
function DUNK_FX.DunkShock(pos, item)
	local floor = floorUnder(pos)
	ring(floor + Vector3.new(0, 0.2, 0), item.a, 36, 0.7)
	task.delay(0.12, function() ring(floor + Vector3.new(0, 0.2, 0), item.b, 26, 0.6) end)
	shake(3, 0.35)
end
function DUNK_FX.DunkLightning(pos, item)
	-- a zig-zag bolt from the sky to the rim
	local points = {pos + Vector3.new(0, 40, 0)}
	for i = 1, 6 do
		local y = 40 - i * 6.6
		table.insert(points, pos + Vector3.new((math.random() - 0.5) * 6, math.max(0, y), (math.random() - 0.5) * 6))
	end
	points[#points] = pos
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local seg = fxPart({Size = Vector3.new(0.4, 0.4, (b - a).Magnitude), Color = item.a, CFrame = CFrame.lookAt((a + b) / 2, b)})
		TweenService:Create(seg, TweenInfo.new(0.45), {Transparency = 1}):Play()
		Debris:AddItem(seg, 0.5)
	end
	burst(pos, item.b, 70)
	edgeFlash(item.a)
	shake(3, 0.4)
end
function DUNK_FX.DunkMeteor(pos, item)
	local meteor = fxPart({Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Color = item.a, Position = pos + Vector3.new(12, 35, 0)})
	local f = Instance.new("Fire")
	f.Size = 10
	f.Parent = meteor
	local tw = TweenService:Create(meteor, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Position = pos})
	tw:Play()
	tw.Completed:Connect(function()
		meteor:Destroy()
		burst(pos, item.b, 100)
		fireAt(pos, 1)
		ring(floorUnder(pos) + Vector3.new(0, 0.2, 0), item.a, 30, 0.6)
		shake(4, 0.45)
	end)
end
function DUNK_FX.DunkGalaxy(pos, item)
	local hole = fxPart({Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5), Color = Color3.new(0, 0, 0), Material = Enum.Material.SmoothPlastic, Position = pos})
	local glowRing = fxPart({Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 1, 1), Color = item.a, CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))})
	TweenService:Create(hole, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = Vector3.new(6, 6, 6)}):Play()
	TweenService:Create(glowRing, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Size = Vector3.new(0.2, 11, 11)}):Play()
	task.delay(0.7, function()
		TweenService:Create(hole, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Size = Vector3.new(0.1, 0.1, 0.1)}):Play()
		TweenService:Create(glowRing, TweenInfo.new(0.25), {Size = Vector3.new(0.2, 0.1, 0.1), Transparency = 1}):Play()
		task.wait(0.25)
		burst(pos, item.b, 90)
		burst(pos, item.a, 60)
		shake(3, 0.35)
	end)
	Debris:AddItem(hole, 1.1)
	Debris:AddItem(glowRing, 1.1)
end
function DUNK_FX.DunkSparks(pos, item)
	for i = 0, 4 do task.delay(i * 0.12, function() burst(pos, i % 2 == 0 and item.a or item.b, 40) end) end
end

-- play the effect `id` at `pos` (returns true if there was one)
local function playItemFx(id, pos)
	local item = id and Config.ITEM_BY_ID[id]
	local f = item and (SCORE_FX[id] or DUNK_FX[id])
	if not f or not pos then return false end
	local ok, err = pcall(f, pos, item)
	if not ok then warn("effect " .. id .. ": " .. tostring(err)) end
	return ok
end

local function shortName(name)
	if not name then return "Someone" end
	local p = Players:FindFirstChild(name)
	return p and p.DisplayName or name
end

------------------------------------------------------------------
-- FREE LEVEL REWARD UNLOCKED popup
------------------------------------------------------------------
local unlockFrame = Instance.new("Frame")
unlockFrame.Size = UDim2.new(0, 300, 0, 78)
unlockFrame.Position = UDim2.new(0.5, 0, 0, 185)
unlockFrame.AnchorPoint = Vector2.new(0.5, 0)
unlockFrame.BackgroundColor3 = PANEL
unlockFrame.Visible = false
unlockFrame.ZIndex = 40
unlockFrame.Parent = gui
corner(unlockFrame, 16)
local unlockStroke = Instance.new("UIStroke")
unlockStroke.Thickness = 2
unlockStroke.Color = Color3.fromRGB(80, 210, 255)
unlockStroke.Parent = unlockFrame
local unlockScale = Instance.new("UIScale")
unlockScale.Parent = unlockFrame
local unlockTitle = label(unlockFrame, {Size = UDim2.new(1, -84, 0, 18), Position = UDim2.new(0, 74, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, Text = "NEW ITEM UNLOCKED!", TextColor3 = Color3.fromRGB(80, 210, 255), ZIndex = 41})
local unlockSwatch = Instance.new("Frame")
unlockSwatch.Size = UDim2.new(0, 52, 0, 52)
unlockSwatch.Position = UDim2.new(0, 12, 0, 13)
unlockSwatch.ZIndex = 41
unlockSwatch.Parent = unlockFrame
corner(unlockSwatch, 26)
local swatchStroke = Instance.new("UIStroke")
swatchStroke.Thickness = 4
swatchStroke.Parent = unlockSwatch
local unlockName = label(unlockFrame, {Size = UDim2.new(1, -84, 0, 24), Position = UDim2.new(0, 74, 0, 27), TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 41})
local unlockSub = label(unlockFrame, {Size = UDim2.new(1, -84, 0, 16), Position = UDim2.new(0, 74, 0, 53), Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SOFT, Text = "", ZIndex = 41})
local unlockId = 0
local function showUnlock(data)
	local item = Config.ITEM_BY_ID[data.id]
	if not item then return end
	unlockId += 1
	local id = unlockId
	unlockName.Text = string.upper(item.name)
	unlockSub.Text = "Level " .. tostring(data.level) .. " reward - now wearing"
	unlockSwatch.BackgroundColor3 = item.a or GOLD
	swatchStroke.Color = item.b or item.c or WHITE
	play("levelup", 1)
	unlockFrame.Visible = true
	unlockScale.Scale = 0.6
	TweenService:Create(unlockScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	task.delay(2.5, function()
		if id == unlockId then unlockFrame.Visible = false end
	end)
end

------------------------------------------------------------------
-- MVP SCREEN after a match: the team lined up, the MVP in the middle
------------------------------------------------------------------
local function mvpScore(e) return (e.pts or 0) + 1.5 * (e.ast or 0) + 1.5 * (e.stl or 0) end

local function cleanClone(model)
	local was = model.Archivable
	model.Archivable = true
	local ok, c = pcall(function() return model:Clone() end)
	model.Archivable = was
	if not ok or not c then return nil end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("BillboardGui") or d:IsA("ForceField") or d:IsA("Sound") or d:IsA("AudioPlayer") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
		end
	end
	local hum = c:FindFirstChildOfClass("Humanoid")
	if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	-- the basketball may be welded to whoever had it
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Basketball" then d:Destroy() end
	end
	return c
end

local mvpGui = Instance.new("Frame")
mvpGui.Size = UDim2.new(1, 0, 1, 0)
mvpGui.BackgroundColor3 = Color3.fromRGB(10, 6, 20)
mvpGui.BackgroundTransparency = 0.08
mvpGui.Visible = false
mvpGui.ZIndex = 50
mvpGui.Parent = gui

local function showMvp(result)
	for _, c in ipairs(mvpGui:GetChildren()) do c:Destroy() end
	-- everything sits on a 960 x 650 "stage" that shrinks to fit small screens
	local stage = Instance.new("Frame")
	stage.Size = UDim2.new(0, 960, 0, 650)
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.new(0.5, 0, 0.5, 0)
	stage.BackgroundTransparency = 1
	stage.ZIndex = 50
	stage.Parent = mvpGui
	Config.fitToScreen(stage, 960, 650, 10)
	local okJson, list = pcall(function() return HttpService:JSONDecode(ReplicatedStorage:GetAttribute("BoxScore") or "[]") end)
	if not okJson then list = {} end
	local byName = {}
	for _, e in ipairs(list) do byName[e.name] = e end
	local winnerTeam = nil -- stays nil on a tie, so both teams can line up
	if not result.tie then
		winnerTeam = result.won and result.team or (result.team == "Purple" and "Gold" or "Purple")
	end

	-- everyone on the court, with their stats (0s if they did nothing).
	-- Both teams line up when they fit (up to 3v3); bigger games show the winners.
	local everyone = {}
	for _, a in ipairs(game:GetService("CollectionService"):GetTagged("HoopsActor")) do
		local team = a:GetAttribute("Team")
		local p = Players:GetPlayerFromCharacter(a)
		if not team and p and p.Team then team = p.Team.Name end
		if team and a:FindFirstChild("HumanoidRootPart") then
			local e = byName[a.Name] or {name = a.Name, pts = 0, ast = 0, stl = 0}
			table.insert(everyone, {model = a, e = e, team = team, display = p and p.DisplayName or a.Name})
		end
	end
	local roster = {}
	for _, r in ipairs(everyone) do
		if #everyone <= 6 or winnerTeam == nil or r.team == winnerTeam then table.insert(roster, r) end
	end
	table.sort(roster, function(x, y) return mvpScore(x.e) > mvpScore(y.e) end)
	while #roster > 6 do table.remove(roster) end
	if #roster == 0 then return end

	-- MVP in the middle, then the rest alternate left and right
	local order = {}
	local n = #roster
	local mid = math.ceil(n / 2)
	order[mid] = roster[1]
	local left, right = mid - 1, mid + 1
	for i = 2, n do
		if (i % 2 == 0 and right <= n) or left < 1 then order[right] = roster[i] right += 1
		else order[left] = roster[i] left -= 1 end
	end

	label(stage, {Size = UDim2.new(0, 600, 0, 64), Position = UDim2.new(0.5, -300, 0, 40), Text = "MATCH MVP", TextColor3 = GOLD, ZIndex = 51})
	local teamColor = winnerTeam == "Gold" and GOLD or (winnerTeam == "Purple" and PURPLE or SOFT)
	label(stage, {Size = UDim2.new(0, 600, 0, 30), Position = UDim2.new(0.5, -300, 0, 106), Font = Enum.Font.GothamBold, TextColor3 = teamColor,
		Text = (winnerTeam and (string.upper(winnerTeam) .. " WINS  ") or "TIE GAME  ") .. result.purple .. " - " .. result.gold, ZIndex = 51})

	local VW, VH = 960, 400
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.new(0, VW, 0, VH)
	vp.Position = UDim2.new(0.5, -VW / 2, 0, 140)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(170, 160, 190)
	vp.LightColor = Color3.fromRGB(255, 240, 220)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.ZIndex = 51
	vp.Parent = stage
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	cam.Parent = vp
	vp.CurrentCamera = cam
	local camPos = Vector3.new(0, 3.2, 19)
	cam.CFrame = CFrame.lookAt(camPos, Vector3.new(0, 2.6, 0))

	-- floor and a gold spotlight disc for the MVP
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(60, 1, 20)
	floor.CFrame = CFrame.new(0, -0.5, 0)
	floor.Color = Color3.fromRGB(196, 140, 80)
	floor.Material = Enum.Material.WoodPlanks
	floor.Parent = world
	local spot = Instance.new("Part")
	spot.Shape = Enum.PartType.Cylinder
	spot.Anchored = true
	spot.Size = Vector3.new(0.12, 5, 5)
	spot.Material = Enum.Material.Neon
	spot.Color = GOLD
	spot.Parent = world

	local SPACING = 4.2
	local vfov = math.rad(cam.FieldOfView)
	local hTan = math.tan(vfov / 2) * (VW / VH)
	for i = 1, n do
		local entry = order[i]
		if entry then
			local x = (i - (n + 1) / 2) * SPACING
			local isMvp = entry == roster[1]
			local z = isMvp and 2 or 0
			local c = cleanClone(entry.model)
			if c then
				c.Parent = world
				if isMvp then pcall(function() c:ScaleTo(1.15) end) end
				local _, size = c:GetBoundingBox()
				local y = size.Y / 2
				c:PivotTo(CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(camPos.X, y, camPos.Z)))
				-- stand them on the floor whatever their height
				local cf, sz = c:GetBoundingBox()
				c:PivotTo(c:GetPivot() + Vector3.new(0, -(cf.Position.Y - sz.Y / 2), 0))
			end
			if isMvp then spot.CFrame = CFrame.new(x, 0.06, z) * CFrame.Angles(0, 0, math.rad(90)) end
			-- where this slot lands on screen (simple perspective maths)
			local depth = camPos.Z - z
			local sx = 0.5 + (x / (depth * hTan)) / 2
			local card = Instance.new("Frame")
			card.Size = UDim2.new(0, 140, 0, isMvp and 92 or 70)
			card.AnchorPoint = Vector2.new(0.5, 0)
			card.Position = UDim2.new(0.5, (sx - 0.5) * VW, 0, 140 + VH + 6)
			card.BackgroundColor3 = isMvp and Color3.fromRGB(60, 45, 10) or PANEL
			card.ZIndex = 52
			card.Parent = stage
			corner(card, 10)
			local st = Instance.new("UIStroke")
			st.Color = isMvp and GOLD or (entry.team == "Gold" and GOLD or PURPLE)
			st.Thickness = isMvp and 3 or 1.5
			st.Parent = card
			local isMe = entry.model == player.Character
			label(card, {Size = UDim2.new(1, -10, 0, 24), Position = UDim2.new(0, 5, 0, 6), Text = entry.display, TextColor3 = isMe and Color3.fromRGB(90, 230, 120) or WHITE, ZIndex = 53})
			label(card, {Size = UDim2.new(1, -10, 0, 18), Position = UDim2.new(0, 5, 0, 34), Font = Enum.Font.GothamBold, TextColor3 = SOFT, ZIndex = 53,
				Text = (entry.e.pts or 0) .. " PTS  " .. (entry.e.ast or 0) .. " AST  " .. (entry.e.stl or 0) .. " STL" .. ((entry.e.blk or 0) > 0 and ("  " .. entry.e.blk .. " BLK") or "")})
			if isMvp then
				label(card, {Size = UDim2.new(1, -10, 0, 26), Position = UDim2.new(0, 5, 0, 58), Text = "MVP", TextColor3 = GOLD, ZIndex = 53})
				label(stage, {Size = UDim2.new(0, 220, 0, 34), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, (sx - 0.5) * VW, 0, 140), Text = "👑 " .. entry.display, TextColor3 = GOLD, ZIndex = 53})
			end
		end
	end

	play("cheer", 0.9)
	edgeFlash(GOLD)
	mvpGui.Visible = true
	mvpGui.BackgroundTransparency = 1
	TweenService:Create(mvpGui, TweenInfo.new(0.4), {BackgroundTransparency = 0.08}):Play()
	task.delay(6.3, function() mvpGui.Visible = false end)
end
remotes:WaitForChild("MatchResult").OnClientEvent:Connect(function(result)
	local ok, err = pcall(showMvp, result)
	if not ok then warn("MVP screen: " .. tostring(err)) end
end)

------------------------------------------------------------------
-- GAME EVENTS
------------------------------------------------------------------
ShotResult.OnClientEvent:Connect(function(grade)
	if grade == "GREEN!" then
		edgeFlash(GREEN)
		play("swish2", 0.6, 1.2)
	end
end)

GameFx.OnClientEvent:Connect(function(kind, data)
	data = data or {}
	local me = data.name == player.Name
	if kind == "score" then
		play("swish", 1)
		playItemFx(data.fx, data.pos) -- the scorer's dunk / score effect (fireworks etc.)
		local big3 = data.pts == 3
		if data.kind == "dunk" then
			play("dunk", 1)
			play("cheer", 1, 1.05)
			if data.pos then burst(data.pos, GOLD, 90) end
			shake(me and 4 or 1.5, 0.5)
			-- POSTERIZED only when someone was actually at the rim
			if me then bigText(data.contested and "POSTERIZED!" or "SLAM!", GOLD) edgeFlash(GOLD) end
			feedLine(shortName(data.name) .. " threw it DOWN!", GOLD)
		elseif data.kind == "green" then
			play("cheer", big3 and 1 or 0.7)
			if data.pos then burst(data.pos, GREEN, 70) end
			if me then
				shake(2.2, 0.35)
				bigText(big3 and "GREEN THREE!" or "GREEN!", GREEN)
			end
			feedLine(shortName(data.name) .. " hit a GREEN" .. (big3 and " THREE" or "") .. "!", GREEN)
		else
			play("cheer", big3 and 0.8 or 0.4)
			if big3 then feedLine(shortName(data.name) .. " drilled a THREE!", GOLD) end
		end
	elseif kind == "rim" then
		play("rim", 0.9, 0.9 + math.random() * 0.2)
	elseif kind == "dunkStart" then
		if me then shake(1, 0.3) end
	elseif kind == "steal" then
		play("cheer", 0.35, 1.2)
		feedLine(shortName(data.name) .. " " .. (data.feed or "stole the ball!"), Color3.fromRGB(255, 120, 90))
		if me then bigText(data.kind or "STOLEN!", Color3.fromRGB(255, 120, 90)) end
	elseif kind == "block" then
		play("rim", 1, 0.7)
		play("cheer", 0.9, 1.1)
		feedLine(shortName(data.name) .. " BLOCKED " .. shortName(data.victim) .. "!", Color3.fromRGB(255, 160, 60))
		if data.pos then burst(data.pos + Vector3.new(0, 3, 0), Color3.fromRGB(255, 160, 60), 40) end
		if me then bigText("REJECTED!", Color3.fromRGB(255, 160, 60)) shake(2, 0.3) edgeFlash(Color3.fromRGB(255, 160, 60)) end
		if data.victim == player.Name then bigText("BLOCKED!", Color3.fromRGB(255, 90, 90)) end
	elseif kind == "crossover" then
		-- quick squeak-ish dribble
		play("dribble", 0.8, 1.3)
	elseif kind == "stepback" or kind == "spin" or kind == "euro" then
		play("dribble", 0.8, kind == "spin" and 1.5 or 1.2)
		local names = {stepback = "STEP-BACK", spin = "SPIN MOVE", euro = "EURO STEP"}
		if me then bigText(names[kind] .. "!", Color3.fromRGB(80, 210, 255)) end
	elseif kind == "lob" then
		play("cheer", 0.5, 1.1)
		feedLine(shortName(data.name) .. " throws the lob to " .. shortName(data.to) .. "...", GOLD)
	elseif kind == "alley" then
		play("cheer", 1, 1.1)
		feedLine(shortName(data.name) .. " ALLEY-OOP!", GOLD)
		if me then bigText("ALLEY-OOP!", GOLD) end
	elseif kind == "taunt" then
		-- big words over the scorer's head for everyone to see
		local who
		for _, a in ipairs(game:GetService("CollectionService"):GetTagged("HoopsActor")) do
			if a.Name == data.name then who = a end
		end
		local head = who and who:FindFirstChild("Head")
		if head then
			local old = head:FindFirstChild("Taunt")
			if old then old:Destroy() end
			local bb = Instance.new("BillboardGui")
			bb.Name = "Taunt"
			bb.Size = UDim2.new(0, 220, 0, 46)
			bb.StudsOffset = Vector3.new(0, 4, 0)
			bb.AlwaysOnTop = true
			bb.MaxDistance = 120
			local t = label(bb, {Size = UDim2.new(1, 0, 1, 0), Text = data.text, TextColor3 = GOLD, TextStrokeTransparency = 0})
			bb.Parent = head
			TweenService:Create(bb, TweenInfo.new(2.2), {StudsOffset = Vector3.new(0, 6, 0)}):Play()
			task.delay(1.8, function() TweenService:Create(t, TweenInfo.new(0.4), {TextTransparency = 1, TextStrokeTransparency = 1}):Play() end)
			Debris:AddItem(bb, 2.3)
		end
		play("cheer", 0.5, 1.2)
	elseif kind == "ankles" then
		play("cheer", 1, 1.15)
		feedLine(shortName(data.name) .. " BROKE " .. shortName(data.victim) .. "'s ANKLES!", GOLD)
		if me then bigText("ANKLES BROKEN!", GOLD) shake(2, 0.35) edgeFlash(GOLD) end
		if data.victim == player.Name then bigText("GOT COOKED!", Color3.fromRGB(255, 90, 90)) end
	elseif kind == "whistle" then
		play("whistle", 0.7)
	elseif kind == "buzzer" then
		play("buzzer", 0.8)
		play("cheer", 0.8)
	elseif kind == "challenge" then
		play("levelup", 0.8)
		bigText("CHALLENGE COMPLETE!", GOLD)
		feedLine(data.text .. "  +$" .. data.cash .. "  +" .. data.xp .. " XP", GOLD)
	elseif kind == "ability" then
		-- someone switched on their AURA ABILITY
		local def = Config.ABILITIES[data.id]
		if def then
			play("levelup", me and 0.8 or 0.4, 1.3)
			feedLine(shortName(data.name) .. " used " .. string.upper(def.name) .. "!", def.color)
			if me then bigText(string.upper(def.name) .. "!", def.color) edgeFlash(def.color) end
			for _, a in ipairs(game:GetService("CollectionService"):GetTagged("HoopsActor")) do
				local root = a.Name == data.name and a:FindFirstChild("HumanoidRootPart")
				if root then
					burst(root.Position, def.color, 50)
					ring(root.Position - Vector3.new(0, 2.8, 0), def.color, 14, 0.5)
				end
			end
		end
	elseif kind == "daily" then
		showDaily(data)
	elseif kind == "unlock" then
		showUnlock(data)
	end
end)

-- level-up sound
local lastLevel = player:GetAttribute("Level")
player:GetAttributeChangedSignal("Level"):Connect(function()
	local lvl = player:GetAttribute("Level")
	if lastLevel and lvl and lvl > lastLevel then
		play("levelup", 0.9)
		edgeFlash(PURPLE)
	end
	lastLevel = lvl
end)

------------------------------------------------------------------
-- DAILY REWARD POPUP
------------------------------------------------------------------
local daily = Instance.new("Frame")
daily.Name = "DailyPopup"
daily.Size = UDim2.new(0, 640, 0, 300)
daily.AnchorPoint = Vector2.new(0.5, 0.5)
daily.Position = UDim2.new(0.5, 0, 0.5, 0)
Config.fitToScreen(daily, 640, 300)
daily.BackgroundColor3 = PANEL
daily.Visible = false
daily.ZIndex = 5
daily.Parent = gui
corner(daily, 16)
local dStroke = Instance.new("UIStroke") dStroke.Color = GOLD dStroke.Thickness = 3 dStroke.Parent = daily
local dTitle = label(daily, {Size = UDim2.new(1, -40, 0, 50), Position = UDim2.new(0, 20, 0, 14), Text = "DAILY REWARD", TextColor3 = GOLD, ZIndex = 6})
local dSub = label(daily, {Size = UDim2.new(1, -40, 0, 24), Position = UDim2.new(0, 20, 0, 66), Font = Enum.Font.Gotham, TextColor3 = SOFT, Text = "", ZIndex = 6})
local dRow = Instance.new("Frame")
dRow.Size = UDim2.new(1, -40, 0, 110)
dRow.Position = UDim2.new(0, 20, 0, 104)
dRow.BackgroundTransparency = 1
dRow.ZIndex = 6
dRow.Parent = daily
local dClose = Instance.new("TextButton")
dClose.Size = UDim2.new(0, 200, 0, 48)
dClose.Position = UDim2.new(0.5, -100, 1, -64)
dClose.BackgroundColor3 = Color3.fromRGB(0, 160, 95)
dClose.Font = Enum.Font.GothamBlack
dClose.TextScaled = true
dClose.TextColor3 = WHITE
dClose.Text = "LET'S GO!"
dClose.ZIndex = 6
dClose.Parent = daily
corner(dClose, 10)
dClose.MouseButton1Click:Connect(function() daily.Visible = false end)

function showDaily(data)
	for _, c in ipairs(dRow:GetChildren()) do c:Destroy() end
	dTitle.Text = "DAILY REWARD - DAY " .. data.day
	dSub.Text = "+$" .. data.cash .. "!  Play every day in a row for bigger rewards. Day 7 = $" .. data.rewards[#data.rewards]
	local n = #data.rewards
	for i, cash in ipairs(data.rewards) do
		local box = Instance.new("Frame")
		box.Size = UDim2.new(1 / n, -8, 1, 0)
		box.Position = UDim2.new((i - 1) / n, 4, 0, 0)
		box.BackgroundColor3 = i < data.day and Color3.fromRGB(40, 90, 60) or (i == data.day and GOLD or Color3.fromRGB(45, 35, 70))
		box.ZIndex = 7
		box.Parent = dRow
		corner(box, 10)
		label(box, {Size = UDim2.new(1, -8, 0.35, 0), Position = UDim2.new(0, 4, 0.08, 0), Text = "DAY " .. i, ZIndex = 8,
			TextColor3 = i == data.day and PANEL or WHITE})
		label(box, {Size = UDim2.new(1, -8, 0.35, 0), Position = UDim2.new(0, 4, 0.52, 0), Text = (i < data.day and "OK" or ("$" .. cash)), ZIndex = 8,
			TextColor3 = i == data.day and PANEL or (i < data.day and GREEN or GOLD)})
	end
	daily.Visible = true
	play("levelup", 0.9)
end

------------------------------------------------------------------
-- DAILY CHALLENGES TRACKER + WIN STREAK (right side)
------------------------------------------------------------------
local tracker = Instance.new("Frame")
tracker.Size = UDim2.new(0, 250, 0, 168)
tracker.Position = UDim2.new(1, -262, 0, 116)
tracker.BackgroundColor3 = PANEL
tracker.BackgroundTransparency = 0.15
tracker.Parent = gui
corner(tracker, 10)
local tStroke = Instance.new("UIStroke") tStroke.Color = PURPLE tStroke.Thickness = 2 tStroke.Parent = tracker
label(tracker, {Size = UDim2.new(1, -20, 0, 20), Position = UDim2.new(0, 10, 0, 6), Text = "DAILY CHALLENGES", TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Left})
local rows = Instance.new("Frame")
rows.Size = UDim2.new(1, -20, 1, -34)
rows.Position = UDim2.new(0, 10, 0, 30)
rows.BackgroundTransparency = 1
rows.Parent = tracker

local streak = label(gui, {Size = UDim2.new(0, 250, 0, 26), Position = UDim2.new(1, -262, 0, 288), Text = "", TextColor3 = Color3.fromRGB(255, 130, 40), TextStrokeTransparency = 0.3})

local function renderChallenges()
	for _, c in ipairs(rows:GetChildren()) do c:Destroy() end
	local ok, list = pcall(function() return HttpService:JSONDecode(player:GetAttribute("Challenges") or "[]") end)
	if not ok then list = {} end
	for i, c in ipairs(list) do
		local y = (i - 1) * 44
		label(rows, {Size = UDim2.new(1, -50, 0, 18), Position = UDim2.new(0, 0, 0, y), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left,
			Text = c.text, TextColor3 = c.done and GREEN or WHITE})
		label(rows, {Size = UDim2.new(0, 50, 0, 18), Position = UDim2.new(1, -50, 0, y), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Right,
			Text = c.done and "DONE" or (c.progress .. "/" .. c.goal), TextColor3 = c.done and GREEN or SOFT})
		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(1, 0, 0, 8)
		bar.Position = UDim2.new(0, 0, 0, y + 22)
		bar.BackgroundColor3 = Color3.fromRGB(60, 50, 80)
		bar.Parent = rows
		corner(bar, 4)
		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(math.clamp(c.progress / c.goal, 0, 1), 0, 1, 0)
		fill.BackgroundColor3 = c.done and GREEN or PURPLE
		fill.Parent = bar
		corner(fill, 4)
	end
end
local function renderStreak()
	local s = player:GetAttribute("WinStreak") or 0
	streak.Text = s >= 2 and (s .. " WIN STREAK - BONUS XP!") or ""
end
player:GetAttributeChangedSignal("Challenges"):Connect(renderChallenges)
player:GetAttributeChangedSignal("WinStreak"):Connect(renderStreak)
renderChallenges()
renderStreak()

-- in the main menu the tracker sits lower; it hides whenever a window is open (so it never covers
-- buttons like the Shop's close X), and on phones it stays out of the way of the touch buttons while playing
local function place()
	local inMenu = player:GetAttribute("InMenu") == true
	tracker.Position = inMenu and UDim2.new(1, -262, 1, -190) or UDim2.new(1, -262, 0, 116)
	streak.Position = inMenu and UDim2.new(1, -262, 1, -218) or UDim2.new(1, -262, 0, 288)
end
player:GetAttributeChangedSignal("InMenu"):Connect(place)
place()
local WINDOWS = {
	{"MenuHUD", "MenuPanel"}, {"MenuHUD", "Results"}, {"ShopHUD", "ShopWindow"}, {"ShopHUD", "PassWindow"},
	{"PerksHUD", "PerksWindow"}, {"TutorialHUD", "Card"}, {"TutorialHUD", "Banner"}, {"FxHUD", "DailyPopup"},
}
-- really on screen: the window AND every frame above it are visible
local function shown(f)
	while f and f:IsA("GuiObject") do
		if not f.Visible then return false end
		f = f.Parent
	end
	return true
end
-- does the challenges box sit on top of the left-hand menu buttons?
local function overlapsMenu()
	local pg = player:FindFirstChild("PlayerGui")
	local side = pg and pg:FindFirstChild("MenuSide", true)
	if not side or not shown(side) then return false end
	local a0, a1 = tracker.AbsolutePosition, tracker.AbsolutePosition + tracker.AbsoluteSize
	local b0, b1 = side.AbsolutePosition, side.AbsolutePosition + side.AbsoluteSize
	return a0.X < b1.X and b0.X < a1.X and a0.Y < b1.Y and b0.Y < a1.Y
end
local function windowOpen()
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then return false end
	for _, w in ipairs(WINDOWS) do
		local g = pg:FindFirstChild(w[1])
		local f = g and g:FindFirstChild(w[2], true)
		if f and f:IsA("GuiObject") and shown(f) and (not g:IsA("ScreenGui") or g.Enabled) then return true end
	end
	return false
end
task.spawn(function()
	while true do
		task.wait(0.2)
		local hasList = (player:GetAttribute("Challenges") or "[]") ~= "[]"
		-- phones have no room for it (menu buttons, touch controls), and on computers it never sits on the menu buttons
		local hide = windowOpen() or Config.isTouch() or mvpGui.Visible or overlapsMenu()
		tracker.Visible = hasList and not hide
		streak.Visible = not hide
		-- small screens: shrink the tracker too
		local cam = workspace.CurrentCamera
		local s = tracker:FindFirstChild("FitScale") or Instance.new("UIScale")
		s.Name = "FitScale"
		s.Parent = tracker
		s.Scale = cam and math.clamp(cam.ViewportSize.Y / 720, 0.6, 1) or 1
	end
end)
