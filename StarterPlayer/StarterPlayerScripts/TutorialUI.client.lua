-- Aura Hoops: 1-minute "how to play" training. Shows on your first visit (after the daily reward),
-- and any time from the menu's HOW TO PLAY button. Finishing it pays $50 + 100 XP once.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("HoopsConfig"))
local remotes = ReplicatedStorage:WaitForChild("HoopsRemotes")
local LobbyAction = remotes:WaitForChild("LobbyAction")
local ShotResult = remotes:WaitForChild("ShotResult")
local TutorialDone = remotes:WaitForChild("TutorialDone", 30)
local ball = workspace:WaitForChild("Basketball")

local PURPLE = Color3.fromRGB(150, 60, 230)
local GOLD = Color3.fromRGB(255, 200, 40)
local GREEN = Color3.fromRGB(0, 160, 95)
local PANEL = Color3.fromRGB(24, 18, 42)
local SOFT = Color3.fromRGB(190, 180, 215)
local WHITE = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui")
gui.Name = "TutorialHUD"
gui.ResetOnSpawn = false
gui.DisplayOrder = 40
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")
local startEvent = Instance.new("BindableEvent")
startEvent.Name = "Start"
startEvent.Parent = gui

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) make("UICorner", {CornerRadius = UDim.new(0, r or 10)}, o) end
local function button(parent, props)
	local b = make("TextButton", {Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = WHITE, AutoButtonColor = true}, parent)
	for k, v in pairs(props) do b[k] = v end
	corner(b, 8)
	make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6)}, b)
	return b
end

-- the words for each control on this device
local function controls()
	if Config.isTouch() then
		return {move = "Move with the joystick (bottom left). Tap SPRINT to run faster.", shoot = "HOLD the SHOOT button", dunk = "tap DUNK", pass = "PASS", steal = "STEAL", cross = "MOVE", block = "BLOCK (the shoot button on defence)"}
	elseif Config.isGamepad() then
		return {move = "Move with the left stick. Hold LT to sprint.", shoot = "HOLD RT", dunk = "press RT", pass = "X", steal = "B", cross = "Y", block = "RT on defence"}
	end
	return {move = "Move with W A S D. Hold SHIFT to sprint.", shoot = "HOLD E (or left click)", dunk = "press E", pass = "Q", steal = "F", cross = "R", block = "E on defence"}
end

------------------------------------------------------------------
-- BIG CARD (welcome, tips, finish) and the small step banner
------------------------------------------------------------------
local card = make("Frame", {Name = "Card", Size = UDim2.new(0, 560, 0, 300), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), BackgroundColor3 = PANEL, Visible = false}, gui)
Config.fitToScreen(card, 560, 300)
corner(card, 16)
make("UIStroke", {Color = GOLD, Thickness = 3}, card)
local cardTitle = make("TextLabel", {Size = UDim2.new(1, -40, 0, 48), Position = UDim2.new(0, 20, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextColor3 = GOLD, Text = ""}, card)
local cardText = make("TextLabel", {Size = UDim2.new(1, -40, 0, 150), Position = UDim2.new(0, 20, 0, 70), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = false, TextSize = 20, TextWrapped = true, TextColor3 = WHITE, TextYAlignment = Enum.TextYAlignment.Top, Text = ""}, card)
local yesB = button(card, {Size = UDim2.new(0.5, -30, 0, 52), Position = UDim2.new(0, 20, 1, -70), BackgroundColor3 = GREEN, Text = ""})
local noB = button(card, {Size = UDim2.new(0.5, -30, 0, 52), Position = UDim2.new(0.5, 10, 1, -70), BackgroundColor3 = Color3.fromRGB(70, 60, 95), Text = ""})

local banner = make("Frame", {Name = "Banner", Size = UDim2.new(0, 620, 0, 86), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 122), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, Visible = false}, gui)
Config.fitToScreen(banner, 620, 86)
corner(banner, 12)
make("UIStroke", {Color = PURPLE, Thickness = 2}, banner)
local stepNum = make("TextLabel", {Size = UDim2.new(0, 120, 0, 20), Position = UDim2.new(0, 14, 0, 8), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = GOLD, Text = ""}, banner)
local stepText = make("TextLabel", {Size = UDim2.new(1, -110, 0, 48), Position = UDim2.new(0, 14, 0, 30), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, Text = ""}, banner)
local skipB = button(banner, {Size = UDim2.new(0, 80, 0, 34), Position = UDim2.new(1, -92, 0, 26), BackgroundColor3 = Color3.fromRGB(70, 60, 95), Text = "SKIP"})

local yesConn, noConn
local function showCard(title, body, yesText, onYes, noText, onNo)
	cardTitle.Text = title
	cardText.Text = body
	yesB.Text = yesText
	noB.Text = noText or ""
	noB.Visible = noText ~= nil
	yesB.Size = noText and UDim2.new(0.5, -30, 0, 52) or UDim2.new(1, -40, 0, 52)
	if yesConn then yesConn:Disconnect() end
	if noConn then noConn:Disconnect() end
	yesConn = yesB.MouseButton1Click:Connect(function() card.Visible = false onYes() end)
	noConn = noB.MouseButton1Click:Connect(function() card.Visible = false if onNo then onNo() end end)
	card.Visible = true
end

------------------------------------------------------------------
-- THE STEPS
------------------------------------------------------------------
local running = false
local stepIndex = 0
local steps
local stepConn = {}
local function clearStep()
	for _, c in ipairs(stepConn) do c:Disconnect() end
	table.clear(stepConn)
end
local function finish(completed)
	running = false
	clearStep()
	banner.Visible = false
	if not completed then return end
	local firstTime = not player:GetAttribute("TutorialDone")
	if TutorialDone and firstTime then TutorialDone:FireServer() end
	local c = controls()
	showCard("YOU'RE READY!",
		(firstTime and ("Nice work! +$" .. Config.CASH.Tutorial .. " and +" .. Config.XP.Tutorial .. " XP!") or "Nice work!") .. "\n\n"
			.. "On defence: " .. c.steal .. " steals near the ball carrier (red ring), " .. c.block .. " blocks a shot. "
			.. c.pass .. " passes to the teammate with the blue ring, " .. c.cross .. " is a crossover that can break ankles.\n\nNow play a real game!",
		"PLAY VS BOTS", function()
			LobbyAction:FireServer({action = "menu"})
			LobbyAction:FireServer({action = "queue", mode = "Unranked", playlist = "1v1", botsNow = true})
		end,
		"KEEP PRACTISING", nil)
end

local stepDone = false -- true between finishing a step and the next one starting
local function goTo(i)
	clearStep()
	stepDone = false
	stepIndex = i
	local step = steps[i]
	if not step then finish(true) return end
	stepNum.Text = "STEP " .. i .. " / " .. #steps
	stepText.Text = step.text()
	banner.Visible = true
	step.watch(function(message)
		if running and stepIndex == i and not stepDone then
			stepDone = true
			stepText.Text = message or "Nice!"
			task.delay(message and 1.8 or 0.8, function() if running and stepIndex == i then goTo(i + 1) end end)
		end
	end)
end

local function iHaveBall() return ball:GetAttribute("Holder") == player.Name end
steps = {
	{ -- 1: move
		text = function() return controls().move end,
		watch = function(done)
			local moved, last = 0, nil
			table.insert(stepConn, RunService.Heartbeat:Connect(function()
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if not root then return end
				-- small steps only, so being moved onto the court doesn't count as walking
				if last then moved += math.min(3, ((root.Position - last) * Vector3.new(1, 0, 1)).Magnitude) end
				last = root.Position
				if moved > 30 then done() end
			end))
		end,
	},
	{ -- 2: get the ball
		text = function() return "Grab the ball: just run into it (it's in the middle of the court)." end,
		watch = function(done)
			if iHaveBall() then done() return end
			table.insert(stepConn, ball:GetAttributeChangedSignal("Holder"):Connect(function() if iHaveBall() then done() end end))
		end,
	},
	{ -- 3: shoot
		text = function() return controls().shoot .. " to shoot, and let go when the bar reaches the GREEN zone." end,
		watch = function(done)
			table.insert(stepConn, ShotResult.OnClientEvent:Connect(function(grade)
				if grade ~= "DUNK!" and grade ~= "Rimmed out!" and grade ~= "BLOCKED!" then done() end
			end))
		end,
	},
	{ -- 4: hit a green (moves on after 4 tries so nobody gets stuck)
		text = function() return "Now hit a GREEN release: let go right in the green. Greens always go in!" end,
		watch = function(done)
			local tries = 0
			table.insert(stepConn, ShotResult.OnClientEvent:Connect(function(grade)
				if stepDone then return end
				if grade == "GREEN!" then done() return end
				if grade ~= "DUNK!" and grade ~= "Rimmed out!" and grade ~= "BLOCKED!" then
					tries += 1
					if tries >= 4 then
						done("Close! You'll get it. Let's move on.")
					else
						stepText.Text = grade .. "! Try again: let go in the green. (" .. tries .. "/4)"
					end
				end
			end))
		end,
	},
	{ -- 5: dunk
		text = function() return "Dunk it: grab the ball, run right up to the hoop with the arrow, then " .. controls().dunk .. "." end,
		watch = function(done)
			table.insert(stepConn, ShotResult.OnClientEvent:Connect(function(grade)
				if grade == "DUNK!" then done() end
			end))
		end,
	},
}

local function start()
	if running then return end
	showCard("WELCOME TO AURA HOOPS!",
		"Quick 1-minute training: move, shoot a GREEN, and DUNK.\n\n" .. (player:GetAttribute("TutorialDone")
			and "You've already earned the training reward, so this one is just for practice."
			or ("Finish it for $" .. Config.CASH.Tutorial .. " and " .. Config.XP.Tutorial .. " XP!")),
		"LET'S GO", function()
			running = true
			LobbyAction:FireServer({action = "freeplay"})
			task.wait(0.6)
			if running then goTo(1) end
		end,
		"SKIP", function()
			-- skipping marks it as seen so it won't pop up again; the reward is still there from HOW TO PLAY
			if TutorialDone then TutorialDone:FireServer("seen") end
		end)
end
skipB.MouseButton1Click:Connect(function()
	finish(false)
	-- skipping counts as seen, so it won't pop up again next visit (HOW TO PLAY still works)
	if TutorialDone then TutorialDone:FireServer("seen") end
end)
startEvent.Event:Connect(start)

-- leaving the court ends the training
player:GetAttributeChangedSignal("InMenu"):Connect(function()
	if running and player:GetAttribute("InMenu") then finish(false) end
end)

-- FIRST VISIT: wait for your save to load and the daily reward popup to close, then offer the training
task.spawn(function()
	local t = 0
	while player:GetAttribute("TutorialDone") == nil and t < 30 do task.wait(0.5) t += 0.5 end
	if player:GetAttribute("TutorialDone") ~= false or player:GetAttribute("TutorialSeen") then return end
	if ReplicatedStorage:GetAttribute("ServerKind") == "Match" then return end
	task.wait(4) -- the daily reward pops up about 3 seconds after joining
	local fx = player.PlayerGui:FindFirstChild("FxHUD")
	local daily = fx and fx:FindFirstChild("DailyPopup")
	while daily and daily.Visible do task.wait(0.3) end
	start()
end)
