-- Aura Hoops: games.
--  * Hub servers run "free play" games on a loop for players who leave the menu.
--  * Match servers (and Studio test matches) run one queued game: teams from matchmaking,
--    bots for empty unranked spots, overtime if tied, ranked points, then everyone goes back to the menu.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Teams = game:GetService("Teams")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local scores = ReplicatedStorage:WaitForChild("TeamScores")
local actions = ServerStorage:WaitForChild("HoopsActions")
local award = ServerStorage:WaitForChild("AwardXP")
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local MatchEnded = remotes:WaitForChild("MatchEnded")
local MatchResult = remotes:WaitForChild("MatchResult")
local GameFx = remotes:WaitForChild("GameFx")
local rankedResult = ServerStorage:WaitForChild("RankedResult", 30)
local botControl = ServerStorage:WaitForChild("BotControl", 30)
local backToMenu = ServerStorage:WaitForChild("BackToMenu", 30)
local startLocalMatch = ServerStorage:WaitForChild("StartLocalMatch", 30)

local IS_MATCH_SERVER = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0

ReplicatedStorage:SetAttribute("MatchTime", Config.MATCH_LENGTH)
ReplicatedStorage:SetAttribute("MatchState", "Playing")
ReplicatedStorage:SetAttribute("MatchMode", "Free Play")

local function setJumbotronLine(text)
	local arena = workspace:FindFirstChild("Arena")
	local box = arena and arena:FindFirstChild("Jumbotron") and arena.Jumbotron:FindFirstChild("Box")
	if not box then return end
	for _, g in ipairs(box:GetChildren()) do
		if g:IsA("SurfaceGui") then
			local frame = g:FindFirstChildOfClass("Frame")
			local clock = frame and frame:FindFirstChild("Clock")
			if frame and not clock then
				clock = Instance.new("TextLabel")
				clock.Name = "Clock"
				clock.Size = UDim2.new(1, 0, 0.12, 0)
				clock.Position = UDim2.new(0, 0, 0.86, 0)
				clock.BackgroundTransparency = 1
				clock.Font = Enum.Font.GothamBold
				clock.TextScaled = true
				clock.TextColor3 = Color3.fromRGB(255, 200, 40)
				clock.Parent = frame
			end
			if clock then clock.Text = text end
		end
	end
end

local function addStat(player, stat, n)
	local s = ServerStorage:FindFirstChild("AddStat")
	if s then s:Fire(player, stat, n) end
end

local function onCourt(player)
	return player.Team ~= nil and not player:GetAttribute("InMenu")
end

-- AFK CHECK: how far each player moved during this game. Standing still all game = no rewards.
local AFK_MIN_STUDS = 60
local moved = {}
local lastPos = {}
local function trackMovement()
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and onCourt(player) then
			local last = lastPos[player]
			if last then moved[player] = (moved[player] or 0) + math.min(25, ((root.Position - last) * Vector3.new(1, 0, 1)).Magnitude) end
			lastPos[player] = root.Position
		else
			lastPos[player] = nil
		end
	end
end
local function wasActive(player) return (moved[player] or 0) >= AFK_MIN_STUDS end
Players.PlayerRemoving:Connect(function(p) moved[p] = nil lastPos[p] = nil end)

-- PRACTICE: Free Play with nobody on the other team. The screens show "PRACTICE" and no rewards are given.
local function teamsOnCourt()
	local count = {Purple = 0, Gold = 0}
	for _, player in ipairs(Players:GetPlayers()) do
		if onCourt(player) and count[player.Team.Name] then count[player.Team.Name] += 1 end
	end
	return count
end
local function updatePractice()
	if ReplicatedStorage:GetAttribute("MatchMode") ~= "Free Play" then
		ReplicatedStorage:SetAttribute("Practice", nil)
		return
	end
	local c = teamsOnCourt()
	ReplicatedStorage:SetAttribute("Practice", (c.Purple == 0 or c.Gold == 0) or nil)
end
task.spawn(function()
	while true do
		updatePractice()
		task.wait(1)
	end
end)

------------------------------------------------------------------
-- one game on the clock. `stopFlag` lets a queued match interrupt free play.
------------------------------------------------------------------
local interrupt = false
local function playClock(seconds, allowOvertime)
	actions:Invoke("resetScores")
	actions:Invoke("kickoff") -- tip-off: one team starts with the ball in the centre
	ReplicatedStorage:SetAttribute("MatchState", "Playing")
	local timeLeft = seconds
	table.clear(moved)
	table.clear(lastPos)
	while timeLeft > 0 do
		if interrupt then return false end
		trackMovement()
		ReplicatedStorage:SetAttribute("MatchTime", timeLeft)
		setJumbotronLine(string.format("%d:%02d", timeLeft // 60, timeLeft % 60))
		task.wait(1)
		timeLeft -= 1
	end
	ReplicatedStorage:SetAttribute("MatchTime", 0)
	GameFx:FireAllClients("buzzer", {})
	if allowOvertime and scores.Purple.Value == scores.Gold.Value then
		-- next basket wins (up to 2 minutes)
		ReplicatedStorage:SetAttribute("MatchState", "Overtime")
		setJumbotronLine("OVERTIME - NEXT BASKET WINS")
		local t = 0
		while scores.Purple.Value == scores.Gold.Value and t < 120 do
			task.wait(0.25)
			t += 0.25
		end
	end
	return true
end

local function winnerName()
	local purple, gold = scores.Purple.Value, scores.Gold.Value
	return purple > gold and "Purple" or (gold > purple and "Gold" or nil), purple, gold
end

------------------------------------------------------------------
-- QUEUED MATCH
------------------------------------------------------------------
local function placeTeams()
	for _, player in ipairs(Players:GetPlayers()) do
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if root and player.Team then
			local z = player.Team.Name == "Purple" and -14 or 14
			root.CFrame = CFrame.lookAt(Vector3.new(math.random(-10, 10), 4, z), Vector3.new(0, 4, 0))
		end
	end
end

local startTotals = {}
local function runQueuedMatch(info, isLocal)
	local mode, playlist = info.mode, info.playlist
	local size = Config.PLAYLIST_SIZE[playlist] or 3
	ReplicatedStorage:SetAttribute("MatchMode", mode .. " " .. playlist)
	ReplicatedStorage:SetAttribute("MatchState", "Starting")
	setJumbotronLine(string.upper(mode) .. " " .. playlist)
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("PlayAgain", nil)
		p:SetAttribute("ResultsDone", nil)
	end

	-- wait for everyone to arrive (up to 25 seconds on a real match server)
	local expected = {}
	for _, teamName in ipairs({"Purple", "Gold"}) do
		for _, id in ipairs(info.teams[teamName] or {}) do expected[id] = teamName end
	end
	local waitUntil = os.clock() + (isLocal and 0 or 25)
	repeat
		local allHere = true
		for id in pairs(expected) do if not Players:GetPlayerByUserId(id) then allHere = false end end
		if allHere then break end
		task.wait(0.5)
	until os.clock() > waitUntil

	-- put players on their teams
	local present = {Purple = 0, Gold = 0}
	for _, player in ipairs(Players:GetPlayers()) do
		local teamName = expected[player.UserId]
		if teamName then
			player.Team = Teams:FindFirstChild(teamName)
			player:SetAttribute("InMenu", false)
			if player.Character then
				game:GetService("CollectionService"):AddTag(player.Character, "HoopsActor")
			end
			present[teamName] += 1
		elseif isLocal then
			-- in a Studio test, anyone not in the match watches from the menu
			player:SetAttribute("InMenu", true)
		end
	end
	-- unranked: bots fill any empty spot. Their difficulty depends on the players' levels,
	-- so brand-new players get Rookie bots they can actually beat.
	ReplicatedStorage:SetAttribute("Practice", nil)
	if botControl then
		botControl:Invoke("clear")
		if mode == "Unranked" then
			local sum, n = 0, 0
			for _, player in ipairs(Players:GetPlayers()) do
				if expected[player.UserId] then
					sum += player:GetAttribute("Level") or 1
					n += 1
				end
			end
			local botLevel = Config.botLevelFor(n > 0 and sum / n or 1)
			ReplicatedStorage:SetAttribute("BotLevel", botLevel)
			for _, teamName in ipairs({"Purple", "Gold"}) do
				local missing = size - present[teamName]
				if missing > 0 then botControl:Invoke("spawn", teamName, missing, botLevel) end
			end
		end
	end
	placeTeams()

	-- note everyone's XP and cash now, so the results can show what this game earned
	startTotals = {}
	for _, player in ipairs(Players:GetPlayers()) do
		startTotals[player] = {xp = player:GetAttribute("TotalXP") or 0, cash = player:GetAttribute("Cash") or 0}
	end
	-- 3, 2, 1
	for i = 3, 1, -1 do
		ReplicatedStorage:SetAttribute("MatchState", "Countdown " .. i)
		setJumbotronLine(tostring(i))
		task.wait(1)
	end
	playClock(Config.MATCH_LENGTH_QUEUED, true)

	local winner, purple, gold = winnerName()
	ReplicatedStorage:SetAttribute("MatchState", "Finished")
	setJumbotronLine(winner and (winner:upper() .. " WINS!") or "TIE GAME!")

	-- each team's average MMR (for ranked points)
	local avg = {}
	for _, teamName in ipairs({"Purple", "Gold"}) do
		local sum, n = 0, 0
		for _, player in ipairs(Players:GetPlayers()) do
			if player.Team and player.Team.Name == teamName and expected[player.UserId] then
				sum += player:GetAttribute("MMR_" .. playlist) or Config.START_MMR
				n += 1
			end
		end
		avg[teamName] = n > 0 and sum / n or Config.START_MMR
	end

	-- rewards: XP and cash the player had before this point were noted when the game started
	local changes = {}
	local afk = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local teamName = expected[player.UserId]
		if teamName then
			local won = winner == teamName
			if not wasActive(player) then
				afk[player] = true -- stood still all game: no XP or cash
			elseif won then
				award:Fire(player, Config.XP.Win, "You won!")
				addStat(player, "Wins", 1)
			else
				award:Fire(player, Config.XP.Loss, winner and "Game played" or "Tie game")
				addStat(player, "Losses", 1)
			end
			-- going AFK can't dodge a ranked loss, but an AFK player never gains rank
			if mode == "Ranked" and winner and rankedResult and not (afk[player] and won) then
				local other = teamName == "Purple" and "Gold" or "Purple"
				changes[player] = rankedResult:Invoke(player, playlist, won, avg[other])
			end
		end
	end
	task.wait(1) -- let the rewards land before we add them up
	for _, player in ipairs(Players:GetPlayers()) do
		local teamName = expected[player.UserId]
		if teamName then
			-- someone who arrived after the start has no starting totals: count from what they have now
			local before = startTotals[player] or {xp = player:GetAttribute("TotalXP") or 0, cash = player:GetAttribute("Cash") or 0}
			MatchResult:FireClient(player, {
				mode = mode, playlist = playlist, won = winner == teamName, tie = winner == nil,
				purple = purple, gold = gold, team = teamName,
				change = changes[player], mmr = player:GetAttribute("MMR_" .. playlist),
				played = player:GetAttribute("Played_" .. playlist),
				xp = math.max(0, (player:GetAttribute("TotalXP") or 0) - (before.xp or 0)),
				cash = math.max(0, (player:GetAttribute("Cash") or 0) - (before.cash or 0)),
				afk = afk[player] or nil,
				canRequeue = true,
			})
		end
	end
	-- MVP screen, then the results with PLAY AGAIN. Stay up to 35 s so there's time to read them,
	-- but move on as soon as everyone has pressed PLAY AGAIN or MENU.
	task.wait(8)
	local waited = 8
	while waited < 35 do
		local allDone = true
		for id in pairs(expected) do
			local p = Players:GetPlayerByUserId(id)
			if p and not (p:GetAttribute("PlayAgain") or p:GetAttribute("ResultsDone")) then allDone = false end
		end
		if allDone then break end
		task.wait(0.5)
		waited += 0.5
	end
	task.wait(1)
	if botControl then botControl:Invoke("clear") end
	actions:Invoke("resetScores")

	-- back to the menu
	if isLocal then
		for _, player in ipairs(Players:GetPlayers()) do
			if backToMenu then backToMenu:Fire(player) end
		end
		ReplicatedStorage:SetAttribute("MatchMode", "Free Play")
	else
		-- back to a hub server. Players who pressed PLAY AGAIN start searching the same mode as soon as they land.
		local again, rest = {}, {}
		for _, p in ipairs(Players:GetPlayers()) do
			table.insert(p:GetAttribute("PlayAgain") and again or rest, p)
		end
		local function send(list, data)
			if #list == 0 then return end
			local options = Instance.new("TeleportOptions")
			if data then options:SetTeleportData(data) end
			local ok = pcall(function() TeleportService:TeleportAsync(game.PlaceId, list, options) end)
			if not ok then
				for _, p in ipairs(list) do p:Kick("Match over! Rejoin Aura Hoops to play again.") end
			end
		end
		send(again, {requeue = {mode = mode, playlist = playlist}})
		send(rest, nil)
	end
end

------------------------------------------------------------------
-- START-UP
------------------------------------------------------------------
if IS_MATCH_SERVER then
	-- read the match details the hub sent with the players
	local info
	local function readJoin(player)
		if info then return end
		local ok, join = pcall(function() return player:GetJoinData() end)
		if ok and join and join.SourcePlaceId == game.PlaceId and type(join.TeleportData) == "table" and type(join.TeleportData.match) == "table" then
			info = join.TeleportData.match
		end
	end
	Players.PlayerAdded:Connect(readJoin)
	for _, p in ipairs(Players:GetPlayers()) do readJoin(p) end
	local t = 0
	while not info and t < 60 do task.wait(0.5) t += 0.5 end
	if info then
		runQueuedMatch(info, false)
	else
		for _, p in ipairs(Players:GetPlayers()) do p:Kick("Match could not start. Please rejoin.") end
	end
	return
end

-- HUB: queued matches in Studio run right here
local pendingLocal = nil
startLocalMatch.Event:Connect(function(info)
	pendingLocal = info
	interrupt = true
end)

while true do
	if pendingLocal then
		local info = pendingLocal
		pendingLocal = nil
		interrupt = false
		runQueuedMatch(info, true)
	else
		-- FREE PLAY game
		ReplicatedStorage:SetAttribute("MatchMode", "Free Play")
		local finished = playClock(Config.MATCH_LENGTH, false)
		if finished then
			local winner, purple, gold = winnerName()
			ReplicatedStorage:SetAttribute("MatchState", "Intermission")
			setJumbotronLine(winner and (winner:upper() .. " WINS!") or "TIE GAME!")
			-- rewards only for a real game (players on both teams) and only if you actually played
			local c = teamsOnCourt()
			local realGame = c.Purple > 0 and c.Gold > 0
			for _, player in ipairs(Players:GetPlayers()) do
				if onCourt(player) and realGame and wasActive(player) then
					if winner == nil then
						award:Fire(player, Config.XP.Loss, "Tie game")
						addStat(player, "Losses", 1)
					elseif player.Team.Name == winner then
						award:Fire(player, Config.XP.Win, "You won!")
						addStat(player, "Wins", 1)
					else
						award:Fire(player, Config.XP.Loss, "Game played")
						addStat(player, "Losses", 1)
					end
				end
			end
			if realGame then MatchEnded:FireAllClients(winner, purple, gold) end
			local t = 0
			while t < Config.INTERMISSION and not pendingLocal do task.wait(0.5) t += 0.5 end
		end
	end
end
