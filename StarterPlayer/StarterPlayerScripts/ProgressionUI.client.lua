-- Aura Hoops: level bar, XP popups, perks menu, rebirth, Robux shop, sprint + stamina, game clock.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local SpendPerk = remotes:WaitForChild("SpendPerk")
local RebirthRemote = remotes:WaitForChild("Rebirth")
local ResetPerks = remotes:WaitForChild("ResetPerks")
local XPGained = remotes:WaitForChild("XPGained")
local MatchEnded = remotes:WaitForChild("MatchEnded")

local PURPLE = Color3.fromRGB(150, 60, 230)
local GOLD = Color3.fromRGB(255, 200, 40)
local DARK = Color3.fromRGB(18, 12, 32)

local gui = Instance.new("ScreenGui")
gui.Name = "ProgressionHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 10 -- draw above the score and help text
gui.Parent = player:WaitForChild("PlayerGui")

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) make("UICorner", {CornerRadius = UDim.new(0, r or 8)}, o) end

------------------------------------------------------------------
-- LEVEL + XP BAR (top left)
------------------------------------------------------------------
local levelBox = make("Frame", {Size = UDim2.new(0, 260, 0, 54), Position = UDim2.new(0, 12, 0, 60), BackgroundColor3 = DARK, BackgroundTransparency = 0.15}, gui)
corner(levelBox)
local levelText = make("TextLabel", {Size = UDim2.new(1, -16, 0, 26), Position = UDim2.new(0, 8, 0, 4), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "LEVEL 1"}, levelBox)
local xpBack = make("Frame", {Size = UDim2.new(1, -16, 0, 14), Position = UDim2.new(0, 8, 0, 34), BackgroundColor3 = Color3.fromRGB(50, 40, 70)}, levelBox)
corner(xpBack, 6)
local xpFill = make("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = PURPLE}, xpBack)
corner(xpFill, 6)
local xpText = make("TextLabel", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 2}, xpBack)

local function updateLevel()
	local level = player:GetAttribute("Level") or 1
	local xpNow = player:GetAttribute("XP") or 0
	local need = player:GetAttribute("XPNeeded") or 100
	local reb = player:GetAttribute("Rebirths") or 0
	levelText.Text = "LEVEL " .. level .. (reb > 0 and ("   ★ REBIRTH " .. reb) or "")
	if level >= Config.MAX_LEVEL then
		xpFill.Size = UDim2.new(1, 0, 1, 0)
		xpText.Text = "MAX LEVEL - REBIRTH READY"
	else
		xpFill.Size = UDim2.new(math.clamp(xpNow / math.max(1, need), 0, 1), 0, 1, 0)
		xpText.Text = xpNow .. " / " .. need .. " XP"
	end
end

------------------------------------------------------------------
-- XP POPUPS
------------------------------------------------------------------
local popup = make("TextLabel", {Size = UDim2.new(0, 400, 0, 40), Position = UDim2.new(0.5, -200, 0.28, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = GOLD, TextStrokeTransparency = 0, Text = ""}, gui)
local popupId = 0
local function showPopup(text, color)
	popupId += 1
	local id = popupId
	popup.Text = text
	popup.TextColor3 = color or GOLD
	popup.TextTransparency = 0
	popup.TextStrokeTransparency = 0
	task.delay(1.6, function()
		if id == popupId then
			TweenService:Create(popup, TweenInfo.new(0.4), {TextTransparency = 1, TextStrokeTransparency = 1}):Play()
		end
	end)
end
XPGained.OnClientEvent:Connect(function(amount, reason, leveledUp)
	if leveledUp and amount == 0 then
		showPopup(reason, PURPLE)
	elseif leveledUp then
		showPopup(reason .. "  +" .. amount .. " XP   LEVEL UP! (" .. (player:GetAttribute("Level") or 1) .. ")", PURPLE)
	elseif amount > 0 then
		showPopup(reason .. "  +" .. amount .. " XP")
	end
end)

------------------------------------------------------------------
-- GAME CLOCK (under the team score)
------------------------------------------------------------------
local clock = make("TextLabel", {Size = UDim2.new(0, 120, 0, 26), Position = UDim2.new(0.5, -60, 0, 52), BackgroundColor3 = DARK, BackgroundTransparency = 0.2, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = GOLD, Text = ""}, gui)
corner(clock, 6)
local function updateClock()
	local t = ReplicatedStorage:GetAttribute("MatchTime") or 0
	clock.Visible = not ReplicatedStorage:GetAttribute("Practice") -- shooting around alone: no clock
	if ReplicatedStorage:GetAttribute("MatchState") == "Intermission" then
		clock.Text = "NEXT GAME SOON"
		clock.Size = UDim2.new(0, 200, 0, 26)
		clock.Position = UDim2.new(0.5, -100, 0, 52)
	else
		clock.Text = string.format("%d:%02d", t // 60, t % 60)
		clock.Size = UDim2.new(0, 120, 0, 26)
		clock.Position = UDim2.new(0.5, -60, 0, 52)
	end
end
ReplicatedStorage:GetAttributeChangedSignal("MatchTime"):Connect(updateClock)
ReplicatedStorage:GetAttributeChangedSignal("MatchState"):Connect(updateClock)
ReplicatedStorage:GetAttributeChangedSignal("Practice"):Connect(updateClock)
updateClock()
MatchEnded.OnClientEvent:Connect(function(winner, purple, gold)
	local text = winner and (winner:upper() .. " WINS " .. math.max(purple, gold) .. "-" .. math.min(purple, gold)) or ("TIE GAME " .. purple .. "-" .. gold)
	showPopup(text, winner == "Gold" and GOLD or PURPLE)
end)

------------------------------------------------------------------
-- SPRINT + STAMINA (hold Shift)
------------------------------------------------------------------
local WALK, RUN, DRAIN = 16, 24, 25
local stamina = 100
local staminaBack = make("Frame", {Size = UDim2.new(0, 200, 0, 10), Position = UDim2.new(0.5, -100, 1, -66), BackgroundColor3 = Color3.fromRGB(40, 40, 50)}, gui)
corner(staminaBack, 5)
local staminaFill = make("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(80, 220, 120)}, staminaBack)
corner(staminaFill, 5)
local staminaLabel = make("TextLabel", {Size = UDim2.new(0, 200, 0, 14), Position = UDim2.new(0, 0, 0, -15), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "STAMINA (hold Shift to sprint)"}, staminaBack)
local sprinting = false
local sprintToggle = false -- phones: tap SPRINT to turn it on and off
-- Shift / left trigger. Bound above Roblox's Shift Lock so sprinting never flips your camera into Shift Lock.
local ContextActionService = game:GetService("ContextActionService")
ContextActionService:BindActionAtPriority("AuraSprint", function(_, state)
	if state == Enum.UserInputState.Begin then
		sprinting = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		sprinting = false
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL2)
-- phone SPRINT button (bottom left, above the thumbstick)
local sprintButton = make("TextButton", {Size = UDim2.new(0, 76, 0, 76), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -200), BackgroundColor3 = Color3.fromRGB(60, 60, 80), BackgroundTransparency = 0.15, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "SPRINT", Visible = false}, gui)
make("UICorner", {CornerRadius = UDim.new(1, 0)}, sprintButton)
make("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, sprintButton)
sprintButton.Activated:Connect(function()
	sprintToggle = not sprintToggle
	sprintButton.BackgroundColor3 = sprintToggle and Color3.fromRGB(60, 200, 110) or Color3.fromRGB(60, 60, 80)
end)
local function updateSprintDevice()
	local touch = Config.isTouch()
	sprintButton.Visible = touch
	if not touch and sprintToggle then
		-- switched to keys or a controller: turn the phone sprint toggle off
		sprintToggle = false
		sprintButton.BackgroundColor3 = Color3.fromRGB(60, 60, 80)
	end
	staminaLabel.Text = touch and "STAMINA" or (Config.isGamepad() and "STAMINA (hold LT to sprint)" or "STAMINA (hold Shift to sprint)")
end
pcall(function() UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateSprintDevice) end)
UserInputService.LastInputTypeChanged:Connect(updateSprintDevice)
updateSprintDevice()
-- other scripts spend stamina through this (a crossover costs some): UseStamina:Invoke(amount) -> true if you had enough
local useStamina = Instance.new("BindableFunction")
useStamina.Name = "UseStamina"
useStamina.OnInvoke = function(amount)
	if stamina < amount then return false end
	stamina -= amount
	return true
end
useStamina.Parent = player
local tired = false
RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local s = Config.perk(character, "Stamina")
	local maxStamina = Config.Effects.maxStamina(s)
	local moving = hum.MoveDirection.Magnitude > 0.1
	if stamina <= 0 then tired = true elseif stamina > maxStamina * 0.25 then tired = false end
	local running = (sprinting or sprintToggle) and moving and not tired
	if running then
		stamina = math.max(0, stamina - DRAIN * dt)
	else
		stamina = math.min(maxStamina, stamina + Config.Effects.staminaRegen(s) * dt)
	end
	if hum.WalkSpeed ~= 0 then -- 0 means you're lining up a shot
		hum.WalkSpeed = running and RUN or WALK
	end
	staminaFill.Size = UDim2.new(stamina / maxStamina, 0, 1, 0)
	staminaFill.BackgroundColor3 = tired and Color3.fromRGB(230, 80, 60) or Color3.fromRGB(80, 220, 120)
end)

------------------------------------------------------------------
-- PERKS MENU (button on the left, or press P)
------------------------------------------------------------------
local openButton = make("TextButton", {Size = UDim2.new(0, 120, 0, 36), Position = UDim2.new(0, 12, 0, 122), BackgroundColor3 = PURPLE, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "PERKS (P)"}, gui)
corner(openButton)
local pointsBadge = make("TextLabel", {Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, -10, 0, -10), BackgroundColor3 = GOLD, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = DARK, Text = "0", Visible = false}, openButton)
corner(pointsBadge, 13)

-- the perks window gets its own layer above the SHOP/PASS buttons and the main menu,
-- so it can be opened from the menu (PERKS button) and nothing draws over it
local perksGui = make("ScreenGui", {Name = "PerksHUD", ResetOnSpawn = false, DisplayOrder = 26}, player:WaitForChild("PlayerGui"))
local openPerksEvent = make("BindableEvent", {Name = "Open"}, perksGui)
local menu = make("Frame", {Name = "PerksWindow", Size = UDim2.new(0, 460, 0, 520), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), BackgroundColor3 = DARK, Visible = false}, perksGui)
Config.fitToScreen(menu, 460, 520)
corner(menu, 12)
make("UIStroke", {Color = PURPLE, Thickness = 2}, menu)
make("TextLabel", {Size = UDim2.new(1, -20, 0, 36), Position = UDim2.new(0, 10, 0, 8), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "PERKS"}, menu)
local close = make("TextButton", {Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(1, -38, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "X"}, menu)
corner(close, 6)
local pointsText = make("TextLabel", {Size = UDim2.new(1, -20, 0, 22), Position = UDim2.new(0, 10, 0, 46), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = GOLD, Text = ""}, menu)

local rows = {}
for i, p in ipairs(Config.PERKS) do
	local y = 76 + (i - 1) * 50
	local row = make("Frame", {Size = UDim2.new(1, -20, 0, 44), Position = UDim2.new(0, 10, 0, y), BackgroundColor3 = Color3.fromRGB(35, 25, 55)}, menu)
	corner(row, 8)
	make("TextLabel", {Size = UDim2.new(0, 190, 0, 22), Position = UDim2.new(0, 8, 0, 3), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = p.name}, row)
	make("TextLabel", {Size = UDim2.new(0, 190, 0, 15), Position = UDim2.new(0, 8, 0, 25), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(190, 180, 210), Text = p.info}, row)
	local barBack = make("Frame", {Size = UDim2.new(0, 150, 0, 14), Position = UDim2.new(0, 205, 0, 8), BackgroundColor3 = Color3.fromRGB(60, 50, 80)}, row)
	corner(barBack, 5)
	local bonusFill = make("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = GOLD}, barBack)
	corner(bonusFill, 5)
	local fill = make("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = PURPLE}, barBack)
	corner(fill, 5)
	local value = make("TextLabel", {Size = UDim2.new(0, 150, 0, 16), Position = UDim2.new(0, 205, 0, 24), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "0/10"}, row)
	local plus = make("TextButton", {Size = UDim2.new(0, 40, 0, 34), Position = UDim2.new(1, -46, 0, 5), BackgroundColor3 = Color3.fromRGB(60, 180, 90), Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "+"}, row)
	corner(plus, 6)
	plus.MouseButton1Click:Connect(function() SpendPerk:FireServer(p.id) end)
	rows[p.id] = {fill = fill, bonus = bonusFill, value = value, plus = plus}
end

local resetButton = make("TextButton", {Size = UDim2.new(0, 140, 0, 34), Position = UDim2.new(0, 10, 1, -86), BackgroundColor3 = Color3.fromRGB(90, 80, 110), Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "Reset perks"}, menu)
corner(resetButton, 6)
resetButton.MouseButton1Click:Connect(function() ResetPerks:FireServer() end)
local rebirthButton = make("TextButton", {Size = UDim2.new(0, 280, 0, 34), Position = UDim2.new(1, -290, 1, -86), BackgroundColor3 = Color3.fromRGB(80, 70, 100), Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "REBIRTH (reach level 80)"}, menu)
corner(rebirthButton, 6)
rebirthButton.MouseButton1Click:Connect(function()
	if (player:GetAttribute("Level") or 1) >= Config.MAX_LEVEL then
		if rebirthButton.Text:find("SURE") then
			RebirthRemote:FireServer()
		else
			rebirthButton.Text = "SURE? Level resets to 1. Click again"
			task.delay(3, function() rebirthButton.Text = "REBIRTH NOW" end)
		end
	end
end)

-- Robux shop
local shopRow = make("Frame", {Size = UDim2.new(1, -20, 0, 36), Position = UDim2.new(0, 10, 1, -44), BackgroundTransparency = 1}, menu)
make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8)}, shopRow)
for _, product in ipairs(Config.PRODUCTS) do
	local b = make("TextButton", {Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Color3.fromRGB(0, 150, 90), Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "BUY " .. product.label .. "  -  R$ " .. product.price .. "  (perks are off in Ranked)"}, shopRow)
	corner(b, 6)
	b.MouseButton1Click:Connect(function()
		if product.productId ~= 0 then
			MarketplaceService:PromptProductPurchase(player, product.productId)
		else
			showPopup("Shop coming soon!")
		end
	end)
end

local function updateMenu()
	local reb = player:GetAttribute("Rebirths") or 0
	local free = player:GetAttribute("PerkPoints") or 0
	local level = player:GetAttribute("Level") or 1
	pointsText.Text = "Perk points to spend: " .. free .. "   (1 per level)"
	pointsBadge.Text = tostring(free)
	pointsBadge.Visible = free > 0
	for _, p in ipairs(Config.PERKS) do
		local r = rows[p.id]
		local assigned = player:GetAttribute("Assigned_" .. p.id) or 0
		local bonus = reb * Config.REBIRTH_BONUS
		local maxTotal = Config.POINTS_PER_PERK + bonus -- the bar is full when the number is maxed
		r.bonus.Size = UDim2.new(bonus / maxTotal, 0, 1, 0)
		r.fill.Position = UDim2.new(bonus / maxTotal, 0, 0, 0)
		r.fill.Size = UDim2.new(assigned / maxTotal, 0, 1, 0)
		r.value.Text = assigned .. "/" .. Config.POINTS_PER_PERK .. (bonus > 0 and ("  (+" .. bonus .. " rebirth)") or "")
		r.plus.BackgroundColor3 = (free > 0 and assigned < Config.POINTS_PER_PERK) and Color3.fromRGB(60, 180, 90) or Color3.fromRGB(70, 70, 80)
	end
	if level >= Config.MAX_LEVEL and reb < Config.MAX_REBIRTHS then
		rebirthButton.Text = "REBIRTH NOW"
		rebirthButton.BackgroundColor3 = GOLD
		rebirthButton.TextColor3 = DARK
	elseif reb >= Config.MAX_REBIRTHS then
		rebirthButton.Text = "MAX REBIRTHS"
		rebirthButton.BackgroundColor3 = Color3.fromRGB(80, 70, 100)
		rebirthButton.TextColor3 = Color3.new(1, 1, 1)
	else
		rebirthButton.Text = "REBIRTH (reach level " .. Config.MAX_LEVEL .. ")"
		rebirthButton.BackgroundColor3 = Color3.fromRGB(80, 70, 100)
		rebirthButton.TextColor3 = Color3.new(1, 1, 1)
	end
end

local function toggleMenu()
	menu.Visible = not menu.Visible
	if menu.Visible then
		-- one window at a time: close the shop and pass
		local shop = player.PlayerGui:FindFirstChild("ShopHUD")
		for _, name in ipairs({"ShopWindow", "PassWindow"}) do
			local w = shop and shop:FindFirstChild(name, true)
			if w then w.Visible = false end
		end
	end
end
openPerksEvent.Event:Connect(function() if not menu.Visible then toggleMenu() end end)
openButton.MouseButton1Click:Connect(toggleMenu)
close.MouseButton1Click:Connect(function() menu.Visible = false end)
UserInputService.InputBegan:Connect(function(input, gp)
	if not gp and input.KeyCode == Enum.KeyCode.P then toggleMenu() end
end)

player.AttributeChanged:Connect(function()
	updateLevel()
	updateMenu()
end)
updateLevel()
updateMenu()
