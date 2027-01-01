--!strict
-- Gear panel (I / DPad Right / GEAR button): equip load, attributes and equipment. The server applies changes.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local ItemDatabase = require(Shared.Data.ItemDatabase)
local Types = require(Shared.Types.GameTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Formulas = require(Shared.Stats.Formulas)
local Janitor = require(Shared.Util.Janitor)
local ProfileController = require(script.Parent.ProfileController)
local SoundController = require(script.Parent.SoundController)
local ItemInspectUI = require(script.Parent.UI.ItemInspectUI)

local ACTION = "OzGear"
local PANEL = Color3.fromRGB(20, 16, 12)
local ROW = Color3.fromRGB(38, 31, 23)
local WORN = Color3.fromRGB(92, 68, 34)
local TRIM = Color3.fromRGB(168, 138, 84)
local PARCHMENT = Color3.fromRGB(236, 220, 186)

local REASONS: { [string]: string } = {
	InCombat = "You cannot change gear while fighting.",
	Dead = "Not now.",
	Required = "You cannot go unarmed.", AlreadyEquipped = "Already worn.",
	RateLimited = "Slow down.",
}

local TIER_COLORS: { [string]: Color3 } = {
	Light = Color3.fromRGB(150, 210, 140), Medium = Color3.fromRGB(236, 220, 186),
	Heavy = Color3.fromRGB(232, 170, 90), Overloaded = Color3.fromRGB(224, 90, 70),
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local rows = Janitor.new()
local gui: ScreenGui
local summary: TextLabel
local load: TextLabel
local status: TextLabel
local list: ScrollingFrame
local busy = false

local InventoryController = {}

local function label(parent: Instance, position: UDim2, size: UDim2, textSize: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = position
	l.Size = size
	l.Font = Enum.Font.Antique
	l.TextSize = textSize
	l.TextColor3 = PARCHMENT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = ""
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, position: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Position = position
	b.Size = size
	b.BackgroundColor3 = PANEL
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = PARCHMENT
	b.Text = text
	b.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = TRIM
	stroke.Parent = b
	return b
end

local function request(action: () -> Types.RequestResult)
	if busy then
		return
	end
	busy = true
	status.Text = ""
	janitor:Add(task.spawn(function()
		local result = action()
		busy = false
		if result.ok then
			SoundController.play("Journal")
		else
			status.Text = REASONS[result.error or ""] or "That did not work."
		end
	end), nil, "request")
end

local function render(snapshot: Types.ProfileSnapshot)
	if not gui.Enabled then
		return
	end
	local data, derived = snapshot.data, snapshot.derived
	local s = Formulas.offsets(data)
	local a = Formulas.attribute
	summary.Text = `Level {data.Level}   Essence {data.Essence}   Defense {math.floor(derived.defense)}   Poise {derived.maxPoise}\nVIG {a(s.Vigor)}  END {a(s.Endurance)}  STR {a(s.Strength)}  DEX {a(s.Dexterity)}  CRT {a(s.Critical)}  INT {a(s.Intelligence)}  RES {a(s.Resonance)}`
	load.Text = `Equip load {derived.equipWeight} / {math.floor(derived.equipCapacity)}  -  {string.upper(derived.tier)}`
	load.TextColor3 = TIER_COLORS[derived.tier]

	rows:Cleanup()
	local equipment = data.Equipment :: { [string]: string? }
	for index, slot in data.Inventory do
		local item = ItemDatabase.get(slot.itemId)
		if not item then
			continue
		end
		local slotName = item.slot
		local worn = false
		for name, uid in equipment do
			if uid == slot.uid then
				slotName, worn = name :: any, true
			end
		end
		local row = rows:Add(Instance.new("Frame"))
		row.Name = slot.itemId
		row.LayoutOrder = index
		row.Size = UDim2.new(1, -8, 0, 52)
		row.BackgroundColor3 = if worn then WORN else ROW
		row.BorderSizePixel = 0
		label(row, UDim2.fromOffset(10, 4), UDim2.new(1, -204, 0, 20), 18).Text = `{item.name}   ({item.weight} wt)`
		local detail = label(row, UDim2.fromOffset(10, 24), UDim2.new(1, -204, 0, 26), 13)
		detail.TextTransparency = 0.3
		detail.Text = item.description
		local need = item.requirements
		if need then
			local met = Formulas.meets(s, item)
			detail.Text = `Needs STR {need.Strength or 0} DEX {need.Dexterity or 0} INT {need.Intelligence or 0}{if met then "" else " (unmet: slow, 80% weaker)"}. {item.description}`
			detail.TextColor3 = if met then PARCHMENT else TIER_COLORS.Overloaded
		end

		local inspect = button(row, "INSPECT", UDim2.new(1, -188, 0.5, -17), UDim2.fromOffset(84, 34))
		rows:Add(inspect.Activated:Connect(function()
			ItemInspectUI.open(slot.uid)
		end))

		if slotName and not (worn and (ItemDatabase.Required :: any)[slotName]) then
			local b = button(row, if worn then "REMOVE" else "EQUIP", UDim2.new(1, -94, 0.5, -17), UDim2.fromOffset(84, 34))
			rows:Add(b.Activated:Connect(function()
				request(function()
					return if worn then Bridge.unequip(slotName :: Types.EquipmentSlotName) else Bridge.equip(slot.uid)
				end)
			end))
		end
		row.Parent = list
	end
end

local function setOpen(open: boolean)
	if not open then
		ItemInspectUI.close()
	end
	gui.Enabled = open
	status.Text = ""
	local snapshot = ProfileController.get()
	if open and snapshot then
		render(snapshot)
	end
end

function InventoryController.toggle()
	if game:GetService("Players").LocalPlayer:GetAttribute("OZ_SlotEpoch") then setOpen(not gui.Enabled) end
end

function InventoryController.Init()
	gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzGear"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(0.92, 0, 0.86, 0)
	panel.BackgroundColor3 = PANEL
	panel.BackgroundTransparency = 0.08
	panel.Active = true -- clicks on the panel are not attacks
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(520, 460)
	limit.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = TRIM
	stroke.Parent = panel

	label(panel, UDim2.fromOffset(16, 10), UDim2.new(1, -70, 0, 26), 24).Text = "GEAR"
	summary = label(panel, UDim2.fromOffset(16, 40), UDim2.new(1, -32, 0, 38), 15)
	load = label(panel, UDim2.fromOffset(16, 82), UDim2.new(1, -32, 0, 22), 18)
	status = label(panel, UDim2.new(0, 16, 1, -26), UDim2.new(1, -32, 0, 20), 15)
	status.TextColor3 = TIER_COLORS.Heavy

	list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(12, 112)
	list.Size = UDim2.new(1, -24, 1, -142)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local close = button(panel, "X", UDim2.new(1, -44, 0, 8), UDim2.fromOffset(34, 30))
	janitor:Add(close.Activated:Connect(function()
		setOpen(false)
	end))
	janitor:Add(rows)
	gui.Parent = player:WaitForChild("PlayerGui")
end

function InventoryController.Start()
	janitor:Add(ProfileController.onChanged(render))
	janitor:Add(game:GetService("Players").LocalPlayer.CharacterRemoving:Connect(function() setOpen(false) end))
	ContextActionService:BindAction(ACTION, function(_, state)
		if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		InventoryController.toggle()
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.I, Enum.KeyCode.DPadRight)
	janitor:Add(function()
		ContextActionService:UnbindAction(ACTION)
	end)
end

function InventoryController.Destroy()
	janitor:Cleanup()
end

return InventoryController
