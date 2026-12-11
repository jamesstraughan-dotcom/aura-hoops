-- Aura Hoops: main menu (Play, Free Play, Party, Locker, Baller Pass, Ranks), queue bar, invites, match results.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local LobbyAction = remotes:WaitForChild("LobbyAction")
local LobbyUpdate = remotes:WaitForChild("LobbyUpdate")
local MatchResult = remotes:WaitForChild("MatchResult")

local PURPLE = Color3.fromRGB(150, 60, 230)
local GOLD = Color3.fromRGB(255, 200, 40)
local DARK = Color3.fromRGB(14, 10, 26)
local PANEL = Color3.fromRGB(24, 18, 42)
local CARD = Color3.fromRGB(38, 28, 62)
local GREEN = Color3.fromRGB(0, 160, 95)
local RED = Color3.fromRGB(200, 60, 60)
local WHITE = Color3.new(1, 1, 1)
local SOFT = Color3.fromRGB(190, 180, 215)

local gui = Instance.new("ScreenGui")
gui.Name = "MenuHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) make("UICorner", {CornerRadius = UDim.new(0, r or 8)}, o) end
local function text(parent, props)
	local t = make("TextLabel", {BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextColor3 = WHITE}, parent)
	for k, v in pairs(props) do t[k] = v end
	return t
end
local function button(parent, props)
	local b = make("TextButton", {Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = WHITE, AutoButtonColor = true, BackgroundColor3 = CARD}, parent)
	for k, v in pairs(props) do b[k] = v end
	corner(b, 8)
	make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6)}, b)
	return b
end
local function send(msg) LobbyAction:FireServer(msg) end

-- small rank badge: a coloured diamond with the rank's letter
local function rankBadge(parent, mmr, played, size, position)
	local name, div, color = Config.rankFor(mmr)
	local placing = (played or 0) < Config.PLACEMENT_MATCHES
	local holder = make("Frame", {Size = size, Position = position or UDim2.new(), BackgroundTransparency = 1}, parent)
	local gem = make("Frame", {Size = UDim2.new(0.7, 0, 0.7, 0), Position = UDim2.new(0.15, 0, 0.15, 0), Rotation = 45, BackgroundColor3 = placing and Color3.fromRGB(80, 80, 95) or color}, holder)
	make("UIAspectRatioConstraint", {}, gem)
	corner(gem, 6)
	make("UIStroke", {Color = WHITE, Thickness = 2, Transparency = 0.4}, gem)
	make("UIGradient", {Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150)), Rotation = 90}, gem)
	text(holder, {Size = UDim2.new(0.6, 0, 0.4, 0), Position = UDim2.new(0.2, 0, 0.3, 0), Font = Enum.Font.GothamBlack, TextColor3 = DARK, Text = placing and "?" or name:sub(1, 1)})
	return holder, name, div, color, placing
end

------------------------------------------------------------------
-- MENU LAYOUT
------------------------------------------------------------------
local menu = make("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Visible = false}, gui)
-- dark fade on the left
local side = make("Frame", {Size = UDim2.new(0, 420, 1, 0), BackgroundColor3 = DARK, BackgroundTransparency = 0.15, BorderSizePixel = 0}, menu)
make("UIGradient", {Transparency = NumberSequence.new(0, 0.4), Rotation = 0}, side)
text(side, {Size = UDim2.new(1, -60, 0, 70), Position = UDim2.new(0, 30, 0, 40), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left, Text = "AURA HOOPS"})
local titleGlow = text(side, {Size = UDim2.new(1, -60, 0, 24), Position = UDim2.new(0, 32, 0, 108), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, Text = "GREEN OR NOTHING"})
local profile = text(side, {Size = UDim2.new(1, -60, 0, 22), Position = UDim2.new(0, 32, 0, 140), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextColor3 = SOFT, Text = ""})

local nav = make("Frame", {Size = UDim2.new(1, -60, 0, 420), Position = UDim2.new(0, 30, 0, 190), BackgroundTransparency = 1}, side)
make("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 12)}, nav)
local navButtons = {}
local function navButton(label, order, color)
	local b = button(nav, {Size = UDim2.new(1, 0, 0, 54), LayoutOrder = order, Text = label, TextXAlignment = Enum.TextXAlignment.Left, BackgroundColor3 = color or CARD})
	navButtons[label] = b
	return b
end
local playB = navButton("PLAY", 1, PURPLE)
local freeB = navButton("FREE PLAY", 2)
local partyB = navButton("PARTY", 3)
local ranksB = navButton("RANKS", 4)
local lockerB = navButton("LOCKER & SHOP", 5)
local passB = navButton("BALLER PASS", 6, Color3.fromRGB(150, 110, 10))

-- right-hand panels
local content = make("Frame", {Size = UDim2.new(0, 620, 0, 470), Position = UDim2.new(0, 460, 0.5, -235), BackgroundColor3 = PANEL, BackgroundTransparency = 0.05, Visible = false}, menu)
corner(content, 14)
make("UIStroke", {Color = PURPLE, Thickness = 2}, content)
local contentTitle = text(content, {Size = UDim2.new(1, -40, 0, 40), Position = UDim2.new(0, 20, 0, 14), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left, Text = ""})
local body = make("Frame", {Size = UDim2.new(1, -40, 1, -74), Position = UDim2.new(0, 20, 0, 62), BackgroundTransparency = 1}, content)
local function clearBody()
	for _, c in ipairs(body:GetChildren()) do c:Destroy() end
end

------------------------------------------------------------------
-- STATE FROM THE SERVER
------------------------------------------------------------------
local party = nil
local currentPanel = nil

-- queue bar (bottom middle)
local queueBar = make("Frame", {Size = UDim2.new(0, 460, 0, 64), Position = UDim2.new(0.5, -230, 0, 14), BackgroundColor3 = PANEL, Visible = false}, gui)
corner(queueBar, 12)
make("UIStroke", {Color = GOLD, Thickness = 2}, queueBar)
local queueText = text(queueBar, {Size = UDim2.new(1, -150, 0, 26), Position = UDim2.new(0, 16, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBlack, Text = "SEARCHING"})
local queueTime = text(queueBar, {Size = UDim2.new(1, -150, 0, 20), Position = UDim2.new(0, 16, 0, 36), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextColor3 = SOFT, Text = "0:00"})
local cancelB = button(queueBar, {Size = UDim2.new(0, 118, 0, 44), Position = UDim2.new(1, -128, 0, 10), BackgroundColor3 = RED, Text = "CANCEL"})
cancelB.MouseButton1Click:Connect(function() send({action = "cancel"}) end)

-- toasts
local toast = text(gui, {Size = UDim2.new(0, 600, 0, 34), Position = UDim2.new(0.5, -300, 0, 70), TextColor3 = GOLD, TextStrokeTransparency = 0, Text = "", TextTransparency = 1, TextStrokeTransparency = 1})
local toastId = 0
local function showToast(msg, color)
	toastId += 1
	local id = toastId
	toast.Text = msg
	toast.TextColor3 = color or GOLD
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0
	task.delay(3, function()
		if id == toastId then TweenService:Create(toast, TweenInfo.new(0.5), {TextTransparency = 1, TextStrokeTransparency = 1}):Play() end
	end)
end

-- party invite popup
local invite = make("Frame", {Size = UDim2.new(0, 420, 0, 110), Position = UDim2.new(0.5, -210, 0, 110), BackgroundColor3 = PANEL, Visible = false}, gui)
corner(invite, 12)
make("UIStroke", {Color = GOLD, Thickness = 2}, invite)
local inviteText = text(invite, {Size = UDim2.new(1, -30, 0, 30), Position = UDim2.new(0, 15, 0, 12), Text = ""})
local inviteYes = button(invite, {Size = UDim2.new(0.5, -22, 0, 44), Position = UDim2.new(0, 15, 0, 54), BackgroundColor3 = GREEN, Text = "JOIN"})
local inviteNo = button(invite, {Size = UDim2.new(0.5, -22, 0, 44), Position = UDim2.new(0.5, 7, 0, 54), BackgroundColor3 = RED, Text = "NO THANKS"})
local invitePartyId = nil
inviteYes.MouseButton1Click:Connect(function()
	if invitePartyId then send({action = "accept", partyId = invitePartyId}) end
	invite.Visible = false
end)
inviteNo.MouseButton1Click:Connect(function() invite.Visible = false end)

------------------------------------------------------------------
-- PANELS
------------------------------------------------------------------
local panels = {}

function panels.PLAY()
	contentTitle.Text = "PLAY"
	local isLeader = party and party.leaderId == player.UserId
	local partySize = party and #party.members or 1
	text(body, {Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.Gotham, TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Left,
		Text = isLeader and ("Your party: " .. partySize .. " player" .. (partySize == 1 and "" or "s") .. ". Pick a mode to start searching.") or "Only your party leader can start a search."})
	for col, mode in ipairs({"Unranked", "Ranked"}) do
		local x = (col - 1) * 296
		local head = text(body, {Size = UDim2.new(0, 280, 0, 30), Position = UDim2.new(0, x, 0, 34), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = mode == "Ranked" and GOLD or WHITE, Text = string.upper(mode)})
		text(body, {Size = UDim2.new(0, 280, 0, 16), Position = UDim2.new(0, x, 0, 66), Font = Enum.Font.Gotham, TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Left,
			Text = mode == "Ranked" and "Real players only. Win to rank up!" or "Just for fun. Bots fill empty spots."})
		for i, pl in ipairs(Config.PLAYLISTS) do
			local y = 90 + (i - 1) * 76
			local tooBig = partySize > pl.size
			local b = button(body, {Size = UDim2.new(0, 280, 0, 66), Position = UDim2.new(0, x, 0, y), Text = "",
				BackgroundColor3 = tooBig and Color3.fromRGB(50, 45, 60) or (mode == "Ranked" and Color3.fromRGB(70, 50, 20) or CARD)})
			text(b, {Size = UDim2.new(0.5, 0, 0.6, 0), Position = UDim2.new(0, 0, 0.2, 0), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left, Text = pl.id})
			if mode == "Ranked" then
				local mmr = player:GetAttribute("MMR_" .. pl.id) or Config.START_MMR
				local played = player:GetAttribute("Played_" .. pl.id) or 0
				local _, name, div, color, placing = rankBadge(b, mmr, played, UDim2.new(0, 46, 0, 46), UDim2.new(1, -46, 0, 2))
				text(b, {Size = UDim2.new(0.5, -50, 0.4, 0), Position = UDim2.new(0.45, 0, 0.1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = placing and SOFT or color, Text = placing and "Placement" or name})
				text(b, {Size = UDim2.new(0.5, -50, 0.32, 0), Position = UDim2.new(0.45, 0, 0.55, 0), Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = SOFT,
					Text = placing and (played .. "/" .. Config.PLACEMENT_MATCHES .. " played") or div})
			elseif tooBig then
				text(b, {Size = UDim2.new(0.5, 0, 0.4, 0), Position = UDim2.new(0.5, 0, 0.3, 0), Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = SOFT, Text = "party too big"})
			end
			b.MouseButton1Click:Connect(function()
				if tooBig then showToast("Your party is too big for " .. pl.id, RED) return end
				send({action = "queue", mode = mode, playlist = pl.id})
			end)
		end
	end
end

function panels.PARTY()
	contentTitle.Text = "PARTY"
	local members = party and party.members or {}
	text(body, {Size = UDim2.new(0.5, -10, 0, 22), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left, Text = "YOUR PARTY (" .. #members .. "/" .. Config.MAX_PARTY .. ")"})
	for i, m in ipairs(members) do
		local row = make("Frame", {Size = UDim2.new(0.5, -10, 0, 40), Position = UDim2.new(0, 0, 0, 30 + (i - 1) * 46), BackgroundColor3 = CARD}, body)
		corner(row, 8)
		text(row, {Size = UDim2.new(1, -20, 0.6, 0), Position = UDim2.new(0, 10, 0.2, 0), TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = m.leader and GOLD or WHITE, Text = (m.leader and "★ " or "") .. m.name .. (m.userId == player.UserId and " (you)" or "")})
	end
	local leave = button(body, {Size = UDim2.new(0.5, -10, 0, 44), Position = UDim2.new(0, 0, 1, -44), BackgroundColor3 = RED, Text = "LEAVE PARTY"})
	leave.Visible = #members > 1
	leave.MouseButton1Click:Connect(function() send({action = "leave"}) end)

	text(body, {Size = UDim2.new(0.5, -10, 0, 22), Position = UDim2.new(0.5, 10, 0, 0), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left, Text = "INVITE"})
	local friends = button(body, {Size = UDim2.new(0.5, -10, 0, 48), Position = UDim2.new(0.5, 10, 0, 30), BackgroundColor3 = GREEN, Text = "INVITE FRIENDS TO THE GAME"})
	friends.MouseButton1Click:Connect(function()
		local ok, can = pcall(function() return SocialService:CanSendGameInviteAsync(player) end)
		if ok and can then
			pcall(function() SocialService:PromptGameInvite(player) end)
		else
			showToast("Invites aren't available right now", RED)
		end
	end)
	text(body, {Size = UDim2.new(0.5, -10, 0, 18), Position = UDim2.new(0.5, 10, 0, 88), Font = Enum.Font.Gotham, TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Left, Text = "Players in this server:"})
	local list = make("ScrollingFrame", {Size = UDim2.new(0.5, -10, 1, -116), Position = UDim2.new(0.5, 10, 0, 112), BackgroundTransparency = 1, ScrollBarThickness = 5, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, body)
	make("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6)}, list)
	local inParty = {}
	for _, m in ipairs(members) do inParty[m.userId] = true end
	local any = false
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and not inParty[other.UserId] then
			any = true
			local row = make("Frame", {Size = UDim2.new(1, -8, 0, 40), BackgroundColor3 = CARD}, list)
			corner(row, 8)
			text(row, {Size = UDim2.new(1, -110, 0.6, 0), Position = UDim2.new(0, 10, 0.2, 0), TextXAlignment = Enum.TextXAlignment.Left, Text = other.DisplayName})
			local inv = button(row, {Size = UDim2.new(0, 90, 0, 32), Position = UDim2.new(1, -96, 0, 4), BackgroundColor3 = PURPLE, Text = "INVITE"})
			inv.MouseButton1Click:Connect(function() send({action = "invite", userId = other.UserId}) end)
		end
	end
	if not any then
		text(list, {Size = UDim2.new(1, -8, 0, 40), Font = Enum.Font.Gotham, TextColor3 = SOFT, TextWrapped = true, TextScaled = false, TextSize = 16, Text = "Nobody else is here yet. Invite your friends!"})
	end
end

function panels.RANKS()
	contentTitle.Text = "RANKS"
	text(body, {Size = UDim2.new(1, 0, 0, 20), Font = Enum.Font.Gotham, TextColor3 = SOFT, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Each mode has its own rank. Play " .. Config.PLACEMENT_MATCHES .. " placement games, then win to climb. Bronze, Silver, Gold, Platinum, Diamond, Champion, Legend, Aura God."})
	for i, pl in ipairs(Config.PLAYLISTS) do
		local mmr = player:GetAttribute("MMR_" .. pl.id) or Config.START_MMR
		local played = player:GetAttribute("Played_" .. pl.id) or 0
		local wins = player:GetAttribute("RankWins_" .. pl.id) or 0
		local col = (i - 1) % 2
		local rowN = (i - 1) // 2
		local card = make("Frame", {Size = UDim2.new(0.5, -8, 0, 170), Position = UDim2.new(col * 0.5, col * 8, 0, 34 + rowN * 180), BackgroundColor3 = CARD}, body)
		corner(card, 10)
		local _, name, div, color, placing = rankBadge(card, mmr, played, UDim2.new(0, 96, 0, 96), UDim2.new(0, 10, 0, 34))
		text(card, {Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0, 6), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left, Text = pl.id .. " RANKED"})
		text(card, {Size = UDim2.new(1, -125, 0, 28), Position = UDim2.new(0, 115, 0, 44), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = placing and SOFT or color, Text = placing and "UNRANKED" or string.upper(name)})
		text(card, {Size = UDim2.new(1, -125, 0, 20), Position = UDim2.new(0, 115, 0, 76), Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SOFT,
			Text = placing and ("Placement " .. played .. "/" .. Config.PLACEMENT_MATCHES) or div})
		local _, _, _, frac = Config.rankFor(mmr)
		local bar = make("Frame", {Size = UDim2.new(1, -125, 0, 10), Position = UDim2.new(0, 115, 0, 104), BackgroundColor3 = Color3.fromRGB(60, 50, 80)}, card)
		corner(bar, 5)
		local fill = make("Frame", {Size = UDim2.new(placing and played / Config.PLACEMENT_MATCHES or frac, 0, 1, 0), BackgroundColor3 = placing and SOFT or color}, bar)
		corner(fill, 5)
		text(card, {Size = UDim2.new(1, -125, 0, 18), Position = UDim2.new(0, 115, 0, 124), Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SOFT,
			Text = wins .. " wins from " .. played .. " games"})
	end
end

local function openPanel(name)
	if currentPanel == name and content.Visible then
		content.Visible = false
		currentPanel = nil
		return
	end
	currentPanel = name
	clearBody()
	panels[name]()
	content.Visible = true
end
local function refreshPanel()
	if currentPanel and content.Visible then clearBody() panels[currentPanel]() end
end

playB.MouseButton1Click:Connect(function() openPanel("PLAY") end)
partyB.MouseButton1Click:Connect(function() openPanel("PARTY") end)
ranksB.MouseButton1Click:Connect(function() openPanel("RANKS") end)
freeB.MouseButton1Click:Connect(function()
	send({action = "freeplay"})
	showToast("Free play! Press M or LEAVE FREE PLAY (top right) to go back to the menu")
end)
local function openShopHud(which)
	content.Visible = false
	currentPanel = nil
	local shop = player.PlayerGui:FindFirstChild("ShopHUD")
	local ev = shop and shop:FindFirstChild("Open")
	if ev then ev:Fire(which) end
end
lockerB.MouseButton1Click:Connect(function() openShopHud("shop") end)
passB.MouseButton1Click:Connect(function() openShopHud("pass") end)

-- "MENU" button while playing free play
local menuButton = button(gui, {Size = UDim2.new(0, 250, 0, 44), Position = UDim2.new(1, -262, 0, 62), BackgroundColor3 = RED, Text = "LEAVE FREE PLAY (M)", Visible = false})
menuButton.MouseButton1Click:Connect(function() send({action = "menu"}) end)
-- M key leaves free play too
game:GetService("UserInputService").InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.M and menuButton.Visible then send({action = "menu"}) end
end)

------------------------------------------------------------------
-- MATCH RESULTS
------------------------------------------------------------------
local results = make("Frame", {Size = UDim2.new(0, 520, 0, 340), Position = UDim2.new(0.5, -260, 0.5, -170), BackgroundColor3 = PANEL, Visible = false}, gui)
corner(results, 16)
local resultsStroke = make("UIStroke", {Color = GOLD, Thickness = 3}, results)
local resultTitle = text(results, {Size = UDim2.new(1, -40, 0, 60), Position = UDim2.new(0, 20, 0, 16), Font = Enum.Font.GothamBlack, Text = ""})
local resultScore = text(results, {Size = UDim2.new(1, -40, 0, 34), Position = UDim2.new(0, 20, 0, 80), Text = ""})
local resultMode = text(results, {Size = UDim2.new(1, -40, 0, 20), Position = UDim2.new(0, 20, 0, 118), Font = Enum.Font.Gotham, TextColor3 = SOFT, Text = ""})
local resultRank = make("Frame", {Size = UDim2.new(1, -40, 0, 150), Position = UDim2.new(0, 20, 0, 150), BackgroundTransparency = 1}, results)

MatchResult.OnClientEvent:Connect(function(r)
	for _, c in ipairs(resultRank:GetChildren()) do c:Destroy() end
	resultTitle.Text = r.tie and "TIE GAME" or (r.won and "VICTORY!" or "DEFEAT")
	resultTitle.TextColor3 = r.tie and SOFT or (r.won and GOLD or RED)
	resultsStroke.Color = r.won and GOLD or (r.tie and SOFT or RED)
	resultScore.Text = "PURPLE " .. r.purple .. "  -  " .. r.gold .. " GOLD"
	resultMode.Text = string.upper(r.mode) .. " " .. r.playlist .. "  |  Back to the menu in a few seconds"
	if r.mode == "Ranked" and r.mmr then
		local _, name, div, color, placing = rankBadge(resultRank, r.mmr, r.played, UDim2.new(0, 110, 0, 110), UDim2.new(0, 20, 0, 10))
		text(resultRank, {Size = UDim2.new(1, -160, 0, 34), Position = UDim2.new(0, 150, 0, 20), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = placing and SOFT or color, Text = placing and ("PLACEMENT " .. r.played .. "/" .. Config.PLACEMENT_MATCHES) or string.upper(name)})
		text(resultRank, {Size = UDim2.new(1, -160, 0, 22), Position = UDim2.new(0, 150, 0, 58), Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = SOFT, Text = placing and "Rank shown after placements" or div})
		if r.change then
			text(resultRank, {Size = UDim2.new(1, -160, 0, 30), Position = UDim2.new(0, 150, 0, 86), Font = Enum.Font.GothamBlack, TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = r.change >= 0 and Color3.fromRGB(90, 230, 120) or RED, Text = (r.change >= 0 and "+" or "") .. r.change .. " rank points"})
		end
	else
		text(resultRank, {Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 0, 40), Font = Enum.Font.Gotham, TextColor3 = SOFT, Text = "Unranked game: XP and Baller Pass progress earned!"})
	end
	content.Visible = false
	currentPanel = nil
	-- the MVP lineup shows first, then this
	task.delay(6.5, function()
		results.Visible = true
		task.delay(5, function() results.Visible = false end)
	end)
end)

------------------------------------------------------------------
-- SERVER MESSAGES
------------------------------------------------------------------
local function updateQueueBar()
	local q = party and party.queue
	queueBar.Visible = q ~= nil
	if q then
		queueText.Text = "SEARCHING " .. string.upper(q.mode) .. " " .. q.playlist
		-- close the panel so the search bar never covers it
		content.Visible = false
		currentPanel = nil
	end
end

LobbyUpdate.OnClientEvent:Connect(function(msg)
	if msg.type == "party" then
		party = msg.party
		updateQueueBar()
		refreshPanel()
	elseif msg.type == "toast" then
		showToast(msg.text)
	elseif msg.type == "invite" then
		invitePartyId = msg.partyId
		inviteText.Text = msg.from .. " invited you to their party!"
		invite.Visible = true
		task.delay(20, function() if invitePartyId == msg.partyId then invite.Visible = false end end)
	elseif msg.type == "matchFound" then
		queueBar.Visible = false
		showToast("MATCH FOUND! " .. string.upper(msg.mode) .. " " .. msg.playlist, Color3.fromRGB(90, 230, 120))
	elseif msg.type == "showMenu" then
		menu.Visible = true
	end
end)

RunService.Heartbeat:Connect(function()
	local q = party and party.queue
	if q and queueBar.Visible then
		local s = math.max(0, math.floor(workspace:GetServerTimeNow() - q.since))
		queueTime.Text = string.format("Searching for %d:%02d", s // 60, s % 60)
	end
end)

------------------------------------------------------------------
-- SHOW / HIDE THE MENU (and the game HUD) + MENU CAMERA
------------------------------------------------------------------
local camAngle = 0
local function applyMenuState()
	local inMenu = player:GetAttribute("InMenu") == true and ReplicatedStorage:GetAttribute("ServerKind") ~= "Match"
	menu.Visible = inMenu
	menuButton.Visible = not inMenu and ReplicatedStorage:GetAttribute("ServerKind") ~= "Match" and ReplicatedStorage:GetAttribute("MatchMode") == "Free Play"
	for _, name in ipairs({"HoopsHUD", "ProgressionHUD"}) do
		local g = player.PlayerGui:FindFirstChild(name)
		if g then g.Enabled = not inMenu end
	end
	local shop = player.PlayerGui:FindFirstChild("ShopHUD")
	if shop then shop:SetAttribute("InMenu", inMenu) end
	local cam = workspace.CurrentCamera
	if not inMenu then
		cam.CameraType = Enum.CameraType.Custom
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then cam.CameraSubject = hum end
	end
end
player:GetAttributeChangedSignal("InMenu"):Connect(applyMenuState)
ReplicatedStorage:GetAttributeChangedSignal("ServerKind"):Connect(applyMenuState)
ReplicatedStorage:GetAttributeChangedSignal("MatchMode"):Connect(applyMenuState)
player.CharacterAdded:Connect(function() task.wait(0.5) applyMenuState() end)

RunService.RenderStepped:Connect(function(dt)
	if menu.Visible then
		camAngle += dt * 0.06
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		local pos = Vector3.new(math.cos(camAngle) * 62, 30, math.sin(camAngle) * 62)
		cam.CFrame = CFrame.lookAt(pos, Vector3.new(0, 6, 0))
	end
	local level = player:GetAttribute("Level") or 1
	local cash = player:GetAttribute("Cash") or 0
	profile.Text = player.DisplayName .. "  |  Level " .. level .. "  |  $" .. cash
end)

player.AttributeChanged:Connect(function(name)
	if name:sub(1, 4) == "MMR_" or name:sub(1, 7) == "Played_" then refreshPanel() end
end)

task.wait(1)
applyMenuState()
send({action = "refresh"})
