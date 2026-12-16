-- Aura Hoops: computer players that fill empty spots in unranked matches.
-- ServerStorage.BotControl:Invoke("spawn", teamName, count) / Invoke("clear")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local actions = ServerStorage:WaitForChild("HoopsActions")
local ball = workspace:WaitForChild("Basketball")
local hoops = workspace:WaitForChild("AuraHoopsCourt"):WaitForChild("Hoops")

local TEAMS = {
	Purple = {attack = hoops.HoopSouth.RimCenter.Position, defend = hoops.HoopNorth.RimCenter.Position, color = Color3.fromRGB(120, 40, 200), shorts = Color3.fromRGB(60, 20, 110)},
	Gold = {attack = hoops.HoopNorth.RimCenter.Position, defend = hoops.HoopSouth.RimCenter.Position, color = Color3.fromRGB(240, 190, 30), shorts = Color3.fromRGB(120, 90, 10)},
}
local NAMES = {"Dre", "Marcus", "Tyrell", "Jamal", "Kenji", "Leo", "Mateo", "Omar", "Rico", "Theo", "Vince", "Zeke",
	"Andre", "Blake", "Cyrus", "Darius", "Eli", "Felix", "Hugo", "Isaiah", "Jace", "Kai", "Nico", "Quinn"}
local SKIN = {
	Color3.fromRGB(255, 220, 177), Color3.fromRGB(234, 184, 146), Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36), Color3.fromRGB(100, 60, 30), Color3.fromRGB(70, 42, 22),
}

local folder = workspace:FindFirstChild("Bots") or Instance.new("Folder")
folder.Name = "Bots"
folder.Parent = workspace

local bots = {}
local usedNames = {}

local function gauss()
	return math.sqrt(-2 * math.log(math.max(1e-6, math.random()))) * math.cos(2 * math.pi * math.random())
end
local function flatDist(a, b) return ((a - b) * Vector3.new(1, 0, 1)).Magnitude end
local function flat(v) return v * Vector3.new(1, 0, 1) end

local function pickName()
	local free = {}
	for _, n in ipairs(NAMES) do if not usedNames[n] then table.insert(free, n) end end
	local n = #free > 0 and free[math.random(1, #free)] or ("Baller" .. math.random(10, 99))
	usedNames[n] = true
	return n
end

local function nameTag(model, name, color)
	local head = model:FindFirstChild("Head")
	if not head then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "NameTag"
	-- sized in studs (not pixels) so far-away tags shrink instead of piling on top of each other
	bb.Size = UDim2.new(4.5, 0, 0.8, 0)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.MaxDistance = 60
	bb.AlwaysOnTop = false
	local t = Instance.new("TextLabel")
	t.Size = UDim2.new(1, 0, 1, 0)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	t.Text = name .. " (BOT)"
	t.Parent = bb
	bb.Parent = head
end

-- difficulty for this match (MatchServer picks it from the players' levels)
local difficulty = Config.BOT_LEVELS.Pro

local function dress(model, teamName)
	-- team kit plus a random headband and shoes from the shop, so bots don't look like default avatars
	local dressBot = ServerStorage:FindFirstChild("DressBot")
	if not dressBot then return end
	local function pick(cat)
		local list = {}
		for _, item in ipairs(Config.ITEMS) do
			if item.cat == cat and item.source == "Shop" then table.insert(list, item.id) end
		end
		return #list > 0 and list[math.random(1, #list)] or nil
	end
	pcall(function()
		dressBot:Invoke(model, {
			Kit = {a = TEAMS[teamName].color, b = TEAMS[teamName].shorts, c = Color3.new(1, 1, 1)},
			Headband = math.random() < 0.6 and pick("Headband") or nil,
			Shoes = pick("Shoes"),
		})
	end)
end

local function spawnBot(teamName, index)
	local info = TEAMS[teamName]
	local skin = SKIN[math.random(1, #SKIN)]
	local desc = Instance.new("HumanoidDescription")
	desc.TorsoColor = info.color
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.LeftLegColor = info.shorts
	desc.RightLegColor = info.shorts
	desc.HeadColor = skin
	desc.HeightScale = 0.95 + math.random() * 0.15
	desc.WidthScale = 0.9 + math.random() * 0.15
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok then warn("Aura Hoops bot error: " .. tostring(model)) return end
	local name = pickName()
	model.Name = name
	model:SetAttribute("Team", teamName)
	model:SetAttribute("IsBot", true)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.WalkSpeed = difficulty.speed + math.random() * 1.5
	end
	model:SetAttribute("BotTackle", difficulty.tackleSuccess)
	model:SetAttribute("BotDunk", difficulty.dunkMake)
	model:SetAttribute("Level", math.random(1, 30)) -- the number on the back of the jersey
	nameTag(model, name, info.color:Lerp(Color3.new(1, 1, 1), 0.3))
	local side = (info.defend.Z > 0) and 1 or -1
	model:PivotTo(CFrame.new((index - 2) * 6, 4, side * 14))
	model.Parent = folder
	pcall(function() model.HumanoidRootPart:SetNetworkOwner(nil) end)
	CollectionService:AddTag(model, "HoopsActor")
	task.defer(dress, model, teamName)
	table.insert(bots, {model = model, team = teamName, index = index, shooting = false,
		skill = difficulty.shotSpread * (0.8 + math.random() * 0.4), nextMove = 0})
end

local function clear()
	for _, b in ipairs(bots) do if b.model then b.model:Destroy() end end
	bots = {}
	usedNames = {}
end

local control = ServerStorage:FindFirstChild("BotControl") or Instance.new("BindableFunction")
control.Name = "BotControl"
control.Parent = ServerStorage
control.OnInvoke = function(action, teamName, n, level)
	if action == "spawn" and TEAMS[teamName] then
		difficulty = Config.BOT_LEVELS[level or "Pro"] or Config.BOT_LEVELS.Pro
		for i = 1, (n or 0) do spawnBot(teamName, i) end
		return #bots
	elseif action == "clear" then
		clear()
		return 0
	end
end

-- everyone on a team, sorted so each defender gets a fixed player to guard
local function teamList(team)
	local list = {}
	for _, a in ipairs(CollectionService:GetTagged("HoopsActor")) do
		if a:GetAttribute("Team") == team and a:FindFirstChild("HumanoidRootPart") then table.insert(list, a) end
	end
	table.sort(list, function(a, b) return a.Name < b.Name end)
	return list
end

-- spread-out attacking spots around the hoop (corners, wings, top, elbows, posts)
local SPOTS = {
	Vector3.new(-17, 0, 3), Vector3.new(17, 0, 3), Vector3.new(-12, 0, 14), Vector3.new(12, 0, 14),
	Vector3.new(0, 0, 20), Vector3.new(-6, 0, 9), Vector3.new(6, 0, 9), Vector3.new(0, 0, 4),
}
local function attackSpot(info, slot)
	local s = SPOTS[((slot - 1) % #SPOTS) + 1]
	local inward = info.attack.Z > 0 and -1 or 1 -- from the hoop towards half court
	return Vector3.new(info.attack.X + s.X, info.attack.Y, info.attack.Z + s.Z * inward)
end

task.spawn(function()
	while true do
		task.wait(0.15)
		if #bots > 0 then
			local holderName = ball:GetAttribute("Holder")
			local holderTeam = ball:GetAttribute("HolderTeam")
			local holderModel = nil
			if holderName then
				for _, a in ipairs(CollectionService:GetTagged("HoopsActor")) do
					if a.Name == holderName then holderModel = a break end
				end
			end
			local rosters = {Purple = teamList("Purple"), Gold = teamList("Gold")}
			for _, b in ipairs(bots) do
				local m = b.model
				local hum = m and m:FindFirstChildOfClass("Humanoid")
				local root = m and m:FindFirstChild("HumanoidRootPart")
				if hum and root and m.Parent and not m:GetAttribute("Knocked") then
					local info = TEAMS[b.team]
					local other = b.team == "Purple" and "Gold" or "Purple"
					local pos = root.Position
					local mine = rosters[b.team]
					local myIndex = table.find(mine, m) or b.index
					if holderModel == m then
						if not b.shooting then
							local d = flatDist(pos, info.attack)
							-- is someone right on me?
							local pressured = false
							for _, o in ipairs(rosters[other]) do
								local r = o:FindFirstChild("HumanoidRootPart")
								if r and (r.Position - pos).Magnitude < 6 then pressured = true end
							end
							local wantShot = (d < 9) or (d < 16 and not pressured and math.random() < 0.25)
								or (d < 24 and not pressured and math.random() < 0.08) or (d < 30 and math.random() < 0.015)
							if pressured and math.random() < 0.06 then
								actions:Invoke("crossover", m, math.random() < 0.5 and -1 or 1)
							elseif pressured and d > 12 and math.random() < 0.03 then
								actions:Invoke("spin", m) -- spin past the defender
							elseif pressured and wantShot and d > 12 and math.random() < 0.5 and actions:Invoke("stepback", m) then
								-- step back first, shoot on a later tick with the space it made
							elseif wantShot then
								b.shooting = true
								hum:MoveTo(pos)
								local r = actions:Invoke("startShot", m)
								if r == "dunk" then
									task.delay(0.5, function() b.shooting = false end)
								else
									-- aim for the middle of the green, with a miss spread that depends on difficulty
									local hold = math.max(0.3, Config.METER_TIME * Config.GREEN_CENTER + gauss() * b.skill)
									task.delay(hold, function()
										actions:Invoke("releaseShot", m)
										b.shooting = false
									end)
								end
							elseif (pressured and math.random() < 0.15) or math.random() < 0.03 then
								actions:Invoke("pass", m)
							else
								-- drive to the hoop, curving to the side away from defenders
								local lane = ((myIndex % 2 == 0) and 1 or -1) * 4
								hum:MoveTo(info.attack + Vector3.new(lane, 0, 0) + flat(pos - info.attack).Unit * 3)
							end
						end
					elseif holderModel and holderTeam == b.team then
						-- get open in your own spot
						hum:MoveTo(attackSpot(info, myIndex))
					elseif ball:GetAttribute("KickoffHold") == b.team then
						-- we just scored: set up in our own half while they bring it up
						local toOwn = flat(info.defend)
						toOwn = toOwn.Magnitude > 0.1 and toOwn.Unit or Vector3.zAxis
						hum:MoveTo(toOwn * (12 + (myIndex % 3) * 5) + Vector3.new(((myIndex % 2 == 0) and 1 or -1) * (4 + myIndex * 3), 0, 0))
					else
						-- DEFENCE: man-to-man. Guard "your" player, standing between them and your hoop.
						local opponents = rosters[other]
						local mark = #opponents > 0 and opponents[((myIndex - 1) % #opponents) + 1] or nil
						if holderModel and holderTeam == other then
							-- whoever is closest to the ball carrier helps on the ball too
							local hRoot = holderModel:FindFirstChild("HumanoidRootPart")
							if hRoot then
								local closest, best = nil, math.huge
								for _, t in ipairs(mine) do
									local r = t:FindFirstChild("HumanoidRootPart")
									if r and not t:GetAttribute("Knocked") then
										local dd = flatDist(r.Position, hRoot.Position)
										if dd < best then closest, best = t, dd end
									end
								end
								if closest == m then mark = holderModel end
							end
						end
						if mark and mark:FindFirstChild("HumanoidRootPart") then
							local mPos = mark.HumanoidRootPart.Position
							local toHoop = flat(info.defend - mPos)
							local guardPos = mPos + (toHoop.Magnitude > 0.1 and toHoop.Unit or Vector3.zero) * (mark == holderModel and 2.5 or 4)
							hum:MoveTo(guardPos)
							if mark == holderModel and flatDist(pos, mPos) < 6 then
								if ball:GetAttribute("Charging") and math.random() < difficulty.blockRate * 6 then
									actions:Invoke("block", m) -- jump at a shooter
								elseif math.random() < difficulty.tackleRate then
									actions:Invoke("tackle", m)
								end
							end
						elseif not holderModel then
							-- loose ball: the two closest go for it, the rest get back
							local closer = 0
							for _, t in ipairs(mine) do
								local r = t:FindFirstChild("HumanoidRootPart")
								if r and t ~= m and flatDist(r.Position, ball.Position) < flatDist(pos, ball.Position) then closer += 1 end
							end
							if closer < 2 then hum:MoveTo(ball.Position) else hum:MoveTo(attackSpot(info, myIndex)) end
						end
						if not holderModel then
							local closer = 0
							for _, t in ipairs(mine) do
								local r = t:FindFirstChild("HumanoidRootPart")
								if r and t ~= m and flatDist(r.Position, ball.Position) < flatDist(pos, ball.Position) then closer += 1 end
							end
							if closer < 2 then hum:MoveTo(ball.Position) end
						end
					end
				end
			end
		end
	end
end)
