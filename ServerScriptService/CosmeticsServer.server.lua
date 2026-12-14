-- Aura Hoops: puts the equipped kit, aura glow, headband and shoes on each player.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local function cover(character, partName, scale, color, neon, folder)
	local base = character:FindFirstChild(partName)
	if not base or not base:IsA("BasePart") then return nil end
	local p = Instance.new("Part")
	p.Name = partName .. "Cover"
	p.Size = base.Size * scale
	p.CFrame = base.CFrame
	p.Color = color
	p.Material = neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = p
	w.Parent = p
	p.Parent = folder
	return p
end

local function label(part, face, text, color)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.CanvasSize = Vector2.new(200, 200)
	g.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = text
	t.Parent = g
	g.Parent = part
end

local builders = {}

-- while a kit is on, hide 3D (layered) clothing like hoodies so the kit shows
local function setLayeredClothingHidden(character, hidden)
	for _, acc in ipairs(character:GetChildren()) do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			if handle and handle:FindFirstChildOfClass("WrapLayer") then
				if hidden then
					if handle:GetAttribute("OrigTransparency") == nil then handle:SetAttribute("OrigTransparency", handle.Transparency) end
					handle.Transparency = 1
				elseif handle:GetAttribute("OrigTransparency") ~= nil then
					handle.Transparency = handle:GetAttribute("OrigTransparency")
				end
			end
		end
	end
end

function builders.Kit(character, item, folder, player)
	setLayeredClothingHidden(character, true)
	-- jersey colour on the arms too (sleeves)
	for _, arm in ipairs({"LeftUpperArm", "RightUpperArm"}) do
		cover(character, arm, Vector3.new(1.12, 0.6, 1.12), item.a, false, folder)
	end
	local jersey = cover(character, "UpperTorso", Vector3.new(1.08, 1.04, 1.15), item.a, false, folder)
	if jersey then
		label(jersey, Enum.NormalId.Front, "AURA", item.c)
		label(jersey, Enum.NormalId.Back, tostring(player:GetAttribute("Level") or 1), item.c)
	end
	cover(character, "LowerTorso", Vector3.new(1.1, 1.1, 1.18), item.b, false, folder)
	for _, leg in ipairs({"LeftUpperLeg", "RightUpperLeg"}) do
		local shorts = cover(character, leg, Vector3.new(1.18, 1.0, 1.18), item.b, false, folder)
		if shorts and item.neon then
			-- a glowing stripe down the side
			local stripe = cover(character, leg, Vector3.new(1.22, 0.95, 0.3), item.c, true, folder)
		end
	end
end

function builders.Aura(character, item, folder)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then return end
	local att = Instance.new("Attachment")
	att.Name = "AuraAttachment"
	att.Position = Vector3.new(0, -2.5, 0)
	att.Parent = root
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = SPARKLE
	pe.Rate = 45
	pe.Lifetime = NumberRange.new(0.8, 1.3)
	pe.Speed = NumberRange.new(3, 6)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 0)})
	pe.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1)})
	if item.rainbow then
		pe.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 50, 50)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 40)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 255, 100)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(60, 140, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 60, 255)),
		})
	elseif item.b then
		pe.Color = ColorSequence.new(item.a, item.b)
	else
		pe.Color = ColorSequence.new(item.a)
	end
	pe.Parent = att
	local light = Instance.new("PointLight")
	light.Color = item.a or Color3.fromRGB(255, 255, 255)
	light.Brightness = 4
	light.Range = 12
	light.Parent = att
	-- remember what to clean up later
	local tag = Instance.new("ObjectValue")
	tag.Name = "AuraRef"
	tag.Value = att
	tag.Parent = folder
	if item.rainbow then
		task.spawn(function()
			local h = 0
			while light.Parent do
				h = (h + 0.01) % 1
				light.Color = Color3.fromHSV(h, 1, 1)
				task.wait(0.05)
			end
		end)
	end
end

function builders.Headband(character, item, folder)
	local head = character:FindFirstChild("Head")
	if not head then return end
	local band = Instance.new("Part")
	band.Name = "Headband"
	band.Size = Vector3.new(head.Size.X * 1.08, math.max(0.2, head.Size.Y * 0.18), head.Size.Z * 1.08)
	band.CFrame = head.CFrame * CFrame.new(0, head.Size.Y * 0.22, 0)
	band.Color = item.a
	band.Material = item.neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0 = head
	w.Part1 = band
	w.Parent = band
	band.Parent = folder
end

function builders.Shoes(character, item, folder)
	for _, foot in ipairs({"LeftFoot", "RightFoot"}) do
		cover(character, foot, Vector3.new(1.2, 1.15, 1.15), item.a, item.neon, folder)
		local sole = cover(character, foot, Vector3.new(1.24, 0.35, 1.2), item.b or item.a, false, folder)
		if sole then
			local base = character[foot]
			sole.WeldConstraint:Destroy()
			sole.CFrame = base.CFrame * CFrame.new(0, -base.Size.Y * 0.45, 0)
			local w = Instance.new("WeldConstraint")
			w.Part0 = base
			w.Part1 = sole
			w.Parent = sole
		end
	end
end

local function clear(character, category)
	local folder = character:FindFirstChild("Cos_" .. category)
	if folder then
		for _, v in ipairs(folder:GetChildren()) do
			if v:IsA("ObjectValue") and v.Value then v.Value:Destroy() end
		end
		folder:Destroy()
	end
end

local function apply(player, category)
	local character = player.Character
	if not character or not character:FindFirstChild("HumanoidRootPart") then return end
	clear(character, category)
	if category == "Kit" then setLayeredClothingHidden(character, false) end
	local itemId = player:GetAttribute("Equipped_" .. category)
	local item = itemId and Config.ITEM_BY_ID[itemId]
	if not item then return end
	local folder = Instance.new("Folder")
	folder.Name = "Cos_" .. category
	folder.Parent = character
	builders[category](character, item, folder, player)
end

local function applyAll(player)
	for _, cat in ipairs(Config.CATEGORIES) do apply(player, cat) end
end

Players.PlayerAdded:Connect(function(player)
	player.CharacterAppearanceLoaded:Connect(function()
		applyAll(player)
	end)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 5)
		task.wait(1)
		applyAll(player)
	end)
	for _, cat in ipairs(Config.CATEGORIES) do
		player:GetAttributeChangedSignal("Equipped_" .. cat):Connect(function() apply(player, cat) end)
	end
	-- the number on the back of the jersey is your level
	player:GetAttributeChangedSignal("Level"):Connect(function() apply(player, "Kit") end)
end)
for _, p in ipairs(Players:GetPlayers()) do
	for _, cat in ipairs(Config.CATEGORIES) do
		p:GetAttributeChangedSignal("Equipped_" .. cat):Connect(function() apply(p, cat) end)
	end
	applyAll(p)
end

-- BOTS: BotServer dresses computer players through this, so they wear a team kit and some gear.
-- DressBot:Invoke(model, {Kit = {a = jersey, b = shorts, c = trim}, Headband = itemId, Shoes = itemId})
local ServerStorage = game:GetService("ServerStorage")
local dressBot = ServerStorage:FindFirstChild("DressBot") or Instance.new("BindableFunction")
dressBot.Name = "DressBot"
dressBot.Parent = ServerStorage
dressBot.OnInvoke = function(model, outfit)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or type(outfit) ~= "table" then return false end
	for _, cat in ipairs(Config.CATEGORIES) do
		local item = outfit[cat]
		if type(item) == "string" then item = Config.ITEM_BY_ID[item] end
		if type(item) == "table" and builders[cat] then
			clear(model, cat)
			local folder = Instance.new("Folder")
			folder.Name = "Cos_" .. cat
			folder.Parent = model
			-- the kit builder reads "Level" for the jersey number; the bot model carries its own
			builders[cat](model, item, folder, model)
		end
	end
	return true
end
