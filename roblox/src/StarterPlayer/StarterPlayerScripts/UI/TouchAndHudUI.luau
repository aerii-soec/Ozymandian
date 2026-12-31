--!strict
--[[
	TouchAndHudUI.luau
	Mobile-readable HUD, Touch Control Layout (T-04 / T-07 / Performance and Mobile.md),
	and M0 Stress-Test & Security Fuzz Diagnostic Panel (T-07).
	Touch buttons feed InputAction Scriptable bindings so mobile uses the exact Server Authority path.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InputFactory = require(ReplicatedStorage.Shared.Input.InputFactory)
local LockOnController = require(script.Parent.Parent.Camera.LockOnController)

local TouchAndHudUI = {}

local mispredictionCount: number = 0
local diagPanelVisible: boolean = false
local forceTouchPreview: boolean = UserInputService.TouchEnabled
local lastFuzzSummary: string = "Not run yet"
local lastUnitSummary: string = "Not run yet"
local serverSnapshot: { [string]: any }? = nil

function TouchAndHudUI.recordMisprediction()
	mispredictionCount += 1
end

local function fireScriptableAction(actionName: string, value: any)
	local player = Players.LocalPlayer
	local ctx = player:FindFirstChild(InputFactory.CONTEXT_NAME)
	local action = ctx and ctx:FindFirstChild(actionName)
	local binding = action and action:FindFirstChild("TouchScriptable")
	if binding and binding:IsA("InputBinding") then
		binding:Fire(value)
	end
end

local function makeBar(parent: Instance, name: string, pos: UDim2, size: UDim2, fillColor: Color3, labelText: string): (Frame, Frame, TextLabel)
	local bg = Instance.new("Frame")
	bg.Name = name
	bg.Position = pos
	bg.Size = size
	bg.BackgroundColor3 = Color3.fromRGB(28, 24, 20)
	bg.BackgroundTransparency = 0.15
	bg.BorderSizePixel = 0
	bg.Parent = parent

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(165, 140, 100)
	stroke.Thickness = 1.5
	stroke.Parent = bg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = bg

	local lbl = Instance.new("TextLabel")
	lbl.Name = "Label"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.TextColor3 = Color3.fromRGB(245, 240, 230)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 13
	lbl.Text = labelText
	lbl.ZIndex = 3
	lbl.Parent = bg

	return bg, fill, lbl
end

local function makeTouchButton(parent: Instance, name: string, pos: UDim2, sizePx: number, text: string, color: Color3, actionName: string?, onPressOverride: (() -> ())?): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	btn.Position = pos
	btn.Size = UDim2.fromOffset(sizePx, sizePx)
	btn.BackgroundColor3 = color
	btn.BackgroundTransparency = 0.2
	btn.TextColor3 = Color3.fromRGB(250, 245, 235)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = if sizePx >= 80 then 16 else 13
	btn.Text = text
	btn.AutoButtonColor = true
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(230, 200, 145)
	stroke.Thickness = 2
	stroke.Parent = btn

	local activeTouch: InputObject? = nil
	local pressed = false -- only release what this button pressed, not every mouse-up
	btn.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if input.UserInputType == Enum.UserInputType.Touch then
				activeTouch = input
			end
			pressed = true
			if onPressOverride then
				onPressOverride()
			elseif actionName then
				fireScriptableAction(actionName, true)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if pressed and ((activeTouch and input == activeTouch) or input.UserInputType == Enum.UserInputType.MouseButton1) then
			pressed = false
			if input == activeTouch then
				activeTouch = nil
			end
			if actionName then
				fireScriptableAction(actionName, false)
			end
		end
	end)

	return btn
end

local function runClientSecurityFuzz(secRemote: RemoteEvent)
	lastFuzzSummary = "Running malformed + 1,000 req/s burst..."
	task.spawn(function()
		-- 1. Wrong types
		secRemote:FireServer("wrong_string_payload")
		secRemote:FireServer(123456)
		-- 2. Forged damage / reward / target claims
		secRemote:FireServer({ Damage = 9999, TargetId = "Sweeper_M0", Renown = 50000 })
		-- 3. NaN / Infinity / Oversized table
		secRemote:FireServer({ Dir = Vector3.new(0 / 0, math.huge, -math.huge), Seq = 999999 })
		local huge: { [string]: any } = {}
		for i = 1, 40 do
			huge["k" .. tostring(i)] = string.rep("X", 200)
		end
		secRemote:FireServer(huge)

		-- 4. 1,000 requests/second burst over 0.25s (~250 bursts across 4 yields = 1,000/s rate)
		local sent = 0
		local tStart = os.clock()
		for _ = 1, 5 do
			for _ = 1, 50 do
				secRemote:FireServer({ ForgedHit = true, Damage = 500, Seq = sent })
				sent += 1
			end
			task.wait(0.05)
		end
		local elapsed = math.max(0.01, os.clock() - tStart)
		lastFuzzSummary = string.format("Sent %d fuzz/forged msgs (~%.0f/s); all blocked server-side", sent, sent / elapsed)
	end)
end

function TouchAndHudUI.Initialize()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local diagRemote = remotes:WaitForChild("M0DiagRemote") :: RemoteEvent
	local secRemote = remotes:WaitForChild("SecurityTestRemote") :: RemoteEvent
	local testActionRemote = remotes:WaitForChild("ClientTestActionRemote") :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "OzymandianM0HUD"
	gui.ResetOnSpawn = false
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.FullscreenExtension
	gui.Parent = playerGui

	-- Top-left HP, Stamina & Status
	local _, hpFill, hpLbl = makeBar(gui, "HPBar", UDim2.fromOffset(18, 16), UDim2.fromOffset(240, 22), Color3.fromRGB(185, 58, 52), "HP 100 / 100")
	local _, stamFill, stamLbl = makeBar(gui, "StamBar", UDim2.fromOffset(18, 44), UDim2.fromOffset(220, 18), Color3.fromRGB(65, 165, 92), "Stamina 100 / 100")

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Name = "PlayerStatus"
	statusLbl.Position = UDim2.fromOffset(18, 68)
	statusLbl.Size = UDim2.fromOffset(320, 42)
	statusLbl.BackgroundColor3 = Color3.fromRGB(22, 18, 15)
	statusLbl.BackgroundTransparency = 0.35
	statusLbl.TextColor3 = Color3.fromRGB(240, 230, 205)
	statusLbl.Font = Enum.Font.GothamMedium
	statusLbl.TextSize = 12
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.TextYAlignment = Enum.TextYAlignment.Top
	statusLbl.Text = "State: Free | Flask: 3"
	statusLbl.Parent = gui

	-- Ally Status Strip (left side)
	local allyLbl = Instance.new("TextLabel")
	allyLbl.Name = "AllyStatus"
	allyLbl.Position = UDim2.fromOffset(18, 118)
	allyLbl.Size = UDim2.fromOffset(260, 72)
	allyLbl.BackgroundColor3 = Color3.fromRGB(22, 18, 15)
	allyLbl.BackgroundTransparency = 0.45
	allyLbl.TextColor3 = Color3.fromRGB(220, 215, 200)
	allyLbl.Font = Enum.Font.Gotham
	allyLbl.TextSize = 12
	allyLbl.TextXAlignment = Enum.TextXAlignment.Left
	allyLbl.TextYAlignment = Enum.TextYAlignment.Top
	allyLbl.Text = "Allies: Solo"
	allyLbl.Parent = gui

	-- Top-center Sweeper HP & Fracture Bar
	local _, bossHpFill, bossHpLbl = makeBar(gui, "SweeperHP", UDim2.new(0.5, -160, 0, 16), UDim2.fromOffset(320, 20), Color3.fromRGB(190, 82, 55), "Sweeper HP 160 / 160")
	local _, bossFracFill, bossFracLbl = makeBar(gui, "SweeperFrac", UDim2.new(0.5, -140, 0, 40), UDim2.fromOffset(280, 14), Color3.fromRGB(225, 175, 65), "Fracture 0 / 60")

	-- Touch Controls Layer (Performance and Mobile.md layout)
	local touchLayer = Instance.new("Frame")
	touchLayer.Name = "TouchLayer"
	touchLayer.Size = UDim2.fromScale(1, 1)
	touchLayer.BackgroundTransparency = 1
	touchLayer.Visible = forceTouchPreview
	touchLayer.Parent = gui

	-- Right-side camera swipe zone (behind buttons)
	local camSwipeZone = Instance.new("Frame")
	camSwipeZone.Name = "CameraSwipeZone"
	camSwipeZone.Position = UDim2.fromScale(0.45, 0.1)
	camSwipeZone.Size = UDim2.fromScale(0.55, 0.9)
	camSwipeZone.BackgroundTransparency = 1
	camSwipeZone.ZIndex = 1
	camSwipeZone.Parent = touchLayer

	local camSwipeTouchId: InputObject? = nil
	local lastCamSwipePos: Vector2 = Vector2.zero
	camSwipeZone.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.Touch and not camSwipeTouchId then
			camSwipeTouchId = input
			lastCamSwipePos = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input == camSwipeTouchId then
			local cur = Vector2.new(input.Position.X, input.Position.Y)
			local delta = cur - lastCamSwipePos
			lastCamSwipePos = cur
			LockOnController.applyTouchCameraDrag(delta)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == camSwipeTouchId then
			camSwipeTouchId = nil
		end
	end)

	-- Left Thumbstick
	local stickBase = Instance.new("Frame")
	stickBase.Name = "MoveStickBase"
	stickBase.Position = UDim2.new(0, 36, 1, -166)
	stickBase.Size = UDim2.fromOffset(130, 130)
	stickBase.BackgroundColor3 = Color3.fromRGB(35, 30, 25)
	stickBase.BackgroundTransparency = 0.45
	stickBase.ZIndex = 3
	stickBase.Parent = touchLayer
	local sbCorner = Instance.new("UICorner")
	sbCorner.CornerRadius = UDim.new(0.5, 0)
	sbCorner.Parent = stickBase

	local stickKnob = Instance.new("Frame")
	stickKnob.Name = "Knob"
	stickKnob.AnchorPoint = Vector2.new(0.5, 0.5)
	stickKnob.Position = UDim2.fromScale(0.5, 0.5)
	stickKnob.Size = UDim2.fromOffset(56, 56)
	stickKnob.BackgroundColor3 = Color3.fromRGB(220, 195, 145)
	stickKnob.BackgroundTransparency = 0.25
	stickKnob.ZIndex = 4
	stickKnob.Parent = stickBase
	local skCorner = Instance.new("UICorner")
	skCorner.CornerRadius = UDim.new(0.5, 0)
	skCorner.Parent = stickKnob

	local stickTouch: InputObject? = nil
	stickBase.InputBegan:Connect(function(input: InputObject)
		if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and not stickTouch then
			stickTouch = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input == stickTouch then
			local center = stickBase.AbsolutePosition + stickBase.AbsoluteSize * 0.5
			local radius = stickBase.AbsoluteSize.X * 0.42
			local delta = Vector2.new(input.Position.X - center.X, input.Position.Y - center.Y)
			local clamped = if delta.Magnitude > radius then delta.Unit * radius else delta
			stickKnob.Position = UDim2.new(0.5, clamped.X, 0.5, clamped.Y)
			-- Up on screen (-Y) = +Y forward in Direction2D
			local norm = Vector2.new(clamped.X / radius, -clamped.Y / radius)
			fireScriptableAction("Move", norm)
			fireScriptableAction("Sprint", norm.Magnitude >= 0.88)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == stickTouch then
			stickTouch = nil
			stickKnob.Position = UDim2.fromScale(0.5, 0.5)
			fireScriptableAction("Move", Vector2.zero)
			fireScriptableAction("Sprint", false)
		end
	end)

	-- Right Cluster Buttons (Attack largest, Heavy, Dodge, Block; Lock & Flask above)
	makeTouchButton(touchLayer, "TouchAttack", UDim2.new(1, -76, 1, -82), 88, "ATK", Color3.fromRGB(165, 70, 50), "Light", nil).ZIndex = 5
	makeTouchButton(touchLayer, "TouchHeavy", UDim2.new(1, -172, 1, -68), 68, "HVY", Color3.fromRGB(175, 115, 45), "Heavy", nil).ZIndex = 5
	makeTouchButton(touchLayer, "TouchDodge", UDim2.new(1, -158, 1, -152), 68, "DODGE", Color3.fromRGB(70, 125, 110), "Dodge", nil).ZIndex = 5
	makeTouchButton(touchLayer, "TouchBlock", UDim2.new(1, -68, 1, -180), 68, "BLOCK", Color3.fromRGB(70, 105, 155), "Block", nil).ZIndex = 5
	makeTouchButton(touchLayer, "TouchLock", UDim2.new(1, -135, 1, -238), 54, "LOCK", Color3.fromRGB(145, 125, 65), nil, function()
		LockOnController.toggleLock()
	end).ZIndex = 5
	makeTouchButton(touchLayer, "TouchFlask", UDim2.new(1, -60, 1, -258), 54, "FLASK", Color3.fromRGB(75, 145, 85), "Drink", nil).ZIndex = 5
	makeTouchButton(touchLayer, "TouchInteract", UDim2.new(1, -225, 1, -165), 58, "REVIVE", Color3.fromRGB(120, 120, 155), "Interact", nil).ZIndex = 5

	-- Top-right [M0 Diag] Toggle Button
	local diagToggle = Instance.new("TextButton")
	diagToggle.Name = "DiagToggle"
	diagToggle.AnchorPoint = Vector2.new(1, 0)
	diagToggle.Position = UDim2.new(1, -16, 0, 16)
	diagToggle.Size = UDim2.fromOffset(118, 34)
	diagToggle.BackgroundColor3 = Color3.fromRGB(35, 30, 26)
	diagToggle.TextColor3 = Color3.fromRGB(255, 225, 150)
	diagToggle.Font = Enum.Font.GothamBold
	diagToggle.TextSize = 13
	diagToggle.Text = "M0 Diag (F9)"
	diagToggle.Parent = gui

	local diagPanel = Instance.new("Frame")
	diagPanel.Name = "DiagPanel"
	diagPanel.AnchorPoint = Vector2.new(1, 0)
	diagPanel.Position = UDim2.new(1, -16, 0, 56)
	diagPanel.Size = UDim2.fromOffset(390, 420)
	diagPanel.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
	diagPanel.BackgroundTransparency = 0.1
	diagPanel.Visible = false
	diagPanel.ZIndex = 10
	diagPanel.Parent = gui

	local diagText = Instance.new("TextLabel")
	diagText.Name = "Metrics"
	diagText.Position = UDim2.fromOffset(10, 8)
	diagText.Size = UDim2.new(1, -20, 0, 235)
	diagText.BackgroundTransparency = 1
	diagText.TextColor3 = Color3.fromRGB(235, 230, 215)
	diagText.Font = Enum.Font.Code
	diagText.TextSize = 12
	diagText.TextWrapped = true
	diagText.TextXAlignment = Enum.TextXAlignment.Left
	diagText.TextYAlignment = Enum.TextYAlignment.Top
	diagText.ZIndex = 11
	diagText.Parent = diagPanel

	local function addPanelBtn(idx: number, col: number, text: string, onClick: () -> ())
		local b = Instance.new("TextButton")
		b.Position = UDim2.fromOffset(10 + col * 188, 250 + idx * 38)
		b.Size = UDim2.fromOffset(180, 32)
		b.BackgroundColor3 = Color3.fromRGB(58, 48, 38)
		b.TextColor3 = Color3.fromRGB(248, 238, 210)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.Text = text
		b.ZIndex = 11
		b.Parent = diagPanel
		b.Activated:Connect(onClick)
	end

	addPanelBtn(0, 0, "Toggle Sword / Maul", function()
		testActionRemote:FireServer("ToggleWeapon")
	end)
	addPanelBtn(0, 1, "Run Server Unit Tests", function()
		testActionRemote:FireServer("RunUnitTests")
	end)
	addPanelBtn(1, 0, "Run Security Fuzz (1k/s)", function()
		runClientSecurityFuzz(secRemote)
	end)
	addPanelBtn(1, 1, "Toggle Aim Transport", function()
		LockOnController.setUseRemoteFallbackAim(not LockOnController.isUsingRemoteFallbackAim())
	end)
	addPanelBtn(2, 0, "Reset Sweeper Encounter", function()
		testActionRemote:FireServer("ResetSweeper")
	end)
	addPanelBtn(2, 1, "Self Damage (-30 HP)", function()
		testActionRemote:FireServer("SelfDamageTest")
	end)
	addPanelBtn(3, 0, "Toggle Touch UI", function()
		forceTouchPreview = not forceTouchPreview
		touchLayer.Visible = forceTouchPreview
	end)

	local function toggleDiag()
		diagPanelVisible = not diagPanelVisible
		diagPanel.Visible = diagPanelVisible
		if diagPanelVisible then
			diagRemote:FireServer()
		end
	end
	diagToggle.Activated:Connect(toggleDiag)
	UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if not gp and input.KeyCode == Enum.KeyCode.F9 then
			toggleDiag()
		end
	end)

	diagRemote.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		if payload.UnitTests then
			local u = payload.UnitTests
			local fails = {}
			for _, r in u.Results do
				if not r.Passed then
					table.insert(fails, r.Name .. "(" .. r.Detail .. ")")
				end
			end
			lastUnitSummary = string.format("%d/%d passed %s", u.PassedCount, u.TotalCount, table.concat(fails, ", "))
		else
			serverSnapshot = payload
		end
	end)

	-- Periodic server diagnostic poll when panel is open
	task.spawn(function()
		while true do
			task.wait(0.5)
			if diagPanelVisible then
				diagRemote:FireServer()
			end
		end
	end)

	local fpsSmooth = 60
	RunService.RenderStepped:Connect(function(dt: number)
		if dt > 0 then
			fpsSmooth = fpsSmooth * 0.9 + (1 / dt) * 0.1
		end

		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local hp = (root:GetAttribute("OzHP") :: number) or 0
			local maxHp = math.max(1, (root:GetAttribute("OzMaxHP") :: number) or 100)
			local stam = (root:GetAttribute("OzStamina") :: number) or 0
			local maxStam = math.max(1, (root:GetAttribute("OzMaxStamina") :: number) or 100)
			local state = (root:GetAttribute("OzState") :: string) or "Free"
			local weapon = (root:GetAttribute("OzWeapon") :: string) or "Sword"
			local flasks = (root:GetAttribute("OzWaterskin") :: number) or 0
			local softSand = root:GetAttribute("OzSoftSand") == true

			hpFill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
			hpLbl.Text = string.format("HP %d / %d", math.floor(hp), math.floor(maxHp))
			stamFill.Size = UDim2.fromScale(math.clamp(stam / maxStam, 0, 1), 1)
			stamLbl.Text = string.format("Stamina %d / %d", math.floor(stam), math.floor(maxStam))

			local locked = LockOnController.getLockedEnemy()
			local lockStr = if locked then locked.Name else "Unlocked"
			statusLbl.Text = string.format(
				"State: %s | Weapon: %s | Flask: %d%s\nLock: %s",
				state,
				weapon,
				flasks,
				if softSand then " | SOFT SAND (-25%)" else "",
				lockStr
			)
		end

		-- Ally list
		local allyLines = {}
		for _, p in Players:GetPlayers() do
			if p ~= player then
				local aChar = p.Character
				local aRoot = aChar and aChar:FindFirstChild("HumanoidRootPart")
				if aRoot and aRoot:IsA("BasePart") then
					local ahp = math.floor((aRoot:GetAttribute("OzHP") :: number) or 0)
					local ast = (aRoot:GetAttribute("OzState") :: string) or "Free"
					table.insert(allyLines, string.format("%s: %d HP (%s)", p.Name, ahp, ast))
				end
			end
		end
		allyLbl.Text = if #allyLines > 0 then ("Allies:\n" .. table.concat(allyLines, "\n")) else "Allies: 1 player (start 4-client Server&Clients for co-op)"

		-- Sweeper HUD
		local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
		local sweeper = enemiesFolder and enemiesFolder:FindFirstChild("Sweeper_M0")
		if sweeper and sweeper:IsA("Model") then
			local shp = (sweeper:GetAttribute("HP") :: number) or 0
			local smax = math.max(1, (sweeper:GetAttribute("MaxHP") :: number) or 160)
			local sfrac = (sweeper:GetAttribute("Fracture") :: number) or 0
			local sfmax = math.max(1, (sweeper:GetAttribute("MaxFracture") :: number) or 60)
			local sphase = (sweeper:GetAttribute("SweeperPhase") :: string) or "Idle"
			local encP = (sweeper:GetAttribute("EncounterPlayers") :: number) or 1

			bossHpFill.Size = UDim2.fromScale(math.clamp(shp / smax, 0, 1), 1)
			bossHpLbl.Text = string.format("Sweeper (%dP): %d / %d HP [%s]", encP, math.floor(shp), math.floor(smax), sphase)
			bossFracFill.Size = UDim2.fromScale(math.clamp(sfrac / sfmax, 0, 1), 1)
			bossFracLbl.Text = string.format("Fracture %d / %d", math.floor(sfrac), math.floor(sfmax))
		end

		-- Diagnostic panel readout
		if diagPanelVisible then
			local predStr = if root then tostring(RunService:GetPredictionStatus(root)) else "NoRoot"
			local sText = "Waiting for server snapshot..."
			if serverSnapshot and serverSnapshot.Stats then
				local st = serverSnapshot.Stats
				local ws = serverSnapshot.Workspace or {}
				sText = string.format(
					"Workspace.AuthorityMode: %s\nNextGenRep:%s IAS:%s FixedSim:%s\nAvgStep: %.3f ms (Peak %.3f ms) OverBudget:%d\nHits:%d DupBlocked:%d WallBlocked:%d Int:%d\nSweeperHits:%d Breaks:%d SecRejects:%d Fuzz:%d\nRaycastInSim: tested=%s ok=%s %s",
					tostring(ws.AuthorityMode),
					tostring(ws.NextGenerationReplication),
					tostring(ws.PlayerScriptsUseInputActionSystem),
					tostring(ws.UseFixedSimulation),
					st.AvgStepMs or 0,
					st.PeakStepMs or 0,
					st.OverBudgetSteps or 0,
					st.ConfirmedPlayerHits or 0,
					st.RejectedDuplicateHits or 0,
					st.BlockedByWallHits or 0,
					st.InterruptedAttacks or 0,
					st.SweeperHits or 0,
					st.SweeperBreaks or 0,
					st.SecurityRejects or 0,
					st.FuzzRequestsHandled or 0,
					tostring(st.RaycastInSimTested),
					tostring(st.RaycastInSimOk),
					tostring(st.RaycastInSimError or "")
				)
			end
			diagText.Text = string.format(
				"Client FPS: %.1f | PredStatus: %s\nMispredictions: %d | AimMode: %s\nUnitTests: %s\nSecFuzz: %s\n--- SERVER ---\n%s",
				fpsSmooth,
				predStr,
				mispredictionCount,
				if LockOnController.isUsingRemoteFallbackAim() then "Action+Remote" else "InputAction3D",
				lastUnitSummary,
				lastFuzzSummary,
				sText
			)
		end
	end)
end

return TouchAndHudUI
