--!strict
-- The two menus: at a monolith (level up, storage, travel) and "worlds" (M) for summons and invasions.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local Formulas = require(Shared.Stats.Formulas)
local ItemDatabase = require(Shared.Data.ItemDatabase)
local Types = require(Shared.Types.GameTypes)
local SoundController = require(script.Parent.Parent.SoundController)

local ACTION = "OzWorlds"
local PANEL = Color3.fromRGB(20, 16, 12)
local ROW = Color3.fromRGB(38, 31, 23)
local TRIM = Color3.fromRGB(168, 138, 84)
local PARCHMENT = Color3.fromRGB(236, 220, 186)
local Classes = require(Shared.Data.ClassDatabase)
local Mastery = require(Shared.Stats.Mastery)
local Select = require(script.Parent.CharacterSelect)
local Gui = game:GetService("GuiService")
local STATS = Classes.Stats
local chosen: string? = nil
local EFFECT: { [string]: string } = {
	Critical = "crit chance and power", Intelligence = "mana and magic", Vigor = "health", Endurance = "stamina, equip load", Strength = "weapon scaling",
	Dexterity = "weapon scaling", Resonance = "essence found",
}
local REASONS: { [string]: string } = {
	NotEnoughEssence = "Not enough essence.", NotResting = "You must be resting.", Equipped = "Unequip it first.",
	NoWorlds = "No worlds can be invaded right now.", Unavailable = "Not now.", NotJoined = "You are alone already.",
	LevelCap = "Level limit reached.", NoPoints = "No invested points.", InCombat = "Leave combat first.", StaleCharacter = "Profile changed. Try again.",
	Maxed = "That attribute can grow no further.", Undiscovered = "Kindle it first.", RateLimited = "Slow down.",
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local rows = Janitor.new()
local gui: ScreenGui
local heading: TextLabel
local summary: TextLabel
local status: TextLabel
local list: ScrollingFrame

local mode = "Closed" -- Closed | Level | Storage | Travel | Worlds
local monolith: Bridge.WorldPayload? = nil
local session: Bridge.WorldPayload? = nil
local snapshot: Types.ProfileSnapshot? = nil
local busy = false

local MenuController = {}
local render: () -> ()

function MenuController.mode(): string
	return mode
end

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

local function button(parent: Instance, caption: string, position: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Position = position
	b.Size = size
	b.BackgroundColor3 = PANEL
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = PARCHMENT
	b.Text = caption
	b.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = TRIM
	stroke.Parent = b
	return b
end

local function request(name: string, payload: any)
	if busy then
		return
	end
	busy = true
	status.Text = ""
	janitor:Add(task.spawn(function()
		local result = Bridge.call(name, payload)
		busy = false
		if result.ok then
			if name == "Roster" then
				mode, monolith, snapshot = "Closed", nil, nil
				gui.Enabled = false
				Select.open(result)
			end
			SoundController.play("Journal")
		else
			status.Text = REASONS[result.error or ""] or "That did not work."
		end
		render()
	end), nil, "request")
end

local function row(order: number, caption: string, action: string?, activate: (() -> ())?)
	local f = rows:Add(Instance.new("Frame"))
	f.Name = action or "Info"
	f.LayoutOrder = order
	f.Size = UDim2.new(1, -8, 0, 62)
	f.BackgroundColor3 = ROW
	f.BorderSizePixel = 0
	label(f, UDim2.fromOffset(10, 0), UDim2.new(1, if action then -120 else -20, 1, 0), 15).Text = caption
	if action and activate then
		local b = button(f, action, UDim2.new(1, -104, 0.5, -24), UDim2.fromOffset(96, 48))
		rows:Add(b.Activated:Connect(function()
			activate()
		end))
	end
	f.Parent = list
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad and not Gui.SelectedObject and action then
		Gui.SelectedObject = f:FindFirstChildOfClass("TextButton")
	end
end

local function nameOf(itemId: string): string
	local item = ItemDatabase.get(itemId)
	return if item then item.name else itemId
end

function render()
	if Gui.SelectedObject and Gui.SelectedObject:IsDescendantOf(list) then Gui.SelectedObject = nil end
	rows:Cleanup()
	gui.Enabled = mode ~= "Closed"
	if mode == "Closed" then
		return
	end
	local data = snapshot and snapshot.data
	local atMonolith = mode ~= "Worlds"
	heading.Text = if atMonolith then string.upper((monolith and monolith.title) or "Monolith") else "WORLDS"
	summary.Text = if data then `Level {data.Level}   Essence {data.Essence}` else ""

	if mode == "Level" and data and snapshot then
		local revision = snapshot.revision
		local cost = if data.Unspent > 0 then 0 else Formulas.levelCost(data.Level)
		local capped = data.Level >= Classes.Limit and data.Unspent == 0
		summary.Text ..= if data.Unspent > 0 then `   {data.Unspent} free points` elseif capped then "   MAX" else `   Next {cost}`
		local offsets = Formulas.offsets(data) :: any
		local stat = chosen
		if stat then
			if stat == "Respec" then
				row(1, `Reassign {Formulas.level(data.Stats)-1} invested points. Your level, class, mastery and Essence stay the same.`)
			else
				local preview = table.clone(data)
				preview.Stats = table.clone(data.Stats)
				local stats = preview.Stats :: any
				stats[stat] += 1
				local before, after = snapshot.derived, Formulas.derive(preview)
				row(1, `{stat}   {offsets[stat]+10} → {offsets[stat]+11}     ·     Cost {cost}\nEssence   {data.Essence} → {data.Essence-cost}`)
				local function compare(key: string, labelText: string, factor: number)
					local old, new = (before :: any)[key], (after :: any)[key]
					if old ~= new then
						row(3 + #list:GetChildren(), string.format("%s   %.2f  →  %.2f",labelText,old*factor,new*factor))
					end
				end
				compare("maxHealth","Health",1)
				compare("maxStamina","Stamina",1)
				compare("equipCapacity","Capacity",1)
				compare("damageMultiplier","Weapon power %",100)
				compare("critChance","Critical chance %",100)
				compare("critMultiplier","Critical power %",100)
				compare("maxMana","Mana",1)
				compare("magicMultiplier","Magic power %",100)
				compare("resistance","Resistance",1)
				compare("essenceMultiplier","Essence %",100)
			end
			row(2,"Keep current stats","BACK",function() chosen = nil render() end)
			row(3,if stat == "Respec" then "Return points" else "Invest one point","CONFIRM",function()
				chosen = nil
				request("LevelUp",{stat=stat,revision=revision})
			end)
			return
		end
		row(0,`{data.ClassId}   ·   Change character`,"SLOTS",function() request("Roster",{action="Return",revision=revision}) end)
		for i, name in STATS do
			row(i, `{name}  {10+offsets[name]}\n{EFFECT[name]}`, if capped then nil else "PREVIEW", function()
				chosen = name
				list.CanvasPosition = Vector2.zero
				render()
			end)
		end
		row(10,"Reassign invested points","RESPEC",function() chosen = "Respec" list.CanvasPosition = Vector2.zero render() end)
	elseif mode == "Mastery" and data then
		local family, item = Mastery.equipped(data)
		summary.Text = "Skills at 10 / 20 / 30 • Signature at 40 + discovery or upgrade"
		for i, name in Mastery.Families do
			local record = data.Mastery[name]
			if not record then continue end
			local progress = if record.rank == 50 then "MAX" else `{record.xp} / {Mastery.cost(record.rank)} XP`
			local count = math.min(3, math.floor(record.rank/10))
			local special = if family == name and item and Mastery.allowed(data,item.itemId,4) then " • Signature ready" else ""
			if family == name and item and special == "" then
				local site = Mastery.Discovery[item.itemId]
				special = if site then ` • Rank 40 + {site}` else " • Rank 40 + upgrade"
			end
			row(if family == name then 0 else i, `{if family == name then "◆ " else ""}{name}    Rank {record.rank}    ·    {progress}\n{count} / 3 family thresholds{special}`)
		end
	elseif mode == "Storage" and data then
		local order = 0
		for _, slot in data.Inventory do
			local worn = false
			for _, uid in data.Equipment :: any do
				worn = worn or uid == slot.uid
			end
			if not worn then
				order += 1
				row(order, `Carried · {nameOf(slot.itemId)}`, "STORE", function()
					request("Deposit", { uid = slot.uid })
				end)
			end
		end
		for _, slot in data.Storage do
			order += 1
			row(order, `Stored · {nameOf(slot.itemId)}`, "TAKE", function()
				request("Withdraw", { uid = slot.uid })
			end)
		end
		if order == 0 then
			row(1, "Nothing to store or take.")
		end
	elseif mode == "Travel" then
		for i, destination in (monolith and monolith.destinations) or {} do
			row(i, destination.title, "TRAVEL", function()
				request("Travel", { id = destination.id })
			end)
		end
	elseif mode == "Worlds" then
		local role = (session and session.role) or "Solo"
		summary.Text = `You are: {role}` .. (if session and session.open then "   (open to invasion)" else "")
		local function act(order: number, caption: string, verb: string, action: string)
			row(order, caption, verb, function()
				request("Multiplayer", { action = action })
			end)
		end
		if role == "Solo" then
			act(1, "Write a summon sign where you stand", "SIGN", "PlaceSign")
			act(2, "Wipe your sign away", "ERASE", "RemoveSign")
			if Release.invasions then
				act(3, "Invade another world", "INVADE", "Invade")
				act(4, "Open your world to invaders", "TOGGLE", "Open")
			end
		else
			act(1, if role == "Host" then "Send everyone home" else "Return to your own world", "LEAVE", "Leave")
		end
		for i, member in (session and session.members) or {} do
			row(10 + i, `{member.name} · {member.role}`)
		end
	end
end

function MenuController.open(value: string)
	mode = value
	chosen = nil
	list.CanvasPosition = Vector2.zero
	status.Text = ""
	render()
end

-- Closing a monolith menu also stands you up.
function MenuController.close()
	local wasMonolith = mode ~= "Closed" and mode ~= "Worlds"
	MenuController.open("Closed")
	if wasMonolith then
		monolith = nil
		request("LeaveRest", {})
	end
end

function MenuController.toggleWorlds()
	if not player:GetAttribute("OZ_SlotEpoch") then return end
	if mode == "Worlds" then
		MenuController.close()
	elseif mode == "Closed" then
		MenuController.open("Worlds")
	end
end

local function onWorld(payload: Bridge.WorldPayload)
	if payload.kind == "Monolith" then
		monolith = payload
		MenuController.open("Level")
	elseif payload.kind == "Close" then
		monolith = nil
		if mode ~= "Worlds" then
			MenuController.open("Closed")
		end
	elseif payload.kind == "Session" then
		session = payload
		render()
	end
end

function MenuController.Init()
	gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzMenu"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(0.97, 0, 0.96, 0)
	panel.BackgroundColor3 = PANEL
	panel.BackgroundTransparency = 0.08
	panel.Active = true
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(560, 610)
	limit.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = TRIM
	stroke.Parent = panel

	heading = label(panel, UDim2.fromOffset(16, 10), UDim2.new(1, -70, 0, 26), 22)
	summary = label(panel, UDim2.fromOffset(16, 40), UDim2.new(1, -32, 0, 22), 15)
	status = label(panel, UDim2.new(0, 16, 1, -26), UDim2.new(1, -32, 0, 20), 15)
	status.TextColor3 = Color3.fromRGB(232, 170, 90)
	for i, tab in { "Level", "Mastery", "Storage", "Travel" } do
		local b = button(panel, string.upper(tab), UDim2.new((i-1)/4,5,0,66), UDim2.new(0.25,-10,0,48))
		b.Name = "Tab" .. tab
		janitor:Add(b.Activated:Connect(function()
			if monolith then
				MenuController.open(tab)
			end
		end))
	end

	list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(12, 122)
	list.Size = UDim2.new(1, -24, 1, -152)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local close = button(panel, "X", UDim2.new(1, -44, 0, 8), UDim2.fromOffset(34, 30))
	close.Name = "Close"
	janitor:Add(close.Activated:Connect(MenuController.close))
	janitor:Add(rows)
	gui.Parent = player:WaitForChild("PlayerGui")
end

function MenuController.Start()
	janitor:Add(Bridge.onWorld(onWorld))
	janitor:Add(Bridge.onProfile(function(value)
		if snapshot and value.revision < snapshot.revision then return end
		chosen = nil
		snapshot = value
		if mode ~= "Closed" then
			render()
		end
	end))
	janitor:Add(task.spawn(function()
		snapshot = Bridge.getProfile() or snapshot
	end))
	ContextActionService:BindAction(ACTION, function(_, state)
		if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		MenuController.toggleWorlds()
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.M, Enum.KeyCode.DPadLeft)
	janitor:Add(function()
		ContextActionService:UnbindAction(ACTION)
	end)
end

function MenuController.Destroy()
	janitor:Cleanup()
end

return MenuController
