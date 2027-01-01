--!strict
-- One modal for the account. No avatar spawns and no character replication is consumed until selection.
local Players = game:GetService("Players")
local Gui = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Bridge = require(Shared.Network.NetworkBridge)
local Classes = require(Shared.Data.ClassDatabase)
local Items = require(Shared.Data.ItemDatabase)
local Janitor = require(Shared.Util.Janitor)
local player = Players.LocalPlayer
local Select = {}
local janitor = Janitor.new()
local ink, sand = Color3.fromRGB(25,21,20), Color3.fromRGB(244,225,190)
local gold = Color3.fromRGB(222,176,97)
local screen: ScreenGui
local heading: TextLabel
local strip: TextLabel
local body: ScrollingFrame
local cards: any = nil
local busy, index, origin, color = false, 1, "Knight", "Ochre"
local first: TextButton? = nil
local home: () -> ()
local showClasses: () -> ()
local back: (() -> ())? = nil

local function reset(title: string, subtitle: string, previous: (() -> ())?)
	Gui.SelectedObject = nil
	for _, obj in body:GetChildren() do
		if obj:IsA("GuiObject") then obj:Destroy() end
	end
	body.CanvasPosition = Vector2.zero
	heading.Text, strip.Text = title, subtitle
	first, back = nil, previous
end

local function line(caption: string, order: number, height: number, activate: (() -> ())?, tint: Color3?)
	local cell = Instance.new("TextButton")
	cell.LayoutOrder = order
	cell.Size = UDim2.new(1,-10,0,height)
	cell.BackgroundColor3 = tint or Color3.fromRGB(54,43,33)
	cell.BackgroundTransparency = if activate then 0 else 0.74
	cell.Font = if activate then Enum.Font.GothamMedium else Enum.Font.Gotham
	cell.TextSize = 15
	cell.TextWrapped, cell.Text = true, caption
	cell.TextColor3 = sand
	cell.BorderSizePixel = 0
	cell.AutoButtonColor, cell.Selectable, cell.Active = activate ~= nil, activate ~= nil, activate ~= nil
	cell.Parent = body
	if activate then
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color, stroke.Transparency = gold, 0.6
		stroke.Parent = cell
		cell.Activated:Connect(function()
			if not busy and cell.Parent then activate() end
		end)
		if not first then
			first = cell
			if Input.PreferredInput == Enum.PreferredInput.Gamepad then Gui.SelectedObject = cell end
		end
	end
end

local function call(payload: any, done: (any) -> ())
	if busy then return end
	busy = true
	local action = payload.action
	strip.Text = if action == "Create" or action == "Confirm" then "Saving your changes…" else "Reading the archive…"
	task.spawn(function()
		local reply: any = Bridge.call("Roster", payload)
		if action == "List" then
			for _ = 1, 24 do
				if reply.error ~= "Loading" or not screen.Parent then break end
				task.wait(0.8)
				reply = Bridge.call("Roster", payload)
			end
		end
		if not screen.Parent then return end
		busy = false
		if reply.ok then
			done(reply)
		else
			reset("The archive", if reply.error == "Expired" then "Confirmation expired." else "Unable to continue. Refresh your slots.", nil)
			line("Refresh", 1, 52, function() Select.open() end, nil)
		end
	end)
end

local function play(create: boolean)
	call({action=if create then "Create" else "Continue", slot=index, revision=cards.revision,
		class=if create then origin else nil, color=if create then color else nil}, function()
		Gui.SelectedObject = nil
		screen.Enabled = false
	end)
end

local function look()
	reset("Choose a mantle", `SLOT {index}   /   APPEARANCE`, home)
	for i, name in {"Ochre","Indigo","Sage","Wine"} do
		local rgb = (Classes.Colors :: any)[name]
		line(name, i, 52, function()
			color = name
			showClasses()
		end, Color3.fromRGB(rgb[1],rgb[2],rgb[3]))
	end
	line("Back", 8, 48, home, nil)
end

local function confirm()
	local preset = Classes.get(origin)
	if not preset then return end
	reset(origin, `SLOT {index}   /   {string.upper(color)} MANTLE`, showClasses)
	local names = {}
	local items = table.clone(preset.gear)
	if preset.alternate then table.insert(items,preset.alternate) end
	for _, id in items do
		local item = Items.get(id)
		if item then table.insert(names,item.name) end
	end
	line(table.concat(names,"  ·  "),1,62,nil,nil)
	local attributes = {}
	for i, abbr in {"STR","VIG","DEX","CRT","END","INT","RES"} do
		table.insert(attributes, `{abbr} {preset.stats[i]}`)
	end
	line(table.concat(attributes,"    "),2,58,nil,nil)
	line(`Level 1   ·   {preset.primary} rank 5\nAll weapon families open to every class`,3,58,nil,nil)
	line("Create character",4,54,function() play(true) end, Color3.fromRGB(121,79,32))
	line("Back",5,48,showClasses,nil)
end

showClasses = function()
	reset("Choose your origin", `SLOT {index}   /   STARTING CLASS`, look)
	for i, name in Classes.Order do
		local preset = Classes.get(name)
		if preset then
			line(`{name}\n{preset.role}`, i, 66, function() origin = name confirm() end, nil)
		end
	end
	line("Back",8,48,look,nil)
end

local function manage(card: any)
	reset(`{card.class}   ·   Level {card.level}`, `SLOT {index}   /   {card.shrine}   /   {card.essence} ESSENCE`, home)
	line("Continue",1,56,function() play(false) end,Color3.fromRGB(121,79,32))
	line("Back",2,48,home,nil)
	line("Delete character…",3,48,function()
		call({action="Delete",slot=index,revision=cards.revision},function(reply)
			reset("Delete character?", `SLOT {index}   /   {card.class}   /   LEVEL {card.level}`,home)
			line("All items, levels and progress for this character will be permanently lost.",1,74,nil,nil)
			line("Keep character",2,52,home,nil)
			line(`Permanently delete slot {index}`,3,52,function()
				call({action="Confirm",slot=index,revision=cards.revision,confirm=reply.confirm},function(result)
					cards = result
					home()
				end)
			end, Color3.fromRGB(114,42,32))
		end)
	end,nil)
end

home = function()
	reset("Ozymandian","THE WASTES OF DESOLATION    /    CHARACTERS",nil)
	for i = 1, 3 do
		local saved: any = nil
		for _, entry in cards.cards do if entry.slot == i then saved = entry end end
		local text = if saved then `0{i}     {saved.class}    ·    Level {saved.level}\n{saved.shrine}    /    {saved.essence} Essence` else `0{i}     +   New game`
		line(text,i,72,function()
			index = i
			if saved then manage(saved) else look() end
		end, if i == cards.active then Color3.fromRGB(99,67,36) else nil)
	end
end

function Select.open(returned: any?)
	screen.Enabled = true
	if returned then
		cards = returned
		home()
		return
	end
	reset("Ozymandian","Loading characters…",nil)
	call({action="List"},function(result) cards = result home() end)
end

function Select.Init()
	screen = janitor:Add(Instance.new("ScreenGui"))
	screen.Name, screen.DisplayOrder, screen.ResetOnSpawn = "OzCharacters", 200, false
	local bg = Instance.new("Frame")
	bg.BackgroundColor3, bg.Size, bg.Active = Color3.new(1,1,1), UDim2.fromScale(1,1), true
	bg.Parent = screen
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(91,60,36),ink)
	gradient.Rotation, gradient.Parent = 74,bg
	local panel = Instance.new("Frame")
	panel.BackgroundColor3, panel.BackgroundTransparency = ink,0.12
	panel.AnchorPoint, panel.Position = Vector2.new(0.5,0.5), UDim2.fromScale(0.5,0.5)
	panel.Size, panel.Parent = UDim2.fromScale(0.96,0.96), bg
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize, limit.Parent = Vector2.new(562,540),panel
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Parent = gold,panel
	local function label(y: number, h: number, size: number, font: Enum.Font): TextLabel
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size, l.Position = UDim2.new(1,-24,0,h),UDim2.fromOffset(12,y)
		l.TextSize, l.Font, l.TextWrapped = size,font,true
		l.TextColor3, l.Text, l.Parent = gold,"",panel
		return l
	end
	heading = label(6,44,32,Enum.Font.Antique)
	strip = label(48,36,14,Enum.Font.GothamMedium)
	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency, body.BorderSizePixel, body.ScrollBarThickness = 1,0,4
	body.ScrollBarImageColor3 = gold
	body.Position, body.Size = UDim2.fromOffset(18,90),UDim2.new(1,-28,1,-100)
	body.CanvasSize, body.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	body.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Padding, layout.SortOrder, layout.Parent = UDim.new(0,9),Enum.SortOrder.LayoutOrder,body
	screen.Parent = player:WaitForChild("PlayerGui")
end

function Select.Start()
	janitor:Add(Input.InputBegan:Connect(function(key)
		if not screen.Enabled or busy then return end
		if key.KeyCode == Enum.KeyCode.ButtonB and back then back()
		elseif key.UserInputType == Enum.UserInputType.Gamepad1 and not Gui.SelectedObject then Gui.SelectedObject = first end
	end))
	if player:GetAttribute("OZ_SlotEpoch") then screen.Enabled = false else Select.open() end
end
function Select.Destroy() janitor:Cleanup() end
return Select
