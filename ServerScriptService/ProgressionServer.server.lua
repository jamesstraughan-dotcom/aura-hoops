-- Aura Hoops: levels, XP, perks, rebirth, Robux levels and saving.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local SpendPerk = remotes:WaitForChild("SpendPerk")
local RebirthRemote = remotes:WaitForChild("Rebirth")
local ResetPerks = remotes:WaitForChild("ResetPerks")
local XPGained = remotes:WaitForChild("XPGained")
local BuyItem = remotes:WaitForChild("BuyItem")
local EquipItem = remotes:WaitForChild("EquipItem")
local TutorialDoneRemote = remotes:FindFirstChild("TutorialDone") or Instance.new("RemoteEvent")
TutorialDoneRemote.Name = "TutorialDone"
TutorialDoneRemote.Parent = remotes
local UseBoosterRemote = remotes:FindFirstChild("UseBooster") or Instance.new("RemoteEvent")
UseBoosterRemote.Name = "UseBooster"
UseBoosterRemote.Parent = remotes

local store
local storeOk = pcall(function() store = DataStoreService:GetDataStore("AuraHoopsPlayers_v1") end)
local winsBoard, pointsBoard
pcall(function()
	winsBoard = DataStoreService:GetOrderedDataStore("AllTimeWins_v1")
	pointsBoard = DataStoreService:GetOrderedDataStore("AllTimePoints_v1")
end)
local hasPass = {} -- [player] = true if they own the Baller Pass

local data = {}      -- [player] = table
local loaded = {}    -- [player] = true once their data loaded safely

local function defaultData()
	local d = {Level = 1, XP = 0, Rebirths = 0, Perks = {}, Purchases = {},
		Cash = 0, PlaySeconds = 0, Owned = {}, Equipped = {},
		PassXP = 0, PassClaimed = 0, FreeClaimed = 0, Wins = 0, TotalPoints = 0, Ranked = {},
		WinStreak = 0, BestStreak = 0, LastLoginDay = 0, LoginStreak = 0, Daily = {day = 0, list = {}, bonus = false},
		TotalXP = 0, TutorialDone = false, TutorialSeen = false, Referred = {}, GroupClaimed = false,
		Boosters = {}, BoostUntil = {}}
	for _, p in ipairs(Config.PERKS) do d.Perks[p.id] = 0 end
	return d
end

local function pointsEarned(d)
	return (d.Level - 1) * Config.PERK_POINTS_PER_LEVEL
end
local function pointsSpent(d)
	local n = 0
	for _, v in pairs(d.Perks) do n += v end
	return n
end

-- copy the data onto the player and their character so every script (and the UI) can read it
local function publish(player)
	local d = data[player]
	if not d then return end
	player:SetAttribute("Level", d.Level)
	player:SetAttribute("XP", d.XP)
	player:SetAttribute("XPNeeded", d.Level >= Config.MAX_LEVEL and 0 or Config.xpToNext(d.Level))
	player:SetAttribute("Rebirths", d.Rebirths)
	player:SetAttribute("PerkPoints", pointsEarned(d) - pointsSpent(d))
	player:SetAttribute("Cash", d.Cash)
	for _, pl in ipairs(Config.PLAYLISTS) do
		local r = d.Ranked[pl.id]
		player:SetAttribute("MMR_" .. pl.id, r and r.mmr or Config.START_MMR)
		player:SetAttribute("Played_" .. pl.id, r and r.played or 0)
		player:SetAttribute("RankWins_" .. pl.id, r and r.wins or 0)
	end
	player:SetAttribute("Owned", HttpService:JSONEncode(d.Owned))
	player:SetAttribute("PassXP", d.PassXP)
	player:SetAttribute("PassTier", math.min(Config.PASS_TIERS, d.PassXP // Config.PASS_XP_PER_TIER))
	player:SetAttribute("HasPass", hasPass[player] == true)
	player:SetAttribute("Boosters", HttpService:JSONEncode(d.Boosters or {}))
	for kind in pairs(Config.BOOSTERS) do
		-- when the booster runs out, in server time (so the screen can count down)
		local left = ((d.BoostUntil or {})[kind] or 0) - os.time()
		player:SetAttribute("BoostEnds_" .. kind, left > 0 and workspace:GetServerTimeNow() + left or 0)
	end
	player:SetAttribute("Wins", d.Wins)
	player:SetAttribute("TotalPoints", d.TotalPoints)
	player:SetAttribute("WinStreak", d.WinStreak or 0)
	player:SetAttribute("LoginStreak", d.LoginStreak or 0)
	player:SetAttribute("TotalXP", d.TotalXP or 0)
	player:SetAttribute("TutorialDone", d.TutorialDone == true)
	player:SetAttribute("TutorialSeen", d.TutorialSeen == true)
	player:SetAttribute("GroupClaimed", d.GroupClaimed == true)
	local ch = {}
	for _, c in ipairs(d.Daily and d.Daily.list or {}) do
		local def = Config.CHALLENGES_BY_ID and Config.CHALLENGES_BY_ID[c.id]
		if def then table.insert(ch, {text = string.format(def.text, def.goal), progress = c.progress, goal = def.goal, done = c.done}) end
	end
	player:SetAttribute("Challenges", HttpService:JSONEncode(ch))
	player:SetAttribute("NextCashIn", Config.PLAYTIME_SECONDS - (d.PlaySeconds % Config.PLAYTIME_SECONDS))
	for _, cat in ipairs(Config.CATEGORIES) do
		player:SetAttribute("Equipped_" .. cat, d.Equipped[cat])
	end
	for _, p in ipairs(Config.PERKS) do
		player:SetAttribute("Assigned_" .. p.id, d.Perks[p.id] or 0)
	end
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local lvl = ls:FindFirstChild("Level")
		if not lvl then
			lvl = Instance.new("IntValue")
			lvl.Name = "Level"
			lvl.Parent = ls
		end
		lvl.Value = d.Level
	end
	local character = player.Character
	if character then
		for _, p in ipairs(Config.PERKS) do
			character:SetAttribute("Perk_" .. p.id, (d.Perks[p.id] or 0) + d.Rebirths * Config.REBIRTH_BONUS)
		end
	end
end

-- BOOSTERS: is a 2x XP / 2x cash booster running?
local function boosted(d, kind)
	return ((d.BoostUntil or {})[kind] or 0) > os.time()
end
-- cash earned from playing (2x while a Cash booster runs)
local function earnCash(d, amount)
	if boosted(d, "Cash2") then amount *= 2 end
	d.Cash += amount
	return amount
end

-- BALLER PASS: give one reward entry. skipCash = this cash was already paid out by the old pass
local function grant(d, reward, skipCash)
	if reward.item then
		local item = Config.ITEM_BY_ID[reward.item]
		if not item then return nil end
		d.Owned[reward.item] = true
		-- nothing on in that slot yet? put the new thing on straight away
		if d.Equipped[item.cat] == nil then d.Equipped[item.cat] = reward.item end
		return item.name
	elseif reward.cash then
		if skipCash then return nil end
		d.Cash += reward.cash
		return "+$" .. reward.cash
	elseif reward.booster and Config.BOOSTERS[reward.booster] then
		d.Boosters = d.Boosters or {}
		d.Boosters[reward.booster] = (d.Boosters[reward.booster] or 0) + (reward.count or 1)
		return (reward.count or 1) .. "x " .. Config.BOOSTERS[reward.booster].name .. " booster"
	end
	return nil
end

-- older saves used a different reward list: hand out what they're owed under the new one
-- (items they already have stay; cash they already got isn't paid twice)
local function migratePass(d)
	if d.PassVersion == Config.PASS_VERSION then return end
	d.OldFreeClaimed = d.FreeClaimed or 0 -- old free track: cash at every 5th tier up to here
	d.OldPaidClaimed = d.PassClaimed or 0 -- old pass track: claimed up to this tier
	d.FreeClaimed = 0
	d.PassClaimed = 0
	d.PassVersion = Config.PASS_VERSION
end

-- hand out every reward the player has reached and not been given yet
local function claimPass(player)
	local d = data[player]
	if not d then return end
	migratePass(d)
	local tier = math.min(Config.PASS_TIERS, d.PassXP // Config.PASS_XP_PER_TIER)
	local messages = {}
	-- free track: everyone
	while d.FreeClaimed < tier do
		d.FreeClaimed += 1
		for _, r in ipairs(Config.PASS_FREE[d.FreeClaimed] or {}) do
			-- the old free track only paid cash on every 5th tier, so only those were already paid
			local paidBefore = d.FreeClaimed % 5 == 0 and d.FreeClaimed <= (d.OldFreeClaimed or 0)
			local got = grant(d, r, paidBefore)
			if got then table.insert(messages, "Tier " .. d.FreeClaimed .. ": " .. got) end
		end
	end
	-- premium track: pass owners
	if hasPass[player] then
		while d.PassClaimed < tier do
			d.PassClaimed += 1
			for _, r in ipairs(Config.PASS_PREMIUM[d.PassClaimed] or {}) do
				local got = grant(d, r, d.PassClaimed <= (d.OldPaidClaimed or 0))
				if got then table.insert(messages, "Tier " .. d.PassClaimed .. ": " .. got) end
			end
		end
	end
	if #messages > 0 then
		XPGained:FireClient(player, 0, "BALLER PASS  " .. messages[#messages] .. (#messages > 1 and ("  (+" .. (#messages - 1) .. " more)") or ""), true)
	end
end

local checkLevelRewards -- set further down
local function addXP(player, amount, reason)
	local d = data[player]
	if not d or amount <= 0 then return end
	if boosted(d, "XP2") then
		amount *= 2
		reason = reason and (reason .. " (2x)") or reason
	end
	d.TotalXP = (d.TotalXP or 0) + amount
	-- pass owners fill the pass 25% faster
	local passAmount = math.floor(amount * (hasPass[player] and (1 + Config.PASS_OWNER_XP_BONUS) or 1) + 0.5)
	d.PassXP = math.min(d.PassXP + passAmount, Config.PASS_TIERS * Config.PASS_XP_PER_TIER)
	claimPass(player)
	if d.Level >= Config.MAX_LEVEL then
		publish(player)
		XPGained:FireClient(player, amount, reason, false)
		return
	end
	d.XP += amount
	local leveledUp = false
	while d.Level < Config.MAX_LEVEL and d.XP >= Config.xpToNext(d.Level) do
		d.XP -= Config.xpToNext(d.Level)
		d.Level += 1
		leveledUp = true
	end
	if d.Level >= Config.MAX_LEVEL then d.XP = 0 end
	publish(player)
	XPGained:FireClient(player, amount, reason, leveledUp)
	if leveledUp and checkLevelRewards then task.spawn(checkLevelRewards, player) end
end

local function addLevels(player, levels)
	local d = data[player]
	if not d then return end
	d.Level = math.min(Config.MAX_LEVEL, d.Level + levels)
	if d.Level >= Config.MAX_LEVEL then d.XP = 0 end
	publish(player)
	XPGained:FireClient(player, 0, "+" .. levels .. " Levels!", true)
	if checkLevelRewards then task.spawn(checkLevelRewards, player) end
end

-- SAVING, with a SESSION LOCK: the saved data remembers which server is using it (_lock).
-- Another server won't load it while it's locked, and a server that lost the lock can't overwrite it,
-- so hopping between servers quickly can't lose progress or copy items.
local LOCK_STALE = 1800      -- a lock older than this belongs to a server that crashed
local LOCK_WAIT_TRIES = 12   -- wait up to ~30 s for the old server to finish saving (its shutdown save gets 25 s at most)
local saving = 0             -- saves in progress (BindToClose waits for these)

-- write the player's data. release = true when they're leaving. Returns true if it was written.
local function writeData(player, release)
	local d = data[player]
	if not d or not loaded[player] or not storeOk then return false end
	saving += 1
	local written = false
	local ok, err = pcall(function()
		store:UpdateAsync("User_" .. player.UserId, function(old)
			if type(old) == "table" and type(old._lock) == "table" and old._lock.job ~= game.JobId then
				written = false
				return nil -- another server owns this data now: don't overwrite it
			end
			local copy = table.clone(d)
			copy._lock = (not release) and {job = game.JobId, t = os.time()} or nil
			written = true
			return copy, {player.UserId}
		end)
	end)
	saving -= 1
	if not ok then
		warn("Aura Hoops: could not save " .. player.Name .. ": " .. tostring(err))
		return false
	end
	if not written then warn("Aura Hoops: " .. player.Name .. "'s data is open on another server, not saved here") end
	return written
end

local function save(player, release)
	local d = data[player]
	if not d or not loaded[player] or not storeOk then return end
	-- all-time leaderboards
	if winsBoard and d.Wins > 0 then pcall(function() winsBoard:SetAsync("User_" .. player.UserId, d.Wins) end) end
	if pointsBoard and d.TotalPoints > 0 then pcall(function() pointsBoard:SetAsync("User_" .. player.UserId, d.TotalPoints) end) end
	writeData(player, release)
end

local function load(player)
	local d = defaultData()
	local ok = false
	if storeOk then
		for attempt = 1, LOCK_WAIT_TRIES + 1 do
			local saved, lockedElsewhere = nil, false
			local force = attempt > LOCK_WAIT_TRIES -- waited long enough: take the lock over
			ok = pcall(function()
				store:UpdateAsync("User_" .. player.UserId, function(old)
					if type(old) == "table" and type(old._lock) == "table" and old._lock.job ~= game.JobId
						and os.time() - (old._lock.t or 0) < LOCK_STALE and not force then
						lockedElsewhere = true
						return nil
					end
					saved = old
					local new = type(old) == "table" and old or {}
					new._lock = {job = game.JobId, t = os.time()}
					return new, {player.UserId}
				end)
			end)
			if ok and not lockedElsewhere then
				if type(saved) == "table" then
					for k, v in pairs(saved) do
						if k ~= "_lock" then d[k] = v end
					end
					for _, p in ipairs(Config.PERKS) do d.Perks[p.id] = d.Perks[p.id] or 0 end
					d.Purchases = d.Purchases or {}
					local fresh = defaultData()
					for k, v in pairs(fresh) do if d[k] == nil then d[k] = v end end
				end
				break
			end
			if not player.Parent then return end
			ok = false
			if attempt <= LOCK_WAIT_TRIES then task.wait(2.5) end
		end
	end
	if not player.Parent then
		-- they left while we were loading: hand the lock straight back
		if ok then
			data[player], loaded[player] = d, true
			writeData(player, true)
			data[player], loaded[player] = nil, nil
		end
		return
	end
	d.Boosters = d.Boosters or {}
	d.BoostUntil = d.BoostUntil or {}
	migratePass(d)
	data[player] = d
	-- only save later if loading worked, so we never overwrite good data with an empty profile
	loaded[player] = ok
	if not ok then warn("Aura Hoops: progress could not be loaded for " .. player.Name .. " (it won't be saved this session)") end
	publish(player)
end

local function checkPass(player)
	local ok, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, Config.PASS_ID)
	end)
	hasPass[player] = ok and owns or false
end

Players.PlayerAdded:Connect(function(player)
	checkPass(player)
	load(player)
	claimPass(player)
	publish(player)
	player.CharacterAdded:Connect(function()
		task.wait() -- let other scripts set up the character first
		publish(player)
	end)
	if player.Character then publish(player) end
end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(load, p) end

Players.PlayerRemoving:Connect(function(player)
	save(player, true)
	data[player] = nil
	loaded[player] = nil
	hasPass[player] = nil
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do task.spawn(save, p, true) end
	-- wait until every save has finished (Roblox gives us up to 30 seconds)
	local t = 0
	task.wait(0.5)
	while saving > 0 and t < 25 do task.wait(0.25) t += 0.25 end
end)

task.spawn(function()
	while true do
		task.wait(120)
		for _, p in ipairs(Players:GetPlayers()) do task.spawn(save, p) end
	end
end)

-- PERKS
SpendPerk.OnServerEvent:Connect(function(player, perkId)
	local d = data[player]
	if not d or type(perkId) ~= "string" or d.Perks[perkId] == nil then return end
	if pointsEarned(d) - pointsSpent(d) <= 0 then return end
	if d.Perks[perkId] >= Config.POINTS_PER_PERK then return end
	d.Perks[perkId] += 1
	publish(player)
end)

ResetPerks.OnServerEvent:Connect(function(player)
	local d = data[player]
	if not d then return end
	for k in pairs(d.Perks) do d.Perks[k] = 0 end
	publish(player)
end)

RebirthRemote.OnServerEvent:Connect(function(player)
	local d = data[player]
	if not d or d.Level < Config.MAX_LEVEL or d.Rebirths >= Config.MAX_REBIRTHS then return end
	d.Rebirths += 1
	d.Level = 1
	d.XP = 0
	for k in pairs(d.Perks) do d.Perks[k] = 0 end
	publish(player)
	XPGained:FireClient(player, 0, "REBIRTH " .. d.Rebirths .. "! All perks +" .. d.Rebirths * Config.REBIRTH_BONUS, true)
	save(player)
end)

-- ROBUX: instant levels
local levelsForProduct = {}
for _, p in ipairs(Config.PRODUCTS) do
	if p.productId ~= 0 then levelsForProduct[p.productId] = p.levels end
end
local itemForProduct = {}
for itemId, productId in pairs(Config.ITEM_PRODUCTS) do itemForProduct[productId] = itemId end
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local levels = levelsForProduct[receipt.ProductId]
	local itemId = itemForProduct[receipt.ProductId]
	if not player or not (levels or itemId) or not data[player] or not loaded[player] then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local d = data[player]
	if d.Purchases[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already given
	end
	-- record the purchase and the new level together; only confirm once that's saved
	local oldLevel, oldXP, hadItem = d.Level, d.XP, itemId and d.Owned[itemId]
	d.Purchases[receipt.PurchaseId] = true
	if levels then
		d.Level = math.min(Config.MAX_LEVEL, d.Level + levels)
		if d.Level >= Config.MAX_LEVEL then d.XP = 0 end
	else
		d.Owned[itemId] = true
	end
	local ok = storeOk and writeData(player, false)
	if not ok then
		d.Purchases[receipt.PurchaseId] = nil
		d.Level, d.XP = oldLevel, oldXP
		if itemId and not hadItem then d.Owned[itemId] = nil end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if itemId then d.Equipped[Config.ITEM_BY_ID[itemId].cat] = itemId end
	publish(player)
	XPGained:FireClient(player, 0, levels and ("+" .. levels .. " Levels!") or ("Unlocked " .. Config.ITEM_BY_ID[itemId].name .. "!"), true)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- other server scripts give XP through this: AwardXP:Fire(player, amount, reason)
local award = ServerStorage:FindFirstChild("AwardXP") or Instance.new("BindableEvent")
award.Name = "AwardXP"
award.Parent = ServerStorage
award.Event:Connect(function(player, amount, reason)
	if typeof(player) == "Instance" and player:IsA("Player") then addXP(player, amount, reason) end
end)
-- for testing in Studio only: give levels without Robux
local testLevels = ServerStorage:FindFirstChild("TestAddLevels") or Instance.new("BindableEvent")
testLevels.Name = "TestAddLevels"
testLevels.Parent = ServerStorage
testLevels.Event:Connect(function(player, n)
	if game:GetService("RunService"):IsStudio() then addLevels(player, n) end
end)

-- SHOP: buy with cash
BuyItem.OnServerEvent:Connect(function(player, itemId)
	local d = data[player]
	local item = type(itemId) == "string" and Config.ITEM_BY_ID[itemId]
	if not d or not item or item.source ~= "Shop" or d.Owned[itemId] then return end
	local price = Config.priceOf(item)
	if d.Cash < price then return end
	d.Cash -= price
	d.Owned[itemId] = true
	d.Equipped[item.cat] = itemId
	publish(player)
	XPGained:FireClient(player, 0, "Unlocked " .. item.name .. "!", true)
end)

-- LOCKER: equip an item you own, or take a category off (itemId = nil)
EquipItem.OnServerEvent:Connect(function(player, category, itemId)
	local d = data[player]
	if not d or type(category) ~= "string" or not table.find(Config.CATEGORIES, category) then return end
	if itemId == nil then
		d.Equipped[category] = nil
	else
		local item = type(itemId) == "string" and Config.ITEM_BY_ID[itemId]
		if not item or item.cat ~= category or not d.Owned[itemId] then return end
		d.Equipped[category] = itemId
	end
	publish(player)
end)

-- BALLER PASS bought in game
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if passId == Config.PASS_ID and purchased then
		hasPass[player] = true
		claimPass(player)
		publish(player)
		XPGained:FireClient(player, 0, "BALLER PASS UNLOCKED!", true)
	end
end)

-- WINS + POINTS for the all-time boards: AddStat:Fire(player, "Wins" or "TotalPoints", amount)
local addStat = ServerStorage:FindFirstChild("AddStat") or Instance.new("BindableEvent")
addStat.Name = "AddStat"
addStat.Parent = ServerStorage
local GameFx = remotes:WaitForChild("GameFx")

-- DAILY CHALLENGES
local function today() return os.time() // 86400 end
local function refreshDaily(player)
	local d = data[player]
	if not d then return end
	d.Daily = d.Daily or {day = 0, list = {}, bonus = false}
	if d.Daily.day == today() then return end
	local rng = Random.new(today() * 7919 + player.UserId % 100000)
	local pool = table.clone(Config.CHALLENGES)
	local list = {}
	for _ = 1, math.min(Config.CHALLENGES_PER_DAY, #pool) do
		local c = table.remove(pool, rng:NextInteger(1, #pool))
		table.insert(list, {id = c.id, progress = 0, done = false})
	end
	d.Daily = {day = today(), list = list, bonus = false}
end

local function challengeProgress(player, id, amount)
	local d = data[player]
	if not d then return end
	refreshDaily(player)
	local changed = false
	for _, c in ipairs(d.Daily.list) do
		local def = Config.CHALLENGES_BY_ID[c.id]
		if c.id == id and not c.done and def then
			c.progress = math.min(def.goal, c.progress + amount)
			changed = true
			if c.progress >= def.goal then
				c.done = true
				local got = earnCash(d, Config.CHALLENGE_REWARD.cash)
				GameFx:FireClient(player, "challenge", {text = string.format(def.text, def.goal), cash = got, xp = Config.CHALLENGE_REWARD.xp})
				addXP(player, Config.CHALLENGE_REWARD.xp, "Challenge done!")
			end
		end
	end
	if changed and not d.Daily.bonus then
		local all = true
		for _, c in ipairs(d.Daily.list) do if not c.done then all = false end end
		if all then
			d.Daily.bonus = true
			local got = earnCash(d, Config.CHALLENGE_ALL_BONUS.cash)
			GameFx:FireClient(player, "challenge", {text = "ALL DAILY CHALLENGES DONE!", cash = got, xp = Config.CHALLENGE_ALL_BONUS.xp})
			addXP(player, Config.CHALLENGE_ALL_BONUS.xp, "Daily bonus!")
		end
	end
	if changed then publish(player) end
end

-- DAILY LOGIN REWARD
local function dailyLogin(player)
	local d = data[player]
	if not d or not loaded[player] then return end
	local t = today()
	if d.LastLoginDay == t then return end
	if d.LastLoginDay == t - 1 then
		d.LoginStreak = (d.LoginStreak or 0) + 1
	else
		d.LoginStreak = 1
	end
	d.LastLoginDay = t
	local dayIndex = ((d.LoginStreak - 1) % #Config.DAILY_LOGIN) + 1
	local cash = Config.DAILY_LOGIN[dayIndex]
	d.Cash += cash
	publish(player)
	task.delay(3, function()
		if player.Parent then GameFx:FireClient(player, "daily", {streak = d.LoginStreak, day = dayIndex, cash = cash, rewards = Config.DAILY_LOGIN}) end
	end)
end

-- FREE LEVEL REWARDS: hand them out (and put them on) as soon as you reach the level
checkLevelRewards = function(player, quiet)
	local d = data[player]
	if not d then return end
	local levels = {}
	for level in pairs(Config.LEVEL_REWARDS) do table.insert(levels, level) end
	table.sort(levels)
	for _, level in ipairs(levels) do
		local id = Config.LEVEL_REWARDS[level]
		local item = Config.ITEM_BY_ID[id]
		if item and d.Level >= level and not d.Owned[id] then
			d.Owned[id] = true
			d.Equipped[item.cat] = id
			publish(player)
			if not quiet then
				task.wait(1.2)
				if player.Parent then GameFx:FireClient(player, "unlock", {id = id, name = item.name, cat = item.cat, level = level}) end
			end
		end
	end
end

-- INVITES: you joined from a friend's invite and they're here = you both get cash (once per friend)
local function inviteReward(player)
	local ok, join = pcall(function() return player:GetJoinData() end)
	local fromId = ok and join and tonumber(join.ReferredByPlayerId) or 0
	if fromId == 0 or fromId == player.UserId then return end
	local inviter = Players:GetPlayerByUserId(fromId)
	-- your friend may have only just joined too: give their save a moment to load
	local t = 0
	while inviter and inviter.Parent and not loaded[inviter] and t < 30 do task.wait(0.5) t += 0.5 end
	local d, di = data[player], inviter and data[inviter]
	if not d or not di or not loaded[player] or not loaded[inviter] then return end
	di.Referred = di.Referred or {}
	local key = tostring(player.UserId)
	if di.Referred[key] then return end
	di.Referred[key] = true
	di.Cash += Config.INVITE_REWARD
	d.Cash += Config.INVITE_REWARD
	publish(player)
	publish(inviter)
	XPGained:FireClient(inviter, 0, player.DisplayName .. " joined from your invite! +$" .. Config.INVITE_REWARD, false)
	XPGained:FireClient(player, 0, "You joined " .. inviter.DisplayName .. "! +$" .. Config.INVITE_REWARD, false)
end

Players.PlayerAdded:Connect(function(player)
	local t = 0
	while not data[player] and t < 30 do task.wait(0.5) t += 0.5 end
	refreshDaily(player)
	dailyLogin(player)
	checkLevelRewards(player, true)
	publish(player)
	inviteReward(player)
end)

-- GROUP REWARD (only when Config.GROUP_ID is set)
local ClaimGroup = remotes:FindFirstChild("ClaimGroup") or Instance.new("RemoteEvent")
ClaimGroup.Name = "ClaimGroup"
ClaimGroup.Parent = remotes
local groupChecking = {}
ClaimGroup.OnServerEvent:Connect(function(player)
	local d = data[player]
	if not d or d.GroupClaimed or Config.GROUP_ID == 0 or groupChecking[player] then return end
	groupChecking[player] = true -- the group check waits on Roblox, so ignore repeat presses until it answers
	local ok, inGroup = pcall(function() return player:IsInGroupAsync(Config.GROUP_ID) end)
	if not ok then ok, inGroup = pcall(function() return player:IsInGroup(Config.GROUP_ID) end) end
	groupChecking[player] = nil
	if data[player] ~= d or d.GroupClaimed then return end
	if ok and inGroup then
		d.GroupClaimed = true
		d.Cash += Config.GROUP_REWARD
		publish(player)
		XPGained:FireClient(player, 0, "Thanks for joining the group! +$" .. Config.GROUP_REWARD, true)
	else
		XPGained:FireClient(player, 0, "Join the group first, then press the button again", false)
	end
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		local t = 0
		while not data[p] and t < 30 do task.wait(0.5) t += 0.5 end
		refreshDaily(p) dailyLogin(p) publish(p)
	end)
end

-- AddStat:Fire(player, stat, amount, reason)
--  Wins / Losses / TotalPoints / Cash / Ch_<challengeId>
addStat.Event:Connect(function(player, stat, amount, reason)
	local d = typeof(player) == "Instance" and data[player]
	if not d or type(stat) ~= "string" or type(amount) ~= "number" then return end
	if stat == "TotalPoints" then
		d.TotalPoints += amount
	elseif stat == "Wins" then
		d.Wins += amount
		d.WinStreak = (d.WinStreak or 0) + 1
		d.BestStreak = math.max(d.BestStreak or 0, d.WinStreak)
		local winCash = earnCash(d, Config.CASH.Win)
		if d.WinStreak >= 2 then
			local bonus = math.min(Config.STREAK_BONUS_MAX, Config.STREAK_BONUS_PER_WIN * (d.WinStreak - 1))
			addXP(player, math.floor(Config.XP.Win * bonus), d.WinStreak .. " WIN STREAK!")
		end
		XPGained:FireClient(player, 0, "+$" .. winCash .. " for the win!", false)
		challengeProgress(player, "Wins", 1)
		challengeProgress(player, "Games", 1)
	elseif stat == "Losses" then
		d.WinStreak = 0
		local lossCash = earnCash(d, Config.CASH.Loss)
		XPGained:FireClient(player, 0, "+$" .. lossCash .. " for playing", false)
		challengeProgress(player, "Games", 1)
	elseif stat == "Cash" then
		earnCash(d, amount)
	elseif stat:sub(1, 3) == "Ch_" then
		challengeProgress(player, stat:sub(4), amount)
		return
	else
		return
	end
	publish(player)
end)

-- CASH FROM PLAYING: $50 for every 30 minutes
task.spawn(function()
	while true do
		task.wait(10)
		for _, player in ipairs(Players:GetPlayers()) do
			local d = data[player]
			if d then
				local before = d.PlaySeconds // Config.PLAYTIME_SECONDS
				d.PlaySeconds += 10
				if d.PlaySeconds // Config.PLAYTIME_SECONDS > before then
					local got = earnCash(d, Config.PLAYTIME_CASH)
					XPGained:FireClient(player, 0, "+$" .. got .. " for playing!", false)
				end
				publish(player)
			end
		end
	end
end)

-- BOOSTERS: use one you own (adds 30 minutes; using another while one runs adds more time)
UseBoosterRemote.OnServerEvent:Connect(function(player, kind)
	local d = data[player]
	local def = type(kind) == "string" and Config.BOOSTERS[kind]
	if not d or not def then return end
	d.Boosters = d.Boosters or {}
	d.BoostUntil = d.BoostUntil or {}
	if (d.Boosters[kind] or 0) <= 0 then return end
	d.Boosters[kind] -= 1
	d.BoostUntil[kind] = math.max(os.time(), d.BoostUntil[kind] or 0) + def.seconds
	publish(player)
	XPGained:FireClient(player, 0, def.name .. " BOOSTER ON! (" .. def.seconds // 60 .. " min)", true)
end)

-- TUTORIAL: finishing the how-to-play training pays out once
TutorialDoneRemote.OnServerEvent:Connect(function(player, kind)
	local d = data[player]
	if not d then return end
	if kind == "seen" then
		d.TutorialSeen = true -- skipped: don't pop it up again
		publish(player)
		return
	end
	if d.TutorialDone then return end
	-- the last training step is a dunk, so no dunk this session = training not finished
	if not player:GetAttribute("HasDunked") then return end
	d.TutorialSeen = true
	d.TutorialDone = true
	d.Cash += Config.CASH.Tutorial
	addXP(player, Config.XP.Tutorial, "Training complete!")
	publish(player)
end)

-- for testing in Studio only
local testCash = ServerStorage:FindFirstChild("TestAddCash") or Instance.new("BindableEvent")
testCash.Name = "TestAddCash"
testCash.Parent = ServerStorage
testCash.Event:Connect(function(player, n)
	if game:GetService("RunService"):IsStudio() and data[player] then
		data[player].Cash += n
		publish(player)
	end
end)
local testPass = ServerStorage:FindFirstChild("TestGivePass") or Instance.new("BindableEvent")
testPass.Name = "TestGivePass"
testPass.Parent = ServerStorage
testPass.Event:Connect(function(player)
	if game:GetService("RunService"):IsStudio() and data[player] then
		hasPass[player] = true
		claimPass(player)
		publish(player)
	end
end)
-- RANKED: RankedResult:Invoke(player, playlist, won, opponentAverageMMR) -> mmr change
local rankedResult = ServerStorage:FindFirstChild("RankedResult") or Instance.new("BindableFunction")
rankedResult.Name = "RankedResult"
rankedResult.Parent = ServerStorage
rankedResult.OnInvoke = function(player, playlist, won, oppMMR)
	local d = data[player]
	if not d or not Config.PLAYLIST_SIZE[playlist] then return 0 end
	local r = d.Ranked[playlist]
	if not r then
		r = {mmr = Config.START_MMR, played = 0, wins = 0}
		d.Ranked[playlist] = r
	end
	local placing = r.played < Config.PLACEMENT_MATCHES
	local k = placing and Config.MMR_K_PLACEMENT or Config.MMR_K
	local expected = 1 / (1 + 10 ^ (((oppMMR or r.mmr) - r.mmr) / 400))
	local change = math.floor(k * ((won and 1 or 0) - expected) + 0.5)
	if won and change < 1 then change = 1 end
	if not won and change > -1 then change = -1 end
	r.mmr = math.max(0, r.mmr + change)
	r.played += 1
	if won then r.wins += 1 end
	publish(player)
	return change
end