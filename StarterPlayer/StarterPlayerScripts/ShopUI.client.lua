-- Aura Hoops: cash display, cosmetics shop + locker (B), Baller Pass screen (L).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local BuyItem = remotes:WaitForChild("BuyItem")
local EquipItem = remotes:WaitForChild("EquipItem")

local PURPLE = Color3.fromRGB(150, 60, 230)
local GOLD = Color3.fromRGB(255, 200, 40)
local DARK = Color3.fromRGB(18, 12, 32)
local CARD = Color3.fromRGB(35, 25, 55)
local GREEN = Color3.fromRGB(0, 150, 90)
local GREY = Color3.fromRGB(70, 70, 80)
local WHITE = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui")
gui.Name = "ShopHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 25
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
	local b = make("TextButton", {Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = WHITE, AutoButtonColor = true}, parent)
	for k, v in pairs(props) do b[k] = v end
	corner(b, 6)
	return b
end

local function owned()
	local ok, t = pcall(function() return HttpService:JSONDecode(player:GetAttribute("Owned") or "{}") end)
	return ok and t or {}
end

------------------------------------------------------------------
-- CASH + BUTTONS (left side, under the PERKS button)
------------------------------------------------------------------
local cashBox = make("Frame", {Size = UDim2.new(0, 260, 0, 30), Position = UDim2.new(0, 12, 0, 166), BackgroundColor3 = DARK, BackgroundTransparency = 0.15}, gui)
corner(cashBox)
local cashText = text(cashBox, {Size = UDim2.new(0.45, 0, 1, -6), Position = UDim2.new(0, 8, 0, 3), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(90, 230, 120), Font = Enum.Font.GothamBlack, Text = "$0"})
local cashTimer = text(cashBox, {Size = UDim2.new(0.55, -8, 1, -10), Position = UDim2.new(0.45, 0, 0, 5), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(190, 180, 210), Font = Enum.Font.Gotham, Text = ""})

local shopButton = button(gui, {Size = UDim2.new(0, 124, 0, 36), Position = UDim2.new(0, 12, 0, 204), BackgroundColor3 = GREEN, Text = "SHOP (B)"})
local passButton = button(gui, {Size = UDim2.new(0, 124, 0, 36), Position = UDim2.new(0, 148, 0, 204), BackgroundColor3 = GOLD, TextColor3 = DARK, Text = "PASS (L)"})

------------------------------------------------------------------
-- SHOP + LOCKER
------------------------------------------------------------------
local shop = make("Frame", {Name = "ShopWindow", Size = UDim2.new(0, 640, 0, 460), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 15), BackgroundColor3 = DARK, Visible = false}, gui)
Config.fitToScreen(shop, 640, 490)
corner(shop, 12)
make("UIStroke", {Color = GREEN, Thickness = 2}, shop)
text(shop, {Size = UDim2.new(0, 300, 0, 34), Position = UDim2.new(0, 14, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBlack, Text = "SHOP & LOCKER"})
local shopCash = text(shop, {Size = UDim2.new(0, 200, 0, 26), Position = UDim2.new(1, -250, 0, 12), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(90, 230, 120), Text = "$0"})
local shopClose = button(shop, {Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(1, -38, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X"})
text(shop, {Size = UDim2.new(1, -28, 0, 18), Position = UDim2.new(0, 14, 0, 44), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(190, 180, 210), Font = Enum.Font.Gotham,
	Text = "Buy with cash (or Robux on classic items). 4 WEEKLY DEALS are 25% off. Gold items come from the Baller Pass."})

local tabs = make("Frame", {Size = UDim2.new(1, -28, 0, 34), Position = UDim2.new(0, 14, 0, 70), BackgroundTransparency = 1}, shop)
make("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8)}, tabs)
local grid = make("ScrollingFrame", {Size = UDim2.new(1, -28, 1, -122), Position = UDim2.new(0, 14, 0, 112), BackgroundTransparency = 1, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()}, shop)
make("UIGridLayout", {SortOrder = Enum.SortOrder.LayoutOrder, CellSize = UDim2.new(0, 142, 0, 206), CellPadding = UDim2.new(0, 10, 0, 10)}, grid)

local currentTab = "Kit"
local tabButtons = {}
local tabNames = {Kit = "KITS", Aura = "AURAS", Headband = "HEADBANDS", Shoes = "SHOES"}

------------------------------------------------------------------
-- 3D PREVIEWS: a little player model wearing the item
------------------------------------------------------------------
local RunService = game:GetService("RunService")
local SKIN = Color3.fromRGB(234, 184, 146)
local BASE_TOP = Color3.fromRGB(110, 110, 120)
local BASE_BOTTOM = Color3.fromRGB(60, 60, 70)
local RAINBOW = {Color3.fromRGB(255, 50, 50), Color3.fromRGB(255, 160, 30), Color3.fromRGB(255, 230, 40), Color3.fromRGB(60, 255, 100), Color3.fromRGB(60, 140, 255), Color3.fromRGB(180, 60, 255)}

local function block(model, name, size, pos, color, neon, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Color = color
	p.Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Parent = model
	return p
end

-- builds a blocky player (feet on y = 0, facing -Z) wearing `item`
local function buildMannequin(item)
	local m = Instance.new("Model")
	local kit = item.cat == "Kit" and item
	local top = kit and kit.a or BASE_TOP
	local bottom = kit and kit.b or BASE_BOTTOM
	local head = block(m, "Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 5.6, 0), SKIN)
	block(m, "Torso", Vector3.new(2, 2, 1), Vector3.new(0, 4, 0), top)
	for _, side in ipairs({-1, 1}) do
		-- arms: sleeve on the top, skin below
		block(m, "Sleeve", Vector3.new(1, 0.8, 1), Vector3.new(1.5 * side, 4.6, 0), kit and top or BASE_TOP)
		block(m, "Arm", Vector3.new(0.9, 1.2, 0.9), Vector3.new(1.5 * side, 3.6, 0), SKIN)
		-- legs: shorts on top, skin below
		block(m, "Shorts", Vector3.new(1, 1.1, 1), Vector3.new(0.5 * side, 2.45, 0), bottom)
		block(m, "Leg", Vector3.new(0.9, 1.3, 0.9), Vector3.new(0.5 * side, 1.25, 0), SKIN)
		-- feet / shoes
		if item.cat == "Shoes" then
			block(m, "Shoe", Vector3.new(1.05, 0.75, 1.45), Vector3.new(0.5 * side, 0.52, -0.15), item.a, item.neon)
			block(m, "Sole", Vector3.new(1.1, 0.18, 1.45), Vector3.new(0.5 * side, 0.09, -0.15), item.b or item.a)
			block(m, "Laces", Vector3.new(0.5, 0.06, 0.6), Vector3.new(0.5 * side, 0.92, -0.45), item.b or WHITE)
			block(m, "Swoosh", Vector3.new(1.08, 0.14, 0.8), Vector3.new(0.5 * side, 0.5, -0.1), item.b or WHITE)
		else
			block(m, "Foot", Vector3.new(0.95, 0.5, 1.3), Vector3.new(0.5 * side, 0.25, -0.15), Color3.fromRGB(40, 40, 45))
		end
		if kit then
			-- trim stripes down the shorts
			block(m, "Stripe", Vector3.new(0.12, 1.1, 1.02), Vector3.new(0.5 * side + 0.45 * side, 2.45, 0), kit.c, kit.neon)
		end
	end
	if kit then
		-- collar trim and a big number on the chest
		block(m, "Collar", Vector3.new(1.2, 0.15, 1.02), Vector3.new(0, 4.93, 0), kit.c, kit.neon)
		block(m, "Number1", Vector3.new(0.18, 0.9, 0.05), Vector3.new(-0.25, 4, -0.52), kit.c, kit.neon)
		block(m, "Number2", Vector3.new(0.18, 0.9, 0.05), Vector3.new(0.25, 4, -0.52), kit.c, kit.neon)
		block(m, "Hem", Vector3.new(2.02, 0.15, 1.02), Vector3.new(0, 3.05, 0), kit.c, kit.neon)
	end
	if item.cat == "Headband" then
		block(m, "Band", Vector3.new(1.3, 0.28, 1.3), Vector3.new(0, 5.85, 0), item.a, item.neon)
		block(m, "Knot", Vector3.new(0.3, 0.25, 0.25), Vector3.new(0.35, 5.85, 0.72), item.a, item.neon)
	end
	-- simple face
	block(m, "EyeL", Vector3.new(0.15, 0.2, 0.05), Vector3.new(-0.25, 5.75, -0.61), Color3.new(0, 0, 0))
	block(m, "EyeR", Vector3.new(0.15, 0.2, 0.05), Vector3.new(0.25, 5.75, -0.61), Color3.new(0, 0, 0))
	if item.cat == "Aura" then
		local colors = item.rainbow and RAINBOW or {item.a, item.b or item.a}
		-- glowing ring at the feet and a soft glow around the body
		for i = 0, 11 do
			local ang = i / 12 * math.pi * 2
			block(m, "Ring", Vector3.new(0.5, 0.12, 0.5), Vector3.new(math.cos(ang) * 1.8, 0.06, math.sin(ang) * 1.8), colors[i % #colors + 1], true)
		end
		block(m, "Glow", Vector3.new(3.8, 6.8, 2.6), Vector3.new(0, 3.3, 0), item.rainbow and WHITE or colors[1], true, 0.92)
		-- sparkles floating up
		local rng = Random.new(#item.id)
		for i = 1, 14 do
			local s = rng:NextNumber(0.15, 0.35)
			block(m, "Sparkle", Vector3.new(s, s, s), Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(0.5, 7), rng:NextNumber(-1.4, 1.4)), colors[i % #colors + 1], true)
		end
	end
	m.PrimaryPart = head
	return m
end

-- where the camera looks for each kind of item
local FOCUS = {
	Kit = {target = Vector3.new(0, 3.3, 0), dist = 8, h = 0.15},
	Aura = {target = Vector3.new(0, 3.4, 0), dist = 10, h = 0.15},
	Headband = {target = Vector3.new(0, 5.6, 0), dist = 4.2, h = 0.25},
	Shoes = {target = Vector3.new(0, 0.5, -0.1), dist = 4.3, h = 0.02},
}

local spinning = {} -- viewports that slowly turn
local function preview(parent, item, size, position, spin)
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.Position = position or UDim2.new()
	vp.BackgroundColor3 = Color3.fromRGB(24, 18, 40)
	vp.Ambient = Color3.fromRGB(170, 170, 180)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.LightDirection = Vector3.new(-1, -1, -1.5)
	corner(vp, 6)
	local model = buildMannequin(item)
	model.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	local f = FOCUS[item.cat]
	local angle = math.rad(item.cat == "Shoes" and -55 or -25)
	local function place(a)
		local offset = Vector3.new(math.sin(a) * f.dist, f.dist * f.h, -math.cos(a) * f.dist)
		cam.CFrame = CFrame.lookAt(f.target + offset, f.target)
	end
	place(angle)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	if spin then spinning[vp] = {place = place, angle = angle} end
	return vp
end
RunService.RenderStepped:Connect(function(dt)
	for vp, s in pairs(spinning) do
		if not vp.Parent then
			spinning[vp] = nil
		elseif vp.Visible then
			s.angle += dt * 0.9
			s.place(s.angle)
		end
	end
end)

local DESCRIPTIONS = {
	Kit = "A full team kit: jersey, shorts and trim. Your level is printed on the back.",
	Aura = "A glowing aura with sparkles that rise around you while you play.",
	Headband = "A headband that sits on your forehead.",
	Shoes = "A pair of basketball kicks with a coloured sole.",
}

-- the big preview window (opens when you click an item)
local detail = make("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = DARK, Visible = false, ZIndex = 5}, shop)
corner(detail, 12)
local detailView = make("Frame", {Size = UDim2.new(0, 300, 0, 380), Position = UDim2.new(0, 20, 0, 40), BackgroundTransparency = 1, ZIndex = 5}, detail)
local detailName = text(detail, {Size = UDim2.new(0, 280, 0, 40), Position = UDim2.new(0, 340, 0, 50), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBlack, ZIndex = 6, Text = ""})
local detailKind = text(detail, {Size = UDim2.new(0, 280, 0, 22), Position = UDim2.new(0, 340, 0, 94), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Text = ""})
local detailInfo = text(detail, {Size = UDim2.new(0, 270, 0, 70), Position = UDim2.new(0, 340, 0, 126), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Font = Enum.Font.Gotham, TextScaled = false, TextSize = 18, TextWrapped = true, TextColor3 = Color3.fromRGB(210, 200, 230), ZIndex = 6, Text = ""})
local detailHow = text(detail, {Size = UDim2.new(0, 270, 0, 26), Position = UDim2.new(0, 340, 0, 210), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6, Text = ""})
local detailButtons = make("Frame", {Size = UDim2.new(0, 270, 0, 46), Position = UDim2.new(0, 340, 0, 250), BackgroundTransparency = 1, ZIndex = 6}, detail)
make("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8)}, detailButtons)
local detailBack = button(detail, {Size = UDim2.new(0, 120, 0, 34), Position = UDim2.new(1, -134, 1, -48), BackgroundColor3 = GREY, Text = "BACK", ZIndex = 6})
text(detail, {Size = UDim2.new(0, 300, 0, 20), Position = UDim2.new(0, 20, 0, 14), Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(190, 180, 210), ZIndex = 6, Text = "Preview (it spins!)"})
detailBack.MouseButton1Click:Connect(function() detail.Visible = false end)
local detailItem = nil

local function showDetail(item)
	detailItem = item
	for _, c in ipairs(detailView:GetChildren()) do c:Destroy() end
	for _, c in ipairs(detailButtons:GetChildren()) do if c:IsA("GuiButton") then c:Destroy() end end
	local vp = preview(detailView, item, UDim2.new(1, 0, 1, 0), nil, true)
	vp.ZIndex = 5
	detailName.Text = item.name
	detailKind.Text = (item.source == "Pass" and "BALLER PASS " or item.source == "Level" and "FREE LEVEL REWARD " or "SHOP ") .. string.upper(item.cat)
	detailKind.TextColor3 = item.source == "Pass" and GOLD or item.source == "Level" and Color3.fromRGB(80, 210, 255) or Color3.fromRGB(90, 230, 120)
	detailInfo.Text = DESCRIPTIONS[item.cat] .. (item.neon and " This one glows!" or "") .. (item.rainbow and " Cycles through every colour." or "")
	local have = owned()
	local cash = player:GetAttribute("Cash") or 0
	if have[item.id] then
		local on = player:GetAttribute("Equipped_" .. item.cat) == item.id
		detailHow.Text = "You own this"
		detailHow.TextColor3 = Color3.fromRGB(90, 230, 120)
		local b = button(detailButtons, {Size = UDim2.new(0, 200, 1, 0), BackgroundColor3 = on and GOLD or PURPLE, TextColor3 = on and DARK or WHITE, Text = on and "TAKE OFF" or "WEAR IT", ZIndex = 6})
		b.MouseButton1Click:Connect(function() EquipItem:FireServer(item.cat, (not on) and item.id or nil) end)
	elseif item.source == "Shop" then
		local price = Config.priceOf(item)
		local productId = Config.ITEM_PRODUCTS[item.id]
		detailHow.Text = (Config.featuredItems()[item.id] and "WEEKLY DEAL! " or "") .. (productId and "Buy it with cash or Robux" or "Buy it with cash")
		detailHow.TextColor3 = Config.featuredItems()[item.id] and GOLD or WHITE
		local bc = button(detailButtons, {Size = UDim2.new(0, productId and 130 or 270, 1, 0), BackgroundColor3 = cash >= price and GREEN or GREY, Text = "$" .. price, ZIndex = 6})
		bc.MouseButton1Click:Connect(function() BuyItem:FireServer(item.id) end)
		if productId then
			local br = button(detailButtons, {Size = UDim2.new(0, 130, 1, 0), BackgroundColor3 = Color3.fromRGB(30, 140, 220), Text = "R$ " .. Config.ITEM_ROBUX_PRICE, ZIndex = 6})
			br.MouseButton1Click:Connect(function() MarketplaceService:PromptProductPurchase(player, productId) end)
		end
	elseif item.source == "Level" then
		local lvl = "?"
		for l, id in pairs(Config.LEVEL_REWARDS) do if id == item.id then lvl = l end end
		detailHow.Text = "FREE! Reach level " .. lvl .. " to unlock it"
		detailHow.TextColor3 = Color3.fromRGB(80, 210, 255)
	else
		local tier = "?"
		for t, r in pairs(Config.PASS_REWARDS) do if r.item == item.id then tier = t end end
		detailHow.Text = "Unlocks at Baller Pass tier " .. tier
		detailHow.TextColor3 = GOLD
	end
	detail.Visible = true
end


local function renderShop()
	for _, c in ipairs(grid:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	for cat, b in pairs(tabButtons) do b.BackgroundColor3 = cat == currentTab and PURPLE or CARD end
	local have = owned()
	local cash = player:GetAttribute("Cash") or 0
	local equipped = player:GetAttribute("Equipped_" .. currentTab)
	for i, item in ipairs(Config.ITEMS) do
		if item.cat == currentTab then
			local deal = Config.featuredItems()[item.id] and not have[item.id]
			local card = make("Frame", {BackgroundColor3 = CARD, LayoutOrder = (deal and -200 or item.source == "Level" and -100 or item.source == "Shop" and 0 or 100) + i}, grid)
			corner(card, 8)
			if item.source == "Pass" then make("UIStroke", {Color = GOLD, Thickness = 1.5}, card) end
			if item.source == "Level" then make("UIStroke", {Color = Color3.fromRGB(80, 210, 255), Thickness = 1.5}, card) end
			-- 3D preview (click it for a big spinning view)
			preview(card, item, UDim2.new(1, -16, 0, 104), UDim2.new(0, 8, 0, 8))
			local open = make("TextButton", {Size = UDim2.new(1, 0, 0, 150), BackgroundTransparency = 1, Text = ""}, card)
			open.MouseButton1Click:Connect(function() showDetail(item) end)
			text(card, {Size = UDim2.new(1, -12, 0, 20), Position = UDim2.new(0, 6, 0, 116), Text = item.name})
			local tag = item.source == "Pass" and "BALLER PASS  (tap to view)" or item.source == "Level" and "FREE LEVEL REWARD" or "SHOP  (tap to view)"
			text(card, {Size = UDim2.new(1, -12, 0, 14), Position = UDim2.new(0, 6, 0, 138), Font = Enum.Font.Gotham, TextColor3 = item.source == "Pass" and GOLD or item.source == "Level" and Color3.fromRGB(80, 210, 255) or Color3.fromRGB(190, 180, 210), Text = tag})
			if have[item.id] then
				local on = equipped == item.id
				local b = button(card, {Size = UDim2.new(1, -16, 0, 34), Position = UDim2.new(0, 8, 1, -42), BackgroundColor3 = on and GOLD or PURPLE, TextColor3 = on and DARK or WHITE, Text = on and "WEARING" or "WEAR"})
				b.MouseButton1Click:Connect(function()
					EquipItem:FireServer(item.cat, (not on) and item.id or nil)
				end)
			elseif item.source == "Shop" then
				local price = Config.priceOf(item)
				local productId = Config.ITEM_PRODUCTS[item.id]
				local canAfford = cash >= price
				local bc = button(card, {Size = productId and UDim2.new(0.5, -11, 0, 34) or UDim2.new(1, -16, 0, 34), Position = UDim2.new(0, 8, 1, -42), BackgroundColor3 = canAfford and GREEN or GREY, Text = "$" .. price})
				bc.MouseButton1Click:Connect(function() BuyItem:FireServer(item.id) end)
				if productId then
					local br = button(card, {Size = UDim2.new(0.5, -11, 0, 34), Position = UDim2.new(0.5, 3, 1, -42), BackgroundColor3 = Color3.fromRGB(30, 140, 220), Text = "R$" .. Config.ITEM_ROBUX_PRICE})
					br.MouseButton1Click:Connect(function() MarketplaceService:PromptProductPurchase(player, productId) end)
				end
				if Config.featuredItems()[item.id] then
					local tagB = text(card, {Size = UDim2.new(0, 70, 0, 18), Position = UDim2.new(1, -76, 0, 4), BackgroundTransparency = 0, BackgroundColor3 = GOLD, TextColor3 = DARK, Font = Enum.Font.GothamBlack, Text = "-25%", ZIndex = 3})
					corner(tagB, 4)
				end
			elseif item.source == "Level" then
				local lvl = "?"
				for l, id in pairs(Config.LEVEL_REWARDS) do if id == item.id then lvl = l end end
				text(card, {Size = UDim2.new(1, -16, 0, 30), Position = UDim2.new(0, 8, 1, -40), TextColor3 = Color3.fromRGB(80, 210, 255), Text = "Free at level " .. lvl})
			else
				local tier = "?"
				for t, r in pairs(Config.PASS_REWARDS) do if r.item == item.id then tier = t end end
				text(card, {Size = UDim2.new(1, -16, 0, 30), Position = UDim2.new(0, 8, 1, -40), TextColor3 = GOLD, Text = "Pass tier " .. tier})
			end
		end
	end
	shopCash.Text = "$" .. cash
end

for _, cat in ipairs(Config.CATEGORIES) do
	local b = button(tabs, {Size = UDim2.new(0, 140, 1, 0), BackgroundColor3 = CARD, Text = tabNames[cat], LayoutOrder = table.find(Config.CATEGORIES, cat)})
	b.MouseButton1Click:Connect(function() currentTab = cat detail.Visible = false renderShop() end)
	tabButtons[cat] = b
end

------------------------------------------------------------------
-- BALLER PASS
------------------------------------------------------------------
local pass = make("Frame", {Name = "PassWindow", Size = UDim2.new(0, 640, 0, 460), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 15), BackgroundColor3 = DARK, Visible = false}, gui)
Config.fitToScreen(pass, 640, 490)
corner(pass, 12)
make("UIStroke", {Color = GOLD, Thickness = 2}, pass)
text(pass, {Size = UDim2.new(0, 300, 0, 34), Position = UDim2.new(0, 14, 0, 8), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBlack, TextColor3 = GOLD, Text = "BALLER PASS"})
local passClose = button(pass, {Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(1, -38, 0, 8), BackgroundColor3 = Color3.fromRGB(200, 60, 60), Text = "X"})
local tierText = text(pass, {Size = UDim2.new(0, 300, 0, 22), Position = UDim2.new(0, 14, 0, 48), TextXAlignment = Enum.TextXAlignment.Left, Text = "Tier 0 / 40"})
local tierBack = make("Frame", {Size = UDim2.new(0, 360, 0, 14), Position = UDim2.new(0, 14, 0, 76), BackgroundColor3 = Color3.fromRGB(50, 40, 70)}, pass)
corner(tierBack, 6)
local tierFill = make("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = GOLD}, tierBack)
corner(tierFill, 6)
local buyPass = button(pass, {Size = UDim2.new(0, 220, 0, 44), Position = UDim2.new(1, -234, 0, 46), BackgroundColor3 = GOLD, TextColor3 = DARK, Text = "BUY PASS  R$ " .. Config.PASS_PRICE})
buyPass.MouseButton1Click:Connect(function() MarketplaceService:PromptGamePassPurchase(player, Config.PASS_ID) end)
text(pass, {Size = UDim2.new(1, -28, 0, 16), Position = UDim2.new(0, 14, 0, 98), TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(190, 180, 210),
	Text = "Earn tiers with XP from playing (" .. Config.PASS_XP_PER_TIER .. " XP per tier). Everyone gets $" .. Config.PASS_FREE_CASH .. " every 5 tiers. Pass owners get every reward."})
local list = make("ScrollingFrame", {Size = UDim2.new(1, -28, 1, -132), Position = UDim2.new(0, 14, 0, 122), BackgroundTransparency = 1, ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.X}, pass)
make("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8)}, list)

local function renderPass()
	for _, c in ipairs(list:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local tier = player:GetAttribute("PassTier") or 0
	local xp = player:GetAttribute("PassXP") or 0
	local has = player:GetAttribute("HasPass") == true
	tierText.Text = "Tier " .. tier .. " / " .. Config.PASS_TIERS .. (has and "   (PASS OWNED)" or "")
	local into = tier >= Config.PASS_TIERS and 1 or (xp % Config.PASS_XP_PER_TIER) / Config.PASS_XP_PER_TIER
	tierFill.Size = UDim2.new(into, 0, 1, 0)
	buyPass.Visible = not has
	for t = 1, Config.PASS_TIERS do
		local reward = Config.PASS_REWARDS[t]
		local reached = t <= tier
		local card = make("Frame", {Size = UDim2.new(0, 112, 1, -10), BackgroundColor3 = reached and Color3.fromRGB(55, 40, 85) or CARD, LayoutOrder = t}, list)
		corner(card, 8)
		if reward.item then make("UIStroke", {Color = GOLD, Thickness = 1.5}, card) end
		text(card, {Size = UDim2.new(1, -10, 0, 26), Position = UDim2.new(0, 5, 0, 6), Font = Enum.Font.GothamBlack, TextColor3 = GOLD, Text = "TIER " .. t})
		if reward.item then
			local item = Config.ITEM_BY_ID[reward.item]
			preview(card, item, UDim2.new(1, -16, 0, 92), UDim2.new(0, 8, 0, 36))
			local open = make("TextButton", {Size = UDim2.new(1, 0, 0, 190), BackgroundTransparency = 1, Text = ""}, card)
			open.MouseButton1Click:Connect(function()
				pass.Visible = false
				shop.Visible = true
				currentTab = item.cat
				renderShop()
				showDetail(item)
			end)
			text(card, {Size = UDim2.new(1, -10, 0, 34), Position = UDim2.new(0, 5, 0, 134), Text = item.name})
			text(card, {Size = UDim2.new(1, -10, 0, 16), Position = UDim2.new(0, 5, 0, 170), Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(190, 180, 210), Text = item.cat})
		else
			text(card, {Size = UDim2.new(1, -10, 0, 50), Position = UDim2.new(0, 5, 0, 60), Font = Enum.Font.GothamBlack, TextColor3 = Color3.fromRGB(90, 230, 120), Text = "$" .. reward.cash})
		end
		if t % 5 == 0 then
			text(card, {Size = UDim2.new(1, -10, 0, 18), Position = UDim2.new(0, 5, 1, -64), Font = Enum.Font.GothamBold, TextColor3 = Color3.fromRGB(90, 230, 120), Text = "FREE +$" .. Config.PASS_FREE_CASH})
		end
		local status = reached and (has and "UNLOCKED" or "NEED PASS") or "LOCKED"
		text(card, {Size = UDim2.new(1, -10, 0, 20), Position = UDim2.new(0, 5, 1, -32), TextColor3 = reached and has and Color3.fromRGB(90, 230, 120) or Color3.fromRGB(190, 180, 210), Text = status})
	end
end

------------------------------------------------------------------
-- OPEN / CLOSE + UPDATES
------------------------------------------------------------------
local function closeOthers(keep)
	local hud = player.PlayerGui:FindFirstChild("ProgressionHUD")
	if hud then
		for _, f in ipairs(hud:GetChildren()) do
			if f:IsA("Frame") and f.Size.X.Offset == 460 then f.Visible = false end -- the perks menu
		end
	end
	if keep ~= shop then shop.Visible = false end
	if keep ~= pass then pass.Visible = false end
end
local function toggleShop() closeOthers(shop) shop.Visible = not shop.Visible detail.Visible = false if shop.Visible then renderShop() end end
local function togglePass() closeOthers(pass) pass.Visible = not pass.Visible if pass.Visible then renderPass() end end
shopButton.MouseButton1Click:Connect(toggleShop)
passButton.MouseButton1Click:Connect(togglePass)
shopClose.MouseButton1Click:Connect(function() shop.Visible = false end)
passClose.MouseButton1Click:Connect(function() pass.Visible = false end)
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.B then toggleShop() end
	if input.KeyCode == Enum.KeyCode.L then togglePass() end
end)

local function updateCash()
	cashText.Text = "$" .. (player:GetAttribute("Cash") or 0)
	local s = player:GetAttribute("NextCashIn") or Config.PLAYTIME_SECONDS
	cashTimer.Text = string.format("+$%d in %d:%02d", Config.PLAYTIME_CASH, s // 60, s % 60)
end
player.AttributeChanged:Connect(function(name)
	if name == "Cash" or name == "NextCashIn" then updateCash() end
	if shop.Visible and (name == "Cash" or name == "Owned" or name:sub(1, 9) == "Equipped_") then renderShop() end
	if pass.Visible and (name == "PassXP" or name == "HasPass") then renderPass() end
	if detail.Visible and detailItem and (name == "Cash" or name == "Owned" or name:sub(1, 9) == "Equipped_") then showDetail(detailItem) end
end)
updateCash()

-- the main menu opens these windows through this event
local openEvent = Instance.new("BindableEvent")
openEvent.Name = "Open"
openEvent.Parent = gui
openEvent.Event:Connect(function(which)
	if which == "shop" then
		closeOthers(shop) shop.Visible = true detail.Visible = false renderShop()
	elseif which == "pass" then
		closeOthers(pass) pass.Visible = true renderPass()
	end
end)
-- in the main menu, hide the cash box and the SHOP / PASS buttons (the menu has its own)
local function menuMode()
	local inMenu = gui:GetAttribute("InMenu") == true
	cashBox.Visible = not inMenu
	shopButton.Visible = not inMenu
	passButton.Visible = not inMenu
end
gui:GetAttributeChangedSignal("InMenu"):Connect(menuMode)
menuMode()