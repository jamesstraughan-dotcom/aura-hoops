-- Aura Hoops: server-side ball logic (holding, dribbling, shooting, passing, scoring, tackling, teams)
-- Works for real players and for computer players ("bots") alike: everything is keyed by the character model.
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local RunService = game:GetService("RunService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local Effects = Config.Effects
local perk = Config.perk
local AwardXP = ServerStorage:WaitForChild("AwardXP", 10)

local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local ShootEvent = remotes:WaitForChild("Shoot")
local TackleEvent = remotes:WaitForChild("Tackle")
local PassEvent = remotes:WaitForChild("Pass")
local KnockedEvent = remotes:WaitForChild("Knocked")
local ScoredEvent = remotes:WaitForChild("Scored")
local ShotResultEvent = remotes:WaitForChild("ShotResult")
local GameFx = remotes:WaitForChild("GameFx")
local CrossoverEvent = remotes:WaitForChild("Crossover")

-- CUSTOM ANIMATIONS (made in Blender; the editable keyframes are in ServerStorage > AnimSaves)
-- After you publish one (right-click it in AnimSaves > Save to Roblox), paste its ID here, e.g. "rbxassetid://1234567890".
-- While an ID is empty, Studio playtests use a temporary local copy of the keyframes; live servers skip that animation.
local POWER_DUNK_ANIMATION_ID = "rbxassetid://95327113010526"      -- AnimSaves > AuraPowerDunk (E at the rim)
local CELEBRATE_2PT_ANIMATION_ID = "rbxassetid://128020719946961"   -- AnimSaves > AuraCelebrate2 (after a 2-pointer or dunk)
local CELEBRATE_3PT_ANIMATION_ID = "rbxassetid://117281327247341"   -- AnimSaves > AuraCelebrate3 (after a 3-pointer)
local DRIBBLE_IDLE_ANIMATION_ID = "rbxassetid://131771771011145"    -- AnimSaves > AuraDribbleIdle (dribbling while standing)
local DRIBBLE_RUN_ANIMATION_ID = "rbxassetid://78285024544758"     -- AnimSaves > AuraDribbleRun (dribbling while moving, upper body only)
local SHOT_OPEN_ANIMATION_ID = "rbxassetid://113803404275094"       -- AnimSaves > AuraShotOpen (jump shot, nobody near you)
local SHOT_THREE_ANIMATION_ID = "rbxassetid://129336744136493"      -- AnimSaves > AuraShotThree (open shot from behind the 3-point line)
local SHOT_QUICK_ANIMATION_ID = "rbxassetid://98943546423113"      -- AnimSaves > AuraShotQuick (quick release, a defender closing in)
local SHOT_FADE_ANIMATION_ID = "rbxassetid://87898857500037"       -- AnimSaves > AuraShotFade (fadeaway, a defender right on you)
local POWER_DUNK_WINDUP = 0.3 -- seconds of crouch in the animation before the jump starts

local function makeAnimation(name, id)
	local anim = Instance.new("Animation")
	anim.Name = name
	if id == "" and RunService:IsStudio() then
		local saves = ServerStorage:FindFirstChild("AnimSaves")
		local seq = saves and saves:FindFirstChild(name)
		if seq then
			local ok, tempId = pcall(function()
				return game:GetService("KeyframeSequenceProvider"):RegisterKeyframeSequence(seq)
			end)
			if ok then id = tempId else warn("[BallServer] could not register " .. name .. " for testing:", tempId) end
		end
	end
	anim.AnimationId = id
	return anim
end
local powerDunkAnim = makeAnimation("AuraPowerDunk", POWER_DUNK_ANIMATION_ID)
local celebrate2Anim = makeAnimation("AuraCelebrate2", CELEBRATE_2PT_ANIMATION_ID)
local celebrate3Anim = makeAnimation("AuraCelebrate3", CELEBRATE_3PT_ANIMATION_ID)
local dribbleIdleAnim = makeAnimation("AuraDribbleIdle", DRIBBLE_IDLE_ANIMATION_ID)
local dribbleRunAnim = makeAnimation("AuraDribbleRun", DRIBBLE_RUN_ANIMATION_ID)
local shotAnims = {
	Open = makeAnimation("AuraShotOpen", SHOT_OPEN_ANIMATION_ID),
	Three = makeAnimation("AuraShotThree", SHOT_THREE_ANIMATION_ID),
	Quick = makeAnimation("AuraShotQuick", SHOT_QUICK_ANIMATION_ID),
	Fade = makeAnimation("AuraShotFade", SHOT_FADE_ANIMATION_ID),
}

local function playAnim(character, anim, priority, fade)
	if anim.AnimationId == "" then return nil end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return nil end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
	if not ok or not track then return nil end
	track.Priority = priority
	track.Looped = false
	track:Play(fade)
	return track
end
local dunkTracks = {} -- character -> the power dunk track while it plays

-- DRIBBLE ANIMATION: one loop (0.5 s) = one ball bounce, phase-locked to the ball.
-- Loop time 0 = ball at the hand, 0.25 s = ball on the floor.
local DRIBBLE_LOOP = 0.5
local DRIBBLE_MAX_DRIFT = 0.04 -- seconds out of sync before we snap the animation back to the ball
local dribbleAnims = {} -- character -> {idle = track, run = track, active = "idle" | "run" | nil}
local crossoverUntil = {} -- character -> time the crossover side-step ends (dribble anim pauses until then)
local function stopDribbleAnim(character, fade)
	local s = dribbleAnims[character]
	if not s or not s.active then return end
	if s.idle and s.idle.IsPlaying then s.idle:Stop(fade or 0.1) end
	if s.run and s.run.IsPlaying then s.run:Stop(fade or 0.1) end
	s.active = nil
end
local function loadDribbleTrack(animator, anim)
	if anim.AnimationId == "" then return nil end
	local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
	if not ok or not track then return nil end
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	return track
end
-- called every Heartbeat while `character` dribbles; phase 0..1 of the current bounce, rate = dribbleTime per second
local function updateDribbleAnim(character, humanoid, moving, phase, rate)
	local s = dribbleAnims[character]
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not s or s.animator ~= animator then -- load once per character (again only if its Animator was replaced)
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = humanoid
		end
		s = {animator = animator, idle = loadDribbleTrack(animator, dribbleIdleAnim), run = loadDribbleTrack(animator, dribbleRunAnim)}
		if not dribbleAnims[character] then
			character.Destroying:Connect(function() dribbleAnims[character] = nil crossoverUntil[character] = nil end)
		end
		dribbleAnims[character] = s
	end
	local want = moving and "run" or "idle"
	local track = s[want] or s.idle or s.run
	if not track then return end
	local speed = DRIBBLE_LOOP * rate / math.pi -- loop length / bounce length
	local target = phase * DRIBBLE_LOOP
	if s.active ~= want then
		local other = s[s.active == "run" and "run" or "idle"]
		if s.active and other and other ~= track then other:Stop(0.15) end
		track:Play(0.15)
		track.TimePosition = target
		s.active = want
	end
	if math.abs(track.Speed - speed) > 0.01 then track:AdjustSpeed(speed) end
	local drift = (track.TimePosition - target + DRIBBLE_LOOP / 2) % DRIBBLE_LOOP - DRIBBLE_LOOP / 2
	if math.abs(drift) > DRIBBLE_MAX_DRIFT then track.TimePosition = target end
end
local function playPowerDunk(character)
	local track = playAnim(character, powerDunkAnim, Enum.AnimationPriority.Action2, 0.05)
	if track then
		dunkTracks[character] = track
		track.Stopped:Connect(function()
			if dunkTracks[character] == track then dunkTracks[character] = nil end
		end)
	end
	return track
end

-- cash and daily challenge progress for real players
local function stat(character, name, amount)
	local player = character and Players:GetPlayerFromCharacter(character)
	local s = ServerStorage:FindFirstChild("AddStat")
	if player and s then s:Fire(player, name, amount or 1) end
end

local court = workspace:WaitForChild("AuraHoopsCourt")
local ball = workspace:WaitForChild("Basketball")
local BALL_HOME = ball.Position
local hoopsFolder = court:WaitForChild("Hoops")

-- settings you can tweak
local PICKUP_RANGE = 4        -- how close you must be to grab a loose ball
local TACKLE_RANGE = Config.TACKLE_RANGE -- how close you must be to steal the ball
local TACKLE_COOLDOWN = Config.TACKLE_COOLDOWN -- seconds between tackles
local KNOCK_TIME = 1.5        -- how long a tackled player is knocked down
local THREE_POINT_DISTANCE = 22
local PASS_RANGE = 70         -- furthest pass
local PASS_COOLDOWN = 0.6
local TACKLE_SUCCESS = Config.TACKLE_SUCCESS -- chance a tackle steals the ball
local MISS_STUMBLE = 0.8      -- seconds you stumble after a missed tackle
local PROTECT_TIME = 1.2      -- seconds you can't be tackled after getting the ball

-- TEAMS: each team attacks one hoop
local TEAM_INFO = {
	{name = "Purple", color = BrickColor.new("Royal purple"), attacks = "HoopSouth"},
	{name = "Gold", color = BrickColor.new("Bright yellow"), attacks = "HoopNorth"},
}
local attackHoop = {}
for _, info in ipairs(TEAM_INFO) do
	local team = Teams:FindFirstChild(info.name)
	if not team then
		team = Instance.new("Team")
		team.Name = info.name
		team.TeamColor = info.color
		team.AutoAssignable = true
		team.Parent = Teams
	end
	attackHoop[info.name] = hoopsFolder:WaitForChild(info.attacks)
end

-- team scores live in ReplicatedStorage so every screen can show them
local scores = ReplicatedStorage:FindFirstChild("TeamScores")
if not scores then
	scores = Instance.new("Folder")
	scores.Name = "TeamScores"
	scores.Parent = ReplicatedStorage
end
for _, info in ipairs(TEAM_INFO) do
	local v = scores:FindFirstChild(info.name) or Instance.new("IntValue")
	v.Name = info.name
	v.Value = 0
	v.Parent = scores
end

-- the jumbotron shows the score
local function updateJumbotron()
	local arena = workspace:FindFirstChild("Arena")
	local box = arena and arena:FindFirstChild("Jumbotron") and arena.Jumbotron:FindFirstChild("Box")
	if not box then return end
	local text = string.format("PURPLE %d  -  %d GOLD", scores.Purple.Value, scores.Gold.Value)
	for _, g in ipairs(box:GetChildren()) do
		if g:IsA("SurfaceGui") then
			local info = g:FindFirstChild("Info", true)
			if info then info.Text = text end
		end
	end
end
scores.Purple.Changed:Connect(updateJumbotron)
scores.Gold.Changed:Connect(updateJumbotron)
updateJumbotron()

-- stats for testing and later features
local stats = ServerStorage:FindFirstChild("HoopsStats") or Instance.new("Folder")
stats.Name = "HoopsStats"
stats.Parent = ServerStorage
local function bump(name, amount)
	stats:SetAttribute(name, (stats:GetAttribute(name) or 0) + (amount or 1))
end

-- the ball passes through players but bounces off everything else
local function ensureGroup(name)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end
ensureGroup("Ball")
ensureGroup("Players")
PhysicsService:CollisionGroupSetCollidable("Ball", "Players", false)
-- players pass through each other, so crowding the ball can't fling anyone into the air
PhysicsService:CollisionGroupSetCollidable("Players", "Players", false)
ball.CollisionGroup = "Ball"

local function setCharacterGroup(character)
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") then d.CollisionGroup = "Players" end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then d.CollisionGroup = "Players" end
	end)
end

-- ACTORS: every character that can play (players and bots, tagged "HoopsActor")
local function teamOf(character)
	return character and character:GetAttribute("Team")
end

local function onCharacter(player, character)
	setCharacterGroup(character)
	character:SetAttribute("Team", player.Team and player.Team.Name or nil)
	CollectionService:AddTag(character, "HoopsActor")
end

local function onPlayerAdded(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local points = Instance.new("IntValue")
	points.Name = "Points"
	points.Parent = ls
	ls.Parent = player
	player.CharacterAdded:Connect(function(c) onCharacter(player, c) end)
	if player.Character then onCharacter(player, player.Character) end
	player:GetPropertyChangedSignal("Team"):Connect(function()
		if player.Character then player.Character:SetAttribute("Team", player.Team and player.Team.Name or nil) end
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do onPlayerAdded(p) end

CollectionService:GetInstanceAddedSignal("HoopsActor"):Connect(function(c)
	if not Players:GetPlayerFromCharacter(c) then setCharacterGroup(c) end
end)

local function getActors()
	local list = {}
	for _, c in ipairs(CollectionService:GetTagged("HoopsActor")) do
		if c.Parent then table.insert(list, c) end
	end
	return list
end

local function getParts(character)
	if not character or not character.Parent then return nil, nil end
	return character:FindFirstChild("HumanoidRootPart"), character:FindFirstChildOfClass("Humanoid")
end

-- give XP to a real player (bots don't level up)
local function xp(character, amount, reason)
	local player = character and Players:GetPlayerFromCharacter(character)
	if player and AwardXP then AwardXP:Fire(player, amount, reason) end
end

-- BOX SCORE for the MVP screen: points, assists and steals for everyone (bots too)
local boxScore = {}
local boxDirty = false
local function box(character, key, n)
	if not character then return end
	local e = boxScore[character.Name]
	if not e then
		local player = Players:GetPlayerFromCharacter(character)
		e = {name = character.Name, userId = player and player.UserId or 0, pts = 0, ast = 0, stl = 0, dnk = 0}
		boxScore[character.Name] = e
	end
	e.team = teamOf(character) or e.team
	e[key] = (e[key] or 0) + (n or 1)
	boxDirty = true
end
task.spawn(function()
	local HttpService = game:GetService("HttpService")
	while true do
		task.wait(0.5)
		if boxDirty then
			boxDirty = false
			local list = {}
			for _, e in pairs(boxScore) do table.insert(list, e) end
			ReplicatedStorage:SetAttribute("BoxScore", HttpService:JSONEncode(list))
		end
	end
end)

local function addPoints(character, pts)
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		local ls = player:FindFirstChild("leaderstats")
		if ls then ls.Points.Value += pts end
		local addStat = ServerStorage:FindFirstChild("AddStat")
		if addStat then addStat:Fire(player, "TotalPoints", pts) end
	else
		character:SetAttribute("Points", (character:GetAttribute("Points") or 0) + pts)
	end
	local team = teamOf(character)
	if team and scores:FindFirstChild(team) then
		scores[team].Value += pts
	end
end

-- BALL STATE
local holder = nil          -- the character holding the ball
local weld = nil
local dribbleTime = 0
local outOfBoundsTime = 0
local lastShooter = nil
local shotPoints = 2
local shotScored = true
local passFrom, passTo = nil, nil -- a pass that is in the air
local pickupBlockedUntil = {}
local tackleReadyAt = {}
local passReadyAt = {}
local protectedUntil = {}
local assistFrom, assistTo, assistTime = nil, nil, 0 -- the last completed pass, for assists
local noGrabUntil = 0 -- nobody can grab a shot just after it leaves the hand
local chargeStart = nil
local lastShotKind = "shot" -- "green", "dunk" or "shot": what the last basket was, for the effects

-- is a defender standing right on this player?
local function contestedBy(character, root)
	for _, other in ipairs(CollectionService:GetTagged("HoopsActor")) do
		if other ~= character and teamOf(other) and teamOf(other) ~= teamOf(character) and not other:GetAttribute("Knocked") then
			local r = other:FindFirstChild("HumanoidRootPart")
			if r and (r.Position - root.Position).Magnitude < Config.CONTEST_RANGE then return true end
		end
	end
	return false
end

-- shooting animation that is playing for each shooter (see startShotAnim below)
local shotTracks = {} -- character -> {track = AnimationTrack, released = bool}
local SHOT_BALL_OFFSET = Vector3.new(-0.2, 0.75, -0.35) -- while a shot animation plays, the ball rides just above the shooting hand

-- shot meter (the player script uses the same numbers to draw the bar)
local METER_TIME = 1.0
local GREEN_CENTER = 0.9
local function greenHalfWidth(distance)
	if distance <= 10 then return 0.06 end
	if distance <= 25 then return 0.06 - (distance - 10) / 15 * 0.03 end
	return math.max(0.01, 0.03 - (distance - 25) * 0.001)
end
local SLIGHT_WIDTH = 0.04
local SLIGHT_MAKE_CHANCE = 0.2
local function rangeFactor(distance)
	if distance <= 26 then return 1 end
	if distance <= 42 then return 1 - (distance - 26) / 16 * 0.5 end
	return math.max(0.02, 0.5 - (distance - 42) / 40 * 0.48)
end

local function serverOwnsBall()
	pcall(function() ball:SetNetworkOwner(nil) end)
end

local function release()
	if weld then weld:Destroy() weld = nil end
	if holder then stopDribbleAnim(holder) end
	holder = nil
	chargeStart = nil
	ball.Massless = false
	ball.CanCollide = true
	ball:SetAttribute("Holder", nil)
	ball:SetAttribute("HolderTeam", nil)
end

local function giveBall(character)
	local root = getParts(character)
	if not root then return end
	release()
	-- a pass that reaches someone: was it caught by a teammate or stolen?
	if passFrom then
		if character == passTo or (teamOf(character) and teamOf(character) == teamOf(passFrom) and character ~= passFrom) then
			bump("PassesCompleted")
			xp(passFrom, Config.XP.PassCompleted, "Pass")
			assistFrom, assistTo, assistTime = passFrom, character, os.clock()
		elseif character ~= passFrom then
			bump("Interceptions")
			xp(character, Config.XP.Interception, "Interception!")
			stat(character, "Ch_Steals", 1)
			box(character, "stl")
			GameFx:FireAllClients("steal", {name = character.Name, kind = "INTERCEPTED!"})
		end
		passFrom, passTo = nil, nil
	end
	holder = character
	shotScored = true -- once someone has the ball, the last shot is over
	protectedUntil[character] = os.clock() + math.max(PROTECT_TIME, Config.STEAL_IMMUNITY)
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	ball.Massless = true
	ball.CanCollide = false
	ball.CFrame = root.CFrame * CFrame.new(1.3, -1, -1.2)
	weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = ball
	weld.C0 = CFrame.new(1.3, -1, -1.2)
	weld.Parent = ball
	ball:SetAttribute("Holder", character.Name)
	ball:SetAttribute("HolderTeam", teamOf(character))
end

local kickoffId = 0 -- bumping this cancels a restart that is waiting
local function resetBall()
	kickoffId += 1
	release()
	passFrom, passTo = nil, nil
	ball.CFrame = CFrame.new(BALL_HOME)
	ball.AssemblyLinearVelocity = Vector3.zero
	ball.AssemblyAngularVelocity = Vector3.zero
	serverOwnsBall()
end

serverOwnsBall()

local shoot -- defined below

RunService.Heartbeat:Connect(function(dt)
	if holder then
		local root, humanoid = getParts(holder)
		if not root or not humanoid or humanoid.Health <= 0 or not weld or not weld.Parent then
			resetBall()
			return
		end
		if chargeStart then
			stopDribbleAnim(holder) -- aiming a shot or dunking: ball overhead
			local hand = shotTracks[holder] and holder:FindFirstChild("RightHand")
			if hand then
				weld.C0 = CFrame.new(root.CFrame:PointToObjectSpace(hand.Position) + SHOT_BALL_OFFSET)
			else
				weld.C0 = CFrame.new(0, 2.3, -0.6)
			end
			if os.clock() - chargeStart > METER_TIME * 1.6 then
				shoot(holder, os.clock() - chargeStart)
			end
			return
		end
		local moving = humanoid.MoveDirection.Magnitude > 0.1
		local rate = moving and 9 or 6
		dribbleTime += dt * rate
		local floorOffset = -(humanoid.HipHeight + root.Size.Y / 2) + ball.Size.Y / 2
		local y = floorOffset + math.abs(math.cos(dribbleTime)) * 2.3
		weld.C0 = CFrame.new(1.3, y, -1.2)
		if (crossoverUntil[holder] or 0) > os.clock() then
			stopDribbleAnim(holder)
		else
			updateDribbleAnim(holder, humanoid, moving, (dribbleTime % math.pi) / math.pi, rate)
		end
	else
		-- loose ball: the closest eligible character grabs it
		local best, bestDist = nil, PICKUP_RANGE
		for _, character in ipairs(getActors()) do
			local root, humanoid = getParts(character)
			if root and humanoid and humanoid.Health > 0
				and not character:GetAttribute("Knocked")
				and (pickupBlockedUntil[character] or 0) < os.clock() then
				local d = (root.Position - ball.Position).Magnitude
				-- you can only grab a ball you can reach (not one flying over your head)
				local reachable = ball.Position.Y < root.Position.Y + 2.2
				if d < bestDist and reachable and os.clock() > noGrabUntil then best, bestDist = character, d end
			end
		end
		if best then giveBall(best) end
		local floor = court:FindFirstChild("CourtWood")
		local half = floor and floor.Size / 2 or Vector3.new(25, 0, 47)
		local pos = ball.Position - (floor and floor.Position or Vector3.zero)
		local outside = math.abs(pos.X) > half.X + 2 or math.abs(pos.Z) > half.Z + 2
		if outside and holder == nil then
			outOfBoundsTime += dt
		else
			outOfBoundsTime = 0
		end
		if ball.Position.Y < -30 or outOfBoundsTime > 1.5 then
			outOfBoundsTime = 0
			bump("OutOfBounds")
			resetBall()
		end
	end
end)

-- which hoop to shoot at: your team's hoop, or the one you face if you have no team
local function targetHoop(character, root)
	local team = teamOf(character)
	if team and attackHoop[team] then return attackHoop[team].RimCenter.Position end
	local target, bestDot = nil, -math.huge
	for _, hoop in ipairs(hoopsFolder:GetChildren()) do
		local flat = (hoop.RimCenter.Position - root.Position) * Vector3.new(1, 0, 1)
		local dot = root.CFrame.LookVector:Dot(flat.Unit)
		if dot > bestDot then target, bestDot = hoop, dot end
	end
	return target.RimCenter.Position
end

-- CONTEXTUAL SHOT ANIMATIONS: the jump shot you get depends on how close the nearest defender is
-- when the shot starts, and on whether you are behind the 3-point line.
local SHOT_TIGHT_RANGE = Config.CONTEST_RANGE -- defender this close: fadeaway (the same range that makes a shot "Contested")
local SHOT_CLOSING_RANGE = 10                 -- defender this close: quick release
local function nearestDefender(character, root)
	local best = math.huge
	for _, other in ipairs(CollectionService:GetTagged("HoopsActor")) do
		if other ~= character and teamOf(other) and teamOf(other) ~= teamOf(character) and not other:GetAttribute("Knocked") then
			local r = other:FindFirstChild("HumanoidRootPart")
			if r then best = math.min(best, (r.Position - root.Position).Magnitude) end
		end
	end
	return best
end
local function shotStyleFor(character, root)
	local d = nearestDefender(character, root)
	if d < SHOT_TIGHT_RANGE then return "Fade" end
	if d < SHOT_CLOSING_RANGE then return "Quick" end
	local rim = targetHoop(character, root)
	if ((rim - root.Position) * Vector3.new(1, 0, 1)).Magnitude >= THREE_POINT_DISTANCE then return "Three" end
	return "Open"
end
local function startShotAnim(character)
	local root = getParts(character)
	if not root then return end
	local style = shotStyleFor(character, root)
	character:SetAttribute("ShotStyle", style)
	local old = shotTracks[character]
	if old then old.track:Stop(0.05) end
	shotTracks[character] = nil
	local track = playAnim(character, shotAnims[style], Enum.AnimationPriority.Action2, 0.08)
	if not track then return end
	local entry = {track = track, released = false}
	shotTracks[character] = entry
	-- freeze on the set pose while the meter charges; the release plays when the shot goes up
	local conn = track:GetMarkerReachedSignal("Set"):Connect(function()
		if not entry.released then track:AdjustSpeed(0) end
	end)
	task.spawn(function()
		while track.IsPlaying and character.Parent do
			-- lost the ball before shooting (stolen, knocked down): drop the pose
			if not entry.released and holder ~= character then track:Stop(0.15) break end
			task.wait()
		end
		conn:Disconnect()
		if shotTracks[character] == entry then shotTracks[character] = nil end
	end)
end
local function releaseShotAnim(character)
	local entry = shotTracks[character]
	if entry and not entry.released then
		entry.released = true
		entry.track:AdjustSpeed(1)
	end
end

shoot = function(character, holdTime)
	local root = getParts(character)
	if not root then return end
	local rim = targetHoop(character, root)

	releaseShotAnim(character)
	release()
	pickupBlockedUntil[character] = os.clock() + 1

	local start = root.Position + Vector3.new(0, 2.5, 0)
	local flat = (rim - start) * Vector3.new(1, 0, 1)
	local forward = flat.Magnitude > 0.1 and flat.Unit or root.CFrame.LookVector * Vector3.new(1, 0, 1)
	-- right under the hoop: shoot it like a layup from a few studs out
	if flat.Magnitude < 5 then
		start = Vector3.new(rim.X, start.Y, rim.Z) - forward * 5
		flat = (rim - start) * Vector3.new(1, 0, 1)
	end
	local distance = flat.Magnitude
	-- where the shooter is standing decides 2 or 3 points (the line is drawn 22 studs from the rim)
	local standDistance = ((rim - root.Position) * Vector3.new(1, 0, 1)).Magnitude
	local side = Vector3.new(-forward.Z, 0, forward.X)
	start += forward * 1.5
	distance -= 1.5
	stats:SetAttribute("LastShots", ((stats:GetAttribute("LastShots") or "") .. string.format("%.0f ", distance)):sub(-120))

	local timing = holdTime / METER_TIME
	local diff = timing - GREEN_CENTER
	local half = greenHalfWidth(distance) * Effects.greenMultiplier(perk(character, "Accuracy"))
	-- a defender right on you makes the shot much harder
	local contested = contestedBy(character, root)
	if contested then half *= 0.55 end
	local grade, makeChance
	if math.abs(diff) <= half then
		grade = "GREEN!"
		makeChance = 1
	elseif math.abs(diff) <= half + SLIGHT_WIDTH then
		grade = (diff < 0 and "Slightly Early" or "Slightly Late") .. (contested and " (Contested)" or "")
		makeChance = (SLIGHT_MAKE_CHANCE + Effects.slightMakeBonus(perk(character, "Accuracy"))) * (contested and 0.5 or 1)
	else
		grade = diff < 0 and "Very Early" or "Very Late"
		makeChance = 0
	end
	makeChance *= rangeFactor(distance - Effects.rangeBonus(perk(character, "Range")))
	local made = math.random() < makeChance
	if grade == "GREEN!" and not made then grade = "Green... but too far!" end

	local longShort, sideways
	if made then
		longShort = (math.random() - 0.5) * 0.4
		sideways = (math.random() - 0.5) * 0.4
	elseif diff < 0 then
		longShort = -(2.6 + math.random() * 1.0)
		sideways = (math.random() - 0.5) * 1.0
	else
		longShort = 0.3 + math.random() * 0.6
		sideways = (math.random() < 0.5 and -1 or 1) * (2.5 + math.random() * 0.8)
	end
	local aim = rim + forward * longShort + side * sideways + Vector3.new(0, 0.2, 0)
	local player = Players:GetPlayerFromCharacter(character)
	if player then ShotResultEvent:FireClient(player, grade, timing, half) end
	local flightTime = 0.45 + distance * 0.01 -- a nice arc that drops into the rim
	local gravity = Vector3.new(0, -workspace.Gravity, 0)
	local velocity = (aim - start - 0.5 * gravity * flightTime * flightTime) / flightTime

	ball.CFrame = CFrame.new(start)
	ball.AssemblyLinearVelocity = velocity
	ball.AssemblyAngularVelocity = -side * 10
	serverOwnsBall()

	lastShooter = character
	noGrabUntil = os.clock() + 0.4
	shotScored = false
	shotPoints = standDistance >= THREE_POINT_DISTANCE and 3 or 2
	bump("Shots")
	if made then bump("ShotsMeantToGoIn") end
	if grade == "GREEN!" then
		bump("Greens")
		stat(character, "Ch_Greens", 1)
	end
	lastShotKind = (grade == "GREEN!" and made) and "green" or "shot"
	if not made then
		task.delay(flightTime * 0.97, function()
			GameFx:FireAllClients("rim", {pos = rim})
		end)
	end
end

-- DUNKS: start a shot close to the rim and you slam it instead
local dunking = {}
local function canDunk(character)
	local root = getParts(character)
	if not root then return false end
	local rim = targetHoop(character, root)
	return ((rim - root.Position) * Vector3.new(1, 0, 1)).Magnitude <= Config.DUNK_RANGE
end
local function dunk(character)
	local root = getParts(character)
	if not root or holder ~= character or dunking[character] then return end
	dunking[character] = true
	chargeStart = os.clock() -- holds the ball overhead and blocks a normal shot
	protectedUntil[character] = os.clock() + 1.5 + POWER_DUNK_WINDUP
	local rim = targetHoop(character, root)
	local flat = (rim - root.Position) * Vector3.new(1, 0, 1)
	local forward = flat.Magnitude > 0.1 and flat.Unit or root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local contested = contestedBy(character, root)
	local made = math.random() < (contested and Config.DUNK_MAKE_CONTESTED or Config.DUNK_MAKE)
	GameFx:FireAllClients("dunkStart", {name = character.Name})
	local startPos = root.Position
	local hang = rim - forward * 1.7 + Vector3.new(0, -1.2, 0)
	local track = playPowerDunk(character)
	if track then
		-- crouch on the spot, facing the rim, while the animation winds up
		local crouchCF = CFrame.lookAt(startPos, startPos + forward)
		local t0 = os.clock()
		while os.clock() - t0 < POWER_DUNK_WINDUP and holder == character do
			character:PivotTo(crouchCF)
			root.AssemblyLinearVelocity = Vector3.zero
			task.wait()
		end
	end
	for i = 1, 9 do
		local a = i / 9
		local p = startPos:Lerp(hang, a) + Vector3.new(0, math.sin(a * math.pi) * 2.5, 0)
		character:PivotTo(CFrame.lookAt(p, p + forward))
		root.AssemblyLinearVelocity = Vector3.zero
		task.wait(0.03)
	end
	if track then
		-- hang on the rim until the animation's BallRelease marker (or a short fallback)
		local hangCF = CFrame.lookAt(hang, hang + forward)
		local released = false
		local conn = track:GetMarkerReachedSignal("BallRelease"):Connect(function() released = true end)
		local deadline = os.clock() + 0.5
		while not released and os.clock() < deadline and holder == character do
			character:PivotTo(hangCF)
			root.AssemblyLinearVelocity = Vector3.zero
			task.wait()
		end
		conn:Disconnect()
	end
	dunking[character] = nil
	if holder ~= character then return end
	release()
	pickupBlockedUntil[character] = os.clock() + 1
	lastShooter = character
	lastShotKind = "dunk"
	shotPoints = 2
	noGrabUntil = os.clock() + 0.5
	bump("Shots")
	if made then
		shotScored = false
		ball.CFrame = CFrame.new(rim + Vector3.new(0, 1.3, 0))
		ball.AssemblyLinearVelocity = Vector3.new(0, -35, 0)
	else
		shotScored = true
		ball.CFrame = CFrame.new(rim + Vector3.new(0, 0.8, 0) - forward * 0.8)
		ball.AssemblyLinearVelocity = -forward * 14 + Vector3.new(0, 14, 0)
		GameFx:FireAllClients("rim", {pos = rim})
	end
	ball.AssemblyAngularVelocity = Vector3.zero
	serverOwnsBall()
	local player = Players:GetPlayerFromCharacter(character)
	if player then ShotResultEvent:FireClient(player, made and "DUNK!" or "Rimmed out!", 0, 0) end
	task.wait(0.15)
	root.AssemblyLinearVelocity = Vector3.new(0, -20, 0)
end

-- CROSSOVER: a quick side-step. Defenders close by can get their ankles broken.
local crossoverReady = {}
local function crossover(character, direction)
	if holder ~= character or chargeStart then return false end
	if (crossoverReady[character] or 0) > os.clock() then return false end
	crossoverReady[character] = os.clock() + Config.CROSSOVER_COOLDOWN
	local root = getParts(character)
	if not root then return false end
	protectedUntil[character] = math.max(protectedUntil[character] or 0, os.clock() + 0.7)
	crossoverUntil[character] = os.clock() + 0.45 -- dribble anim pauses for the side-step, then resumes
	if not Players:GetPlayerFromCharacter(character) then
		local side = root.CFrame.RightVector * (direction or 1)
		root.AssemblyLinearVelocity = side * 45 + root.CFrame.LookVector * 10
	end
	GameFx:FireAllClients("crossover", {name = character.Name})
	-- ankle breaker
	for _, other in ipairs(getActors()) do
		if other ~= character and teamOf(other) ~= teamOf(character) and not other:GetAttribute("Knocked") then
			local r = getParts(other)
			if r and (r.Position - root.Position).Magnitude < 7 and math.random() < Config.ANKLE_BREAK_CHANCE then
				other:SetAttribute("Knocked", true)
				pickupBlockedUntil[other] = os.clock() + 1.4
				local p = Players:GetPlayerFromCharacter(other)
				if p then
					KnockedEvent:FireClient(p, root.CFrame.RightVector * 0.4, 1.4)
				else
					local hum = other:FindFirstChildOfClass("Humanoid")
					if hum then hum.PlatformStand = true end
				end
				task.delay(1.4, function()
					if other.Parent then
						other:SetAttribute("Knocked", nil)
						if not p then
							local hum = other:FindFirstChildOfClass("Humanoid")
							if hum then hum.PlatformStand = false hum:ChangeState(Enum.HumanoidStateType.GettingUp) end
						end
					end
				end)
				xp(character, Config.XP.Steal, "ANKLES BROKEN!")
				stat(character, "Ch_Ankles", 1)
				GameFx:FireAllClients("ankles", {name = character.Name, victim = other.Name, pos = r.Position})
				break
			end
		end
	end
	return true
end

-- PASSING: throw to the teammate you're facing (or the closest one)
local function pass(character)
	if holder ~= character or chargeStart then return false end
	if (passReadyAt[character] or 0) > os.clock() then return false end
	local root = getParts(character)
	if not root then return false end
	local myTeam = teamOf(character)
	local best, bestScore = nil, -math.huge
	for _, other in ipairs(getActors()) do
		if other ~= character and (myTeam == nil or teamOf(other) == myTeam) and not other:GetAttribute("Knocked") then
			local r = getParts(other)
			if r then
				local offset = (r.Position - root.Position) * Vector3.new(1, 0, 1)
				local d = offset.Magnitude
				if d > 3 and d < PASS_RANGE + Effects.passRange(perk(character, "Passing")) then
					-- prefer teammates in front of you, then closer ones
					local score = root.CFrame.LookVector:Dot(offset.Unit) * 2 - d / PASS_RANGE
					if score > bestScore then best, bestScore = other, score end
				end
			end
		end
	end
	if not best then return false end
	local targetRoot = getParts(best)
	passReadyAt[character] = os.clock() + PASS_COOLDOWN

	release()
	pickupBlockedUntil[character] = os.clock() + 0.5
	local start = root.Position + Vector3.new(0, 1, 0)
	local distance = ((targetRoot.Position - start) * Vector3.new(1, 0, 1)).Magnitude
	local flightTime = (0.15 + distance * 0.008) * Effects.passSpeed(perk(character, "Passing"))
	-- lead the pass: aim where the teammate will be
	local lead = targetRoot.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * flightTime
	local target = targetRoot.Position + lead + Vector3.new(0, 0.5, 0)
	start += ((target - start) * Vector3.new(1, 0, 1)).Unit * 1.5
	local gravity = Vector3.new(0, -workspace.Gravity, 0)
	ball.CFrame = CFrame.new(start)
	ball.AssemblyLinearVelocity = (target - start - 0.5 * gravity * flightTime * flightTime) / flightTime
	ball.AssemblyAngularVelocity = Vector3.zero
	serverOwnsBall()
	passFrom, passTo = character, best
	shotScored = true
	bump("Passes")
	return true
end

-- RESTART AFTER A BASKET: everyone goes back to their own half and
-- the team that conceded starts with the ball in the centre
local function kickoff(concedingTeam, delay)
	kickoffId += 1
	local id = kickoffId
	noGrabUntil = os.clock() + 2 -- nobody grabs the ball while it drops through the net
	task.delay(delay or 1.5, function()
		if id ~= kickoffId or holder then return end
		local actors = {}
		for _, c in ipairs(CollectionService:GetTagged("HoopsActor")) do
			local root, hum = getParts(c)
			if root and hum and hum.Health > 0 and teamOf(c) and attackHoop[teamOf(c)] then table.insert(actors, c) end
		end
		-- who takes it: a real player from the conceding team if there is one, otherwise a bot
		local people, bots = {}, {}
		for _, c in ipairs(actors) do
			if teamOf(c) == concedingTeam then
				table.insert(Players:GetPlayerFromCharacter(c) and people or bots, c)
			end
		end
		local pool = #people > 0 and people or bots
		if #pool == 0 then resetBall() return end
		local taker = pool[math.random(1, #pool)]
		local centre = BALL_HOME * Vector3.new(1, 0, 1)
		local count = {}
		for _, c in ipairs(actors) do
			local root = getParts(c)
			local team = teamOf(c)
			local target = attackHoop[team].RimCenter.Position * Vector3.new(1, 0, 1)
			local forward = (target - centre)
			forward = forward.Magnitude > 0.1 and forward.Unit or Vector3.zAxis
			local sideways = forward:Cross(Vector3.yAxis)
			local pos
			if c == taker then
				pos = centre - forward * 2
			else
				count[team] = (count[team] or 0) + 1
				local n = count[team]
				local spread = ((n % 2 == 0) and 1 or -1) * math.min(20, 6 + (n // 2) * 7)
				local back = (team == concedingTeam) and 9 or 14
				pos = centre - forward * (back + (n % 3) * 4) + sideways * spread
			end
			c:PivotTo(CFrame.lookAt(Vector3.new(pos.X, root.Position.Y, pos.Z), Vector3.new(target.X, root.Position.Y, target.Z)))
			root.AssemblyLinearVelocity = Vector3.zero
		end
		noGrabUntil = 0
		passFrom, passTo = nil, nil
		giveBall(taker)
		GameFx:FireAllClients("whistle", {team = concedingTeam})
		protectedUntil[taker] = os.clock() + 2.5 -- a fair start: no instant steal
		-- the team that scored has to stay in its own half for a few seconds
		local scoringTeam = nil
		for name in pairs(attackHoop) do if name ~= concedingTeam then scoringTeam = name end end
		if not scoringTeam then return end
		local f = (attackHoop[scoringTeam].RimCenter.Position - centre) * Vector3.new(1, 0, 1)
		f = f.Magnitude > 0.1 and f.Unit or Vector3.zAxis
		local holdUntil = os.clock() + 3
		ball:SetAttribute("KickoffHold", scoringTeam)
		local conn
		conn = RunService.Heartbeat:Connect(function()
			if os.clock() > holdUntil or holder ~= taker or id ~= kickoffId then
				ball:SetAttribute("KickoffHold", nil)
				conn:Disconnect()
				return
			end
			for _, c in ipairs(getActors()) do
				if teamOf(c) == scoringTeam then
					local r = getParts(c)
					if r then
						local along = (r.Position - centre):Dot(f)
						if along > -4 then
							c:PivotTo(r.CFrame - f * (along + 4))
						end
					end
				end
			end
		end)
	end)
end

-- CELEBRATIONS: the scorer celebrates (bigger for a 3). Waits for a dunk to finish landing first,
-- and stops with a short fade as soon as the scorer moves or gets the ball back, so legs never slide.
local celebrating = {} -- character -> celebration track
local function celebrate(character, points)
	local anim = points == 3 and celebrate3Anim or celebrate2Anim
	if anim.AnimationId == "" then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then return end
	local function wantsToMove()
		local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		return humanoid.MoveDirection.Magnitude > 0 or v.Magnitude > 4
	end
	task.spawn(function()
		-- let the dunk landing finish (never cut it off)
		local waitUntil = os.clock() + 2
		while dunkTracks[character] and dunkTracks[character].IsPlaying and os.clock() < waitUntil do
			task.wait()
		end
		if not character.Parent or humanoid.Health <= 0 or holder == character or wantsToMove() then return end
		local old = celebrating[character]
		if old then old:Stop(0.1) end
		local track = playAnim(character, anim, Enum.AnimationPriority.Action3, 0.1)
		if not track then return end
		celebrating[character] = track
		while track.IsPlaying do
			if not character.Parent or humanoid.Health <= 0 or holder == character or wantsToMove() then
				track:Stop(0.2)
				break
			end
			task.wait()
		end
		if celebrating[character] == track then celebrating[character] = nil end
	end)
end

-- scoring: every frame, check if the ball dropped down through a rim
-- (more reliable than a touch zone, which fast balls can skip straight past)
local lastBallPos = ball.Position
local SCORE_RADIUS = 1.1
RunService.Heartbeat:Connect(function()
	local now = ball.Position
	local prev = lastBallPos
	lastBallPos = now
	if holder or shotScored or prev.Y <= now.Y then return end
	for _, hoop in ipairs(hoopsFolder:GetChildren()) do
		local rim = hoop.RimCenter.Position
		if prev.Y > rim.Y and now.Y <= rim.Y then
			local t = (prev.Y - rim.Y) / (prev.Y - now.Y)
			local crossing = prev:Lerp(now, t)
			if ((crossing - rim) * Vector3.new(1, 0, 1)).Magnitude < SCORE_RADIUS then
				shotScored = true
				bump("Makes")
				bump("PointsScored", shotPoints)
				if lastShooter and lastShooter.Parent then
					addPoints(lastShooter, shotPoints)
					box(lastShooter, "pts", shotPoints)
					if lastShotKind == "dunk" then box(lastShooter, "dnk") end
					xp(lastShooter, shotPoints == 3 and Config.XP.ThreePointer or Config.XP.TwoPointer, shotPoints == 3 and "Three!" or "Bucket!")
					if assistTo == lastShooter and assistFrom and assistFrom ~= lastShooter and os.clock() - assistTime < 8 then
						xp(assistFrom, Config.XP.Assist, "Assist!")
						stat(assistFrom, "Ch_Assists", 1)
						box(assistFrom, "ast")
						bump("Assists")
					end
					assistFrom, assistTo = nil, nil
					ScoredEvent:FireAllClients(lastShooter.Name, shotPoints)
					stat(lastShooter, "Cash", Config.CASH.Basket)
					stat(lastShooter, "Ch_Baskets", 1)
					if shotPoints == 3 then stat(lastShooter, "Ch_Threes", 1) end
					if lastShotKind == "dunk" then stat(lastShooter, "Ch_Dunks", 1) end
					celebrate(lastShooter, shotPoints)
				end
				GameFx:FireAllClients("score", {
					name = lastShooter and lastShooter.Name, team = lastShooter and teamOf(lastShooter),
					pts = shotPoints, kind = lastShotKind, pos = rim,
				})
				-- the other team restarts from the centre
				local scorer = lastShooter and teamOf(lastShooter)
				local conceding = nil
				for name, h in pairs(attackHoop) do
					if scorer then
						if name ~= scorer then conceding = name end
					elseif h ~= hoop then
						conceding = name -- work it out from the hoop the ball went through
					end
				end
				kickoff(conceding)
				return
			end
		end
	end
end)

-- tackling: steal the ball from a nearby opponent and knock them down
local function tackle(character)
	if (tackleReadyAt[character] or 0) > os.clock() then return false end
	tackleReadyAt[character] = os.clock() + math.max(0.6, TACKLE_COOLDOWN - Effects.tackleCooldown(perk(character, "Tackling")) * 0.5)
	bump("TackleAttempts")
	if not holder or holder == character then return false end
	if teamOf(holder) and teamOf(holder) == teamOf(character) then return false end -- no tackling teammates
	local myRoot = getParts(character)
	local theirRoot = getParts(holder)
	if not myRoot or not theirRoot then return false end
	if (myRoot.Position - theirRoot.Position).Magnitude > TACKLE_RANGE + Effects.tackleRange(perk(character, "Tackling")) then return false end
	-- someone who just got the ball can't be tackled straight away
	if (protectedUntil[holder] or 0) > os.clock() then return false end
	-- not every tackle works: a missed tackle makes you stumble
	local successChance = math.clamp(TACKLE_SUCCESS + Effects.physicalityTackle(perk(character, "Physicality")) - Effects.dribbleProtect(perk(holder, "Dribbling")), 0.15, 0.85)
	if math.random() > successChance then
		bump("TacklesMissed")
		character:SetAttribute("Knocked", true)
		pickupBlockedUntil[character] = os.clock() + MISS_STUMBLE
		local p = Players:GetPlayerFromCharacter(character)
		if p then KnockedEvent:FireClient(p, -myRoot.CFrame.LookVector * 0.3, MISS_STUMBLE) end
		task.delay(MISS_STUMBLE, function() if character.Parent then character:SetAttribute("Knocked", nil) end end)
		return false
	end

	local victim = holder
	local knockTime = math.max(0.6, KNOCK_TIME - Effects.knockReduction(perk(victim, "Physicality")))
	local push = (theirRoot.Position - myRoot.Position) * Vector3.new(1, 0, 1)
	push = push.Magnitude > 0 and push.Unit or myRoot.CFrame.LookVector

	giveBall(character)
	bump("Steals")
	xp(character, Config.XP.Steal, "Steal!")
	stat(character, "Ch_Steals", 1)
	box(character, "stl")
	GameFx:FireAllClients("steal", {name = character.Name, kind = "STOLEN!"})
	pickupBlockedUntil[victim] = os.clock() + knockTime
	victim:SetAttribute("Knocked", true)
	local victimPlayer = Players:GetPlayerFromCharacter(victim)
	if victimPlayer then
		KnockedEvent:FireClient(victimPlayer, push, knockTime)
	else
		local hum = victim:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.PlatformStand = true
			theirRoot.AssemblyLinearVelocity = push * 30 + Vector3.new(0, 15, 0)
		end
	end
	task.delay(knockTime, function()
		if victim.Parent then
			victim:SetAttribute("Knocked", nil)
			if not victimPlayer then
				local hum = victim:FindFirstChildOfClass("Humanoid")
				if hum then
					hum.PlatformStand = false
					hum:ChangeState(Enum.HumanoidStateType.GettingUp)
				end
			end
		end
	end)
	return true
end

-- PLAYER INPUT
local function charOf(player) return player.Character end

ShootEvent.OnServerEvent:Connect(function(player, action)
	local c = charOf(player)
	if not c or holder ~= c then return end
	if action == "start" then
		if dunking[c] then return end
		if canDunk(c) then task.spawn(dunk, c) return end
		if not chargeStart then
			chargeStart = os.clock()
			startShotAnim(c)
		end
	elseif action == "release" and chargeStart and not dunking[c] then
		shoot(c, os.clock() - chargeStart)
	end
end)
CrossoverEvent.OnServerEvent:Connect(function(player)
	local c = charOf(player)
	if c then crossover(c) end
end)
TackleEvent.OnServerEvent:Connect(function(player)
	local c = charOf(player)
	if c then tackle(c) end
end)
PassEvent.OnServerEvent:Connect(function(player)
	local c = charOf(player)
	if c then pass(c) end
end)

-- BOTS (and other server scripts) use this to play: Actions:Invoke(action, character, value)
local actions = ServerStorage:FindFirstChild("HoopsActions") or Instance.new("BindableFunction")
actions.Name = "HoopsActions"
actions.Parent = ServerStorage
actions.OnInvoke = function(action, character, value)
	if action == "startShot" then
		if holder == character and not chargeStart and not dunking[character] then
			if canDunk(character) then task.spawn(dunk, character) return "dunk" end
			chargeStart = os.clock()
			startShotAnim(character)
			return true
		end
	elseif action == "releaseShot" then
		if holder == character and chargeStart and not dunking[character] then shoot(character, os.clock() - chargeStart) return true end
	elseif action == "crossover" then
		return crossover(character, value)
	elseif action == "kickoff" then
		-- start of a game: a random team (or the one given) gets the ball in the centre
		kickoff(character or (math.random() < 0.5 and "Purple" or "Gold"), 1.2)
		return true
	elseif action == "pass" then
		return pass(character)
	elseif action == "tackle" then
		return tackle(character)
	elseif action == "resetScores" then
		for _, v in ipairs(scores:GetChildren()) do v.Value = 0 end
		for name in pairs(stats:GetAttributes()) do stats:SetAttribute(name, nil) end
		table.clear(boxScore)
		boxDirty = true
		resetBall()
		return true
	elseif action == "resetBall" then
		resetBall()
		return true
	end
	return false
end

Players.PlayerRemoving:Connect(function(player)
	if player.Character and holder == player.Character then resetBall() end
end)
