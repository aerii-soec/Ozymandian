--!strict
-- Two-sided item card. The front shows numbers and affinities; "Switch View" turns it over to the history.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local ContextActions = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local ItemDatabase = require(Shared.Data.ItemDatabase)
local Skills=require(Shared.Data.Skills)
local Mastery=require(Shared.Stats.Mastery)
local Lore = require(Shared.Data.ItemLoreDatabase)
local Formulas = require(Shared.Stats.Formulas)
local Types = require(Shared.Types.GameTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local StoryKit = require(script.Parent.StoryKit)
local ProfileController = require(script.Parent.Parent.ProfileController)
local SoundController = require(script.Parent.Parent.SoundController)

local WIDTH, HEIGHT = 440, 430
local REASONS: { [string]: string } = {
	NotResting = "You must be resting at a monolith to transpose.",
	InCombat = "Not while fighting.",
	NotUsable = "Nothing happens.",
	RateLimited = "Slow down.",
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local actions = Janitor.new()
local gui: ScreenGui
local card: Frame
local heading: TextLabel
local subheading: TextLabel
local body: TextLabel
local scroll: ScrollingFrame
local footer: Frame
local status: TextLabel
local switchButton: TextButton
local closeButton: TextButton
local selected: string? = nil -- inventory uid
local side = "Stats" -- Stats | Lore
local busy = false
local confirm: Frame
local warning: TextLabel
local keep: TextButton
local sacrifice: TextButton
local pending: { uid: string, option: string }? = nil

local function cancel()
	if pending and (GuiService.SelectedObject == keep or GuiService.SelectedObject == sacrifice) then
		GuiService.SelectedObject = closeButton
	end
	pending = nil
	confirm.Visible = false
	footer.Visible = true
	scroll.Visible = true
	switchButton.Visible = true
end

local ItemInspectUI = {}

function ItemInspectUI.isOpen(): boolean
	return selected ~= nil
end

function ItemInspectUI.view(): string
	return side
end

-- The front of the card, as text.
function ItemInspectUI.statsText(item: Types.ItemDefinition, data: Types.ProfileData): string
	local entry = Lore.forItem(item.id)
	local lines = { entry and entry.summary or item.description, "" }
	local weapon = item.weapon
	if weapon then
		table.insert(lines, `Attack {weapon.base}   Speed x{weapon.speed}   {weapon.class}`)
		table.insert(lines, `Scaling: STR {math.floor(weapon.strength * 1000 + 0.5) / 10}%/pt   DEX {math.floor(weapon.dexterity * 1000 + 0.5) / 10}%/pt`)
		table.insert(lines, `Basic art: {weapon.artName}`)
		local rank=data.Mastery[weapon.class].rank
		local rate=Formulas.derive(data).manaRate
		for i=1,4 do
			local s=Skills.get(weapon.class,item.id,i)
			if not s then continue end
			local need=if i==4 then ` + {Mastery.Discovery[item.id]} or upgrade` else ""
			local state=if Mastery.allowed(data,item.id,i) then "Ready" elseif rank<i*10 then "Locked" else "Check gear"
			table.insert(lines,`\n{i}. {s.name} / {state} / Rank {i*10}{need}\n{s.stamina} STA  {math.round(s.mana*rate)} MP  {s.cooldown}s  {s.description}`)
		end
	end
	if item.defense or item.resistance or item.poise then
		table.insert(lines, `Defence {item.defense or 0}   Poise {item.poise or 0}   Resistance {item.resistance or 0}`)
	end
	local effects = item.effects
	if effects then
		local list = {}
		if effects.maxHealth then
			table.insert(list, `+{effects.maxHealth} health`)
		end
		if effects.maxStamina then
			table.insert(list, `+{effects.maxStamina} stamina`)
		end
		if effects.capacity then
			table.insert(list, `+{effects.capacity} equip load`)
		end
		if effects.essence then
			table.insert(list, `+{math.floor(effects.essence * 100 + 0.5)}% essence`)
		end
		table.insert(lines, `Effect: {table.concat(list, ", ")}`)
	end
	table.insert(lines, `Weight {item.weight}`)
	local need = item.requirements
	if need then
		local met = Formulas.meets(Formulas.offsets(data), item)
		table.insert(lines, `Requires STR {need.Strength or 0}  DEX {need.Dexterity or 0}  INT {need.Intelligence or 0}  ({if met then "met" else "NOT MET"})`)
	else
		table.insert(lines, "Requires nothing")
	end
	if entry then
		table.insert(lines, `Affinity: {entry.affinities}`)
	end
	return table.concat(lines, "\n")
end

local function find(data: Types.ProfileData, uid: string): Types.ItemDefinition?
	for _, slot in data.Inventory do
		if slot.uid == uid then
			return ItemDatabase.get(slot.itemId)
		end
	end
	return nil
end

function ItemInspectUI.close()
	cancel()
	selected = nil
	gui.Enabled = false
	actions:Cleanup()
end

local function request(action: string, uid: string, option: string?)
	if busy then
		return
	end
	busy = true
	status.Text = ""
	janitor:Add(task.spawn(function()
		local result = Bridge.storyAction(action, uid, option)
		busy = false
		if result.ok then
			SoundController.play("Chime")
		else
			status.Text = REASONS[result.error or ""] or "That did not work."
		end
	end), nil, "request")
end

local function render()
	local snapshot = ProfileController.get()
	local uid = selected
	local item = snapshot and uid and find(snapshot.data, uid)
	if not snapshot or not uid or not item then
		ItemInspectUI.close() -- used up, transposed or stored
		return
	end
	local entry = Lore.forItem(item.id)
	heading.Text = item.name
	subheading.Text = if side == "Lore" and entry then `{entry.era}  ·  {entry.name}` else item.category
	switchButton.Text = if side == "Stats" then "Switch View: History" else "Switch View: Stats"
	body.Text = if side == "Stats" then ItemInspectUI.statsText(item, snapshot.data)
		else (entry and entry.lore or "No one remembers this.")
	body.Font = if side == "Lore" then Enum.Font.Fondamento else Enum.Font.Antique

	actions:Cleanup()
	local buttons: { { text: string, action: string, option: string?, reward: string? } } = {}
	if item.use then
		table.insert(buttons, { text = "Use", action = "UseItem" })
	end
	if entry and entry.transpose and item.category == "Remembrance" then
		for _, option in entry.transpose do
			table.insert(buttons, { text = `Transpose: {option.label}`, action = "Transpose", option = option.id, reward = option.label })
		end
	end
	for i, spec in buttons do
		local button = actions:Add(StoryKit.button(footer, spec.text, UDim2.new(1 / #buttons, -6, 1, 0),
			UDim2.fromScale((i - 1) / #buttons, 0), 15))
		actions:Add(button.Activated:Connect(function()
			if busy or pending then
				return
			end
			if spec.action == "Transpose" and spec.option then
				if not player:GetAttribute("OZ_Resting") then
					status.Text = REASONS.NotResting
					return
				end
				status.Text = ""
				pending = { uid = uid, option = spec.option }
				warning.Text = `Trade this memory for {spec.reward}?\n\nThis consumes it permanently. This memory cannot be reclaimed here.`
				scroll.Visible = false
				footer.Visible = false
				switchButton.Visible = false
				confirm.Visible = true
				if Input.PreferredInput == Enum.PreferredInput.Gamepad then
					GuiService.SelectedObject = keep
				end
				return
			end
			request(spec.action, uid, spec.option)
		end))
	end
end

function ItemInspectUI.open(uid: string)
	cancel()
	selected, side = uid, "Stats"
	status.Text = ""
	card.Size = UDim2.new(0.94, 0, 0.94, 0)
	gui.Enabled = true
	render()
end

-- Turns the card over.
function ItemInspectUI.switchView()
	if not selected then
		return
	end
	local half = TweenInfo.new(0.16, Enum.EasingStyle.Sine)
	local shrink = TweenService:Create(card, half, { Size = UDim2.new(0, 0, 0.94, 0) })
	shrink.Completed:Once(function()
		side = if side == "Stats" then "Lore" else "Stats"
		scroll.CanvasPosition = Vector2.new(0, 0)
		render()
		TweenService:Create(card, half, { Size = UDim2.new(0.94, 0, 0.94, 0) }):Play()
	end)
	SoundController.play("Journal")
	shrink:Play()
end

function ItemInspectUI.Init()
	gui = janitor:Add(StoryKit.screen("OzInspect", 11))
	gui:SetAttribute("OZ_Story", true)
	local G = require(script.Parent.Gilt)
	G.scrim(gui)
	card = StoryKit.frame(gui, UDim2.new(0, WIDTH, 0.86, 0), UDim2.fromScale(0.5, 0.5), StoryKit.PANEL, 0.04)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.ClipsDescendants = true
	card.Active = true
	StoryKit.stroke(card)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(WIDTH, HEIGHT)
	limit.Parent = card
	heading = StoryKit.text(card, UDim2.new(1, -60, 0, 48), UDim2.fromOffset(14, 8), 22)
	heading.TextColor3 = StoryKit.GOLD
	G.fit(heading,22)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	subheading = StoryKit.text(card, UDim2.new(1, -28, 0, 18), UDim2.fromOffset(14, 58), 14)
	subheading.TextColor3 = StoryKit.FADED
	G.fit(subheading,14)
	subheading.TextXAlignment = Enum.TextXAlignment.Left
	scroll = StoryKit.scroll(card, UDim2.new(1, -24, 1, -196), UDim2.fromOffset(12, 82))
	body = StoryKit.text(scroll, UDim2.new(1, -10, 0, 0), UDim2.new(), 17)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	footer = StoryKit.frame(card, UDim2.new(1, -24, 0, 38), UDim2.new(0, 12, 1, -108), StoryKit.PANEL, 1)
	switchButton = StoryKit.button(card, "Switch View", UDim2.new(1, -24, 0, 36), UDim2.new(0, 12, 1, -64))
	status = StoryKit.text(card, UDim2.new(1, -24, 0, 20), UDim2.new(0, 12, 1, -24), 14)
	status.TextColor3 = StoryKit.WARNING
	closeButton = StoryKit.button(card, "×", UDim2.fromOffset(44, 44), UDim2.new(1, -50, 0, 4), 16)
	confirm = StoryKit.frame(card, UDim2.new(1, -24, 1, -106), UDim2.fromOffset(12, 78), StoryKit.PANEL)
	confirm.Visible = false
	warning = StoryKit.text(confirm, UDim2.new(1, -10, 1, -54), UDim2.fromOffset(5, 0), 18)
	warning.TextScaled = true
	warning.TextColor3 = StoryKit.GOLD
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 19
	cap.Parent = warning
	keep = StoryKit.button(confirm, "Keep", UDim2.new(0.48, 0, 0, 42), UDim2.new(0, 0, 1, -48))
	sacrifice = StoryKit.button(confirm, "Sacrifice", UDim2.new(0.48, 0, 0, 42), UDim2.new(0.52, 0, 1, -48))
	sacrifice.TextColor3 = StoryKit.WARNING
	gui.Parent = player:WaitForChild("PlayerGui")
	janitor:Add(actions)
end

function ItemInspectUI.Start()
	janitor:Add(keep.Activated:Connect(cancel))
	ContextActions:BindActionAtPriority("OzInspectBack", function(_, state)
		if not selected then
			return Enum.ContextActionResult.Pass
		end
		if state == Enum.UserInputState.Begin then
			if pending then
				cancel()
			else
				ItemInspectUI.close()
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	janitor:Add(function()
		ContextActions:UnbindAction("OzInspectBack")
	end)
	janitor:Add(sacrifice.Activated:Connect(function()
		local trade = pending
		cancel()
		if trade and trade.uid == selected and player:GetAttribute("OZ_Resting") then
			request("Transpose", trade.uid, trade.option)
		end
	end))
	janitor:Add(player:GetAttributeChangedSignal("OZ_Resting"):Connect(cancel))
	janitor:Add(switchButton.Activated:Connect(ItemInspectUI.switchView))
	janitor:Add(closeButton.Activated:Connect(ItemInspectUI.close))
	janitor:Add(ProfileController.onChanged(function()
		if selected then
			render()
		end
	end))
	janitor:Add(player.CharacterAdded:Connect(ItemInspectUI.close))
end

function ItemInspectUI.Destroy()
	ItemInspectUI.close()
	janitor:Cleanup()
end

return ItemInspectUI
