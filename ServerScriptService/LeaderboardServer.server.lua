-- Aura Hoops: all-time leaderboards on the arena end walls (most wins, most points).
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")

local SHOW = 10
local REFRESH = 60

local boards = {
	{store = "AllTimeWins_v1", title = "ALL-TIME WINS", z = -101.2, color = Color3.fromRGB(150, 60, 230)},
	{store = "AllTimePoints_v1", title = "ALL-TIME POINTS", z = 101.2, color = Color3.fromRGB(255, 200, 40)},
}

local folder = workspace:FindFirstChild("Leaderboards") or Instance.new("Folder")
folder.Name = "Leaderboards"
folder.Parent = workspace

local nameCache = {}
local function nameOf(userId)
	if nameCache[userId] then return nameCache[userId] end
	-- display names, the same names players see everywhere else in the game
	local here = Players:GetPlayerByUserId(userId)
	if here then nameCache[userId] = here.DisplayName return here.DisplayName end
	local okInfo, infos = pcall(function() return game:GetService("UserService"):GetUserInfosByUserIdsAsync({userId}) end)
	if okInfo and infos and infos[1] and infos[1].DisplayName then
		nameCache[userId] = infos[1].DisplayName
		return infos[1].DisplayName
	end
	local ok, name = pcall(function() return Players:GetNameFromUserIdAsync(userId) end)
	if ok and name then nameCache[userId] = name return name end
	return "Player " .. userId
end

local function buildBoard(info)
	local part = folder:FindFirstChild(info.title)
	if part then part:Destroy() end
	part = Instance.new("Part")
	part.Name = info.title
	part.Anchored = true
	part.CanCollide = false
	part.Size = Vector3.new(64, 30, 0.6)
	local pos = Vector3.new(0, 39, info.z)
	part.CFrame = CFrame.lookAt(pos, Vector3.new(0, 39, 0))
	part.Color = Color3.fromRGB(14, 10, 26)
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = folder

	local edge = Instance.new("SelectionBox")
	edge.Adornee = part
	edge.Color3 = info.color
	edge.LineThickness = 0.25
	edge.Parent = part

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(920, 520)
	gui.LightInfluence = 0
	gui.Parent = part

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 80)
	title.BackgroundColor3 = info.color
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(14, 10, 26)
	title.Text = info.title
	title.Parent = gui

	local rows = {}
	for i = 1, SHOW do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -40, 0, 40)
		row.Position = UDim2.new(0, 20, 0, 85 + (i - 1) * 43)
		row.BackgroundColor3 = i % 2 == 0 and Color3.fromRGB(30, 22, 50) or Color3.fromRGB(22, 16, 38)
		row.BorderSizePixel = 0
		row.Parent = gui
		local left = Instance.new("TextLabel")
		left.Size = UDim2.new(0.75, 0, 1, 0)
		left.Position = UDim2.new(0, 12, 0, 0)
		left.BackgroundTransparency = 1
		left.Font = Enum.Font.GothamBold
		left.TextScaled = true
		left.TextXAlignment = Enum.TextXAlignment.Left
		left.TextColor3 = i == 1 and Color3.fromRGB(255, 200, 40) or Color3.new(1, 1, 1)
		left.Text = i .. ".  ---"
		left.Parent = row
		local right = Instance.new("TextLabel")
		right.Size = UDim2.new(0.25, -12, 1, 0)
		right.Position = UDim2.new(0.75, 0, 0, 0)
		right.BackgroundTransparency = 1
		right.Font = Enum.Font.GothamBlack
		right.TextScaled = true
		right.TextXAlignment = Enum.TextXAlignment.Right
		right.TextColor3 = info.color
		right.Text = ""
		right.Parent = row
		rows[i] = {left = left, right = right}
	end
	info.rows = rows
end

local function refresh(info)
	local ok, store = pcall(function() return DataStoreService:GetOrderedDataStore(info.store) end)
	if not ok then return end
	local ok2, pages = pcall(function() return store:GetSortedAsync(false, SHOW) end)
	if not ok2 then return end
	local entries = pages:GetCurrentPage()
	for i = 1, SHOW do
		local e = entries[i]
		local r = info.rows[i]
		if e then
			local userId = tonumber(string.match(e.key, "%d+"))
			r.left.Text = i .. ".  " .. (userId and nameOf(userId) or e.key)
			r.right.Text = tostring(e.value)
		else
			r.left.Text = i .. ".  ---"
			r.right.Text = ""
		end
	end
end

for _, info in ipairs(boards) do buildBoard(info) end
while true do
	for _, info in ipairs(boards) do task.spawn(refresh, info) end
	task.wait(REFRESH)
end
