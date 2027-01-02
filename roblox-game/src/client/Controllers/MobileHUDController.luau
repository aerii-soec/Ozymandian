--!strict
-- Touch HUD. Movement uses Roblox's DynamicThumbstick and swipe-to-look; these are the buttons.
-- The JOURNAL button is shown on every device.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Layout = require(Shared.UI.TouchLayout)
local SM = require(Shared.Combat.CharacterStateMachine)
local Janitor = require(Shared.Util.Janitor)
local CharacterController = require(script.Parent.CharacterController)
local LockOnController = require(script.Parent.LockOnController)
local DiscoveryController = require(script.Parent.DiscoveryController)
local InventoryController = require(script.Parent.InventoryController)
local LockState = require(script.Parent.LockState)
local InteractionController = require(script.Parent.InteractionController)
local MenuController = require(script.Parent.UI.MenuController)

local SHORT_ACTIONS: { [string]: string } = {
	["Gather at fog"] = "READY",
	["Raise gate"] = "OPEN",
	["Recover relic"] = "LOOT",
}
local IDLE = Color3.fromRGB(40, 32, 22)
local ACTIVE = Color3.fromRGB(150, 104, 40)

-- press/release intents for the combat buttons
local COMBAT: { [string]: { down: SM.Intent, up: SM.Intent? } } = {
	Attack = { down = "Light" },
	Block = { down = "BlockStart", up = "BlockEnd" },
	Heavy = { down = "HeavyStart", up = "HeavyRelease" },
	Roll = { down = "Dodge" },
	Slide = { down = "Slide" },
	Art = { down = "Art" },
	Vial = { down = "Heal" },
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local buttons: { [string]: TextButton } = {}
local held: { [InputObject]: () -> () } = {}
local sprinting = false
local haptic: Instance? = nil

local MobileHUDController = {}

local function buzz()
	local effect = haptic
	if effect then
		pcall(function()
			(effect :: any):Play()
		end)
	end
end

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function make(parent: Instance, text: string, size: UDim2, position: UDim2, round: boolean): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Size = size
	b.Position = position
	b.Text = text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(244, 226, 190)
	b.BackgroundColor3 = IDLE
	b.BackgroundTransparency = 0.25
	b.AutoButtonColor = false
	b.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if round then UDim.new(1, 0) else UDim.new(0, 8)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(168, 138, 84)
	stroke.Thickness = 1.5
	stroke.Parent = b
	return b
end

-- `down` may return a function to run when that same finger lifts, even if it slid off the button.
local function bind(b: TextButton, down: () -> (() -> ())?)
	janitor:Add(b.InputBegan:Connect(function(input)
		if not isPress(input) or input.UserInputState ~= Enum.UserInputState.Begin then
			return
		end
		buzz()
		local up = down()
		if up then
			held[input] = up
		end
	end))
end

local function setSprint(on: boolean)
	sprinting = on
	CharacterController.send(if on then "SprintStart" else "SprintEnd")
	if buttons.Sprint then
		buttons.Sprint.BackgroundColor3 = if on then ACTIVE else IDLE
	end
end

local function actions(id: string): () -> (() -> ())?
	return function()
		local combat = COMBAT[id]
		if combat then
			CharacterController.send(combat.down)
			local up: SM.Intent? = combat.up
			if up then
				return function()
					CharacterController.send(up :: SM.Intent)
				end
			end
		elseif id == "Sprint" then
			setSprint(not sprinting)
		elseif id == "Lock" then
			LockOnController.toggle()
		elseif id == "Jump" then
			local l = CharacterController.get()
			if l then
				l.humanoid.Jump = true
			end
		elseif id == "Examine" then
			InteractionController.beginHold()
			return InteractionController.endHold
		elseif id == "Worlds" then
			MenuController.toggleWorlds()
		end
		return nil
	end
end

local function buildTouch(gui: ScreenGui): Frame
	-- zero-sized anchor in the bottom-right corner; its UIScale sizes the whole cluster
	local cluster = Instance.new("Frame")
	cluster.Position = UDim2.fromScale(1, 1)
	cluster.Size = UDim2.new()
	cluster.BackgroundTransparency = 1
	cluster.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = cluster

	for _, spot in Layout.Spots do
		local b = make(cluster, spot.label, UDim2.fromOffset(spot.size, spot.size), UDim2.fromOffset(spot.x, spot.y), true)
		b.Name = spot.id
		b.Visible = not spot.combat and spot.id ~= "Examine"
		buttons[spot.id] = b
		bind(b, actions(spot.id))
	end

	local function resize()
		local camera = workspace.CurrentCamera
		if camera then
			scale.Scale = Layout.scale(camera.ViewportSize.X, camera.ViewportSize.Y)
		end
	end
	resize()
	local camera = workspace.CurrentCamera
	if camera then
		janitor:Add(camera:GetPropertyChangedSignal("ViewportSize"):Connect(resize))
	end
	return cluster
end

local function update()
	local l = CharacterController.get()
	local combat = l ~= nil and LockState.inCombatZone(l.root.Position)
	for _, spot in Layout.Spots do
		local b = buttons[spot.id]
		if spot.combat then
			b.Visible = combat
		end
	end
	buttons.Jump.Visible = true
	buttons.Roll.Visible = true
	buttons.Roll.Text = if l and l.humanoid.FloorMaterial == Enum.Material.Air
		and player:GetAttribute("OZ_Unlock_airDash") then "DASH" else "ROLL"
	local verb = InteractionController.current()
	buttons.Examine.Visible = verb ~= nil
	buttons.Examine.Text = if verb then SHORT_ACTIONS[verb] or string.upper(verb) else ""
	buttons.Lock.BackgroundColor3 = if LockOnController.isLocked() then ACTIVE else IDLE

	-- we draw our own jump button, so hide the built-in one
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local touchGui = playerGui and playerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	if jump and jump:IsA("GuiObject") then
		jump.Visible = false
	end
end

function MobileHUDController.Init() end

function MobileHUDController.Start()
	local gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzTouch"
	gui.ResetOnSpawn = false
	-- keeps everything clear of notches, home indicators and the Roblox top bar
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")

	local touch = UserInputService.TouchEnabled
	local book = make(gui, if touch then "JOURNAL" else "JOURNAL [J]", UDim2.fromOffset(104, 40), UDim2.new(1, -62, 0, 60), false)
	janitor:Add(book.Activated:Connect(function()
		buzz()
		DiscoveryController.toggle()
	end))

	local gear = make(gui, if touch then "GEAR" else "GEAR [I]", UDim2.fromOffset(104, 40), UDim2.new(1, -174, 0, 60), false)
	janitor:Add(gear.Activated:Connect(function()
		buzz()
		InventoryController.toggle()
	end))

	local cluster:Frame?=nil
	local function sync()
		local active=UserInputService.TouchEnabled
		book.Text=if active then "JOURNAL" else "JOURNAL [J]"
		gear.Text=if active then "GEAR" else "GEAR [I]"
		book.Size=UDim2.fromOffset(if active then 76 else 104,40)
		gear.Size=UDim2.fromOffset(if active then 60 else 104,40)
		book.Position=if active then UDim2.fromOffset(112,66) else UDim2.new(1,-62,0,82)
		gear.Position=if active then UDim2.fromOffset(38,66) else UDim2.new(1,-174,0,82)
		if active and not cluster then cluster=buildTouch(gui) end
		if cluster then cluster.Visible=active end
	end
	sync()
	janitor:Add(UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(sync))
	pcall(function()
		local effect = Instance.new("HapticEffect")
		effect.Type = Enum.HapticEffectType.UIClick
		effect.Parent = workspace
		haptic = janitor:Add(effect)
	end)
	janitor:Add(UserInputService.InputEnded:Connect(function(input)
		local up = held[input]
		if up then
			held[input] = nil
			up()
		end
	end))
	janitor:Add(player.CharacterAdded:Connect(function()
		sprinting = false
		if buttons.Sprint then buttons.Sprint.BackgroundColor3 = IDLE end
	end))
	janitor:Add(RunService.Heartbeat:Connect(function()
		if cluster and cluster.Visible then update() end
	end))
end

function MobileHUDController.Destroy()
	janitor:Cleanup()
end

return MobileHUDController
