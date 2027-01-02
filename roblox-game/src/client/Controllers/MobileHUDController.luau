--!strict
-- Touch HUD. Movement uses Roblox's DynamicThumbstick and swipe-to-look; these are the buttons.
-- Small screens fold travel and account actions into one drawer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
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

local G = require(script.Parent.UI.Gilt)
local Map = require(script.Parent.UI.WorldMapController)
local Compass = require(script.Parent.UI.CompassController)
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
	b.TextSize = if round then 11 else 13
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(244, 226, 190)
	b.BackgroundColor3 = IDLE
	b.BackgroundTransparency = if round then .41 else .16
	b.AutoButtonColor = false
	b.Parent = parent
	if not round then G.button(b,10) return b end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = if round then UDim.new(1, 0) else UDim.new(0, 8)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Color3.fromRGB(168, 138, 84)
	stroke.Thickness = 1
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
		G.drawer=""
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
		G.fit(b,12,9)
		if spot.id=="Attack" or spot.id=="Examine" then
			b.BackgroundColor3 = Color3.fromRGB(117,70,27)
			b.BackgroundTransparency = .19
		end
		b.Visible = not spot.combat and spot.id ~= "Examine"
		buttons[spot.id] = b
		bind(b, actions(spot.id))
	end

	local function resize()
		scale.Scale = Layout.scale(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
	end
	resize()
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	return cluster
end

local function update()
	local l = CharacterController.get()
	local class = l and l.character:GetAttribute("OZ_WeaponClass")
	local range = Config.shotRange(class,"Light1")
	local combat = l ~= nil and LockState.inCombatZone(l.root.Position,if range then 85 else nil)
	buttons.Attack.Text = if class=="Bow" then "SHOOT" elseif range then "BOLT" else "HIT"
	buttons.Heavy.Text = if class=="Bow" then "DRAW" elseif range then "CHARGE" else "HEAVY"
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

	gui.DisplayOrder = 3
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local parent = player:WaitForChild("PlayerGui")
	local cluster: Frame? = nil
	local function action(id:string, callback:()->()):TextButton
		local b = make(gui,id,UDim2.new(),UDim2.new(),false)
		b.Name = id
		G.fit(b,13,9)
		janitor:Add(b.Activated:Connect(function()
			buzz()
			G.drawer = ""
			callback()
		end))
		return b
	end
	local menu = make(gui,"MENU",UDim2.new(),UDim2.new(),false)
	local gear = action("GEAR",InventoryController.toggle)
	local book = action("JOURNAL",DiscoveryController.toggle)
	local party = action("PARTY",MenuController.toggleWorlds)
	local map = action("MAP",Map.toggle)
	local mark = action("MARK",Compass.mark)
	local function sync()
		local small = G.small(gui)
		local kb = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		local function caption(b:TextButton, key:string)
			b.Text = b.Name .. (if kb and not small then " ["..key.."]" else "")
		end
		caption(book,"J") caption(gear,"I") caption(party,"M") caption(map,"N")
		G.nav(gui,menu,2,0)
		G.nav(gui,gear,2,if small then 1 else 0)
		G.nav(gui,book,0,1)
		G.nav(gui,map,1,1)
		local short = small and gui.AbsoluteSize.Y < 315
		G.nav(gui,party,if short then 3 else 2,if small and not short then 2 else 1)
		G.nav(gui,mark,if short then 4 else 1,if short then 1 else 2)
		menu.Visible = small
		if G.touch() and not cluster then cluster=buildTouch(gui) end
		if not small and G.drawer=="Menu" then G.drawer="" end
	end
	janitor:Add(menu.Activated:Connect(function()
		G.drawer = if G.drawer=="Menu" then "" else "Menu"
	end))
	sync()
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync))
	janitor:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(sync))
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
		local playing = player:GetAttribute("OZ_SlotEpoch") ~= nil and not player:GetAttribute("OZ_Cinematic") and not G.blocked(parent)
		if not playing then G.drawer = "" end
		local small = G.small(gui)
		local expanded = playing and (not small or G.drawer=="Menu")
		local public = not player:GetAttribute("OZ_Encounter")
		gear.Visible,book.Visible,party.Visible = expanded,expanded,expanded
		map.Visible,mark.Visible = expanded and public,expanded and small and public
		menu.Visible = playing and small
		menu.Text = if G.drawer=="Menu" then "CLOSE" else "MENU"
		if cluster then
			local show = playing and G.touch()
			if cluster.Visible and not show then
				for key,up in held do held[key]=nil up() end
				if sprinting then setSprint(false) end
			end
			cluster.Visible = show
			if show then update() end
		end
	end))
end

function MobileHUDController.Destroy()
	janitor:Cleanup()
end

return MobileHUDController
