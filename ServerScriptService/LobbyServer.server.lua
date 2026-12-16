-- Aura Hoops: menu state, parties, matchmaking queues (all servers) and sending matches to private servers.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local LobbyAction = remotes:WaitForChild("LobbyAction")
local LobbyUpdate = remotes:WaitForChild("LobbyUpdate")

local IS_STUDIO = RunService:IsStudio()
local IS_MATCH_SERVER = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
ReplicatedStorage:SetAttribute("ServerKind", IS_MATCH_SERVER and "Match" or "Hub")

local startLocalMatch = ServerStorage:FindFirstChild("StartLocalMatch") or Instance.new("BindableEvent")
startLocalMatch.Name = "StartLocalMatch"
startLocalMatch.Parent = ServerStorage

------------------------------------------------------------------
-- MENU STATE: players in the menu are not on the court
------------------------------------------------------------------
local MENU_SPOT = CFrame.new(-30, 4, 0)
local function setInMenu(player, inMenu)
	player:SetAttribute("InMenu", inMenu)
	local character = player.Character
	if character then
		if inMenu then
			CollectionService:RemoveTag(character, "HoopsActor")
			local ball = workspace:FindFirstChild("Basketball")
			-- drop the ball if they had it
			if ball and ball:GetAttribute("Holder") == character.Name then
				local actions = ServerStorage:FindFirstChild("HoopsActions")
				if actions then pcall(function() actions:Invoke("resetBall") end) end
			end
			character:PivotTo(MENU_SPOT)
		else
			CollectionService:AddTag(character, "HoopsActor")
			-- walk on in your own half, facing the hoop you attack (not the stands)
			local hoops = workspace:FindFirstChild("AuraHoopsCourt") and workspace.AuraHoopsCourt:FindFirstChild("Hoops")
			local attack = ({Purple = "HoopSouth", Gold = "HoopNorth"})[player.Team and player.Team.Name or ""]
			local rim = hoops and attack and hoops:FindFirstChild(attack) and hoops[attack]:FindFirstChild("RimCenter")
			if rim then
				local centre = Vector3.new(0, 0, 0)
				local toRim = (rim.Position - centre) * Vector3.new(1, 0, 1)
				toRim = toRim.Magnitude > 0.1 and toRim.Unit or Vector3.zAxis
				local spot = centre - toRim * 8 + Vector3.new(math.random(-8, 8), 4, 0)
				character:PivotTo(CFrame.lookAt(spot, Vector3.new(rim.Position.X, spot.Y, rim.Position.Z)))
			end
		end
	end
end

------------------------------------------------------------------
-- PARTIES
------------------------------------------------------------------
local partyOf = {}     -- [player] = party
local parties = {}     -- [partyId] = {id, leader, members = {player...}, ticket = nil}

local function partyState(party)
	local members = {}
	for _, m in ipairs(party.members) do
		table.insert(members, {name = m.DisplayName, userId = m.UserId, leader = m == party.leader})
	end
	return {id = party.id, members = members, leaderId = party.leader.UserId,
		queue = party.ticket and {mode = party.ticket.mode, playlist = party.ticket.playlist, since = party.ticket.started} or nil}
end

local function sendParty(party)
	local state = partyState(party)
	for _, m in ipairs(party.members) do
		LobbyUpdate:FireClient(m, {type = "party", party = state})
	end
end

local cancelTicket -- defined below

local function newParty(player)
	local party = {id = HttpService:GenerateGUID(false), leader = player, members = {player}}
	parties[party.id] = party
	partyOf[player] = party
	sendParty(party)
	return party
end

local function leaveParty(player)
	local party = partyOf[player]
	if not party then return end
	if party.ticket then cancelTicket(party, "A party member left") end
	local i = table.find(party.members, player)
	if i then table.remove(party.members, i) end
	partyOf[player] = nil
	if #party.members == 0 then
		parties[party.id] = nil
	else
		if party.leader == player then party.leader = party.members[1] end
		sendParty(party)
	end
end

local function joinParty(player, party)
	if partyOf[player] == party then return end
	if #party.members >= Config.MAX_PARTY then
		LobbyUpdate:FireClient(player, {type = "toast", text = "That party is full"})
		return
	end
	if party.ticket then cancelTicket(party, "Someone joined the party") end
	leaveParty(player)
	table.insert(party.members, player)
	partyOf[player] = party
	sendParty(party)
end

------------------------------------------------------------------
-- MATCHMAKING QUEUES (shared by every server through MemoryStore)
------------------------------------------------------------------
local PREFIX = IS_STUDIO and "STUDIO_" or ""
local maps = {}
local function queueMap(mode, playlist)
	local name = PREFIX .. "AH_Q_" .. mode .. "_" .. playlist
	if not maps[name] then maps[name] = MemoryStoreService:GetSortedMap(name) end
	return maps[name]
end

local function partyMMR(party, playlist)
	local sum = 0
	for _, m in ipairs(party.members) do sum += (m:GetAttribute("MMR_" .. playlist) or Config.START_MMR) end
	return math.floor(sum / #party.members)
end

local function ticketValue(party, t)
	local ids = {}
	for _, m in ipairs(party.members) do table.insert(ids, m.UserId) end
	return {ids = ids, mmr = partyMMR(party, t.playlist), job = game.JobId, t = t.created, botsNow = t.botsNow or nil}
end

function cancelTicket(party, reason)
	local t = party.ticket
	if not t then return end
	party.ticket = nil
	task.spawn(function()
		pcall(function() queueMap(t.mode, t.playlist):RemoveAsync(t.key) end)
	end)
	sendParty(party)
	if reason then
		for _, m in ipairs(party.members) do LobbyUpdate:FireClient(m, {type = "toast", text = "Search stopped: " .. reason}) end
	end
end

local function startTicket(party, mode, playlist, botsNow)
	local size = Config.PLAYLIST_SIZE[playlist]
	if not size or (mode ~= "Ranked" and mode ~= "Unranked") then return end
	if #party.members > size then
		LobbyUpdate:FireClient(party.leader, {type = "toast", text = "Your party is too big for " .. playlist})
		return
	end
	if mode == "Ranked" then
		for _, m in ipairs(party.members) do
			if (m:GetAttribute("Level") or 1) < Config.RANKED_MIN_LEVEL then
				LobbyUpdate:FireClient(party.leader, {type = "toast", text = "Ranked unlocks at Level " .. Config.RANKED_MIN_LEVEL .. (m == party.leader and "" or (" (" .. m.DisplayName .. " isn't there yet)"))})
				return
			end
		end
	end
	if party.ticket then cancelTicket(party) end
	local now = os.time()
	local key = string.format("%012d_%s", now, party.id)
	party.ticket = {key = key, mode = mode, playlist = playlist, created = now, started = workspace:GetServerTimeNow(),
		botsNow = (mode == "Unranked" and botsNow == true) or nil}
	local ok, err = pcall(function()
		queueMap(mode, playlist):SetAsync(key, ticketValue(party, party.ticket), 120)
	end)
	if not ok then
		party.ticket = nil
		LobbyUpdate:FireClient(party.leader, {type = "toast", text = "Matchmaking is busy, try again"})
		warn("Aura Hoops queue error: " .. tostring(err))
	end
	sendParty(party)
end

-- keep our tickets alive while searching
task.spawn(function()
	while true do
		task.wait(30)
		for _, party in pairs(parties) do
			local t = party.ticket
			if t then
				pcall(function() queueMap(t.mode, t.playlist):SetAsync(t.key, ticketValue(party, t), 120) end)
			end
		end
	end
end)

-- tell searching players how many others are searching the same mode (every 5 seconds)
task.spawn(function()
	while true do
		task.wait(5)
		local counted = {}
		for _, party in pairs(parties) do
			local t = party.ticket
			if t then
				local id = t.mode .. "|" .. t.playlist
				if counted[id] == nil then
					local ok, raw = pcall(function() return queueMap(t.mode, t.playlist):GetRangeAsync(Enum.SortDirection.Ascending, 100) end)
					if ok and raw then
						local n = 0
						for _, item in ipairs(raw) do
							if type(item.value) == "table" and item.value.ids and not item.value.claimed then n += #item.value.ids end
						end
						counted[id] = n
					else
						counted[id] = false -- couldn't read the queue: send nothing this time
					end
				end
				if counted[id] then for _, m in ipairs(party.members) do
					LobbyUpdate:FireClient(m, {type = "queueCount", count = counted[id], mode = t.mode})
				end end
			end
		end
	end
end)

------------------------------------------------------------------
-- MATCH FOUND: send the players to a private match server
------------------------------------------------------------------
local function findPlayer(userId)
	return Players:GetPlayerByUserId(userId)
end

local function handleMatch(info)
	-- clear local tickets of parties in this match
	local mine = {}
	for _, teamName in ipairs({"Purple", "Gold"}) do
		for _, id in ipairs(info.teams[teamName]) do
			local p = findPlayer(id)
			if p then
				table.insert(mine, p)
				local party = partyOf[p]
				if party and party.ticket then party.ticket = nil sendParty(party) end
			end
		end
	end
	if #mine == 0 then return end
	for _, p in ipairs(mine) do LobbyUpdate:FireClient(p, {type = "matchFound", mode = info.mode, playlist = info.playlist}) end
	if IS_STUDIO or not info.code then
		-- Studio can't teleport, so play the match right here
		task.wait(2)
		startLocalMatch:Fire(info)
		return
	end
	task.wait(2)
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = info.code
	options:SetTeleportData({match = info})
	local ok, err = pcall(function() TeleportService:TeleportAsync(game.PlaceId, mine, options) end)
	if not ok then
		warn("Aura Hoops teleport failed: " .. tostring(err))
		for _, p in ipairs(mine) do LobbyUpdate:FireClient(p, {type = "toast", text = "Couldn't join the match, please queue again"}) end
	end
end

if not IS_STUDIO then
	pcall(function()
		MessagingService:SubscribeAsync("AH_MatchFound", function(msg)
			local ok, info = pcall(function() return HttpService:JSONDecode(msg.Data) end)
			if ok and type(info) == "table" and info.teams then handleMatch(info) end
		end)
	end)
end

local function announceMatch(info)
	if IS_STUDIO then
		handleMatch(info)
		return
	end
	local ok, code = pcall(function() return TeleportService:ReserveServerAsync(game.PlaceId) end)
	if not ok then warn("Aura Hoops: could not reserve a server: " .. tostring(code)) return end
	info.code = code
	local sent = pcall(function() MessagingService:PublishAsync("AH_MatchFound", HttpService:JSONEncode(info)) end)
	if not sent then handleMatch(info) end -- at least move our own players
end

-- try to build two full teams out of queue entries
local function buildTeams(entries, size)
	local teams = {Purple = {}, Gold = {}}
	local used = {}
	-- biggest parties first so they fit
	table.sort(entries, function(a, b)
		if #a.value.ids ~= #b.value.ids then return #a.value.ids > #b.value.ids end
		return a.value.t < b.value.t
	end)
	for _, e in ipairs(entries) do
		local n = #e.value.ids
		local target = nil
		if #teams.Purple + n <= size and (#teams.Purple <= #teams.Gold or #teams.Gold + n > size) then
			target = "Purple"
		elseif #teams.Gold + n <= size then
			target = "Gold"
		end
		if target then
			for _, id in ipairs(e.value.ids) do table.insert(teams[target], id) end
			table.insert(used, e)
		end
		if #teams.Purple == size and #teams.Gold == size then break end
	end
	return teams, used
end

local function claim(map, entries, matchId)
	local claimed = {}
	for _, e in ipairs(entries) do
		local ok, result = pcall(function()
			return map:UpdateAsync(e.key, function(old)
				if old == nil or old.claimed then return nil end
				old.claimed = matchId
				return old
			end, 60)
		end)
		if ok and result and result.claimed == matchId then
			table.insert(claimed, e)
		else
			-- someone else got one of them: give the rest back
			for _, c in ipairs(claimed) do
				pcall(function()
					map:UpdateAsync(c.key, function(old)
						if old and old.claimed == matchId then old.claimed = nil return old end
						return nil
					end, 120)
				end)
			end
			return false
		end
	end
	for _, e in ipairs(entries) do pcall(function() map:RemoveAsync(e.key) end) end
	return true
end

local function runMatchmaker(mode, playlist)
	local size = Config.PLAYLIST_SIZE[playlist]
	local map = queueMap(mode, playlist)
	local ok, raw = pcall(function() return map:GetRangeAsync(Enum.SortDirection.Ascending, 100) end)
	if not ok or not raw then return end
	local now = os.time()
	local entries = {}
	for _, item in ipairs(raw) do
		local v = item.value
		if type(v) == "table" and not v.claimed and v.ids and now - (v.t or now) < 600 then
			table.insert(entries, {key = item.key, value = v})
		end
	end
	if #entries == 0 then return end
	-- only the server holding the oldest ticket builds the match (stops two servers racing)
	local anchor = entries[1]
	if anchor.value.job ~= game.JobId then return end
	local waited = now - anchor.value.t
	local pool = entries
	if mode == "Ranked" then
		-- the longer you wait, the wider the skill range we accept
		local window = 100 + waited * 8
		pool = {}
		for _, e in ipairs(entries) do
			if math.abs(e.value.mmr - anchor.value.mmr) <= window then table.insert(pool, e) end
		end
	end
	local teams, used = buildTeams(pool, size)
	local full = #teams.Purple == size and #teams.Gold == size
	local withBots = false
	if not full then
		if mode == "Unranked" and (waited >= Config.UNRANKED_BOT_WAIT or anchor.value.botsNow) then
			withBots = true
		else
			return
		end
	end
	-- make sure the oldest party is in it
	local anchorIn = false
	for _, e in ipairs(used) do if e == anchor then anchorIn = true end end
	if not anchorIn then return end
	local matchId = HttpService:GenerateGUID(false)
	if not claim(map, used, matchId) then return end
	local info = {
		matchId = matchId, mode = mode, playlist = playlist, teams = teams,
		bots = {Purple = size - #teams.Purple, Gold = size - #teams.Gold},
	}
	if withBots then
		for _, m in ipairs(Players:GetPlayers()) do
			if table.find(anchor.value.ids, m.UserId) then
				LobbyUpdate:FireClient(m, {type = "toast", text = "Filling empty spots with bots"})
			end
		end
	end
	announceMatch(info)
end

task.spawn(function()
	while true do
		task.wait(2)
		local active = {}
		for _, party in pairs(parties) do
			if party.ticket then active[party.ticket.mode .. "|" .. party.ticket.playlist] = party.ticket end
		end
		for _, t in pairs(active) do
			task.spawn(runMatchmaker, t.mode, t.playlist)
		end
	end
end)

------------------------------------------------------------------
-- PLAYERS JOINING / LEAVING
------------------------------------------------------------------
Players.PlayerAdded:Connect(function(player)
	if IS_MATCH_SERVER then
		player:SetAttribute("InMenu", false)
		return
	end
	player:SetAttribute("InMenu", true)
	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		if player:GetAttribute("InMenu") then setInMenu(player, true) end
	end)
	if player.Character then setInMenu(player, true) end
	-- Roblox parties: players who joined together start in the same party
	local joined = false
	local partyId = player.PartyId
	if partyId and partyId ~= "" then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.PartyId == partyId and partyOf[other] and #partyOf[other].members < Config.MAX_PARTY then
				local party = partyOf[other]
				table.insert(party.members, player)
				partyOf[player] = party
				sendParty(party)
				joined = true
				break
			end
		end
	end
	if not joined then newParty(player) end
	-- pressed PLAY AGAIN at the end of a match: start searching the same mode straight away
	local ok, join = pcall(function() return player:GetJoinData() end)
	local again = ok and join and type(join.TeleportData) == "table" and join.TeleportData.requeue
	if type(again) == "table" and type(again.mode) == "string" and type(again.playlist) == "string" then
		task.delay(3, function()
			local party = partyOf[player]
			if player.Parent and party and party.leader == player and not party.ticket then
				startTicket(party, again.mode, again.playlist, again.mode == "Unranked")
				LobbyUpdate:FireClient(player, {type = "toast", text = "Searching for your next game..."})
			end
		end)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	leaveParty(player)
end)

------------------------------------------------------------------
-- WHAT THE MENU CAN ASK FOR
------------------------------------------------------------------
local pendingInvites = {} -- [invitee] = {[partyId] = true}
local lastInvite = {}

LobbyAction.OnServerEvent:Connect(function(player, msg)
	if type(msg) ~= "table" or type(msg.action) ~= "string" then return end
	local a = msg.action
	if a == "playAgain" then
		-- remembered for the end-of-match teleport (match servers) or queued right now (Studio)
		player:SetAttribute("PlayAgain", true)
		if not IS_MATCH_SERVER then
			local party = partyOf[player]
			local mode, playlist = msg.mode, msg.playlist
			if party and party.leader == player and type(mode) == "string" and type(playlist) == "string" then
				startTicket(party, mode, playlist, mode == "Unranked")
			end
		end
		return
	end
	if a == "resultsDone" then
		-- closed the results with MENU: the match server can send everyone back sooner
		player:SetAttribute("ResultsDone", true)
		return
	end
	if IS_MATCH_SERVER then return end
	local party = partyOf[player]
	if a == "freeplay" then
		-- keep the hub court playable: matches get their own server and court, so this one has a cap
		local onCourt = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= player and p:GetAttribute("InMenu") == false then onCourt += 1 end
		end
		if onCourt >= Config.FREE_PLAY_MAX then
			LobbyUpdate:FireClient(player, {type = "toast", text = "The court is full! Hit PLAY > VS BOTS for your own court"})
			return
		end
		if party and party.ticket then cancelTicket(party) end
		-- a player who joined before BallServer made the teams has none (and can't play): put them on the smaller team
		if not player.Team then
			local Teams = game:GetService("Teams")
			local best, fewest
			for _, name in ipairs({"Purple", "Gold"}) do
				local t = Teams:FindFirstChild(name)
				if t and (not fewest or #t:GetPlayers() < fewest) then best, fewest = t, #t:GetPlayers() end
			end
			if best then player.Team = best end
		end
		setInMenu(player, false)
	elseif a == "menu" then
		setInMenu(player, true)
	elseif a == "queue" then
		if party and party.leader == player then
			startTicket(party, msg.mode, msg.playlist, msg.botsNow == true)
		else
			LobbyUpdate:FireClient(player, {type = "toast", text = "Only the party leader can start a search"})
		end
	elseif a == "cancel" then
		if party then cancelTicket(party, player.DisplayName .. " cancelled") end
	elseif a == "invite" then
		local target = type(msg.userId) == "number" and Players:GetPlayerByUserId(msg.userId)
		if not target or target == player or not party then return end
		if lastInvite[player] and os.clock() - lastInvite[player] < 2 then return end
		lastInvite[player] = os.clock()
		pendingInvites[target] = pendingInvites[target] or {}
		pendingInvites[target][party.id] = true
		LobbyUpdate:FireClient(target, {type = "invite", from = player.DisplayName, partyId = party.id})
		LobbyUpdate:FireClient(player, {type = "toast", text = "Invite sent to " .. target.DisplayName})
	elseif a == "accept" then
		local p = type(msg.partyId) == "string" and parties[msg.partyId]
		if p and pendingInvites[player] and pendingInvites[player][msg.partyId] then
			pendingInvites[player][msg.partyId] = nil
			joinParty(player, p)
		end
	elseif a == "leave" then
		leaveParty(player)
		newParty(player)
	elseif a == "refresh" then
		if party then sendParty(party) end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	pendingInvites[player] = nil
	lastInvite[player] = nil
end)

-- after a match in Studio (or a free-play return) players go back to the menu
local backToMenu = ServerStorage:FindFirstChild("BackToMenu") or Instance.new("BindableEvent")
backToMenu.Name = "BackToMenu"
backToMenu.Parent = ServerStorage
backToMenu.Event:Connect(function(player)
	if player and player.Parent then
		setInMenu(player, true)
		LobbyUpdate:FireClient(player, {type = "showMenu"})
		local party = partyOf[player]
		if party then sendParty(party) end
	end
end)
