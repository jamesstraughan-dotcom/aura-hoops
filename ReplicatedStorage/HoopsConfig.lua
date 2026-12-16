-- Aura Hoops: shared settings for levels, perks, rebirth and the shop.
-- Used by the server (ProgressionServer, BallServer) and by the player scripts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = {}

Config.MAX_LEVEL = 80
Config.POINTS_PER_PERK = 10     -- you can put up to 10 points into each perk
Config.REBIRTH_BONUS = 2        -- each rebirth gives every perk +2 for free
Config.MAX_REBIRTHS = 5         -- so a perk can reach 10 + 2*5 = 20 at most
Config.PERK_POINTS_PER_LEVEL = 1

Config.PERKS = {
	{id = "Accuracy",    name = "Shooting Accuracy", info = "Bigger green window"},
	{id = "Range",       name = "Shooting Range",    info = "Long shots go in more often"},
	{id = "Dribbling",   name = "Dribbling",         info = "Harder to tackle you"},
	{id = "Physicality", name = "Physicality",       info = "Stronger tackles, get up faster"},
	{id = "Passing",     name = "Passing",           info = "Faster, longer passes"},
	{id = "Tackling",    name = "Tackling",          info = "Longer reach, faster tackles"},
	{id = "Stamina",     name = "Stamina",           info = "Sprint for longer"},
}

-- XP you get for each action
Config.XP = {
	TwoPointer = 25,
	ThreePointer = 40,
	Assist = 20,          -- your pass led to a basket (creating a chance)
	PassCompleted = 3,    -- a pass your teammate caught
	Steal = 10,
	Interception = 10,
	Block = 15,
	Tutorial = 100,       -- finishing the how-to-play training (once)
	Win = 150,
	Loss = 40,            -- you still get something for playing the game
}

-- XP needed to go from `level` to the next level
function Config.xpToNext(level)
	return 100 + 25 * level
end

-- Robux shop: instant levels. Put the Developer Product IDs here once they exist.
Config.PRODUCTS = {
	{levels = 5, productId = 3742425342, price = 150, label = "+5 Levels"},

}

------------------------------------------------------------------
-- COSMETICS
-- category: Kit, Aura, Headband, Shoes, Trail, Ball, Title, DunkFx, ScoreFx, Ability
-- source: "Shop" (cash: $100, or the item's own `price`; Robux only if it's in ITEM_PRODUCTS),
--         "Pass" (Baller Pass reward) or "Level" (free level reward)
------------------------------------------------------------------
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
Config.CATEGORIES = {"Kit", "Aura", "Headband", "Shoes", "Trail", "Ball", "Title", "DunkFx", "ScoreFx", "Ability"}
Config.ITEMS = {
	-- kits: a = jersey, b = shorts, c = trim/number
	{id = "KitWhite",   cat = "Kit", name = "Classic White", source = "Shop", a = rgb(240,240,240), b = rgb(240,240,240), c = rgb(150,60,230)},
	{id = "KitBlack",   cat = "Kit", name = "Midnight Black", source = "Shop", a = rgb(25,25,30), b = rgb(25,25,30), c = rgb(255,200,40)},
	{id = "KitBlue",    cat = "Kit", name = "Royal Blue", source = "Shop", a = rgb(30,70,200), b = rgb(30,70,200), c = rgb(255,255,255)},
	{id = "KitPurple",  cat = "Kit", name = "Aura Purple", source = "Pass", a = rgb(120,40,200), b = rgb(70,20,120), c = rgb(255,200,40)},
	{id = "KitGold",    cat = "Kit", name = "Gold Rush", source = "Pass", a = rgb(255,195,30), b = rgb(255,195,30), c = rgb(40,20,70)},
	{id = "KitInferno", cat = "Kit", name = "Inferno", source = "Pass", a = rgb(220,50,20), b = rgb(30,10,5), c = rgb(255,160,0), neon = true},
	{id = "KitGalaxy",  cat = "Kit", name = "Galaxy", source = "Pass", a = rgb(20,10,50), b = rgb(20,10,50), c = rgb(0,230,255), neon = true},
	{id = "KitStreet",  cat = "Kit", name = "Street Legend", source = "Level", a = rgb(15,15,20), b = rgb(15,15,20), c = rgb(255,40,140), neon = true},
	-- aura glows
	{id = "AuraBlue",    cat = "Aura", name = "Blue Glow", source = "Shop", a = rgb(60,140,255)},
	{id = "AuraGreen",   cat = "Aura", name = "Green Glow", source = "Shop", a = rgb(60,230,100)},
	{id = "AuraRed",     cat = "Aura", name = "Red Glow", source = "Shop", a = rgb(255,60,60)},
	{id = "AuraPurple",  cat = "Aura", name = "Purple Aura", source = "Pass", a = rgb(170,70,255)},
	{id = "AuraGold",    cat = "Aura", name = "Golden Aura", source = "Pass", a = rgb(255,200,40)},
	{id = "AuraFire",    cat = "Aura", name = "Fire Aura", source = "Pass", a = rgb(255,120,20), b = rgb(255,40,0)},
	{id = "AuraRainbow", cat = "Aura", name = "Rainbow Aura", source = "Pass", rainbow = true},
	{id = "AuraRookie",  cat = "Aura", name = "Rookie Flame", source = "Level", a = rgb(255,150,20), b = rgb(255,50,0)},
	-- headbands
	{id = "BandWhite",  cat = "Headband", name = "White Headband", source = "Shop", a = rgb(240,240,240)},
	{id = "BandBlack",  cat = "Headband", name = "Black Headband", source = "Shop", a = rgb(25,25,30)},
	{id = "BandRed",    cat = "Headband", name = "Red Headband", source = "Shop", a = rgb(210,30,30)},
	{id = "BandPurple", cat = "Headband", name = "Purple Headband", source = "Pass", a = rgb(150,60,230)},
	{id = "BandGold",   cat = "Headband", name = "Gold Headband", source = "Pass", a = rgb(255,200,40), neon = true},
	{id = "BandNeon",   cat = "Headband", name = "Neon Headband", source = "Pass", a = rgb(60,255,120), neon = true},
	{id = "BandDiamond",cat = "Headband", name = "Diamond Headband", source = "Pass", a = rgb(160,240,255), neon = true},
	-- shoes
	{id = "ShoeWhite",  cat = "Shoes", name = "White Kicks", source = "Shop", a = rgb(240,240,240), b = rgb(200,200,200)},
	{id = "ShoeBlack",  cat = "Shoes", name = "Black Kicks", source = "Shop", a = rgb(25,25,30), b = rgb(240,240,240)},
	{id = "ShoeRed",    cat = "Shoes", name = "Red Kicks", source = "Shop", a = rgb(210,30,30), b = rgb(240,240,240)},
	{id = "ShoePurple", cat = "Shoes", name = "Purple Kicks", source = "Pass", a = rgb(150,60,230), b = rgb(255,200,40)},
	{id = "ShoeGold",   cat = "Shoes", name = "Gold Kicks", source = "Pass", a = rgb(255,200,40), b = rgb(25,25,30), neon = true},
	{id = "ShoeNeon",   cat = "Shoes", name = "Neon Kicks", source = "Pass", a = rgb(60,255,120), b = rgb(25,25,30), neon = true},
	{id = "ShoeLava",   cat = "Shoes", name = "Lava Kicks", source = "Pass", a = rgb(255,90,0), b = rgb(30,10,5), neon = true},
	{id = "ShoeIce",    cat = "Shoes", name = "Ice Kicks", source = "Level", a = rgb(140,230,255), b = rgb(255,255,255), neon = true},
	-- NEW DROP (cash only, premium price)
	{id = "KitIceCold",  cat = "Kit", name = "Ice Cold", source = "Shop", price = 250, a = rgb(170,225,255), b = rgb(240,250,255), c = rgb(30,90,200)},
	{id = "KitCherry",   cat = "Kit", name = "Cherry", source = "Shop", price = 250, a = rgb(200,20,50), b = rgb(240,240,240), c = rgb(255,255,255)},
	{id = "KitTeal",     cat = "Kit", name = "Retro Teal", source = "Shop", price = 250, a = rgb(0,150,150), b = rgb(240,120,40), c = rgb(255,255,255)},
	{id = "KitShadow",   cat = "Kit", name = "Shadow", source = "Shop", price = 400, a = rgb(15,10,20), b = rgb(15,10,20), c = rgb(170,70,255), neon = true},
	{id = "KitLava",     cat = "Kit", name = "Lava Court", source = "Shop", price = 400, a = rgb(40,10,5), b = rgb(40,10,5), c = rgb(255,90,0), neon = true},
	{id = "AuraIce",     cat = "Aura", name = "Ice Aura", source = "Shop", price = 300, a = rgb(170,230,255), b = rgb(255,255,255)},
	{id = "AuraToxic",   cat = "Aura", name = "Toxic Aura", source = "Shop", price = 300, a = rgb(120,255,40), b = rgb(255,240,40)},
	{id = "AuraPink",    cat = "Aura", name = "Pink Glow", source = "Shop", price = 250, a = rgb(255,90,190)},
	{id = "AuraShadow",  cat = "Aura", name = "Shadow Aura", source = "Shop", price = 400, a = rgb(140,40,255), b = rgb(20,0,40)},
	{id = "AuraVolt",    cat = "Aura", name = "Lightning Aura", source = "Shop", price = 400, a = rgb(255,255,120), b = rgb(120,200,255)},
	{id = "BandBlue",    cat = "Headband", name = "Blue Headband", source = "Shop", price = 150, a = rgb(40,90,220)},
	{id = "BandPink",    cat = "Headband", name = "Pink Headband", source = "Shop", price = 150, a = rgb(255,90,190)},
	{id = "BandTeal",    cat = "Headband", name = "Teal Headband", source = "Shop", price = 150, a = rgb(0,170,170)},
	{id = "BandVolt",    cat = "Headband", name = "Volt Headband", source = "Shop", price = 250, a = rgb(220,255,40), neon = true},
	{id = "ShoeBlue",    cat = "Shoes", name = "Blue Kicks", source = "Shop", price = 150, a = rgb(40,90,220), b = rgb(240,240,240)},
	{id = "ShoePink",    cat = "Shoes", name = "Pink Kicks", source = "Shop", price = 150, a = rgb(255,90,190), b = rgb(255,255,255)},
	{id = "ShoeTeal",    cat = "Shoes", name = "Teal Kicks", source = "Shop", price = 150, a = rgb(0,170,170), b = rgb(240,120,40)},
	{id = "ShoeVolt",    cat = "Shoes", name = "Volt Kicks", source = "Shop", price = 300, a = rgb(220,255,40), b = rgb(25,25,30), neon = true},
	--------------------------------------------------------------
	-- NEW ITEM TYPES (Baller Pass season 1)
	-- Trail: a glowing streak behind you when you run
	-- Ball: your ball skin (shows while you have the ball and on your shots)
	-- Title: a glowing name tag over your head
	-- DunkFx: what happens at the rim when you DUNK
	-- ScoreFx: what happens at the rim when you SCORE (fireworks!)
	-- Ability: your AURA ABILITY (one per match, on a cooldown, press V)
	--------------------------------------------------------------
	-- trails
	{id = "TrailSky",     cat = "Trail", name = "Sky Streak", source = "Pass", a = rgb(120,200,255)},
	{id = "TrailPurple",  cat = "Trail", name = "Purple Streak", source = "Pass", a = rgb(170,70,255)},
	{id = "TrailGold",    cat = "Trail", name = "Gold Streak", source = "Pass", a = rgb(255,200,40), b = rgb(255,255,200)},
	{id = "TrailFire",    cat = "Trail", name = "Fire Trail", source = "Pass", a = rgb(255,200,40), b = rgb(255,40,0)},
	{id = "TrailGalaxy",  cat = "Trail", name = "Galaxy Trail", source = "Pass", a = rgb(0,230,255), b = rgb(120,20,200)},
	{id = "TrailRainbow", cat = "Trail", name = "Rainbow Trail", source = "Pass", rainbow = true},
	{id = "TrailWhite",   cat = "Trail", name = "Clean Streak", source = "Shop", price = 200, a = rgb(255,255,255)},
	{id = "TrailPink",    cat = "Trail", name = "Pink Streak", source = "Shop", price = 250, a = rgb(255,90,190)},
	{id = "TrailVolt",    cat = "Trail", name = "Volt Streak", source = "Shop", price = 300, a = rgb(220,255,40), b = rgb(120,200,255)},
	-- ball skins
	{id = "BallBlaze",    cat = "Ball", name = "Blaze Ball", source = "Pass", a = rgb(255,120,20), b = rgb(255,40,0)},
	{id = "BallPurple",   cat = "Ball", name = "Aura Ball", source = "Pass", a = rgb(170,70,255)},
	{id = "BallGold",     cat = "Ball", name = "Gold Ball", source = "Pass", a = rgb(255,200,40), b = rgb(255,255,200)},
	{id = "BallLava",     cat = "Ball", name = "Lava Ball", source = "Pass", a = rgb(255,90,0), b = rgb(120,10,0)},
	{id = "BallGalaxy",   cat = "Ball", name = "Galaxy Ball", source = "Pass", a = rgb(0,230,255), b = rgb(120,20,200)},
	{id = "BallIce",      cat = "Ball", name = "Ice Ball", source = "Shop", price = 300, a = rgb(170,230,255), b = rgb(255,255,255)},
	-- titles (text = what shows over your head)
	{id = "TitleHooper",  cat = "Title", name = "Hooper", text = "HOOPER", source = "Pass", a = rgb(120,200,255)},
	{id = "TitleGrinder", cat = "Title", name = "Grinder", text = "GRINDER", source = "Pass", a = rgb(90,230,120)},
	{id = "TitleBucket",  cat = "Title", name = "Bucket Getter", text = "BUCKET GETTER", source = "Pass", a = rgb(255,160,40)},
	{id = "TitleAnkle",   cat = "Title", name = "Ankle Taker", text = "ANKLE TAKER", source = "Pass", a = rgb(255,80,120)},
	{id = "TitlePoster",  cat = "Title", name = "Poster King", text = "POSTER KING", source = "Pass", a = rgb(255,200,40)},
	{id = "TitleAuraGod", cat = "Title", name = "Aura God", text = "AURA GOD", source = "Pass", rainbow = true},
	{id = "TitleCold",    cat = "Title", name = "Too Cold", text = "TOO COLD", source = "Shop", price = 350, a = rgb(170,230,255)},
	-- dunk effects
	{id = "DunkShock",     cat = "DunkFx", name = "Shockwave", icon = "💥", source = "Pass", a = rgb(255,255,255), b = rgb(120,200,255), info = "A shockwave ring blasts across the floor."},
	{id = "DunkLightning", cat = "DunkFx", name = "Thunder Slam", icon = "⚡", source = "Pass", a = rgb(255,255,120), b = rgb(120,200,255), info = "Lightning strikes the rim as you slam it."},
	{id = "DunkMeteor",    cat = "DunkFx", name = "Meteor", icon = "☄️", source = "Pass", a = rgb(255,120,20), b = rgb(255,40,0), info = "A fireball crashes down on the rim."},
	{id = "DunkGalaxy",    cat = "DunkFx", name = "Black Hole", icon = "🌌", source = "Pass", a = rgb(150,60,255), b = rgb(0,230,255), info = "The rim opens a black hole that sucks everything in."},
	{id = "DunkSparks",    cat = "DunkFx", name = "Spark Shower", icon = "✨", source = "Shop", price = 300, a = rgb(255,200,40), b = rgb(255,255,255), info = "Sparks pour off the rim."},
	-- score effects
	{id = "ScoreConfetti",  cat = "ScoreFx", name = "Confetti", icon = "🎉", source = "Pass", a = rgb(255,90,190), b = rgb(60,200,255), info = "Confetti pops out of the net."},
	{id = "ScoreFireworks", cat = "ScoreFx", name = "Fireworks", icon = "🎆", source = "Pass", a = rgb(255,200,40), b = rgb(255,60,120), info = "Fireworks shoot up over the hoop."},
	{id = "ScoreFlames",    cat = "ScoreFx", name = "On Fire", icon = "🔥", source = "Pass", a = rgb(255,120,20), b = rgb(255,40,0), info = "The net bursts into flames."},
	{id = "ScoreCoins",     cat = "ScoreFx", name = "Money Rain", icon = "💰", source = "Pass", a = rgb(255,210,40), b = rgb(90,230,120), info = "Gold coins rain down over the rim."},
	{id = "ScoreSupernova", cat = "ScoreFx", name = "Supernova", icon = "🌟", source = "Pass", rainbow = true, info = "The hoop explodes in a rainbow supernova with fireworks."},
	-- aura abilities (can't be bought: earned from the Baller Pass, free track and premium track)
	{id = "AbilityLockdown",  cat = "Ability", name = "Lockdown", icon = "🛡️", ability = "Lockdown", source = "Pass", a = rgb(80,150,255)},
	{id = "AbilityAnkle",     cat = "Ability", name = "Ankle Breaker", icon = "🌀", ability = "AnkleBreaker", source = "Pass", a = rgb(255,80,120)},
	{id = "AbilityHeatCheck", cat = "Ability", name = "Heat Check", icon = "🔥", ability = "HeatCheck", source = "Pass", a = rgb(255,120,20)},
	{id = "AbilityRimRocker", cat = "Ability", name = "Rim Rocker", icon = "💪", ability = "RimRocker", source = "Pass", a = rgb(255,200,40)},
}
-- FREE LEVEL REWARDS: flashy items you unlock just by playing (and they get put on for you)
Config.LEVEL_REWARDS = {[2] = "AuraRookie", [4] = "ShoeIce", [6] = "KitStreet"}
Config.ITEM_BY_ID = {}
for _, item in ipairs(Config.ITEMS) do Config.ITEM_BY_ID[item.id] = item end

-- shop prices
Config.ITEM_CASH_PRICE = 100
Config.ITEM_ROBUX_PRICE = 50
-- WEEKLY DEALS: 4 shop items are 25% off each week (changes every Monday, same for everyone)
Config.FEATURED_COUNT = 4
Config.FEATURED_DISCOUNT = 0.25
function Config.weekNumber()
	-- 1 Jan 1970 was a Thursday; +3 days makes weeks start on Monday
	return (os.time() + 3 * 86400) // (7 * 86400)
end
function Config.featuredItems(week)
	week = week or Config.weekNumber()
	local pool = {}
	for _, item in ipairs(Config.ITEMS) do
		if item.source == "Shop" then table.insert(pool, item.id) end
	end
	table.sort(pool)
	local rng = Random.new(week * 7717)
	local picks = {}
	for _ = 1, math.min(Config.FEATURED_COUNT, #pool) do
		local id = table.remove(pool, rng:NextInteger(1, #pool))
		picks[id] = true
	end
	return picks
end
-- the cash price of a shop item right now (weekly deal included)
function Config.priceOf(item)
	local base = item.price or Config.ITEM_CASH_PRICE
	if Config.featuredItems()[item.id] then
		return math.floor(base * (1 - Config.FEATURED_DISCOUNT) / 5 + 0.5) * 5
	end
	return base
end
-- the Developer Product for each shop item (50 Robux each)
Config.ITEM_PRODUCTS = {
	KitWhite = 3742429336, KitBlack = 3742429341, KitBlue = 3742429351,
	AuraBlue = 3742429498, AuraGreen = 3742429507, AuraRed = 3742429522,
	BandWhite = 3742429535, BandBlack = 3742429546, BandRed = 3742429553,
	ShoeWhite = 3742429636, ShoeBlack = 3742429648, ShoeRed = 3742429656,
}

-- cash from playing: $15 for every 5 minutes in the game
Config.PLAYTIME_CASH = 15
Config.PLAYTIME_SECONDS = 5 * 60
-- cash for doing things in a game (real players only)
Config.CASH = {Basket = 3, Win = 25, Loss = 10, Tutorial = 50}

-- SOCIAL REWARDS
Config.INVITE_REWARD = 50   -- you AND the friend you invited, when they join you (once per friend)
Config.GROUP_ID = 0         -- put your Roblox group's ID here to switch on the group reward
Config.GROUP_REWARD = 100   -- one-time cash for joining the group
Config.FREE_PLAY_MAX = 12   -- most players on the hub court at once (matches each get their own server and court)

-- DAILY LOGIN: cash for each day in a row you play (day 7 is the big one, then it starts again)
Config.DAILY_LOGIN = {25, 35, 50, 60, 75, 90, 150}

-- DAILY CHALLENGES: 3 picked each day
Config.CHALLENGES = {
	{id = "Baskets", text = "Score %d baskets", goal = 10},
	{id = "Greens", text = "Hit %d green releases", goal = 5},
	{id = "Wins", text = "Win %d games", goal = 2},
	{id = "Steals", text = "Steal the ball %d times", goal = 3},
	{id = "Threes", text = "Make %d three-pointers", goal = 3},
	{id = "Assists", text = "Get %d assists", goal = 3},
	{id = "Games", text = "Play %d full games", goal = 3},
	{id = "Dunks", text = "Dunk %d times", goal = 3},
	{id = "Ankles", text = "Break %d ankles (crossover)", goal = 2},
}
Config.CHALLENGES_BY_ID = {}
for _, c in ipairs(Config.CHALLENGES) do Config.CHALLENGES_BY_ID[c.id] = c end
Config.CHALLENGES_PER_DAY = 3
Config.CHALLENGE_REWARD = {cash = 40, xp = 100}
Config.CHALLENGE_ALL_BONUS = {cash = 75, xp = 200}

-- WIN STREAKS: +10% win XP for each win in a row (up to +50%)
Config.STREAK_BONUS_PER_WIN = 0.1
Config.STREAK_BONUS_MAX = 0.5

-- MOVES
Config.DUNK_RANGE = 6          -- studs from the rim to dunk instead of shooting
Config.CROSSOVER_COOLDOWN = 2.5
Config.CROSSOVER_STAMINA = 25
Config.ANKLE_BREAK_CHANCE = 0.45
Config.CONTEST_RANGE = 5       -- a defender this close makes your shot harder
-- TACKLING
Config.TACKLE_RANGE = 10       -- reach when the tackle arrives
Config.TACKLE_LUNGE_RANGE = 13 -- you lunge at a ball carrier this close (red ring shows)
Config.TACKLE_SUCCESS = 0.5
Config.DUNK_MAKE = 0.97          -- open dunk (missing a wide-open dunk feels like a bug)
Config.DUNK_MAKE_CONTESTED = 0.5 -- a defender at the rim
Config.DUNK_TOLERANCE = 1.5      -- studs of slack when the player's screen and the server disagree about dunk range
-- SKILL MOVES
Config.MOVE_COOLDOWN = 2.5       -- step-back and spin move share this
Config.MOVE_STAMINA = 20
Config.SPIN_ANKLE_CHANCE = 0.3
Config.EURO_RANGE = 16           -- a crossover this close to the rim becomes a euro step (open dunk/layup)
Config.ALLEY_RANGE = 9           -- pass to a teammate this close to the rim = alley-oop
-- TAUNTS: after you score you can show off for a few seconds
Config.TAUNTS = {"TOO EASY", "COOKED", "CAN'T GUARD ME", "GREEN OR NOTHING"}
Config.TAUNT_WINDOW = 6
-- BLOCKING: press SHOOT on defence to jump and swat a shot that is being lined up
Config.BLOCK_RANGE = 7
Config.BLOCK_CHANCE = 0.4
Config.BLOCK_COOLDOWN = 1.2
Config.STEAL_IMMUNITY = 1.2      -- seconds you are safe after you get the ball
Config.TACKLE_COOLDOWN = 1.5

------------------------------------------------------------------
-- BALLER PASS (season 1): 40 tiers, two tracks.
-- Everyone earns pass XP from playing and gets the FREE track.
-- Buying the pass (200 Robux) adds the PREMIUM track: a reward on every tier,
-- the Heat Check ability right away at tier 1, and Supernova + "AURA GOD" at tier 40.
-- Pass owners also earn pass XP 25% faster.
-- A reward is a list: {item = id}, {cash = n} or {booster = "XP2"/"Cash2", count = n}
------------------------------------------------------------------
Config.PASS_ID = 2117910728
Config.PASS_PRICE = 200
Config.PASS_TIERS = 40
Config.PASS_XP_PER_TIER = 300
Config.PASS_OWNER_XP_BONUS = 0.25
Config.PASS_VERSION = 2 -- bump when the reward list changes in a way old saves need to catch up on
Config.PASS_FREE = {
	[1] = {{item = "AbilityLockdown"}},
	[3] = {{booster = "XP2", count = 1}},
	[5] = {{cash = 50}},
	[8] = {{item = "TitleHooper"}},
	[10] = {{item = "TrailSky"}},
	[13] = {{booster = "Cash2", count = 1}},
	[15] = {{item = "AbilityAnkle"}},
	[18] = {{cash = 75}},
	[20] = {{item = "ScoreConfetti"}},
	[23] = {{booster = "XP2", count = 1}},
	[25] = {{cash = 100}},
	[28] = {{item = "BallBlaze"}},
	[30] = {{item = "DunkShock"}},
	[33] = {{booster = "Cash2", count = 1}},
	[35] = {{cash = 150}},
	[38] = {{item = "TitleGrinder"}},
	[40] = {{item = "ScoreFireworks"}},
}
Config.PASS_PREMIUM = {
	[1] = {{item = "AbilityHeatCheck"}, {booster = "XP2", count = 2}},
	[2] = {{item = "BandPurple"}},
	[3] = {{item = "TrailPurple"}},
	[4] = {{item = "AuraPurple"}},
	[5] = {{item = "DunkLightning"}},
	[6] = {{item = "ShoePurple"}},
	[7] = {{booster = "Cash2", count = 1}},
	[8] = {{item = "KitPurple"}},
	[9] = {{item = "BallPurple"}},
	[10] = {{item = "TitleBucket"}},
	[11] = {{item = "BandGold"}},
	[12] = {{item = "ScoreFlames"}},
	[13] = {{booster = "XP2", count = 1}},
	[14] = {{item = "ShoeGold"}},
	[15] = {{item = "TrailGold"}},
	[16] = {{item = "BallGold"}},
	[17] = {{item = "AuraGold"}},
	[18] = {{cash = 100}},
	[19] = {{item = "TitleAnkle"}},
	[20] = {{item = "AbilityRimRocker"}},
	[21] = {{item = "KitGold"}},
	[22] = {{item = "DunkMeteor"}},
	[23] = {{item = "BandNeon"}},
	[24] = {{booster = "Cash2", count = 1}},
	[25] = {{item = "TrailFire"}},
	[26] = {{item = "ShoeNeon"}},
	[27] = {{item = "ScoreCoins"}},
	[28] = {{item = "BallLava"}},
	[29] = {{item = "AuraFire"}},
	[30] = {{item = "TitlePoster"}},
	[31] = {{booster = "XP2", count = 1}},
	[32] = {{item = "KitInferno"}},
	[33] = {{item = "DunkGalaxy"}},
	[34] = {{item = "BandDiamond"}},
	[35] = {{item = "TrailGalaxy"}},
	[36] = {{item = "ShoeLava"}},
	[37] = {{item = "BallGalaxy"}},
	[38] = {{item = "KitGalaxy"}},
	[39] = {{item = "AuraRainbow"}, {item = "TrailRainbow"}},
	[40] = {{item = "ScoreSupernova"}, {item = "TitleAuraGod"}},
}
-- which tier (and track) gives an item: returns tier, "free"/"premium" (or nil)
function Config.passTierOf(itemId)
	for _, track in ipairs({"free", "premium"}) do
		local list = track == "free" and Config.PASS_FREE or Config.PASS_PREMIUM
		for tier = 1, Config.PASS_TIERS do
			for _, r in ipairs(list[tier] or {}) do
				if r.item == itemId then return tier, track end
			end
		end
	end
	return nil
end

------------------------------------------------------------------
-- PROGRESS BOOSTERS: earned from the pass, used whenever you like (stack by adding time)
------------------------------------------------------------------
Config.BOOSTERS = {
	XP2 = {name = "2x XP", seconds = 30 * 60, info = "Double XP (levels and pass) for 30 minutes"},
	Cash2 = {name = "2x CASH", seconds = 30 * 60, info = "Double cash from games and challenges for 30 minutes"},
}
Config.BOOSTER_ORDER = {"XP2", "Cash2"}

------------------------------------------------------------------
-- AURA ABILITIES: equip ONE (Locker > ABILITY tab), press V (phone: AURA button, controller: D-pad down).
-- Short and on a long cooldown, so they make highlight moments without deciding games.
-- Opponents can see it: your body glows in the ability's colour while it's on.
-- Off in Ranked (like perks), so Ranked stays fair.
------------------------------------------------------------------
Config.ABILITIES_IN_RANKED = false
Config.ABILITIES = {
	Lockdown = {name = "Lockdown", duration = 6, cooldown = 35, color = rgb(80,150,255),
		info = "6 s: longer steal reach (+3 studs) and steals work more often (+15%)."},
	AnkleBreaker = {name = "Ankle Breaker", duration = 6, cooldown = 35, color = rgb(255,80,120),
		info = "6 s: your crossovers and spins break ankles far more often and from further away."},
	HeatCheck = {name = "Heat Check", duration = 8, cooldown = 35, needMakes = 2, color = rgb(255,120,20),
		info = "Charges after 2 baskets. Then 8 s of a 50% bigger green window."},
	RimRocker = {name = "Rim Rocker", duration = 8, cooldown = 35, color = rgb(255,200,40),
		info = "8 s: dunk from much further out (+4 studs)."},
}
Config.LOCKDOWN_RANGE = 3
Config.LOCKDOWN_SUCCESS = 0.15
Config.ANKLE_ABILITY_CHANCE = 0.85   -- crossover (spin gets 2/3 of this)
Config.ANKLE_ABILITY_RADIUS = 10     -- normal is 7
Config.HEAT_CHECK_GREEN = 1.5
Config.RIM_ROCKER_RANGE = 4

-- is `abilityId` switched on for this character right now?
function Config.abilityOn(character, abilityId)
	if not character then return false end
	if Config.isRanked() and not Config.ABILITIES_IN_RANKED then return false end
	if character:GetAttribute("AuraAbility") ~= abilityId then return false end
	return (character:GetAttribute("AuraUntil") or 0) > workspace:GetServerTimeNow()
end
-- the dunk range for this character (Rim Rocker makes it bigger)
function Config.dunkRange(character)
	return Config.DUNK_RANGE + (Config.abilityOn(character, "RimRocker") and Config.RIM_ROCKER_RANGE or 0)
end
-- green window multiplier from abilities (Heat Check)
function Config.abilityGreen(character)
	return Config.abilityOn(character, "HeatCheck") and Config.HEAT_CHECK_GREEN or 1
end

------------------------------------------------------------------
-- MATCHMAKING + RANKED
------------------------------------------------------------------
Config.PLAYLISTS = {
	{id = "1v1", size = 1},
	{id = "2v2", size = 2},
	{id = "3v3", size = 3},
	{id = "6v6", size = 6},
}
Config.PLAYLIST_SIZE = {["1v1"] = 1, ["2v2"] = 2, ["3v3"] = 3, ["6v6"] = 6}
Config.MAX_PARTY = 6
Config.UNRANKED_BOT_WAIT = 10   -- seconds before unranked fills empty spots with bots ("PLAY VS BOTS" skips the wait)
Config.RANKED_MIN_LEVEL = 5     -- Ranked unlocks at this level
Config.MATCH_LENGTH_QUEUED = 240

-- ranks: each one covers 60 MMR, split into 4 divisions of 15 MMR
Config.START_MMR = 450
Config.MMR_PER_RANK = 60
Config.PLACEMENT_MATCHES = 5
Config.MMR_K = 20             -- roughly +/-10 per game against an even team
Config.MMR_K_PLACEMENT = 40   -- bigger swings while placing
Config.RANK_TIERS = {
	{name = "Bronze",   color = Color3.fromRGB(190, 120, 70)},
	{name = "Silver",   color = Color3.fromRGB(200, 205, 215)},
	{name = "Gold",     color = Color3.fromRGB(255, 200, 40)},
	{name = "Platinum", color = Color3.fromRGB(80, 230, 220)},
	{name = "Diamond",  color = Color3.fromRGB(80, 150, 255)},
	{name = "Champion", color = Color3.fromRGB(170, 70, 255)},
	{name = "Legend",   color = Color3.fromRGB(255, 80, 120)},
}
Config.TOP_RANK = {name = "Aura God", color = Color3.fromRGB(255, 255, 255)}
local ROMAN = {"I", "II", "III", "IV"}

-- returns name ("Gold II"), division ("Division III"), colour, and how far through the division (0-1)
function Config.rankFor(mmr)
	mmr = math.max(0, mmr)
	local index = mmr // Config.MMR_PER_RANK -- 0-based rank number
	local tierCount = #Config.RANK_TIERS * 3
	if index >= tierCount then
		return Config.TOP_RANK.name, "", Config.TOP_RANK.color, 1
	end
	local tier = Config.RANK_TIERS[index // 3 + 1]
	local level = index % 3 + 1
	local within = mmr % Config.MMR_PER_RANK
	local perDiv = Config.MMR_PER_RANK / 4
	local div = math.floor(within / perDiv) + 1
	return tier.name .. " " .. ROMAN[level], "Division " .. ROMAN[div], tier.color, (within % perDiv) / perDiv
end

-- match settings
Config.MATCH_LENGTH = 240   -- seconds in a game
Config.INTERMISSION = 12    -- seconds between games

------------------------------------------------------------------
-- SHOOTING (server and player scripts both use these, so the meter always matches the result)
------------------------------------------------------------------
Config.METER_TIME = 0.7     -- seconds to fill the meter
Config.GREEN_CENTER = 0.9   -- where the green window sits on the meter (0-1)
Config.SLIGHT_WIDTH = 0.06  -- the "slightly early/late" band either side of the green
-- half the width of the green window (as a fraction of the meter) at this distance
function Config.greenHalfWidth(distance)
	if distance <= 10 then return 0.08 end
	if distance <= 25 then return 0.08 - (distance - 10) / 15 * 0.035 end
	return math.max(0.015, 0.045 - (distance - 25) * 0.0015)
end
-- chance a "slightly early/late" shot still goes in
function Config.slightMakeChance(distance)
	if distance <= 10 then return 0.65 end
	if distance <= 24 then return 0.65 - (distance - 10) / 14 * 0.4 end
	return 0.25
end
-- chance a badly timed shot still goes in (close shots can still drop)
function Config.offMakeChance(distance)
	if distance <= 8 then return 0.3 end
	if distance <= 20 then return 0.3 - (distance - 8) / 12 * 0.3 end
	return 0
end
-- ROOKIE HELP: a bigger green window while you learn (fades out by level 10, off in Ranked)
function Config.rookieAssist(level)
	if Config.isRanked() then return 1 end
	return 1 + 0.04 * math.max(0, 10 - (level or 10))
end

------------------------------------------------------------------
-- BOT DIFFICULTY (picked from the average level of the real players in the match)
------------------------------------------------------------------
-- shotSpread = how far (in seconds) a bot's release wanders from perfect. Playtest 3: 0.07 made
-- PRO bots hit greens on 2 of every 3 makes, so it's wider now (about 1 in 4 greens up close for PRO).
Config.BOT_LEVELS = {
	Rookie  = {shotSpread = 0.24,  tackleRate = 0.012, tackleSuccess = 0.3, dunkMake = 0.75, blockRate = 0.01,  speed = 14},
	Pro     = {shotSpread = 0.16,  tackleRate = 0.025, tackleSuccess = 0.4, dunkMake = 0.9,  blockRate = 0.025, speed = 15.5},
	AllStar = {shotSpread = 0.11,  tackleRate = 0.04,  tackleSuccess = 0.5, dunkMake = 0.97, blockRate = 0.04,  speed = 17},
}
function Config.botLevelFor(averageLevel)
	if averageLevel < 10 then return "Rookie" end
	if averageLevel < 30 then return "Pro" end
	return "AllStar"
end

-- RANKED is fair: perks, rookie help and bought levels don't count there
function Config.isRanked()
	local mode = ReplicatedStorage:GetAttribute("MatchMode")
	return type(mode) == "string" and mode:sub(1, 6) == "Ranked"
end

-- the name to show for a character: a player's display name, or a bot's name
function Config.displayName(character)
	if not character then return "Someone" end
	local p = Players:GetPlayerFromCharacter(character)
	return p and p.DisplayName or character.Name
end
-- same, from the character's name (what the server sends in events)
function Config.displayNameOf(name)
	if not name then return "Someone" end
	local p = Players:FindFirstChild(name)
	return p and p.DisplayName or name
end

-- PLAYER SCREENS: shrink a fixed-size panel so it always fits (phones, small windows).
-- Give the panel AnchorPoint 0.5, 0.5 and a centred Position so it shrinks around its middle.
local fitConnections = setmetatable({}, {__mode = "k"}) -- [guiObject] = its listeners
function Config.fitToScreen(guiObject, designW, designH, margin)
	-- fitting the same panel again replaces its old listeners
	local old = fitConnections[guiObject]
	if old then for _, c in ipairs(old) do c:Disconnect() end end
	local scale = guiObject:FindFirstChild("FitScale") or Instance.new("UIScale")
	scale.Name = "FitScale"
	scale.Parent = guiObject
	local function update()
		local cam = workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		local m = margin or 24
		scale.Scale = math.clamp(math.min((vp.X - m) / designW, (vp.Y - m) / designH), 0.35, 1)
	end
	local conn
	local function watch()
		if conn then conn:Disconnect() end
		local cam = workspace.CurrentCamera
		if cam then conn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(update) end
		update()
	end
	local camConn = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	watch()
	-- stop listening once the panel is gone
	local destroyConn
	destroyConn = guiObject.Destroying:Connect(function()
		camConn:Disconnect()
		if conn then conn:Disconnect() end
		destroyConn:Disconnect()
	end)
	fitConnections[guiObject] = {camConn, destroyConn, {Disconnect = function() if conn then conn:Disconnect() end end}}
	return scale
end

-- is this player on a phone or tablet (no keyboard)?
function Config.isTouch()
	local UIS = game:GetService("UserInputService")
	local ok, pref = pcall(function() return UIS.PreferredInput end)
	if ok and pref then return pref == Enum.PreferredInput.Touch end
	return UIS.TouchEnabled and not UIS.KeyboardEnabled
end
function Config.isGamepad()
	local UIS = game:GetService("UserInputService")
	local ok, pref = pcall(function() return UIS.PreferredInput end)
	if ok and pref then return pref == Enum.PreferredInput.Gamepad end
	return UIS.GamepadEnabled and not UIS.KeyboardEnabled
end

-- how perks change the game. `s` is the perk's total value (0 to 20)
Config.Effects = {}
function Config.Effects.greenMultiplier(s) return 1 + 0.04 * s end          -- up to 1.8x green window
function Config.Effects.slightMakeBonus(s) return 0.015 * s end             -- slightly-off shots go in more
function Config.Effects.rangeBonus(s) return 1.2 * s end                    -- studs added before long-shot penalty
function Config.Effects.dribbleProtect(s) return 0.015 * s end              -- lowers tackle success against you
function Config.Effects.physicalityTackle(s) return 0.015 * s end           -- raises your tackle success
function Config.Effects.knockReduction(s) return 0.03 * s end               -- seconds less on the floor
function Config.Effects.passSpeed(s) return 1 - 0.02 * s end                -- flight time multiplier
function Config.Effects.passRange(s) return 2 * s end
function Config.Effects.tackleRange(s) return 0.15 * s end
function Config.Effects.tackleCooldown(s) return 0.05 * s end
function Config.Effects.maxStamina(s) return 100 + 10 * s end
function Config.Effects.staminaRegen(s) return 15 + 0.75 * s end

-- read a perk value from a character (players get these as attributes; bots have none).
-- Perks are switched off in Ranked so nobody can pay to win there.
function Config.perk(character, id)
	if Config.isRanked() then return 0 end
	return (character and character:GetAttribute("Perk_" .. id)) or 0
end

return Config
