-- Aura Hoops: AURA ABILITIES.
-- You equip one ability in the Locker (ABILITY tab) and press V (phone: AURA button, controller: D-pad down).
-- It switches on for a few seconds, then has a long cooldown. While it's on your body glows in its colour,
-- so the other team can see it coming. BallServer reads the effect through Config.abilityOn().
-- One ability per match: once you use one in a game, switching in the Locker only counts from the next game.
-- Abilities are off in Ranked (Config.ABILITIES_IN_RANKED), just like perks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local GameFx = remotes:WaitForChild("GameFx")

local UseAbility = remotes:FindFirstChild("UseAbility") or Instance.new("RemoteEvent")
UseAbility.Name = "UseAbility"
UseAbility.Parent = remotes

local lockedThisGame = {} -- [player] = ability id they used this game

local function now() return workspace:GetServerTimeNow() end

local function toast(player, text)
	GameFx:FireClient(player, "toast", {text = text})
end

-- which ability this player has on
local function equippedAbility(player)
	local id = player:GetAttribute("Equipped_Ability")
	local item = id and Config.ITEM_BY_ID[id]
	return item and item.ability
end

local function gameRunning()
	local state = ReplicatedStorage:GetAttribute("MatchState")
	return state == "Playing" or state == "Overtime"
end
local function inFreePlay()
	return ReplicatedStorage:GetAttribute("MatchMode") == "Free Play"
end

local function glow(character, def, duration)
	local old = character:FindFirstChild("AuraAbilityGlow")
	if old then old:Destroy() end
	local h = Instance.new("Highlight")
	h.Name = "AuraAbilityGlow"
	h.FillColor = def.color
	h.FillTransparency = 0.6
	h.OutlineColor = def.color
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = character
	task.delay(duration, function()
		if h.Parent then h:Destroy() end
	end)
end

UseAbility.OnServerEvent:Connect(function(player)
	local character = player.Character
	-- no team needed: a solo player in Free Play has none
	if not character or player:GetAttribute("InMenu") == true or character:GetAttribute("Knocked") then return end
	local abilityId = equippedAbility(player)
	local def = abilityId and Config.ABILITIES[abilityId]
	if not def then
		toast(player, "Equip an Aura Ability in the Locker first (SHOP > ABILITY)")
		return
	end
	if Config.isRanked() and not Config.ABILITIES_IN_RANKED then
		toast(player, "Abilities are off in Ranked")
		return
	end
	if not gameRunning() then return end
	-- one ability per game
	local locked = lockedThisGame[player]
	if locked and locked ~= abilityId and not inFreePlay() then
		toast(player, "You used " .. Config.ABILITIES[locked].name .. " this game. Switch next game!")
		return
	end
	if (player:GetAttribute("AuraReadyAt") or 0) > now() then return end
	if def.needMakes and (character:GetAttribute("HeatMakes") or 0) < def.needMakes then
		toast(player, def.name .. " charges after " .. def.needMakes .. " baskets (" .. (character:GetAttribute("HeatMakes") or 0) .. "/" .. def.needMakes .. ")")
		return
	end
	-- switch it on
	lockedThisGame[player] = abilityId
	if def.needMakes then character:SetAttribute("HeatMakes", 0) end
	character:SetAttribute("AuraAbility", abilityId)
	character:SetAttribute("AuraUntil", now() + def.duration)
	player:SetAttribute("AuraReadyAt", now() + def.duration + def.cooldown)
	glow(character, def, def.duration)
	GameFx:FireAllClients("ability", {name = character.Name, id = abilityId, duration = def.duration})
end)

-- a new game: cooldowns, Heat Check charge and the one-ability lock start fresh
ReplicatedStorage:GetAttributeChangedSignal("MatchState"):Connect(function()
	local state = ReplicatedStorage:GetAttribute("MatchState")
	if state ~= "Starting" and state ~= "Playing" then return end
	table.clear(lockedThisGame)
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("AuraReadyAt", 0)
		local c = p.Character
		if c then
			c:SetAttribute("HeatMakes", 0)
			c:SetAttribute("AuraUntil", 0)
			local g = c:FindFirstChild("AuraAbilityGlow")
			if g then g:Destroy() end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lockedThisGame[player] = nil
end)
