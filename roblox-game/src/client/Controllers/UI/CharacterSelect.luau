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

local G = require(script.Parent.Gilt)
local Art = require(script.Parent.ArchiveArt)
local panel: Frame
local veil: Frame
local stack: UIListLayout
local rule: Frame
local crest: Frame
local uv = UDim2.fromScale
local page = ""
local headerBack: TextButton
local function label(parent:Instance, caption:string, x:number,y:number,w:number,h:number,size:number):TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Text, t.Font, t.TextColor3 = caption,Enum.Font.Antique,G.ivory
	t.TextStrokeTransparency = .78
	t.Size,t.Position = uv(w,h),uv(x,y)
	G.fit(t,size)
	t.Parent = parent
	return t
end

local function layout()
	local safe = screen.AbsoluteSize
	local homePage = page=="Ozymandian"
	local height = math.min(safe.Y-16,if homePage then 488 else 584)
	local width = math.min(safe.X-26,if homePage then 748 else 656,math.max(430,height*(if homePage then 1.57 else 1.28)))
	panel.Size = UDim2.fromOffset(math.max(1,width),math.max(1,height))
	local header = math.clamp(math.floor(height*(if homePage then .264 else .205)),56,120)
	local gap = math.clamp(math.floor(height*.018),5,11)
	local pad = math.max(8,math.floor(height*.045))
	heading.Position,heading.Size = UDim2.fromOffset(10,3),UDim2.new(1,-20,0,math.floor(header*.54))
	rule.Position = UDim2.new(.5,0,0,math.floor(header*.60))
	strip.Position,strip.Size = UDim2.new(.05,0,0,math.floor(header*.68)),UDim2.new(.9,0,0,math.floor(header*.24))
	body.Position,body.Size = UDim2.new(.04,0,0,header),UDim2.new(.92,0,1,-header-pad)
	stack.Padding = UDim.new(0,gap)
	local count = if homePage then 3 elseif page=="Choose a mantle" or page=="Choose your origin" or Classes.get(page) then 5 else 3
	local compact = count==5 and height-header-pad-6-4*gap < 220
	headerBack.Visible = compact and back~=nil
	if compact then
		count = 4
		heading.Position,heading.Size = UDim2.fromOffset(62,3),UDim2.new(1,-124,0,math.floor(header*.54))
		strip.Position,strip.Size = UDim2.fromOffset(62,math.floor(header*.68)),UDim2.new(1,-124,0,math.floor(header*.24))
	end
	local row = math.floor((height-header-pad-6-gap*(count-1))/count)
	for _,cell in body:GetChildren() do
		if cell:IsA("TextButton") then
			cell.Visible = not (compact and cell.Name=="Back")
			cell.Size = UDim2.new(1,-12,0,math.max(if cell.Active then 44 else 37,row))
		end
	end
end

local function reset(title: string, subtitle: string, previous: (() -> ())?)
	Gui.SelectedObject = nil
	for _, obj in body:GetChildren() do
		if obj:IsA("GuiObject") then obj:Destroy() end
	end
	body.CanvasPosition = Vector2.zero
	page = title
	heading.Text, strip.Text = title, subtitle
	first, back = nil, previous
	veil.BackgroundTransparency = if title=="Ozymandian" then 1 else .09
	crest.Visible = title~="Ozymandian"
	layout()
end

local function line(caption: string, order: number, _height: number, activate: (() -> ())?, tint: Color3?): TextButton
	local cell = Instance.new("TextButton")
	cell.Name = if caption=="Back" then "Back" else "Row"..order
	cell.LayoutOrder,cell.Text = order,""
	cell.BorderSizePixel = 0
	cell.AutoButtonColor,cell.Selectable,cell.Active = false,activate~=nil,activate~=nil
	cell.Parent = body
	local slot = page=="Ozymandian"
	local mantle = page=="Choose a mantle" and order<=4
	local class = page=="Choose your origin" and order<=4
	local primary = caption=="Create character" or caption=="Continue"
	local base = if primary then Color3.fromRGB(193,119,34) else tint or Color3.fromRGB(57,43,32)
	if activate then
		local rim = G.button(cell,9,base)
		local selected = (mantle and caption==color) or (class and Classes.Order[order]==origin) or primary
		if selected then
			rim.Thickness = 2
			local glow = G.shape(cell,uv(.5,.5),UDim2.new(1,-7,1,-7),G.gold)
			glow.BackgroundTransparency = .91
			G.round(glow,7)
			G.rim(glow,G.ivory,2).Transparency = .65
		end
		if mantle then
			rim.Color = base:Lerp(G.ivory,.5)
		end
		cell.Activated:Connect(function()
			if not busy and cell.Parent then activate() end
		end)
		if not first then
			first = cell
			if Input.PreferredInput == Enum.PreferredInput.Gamepad then Gui.SelectedObject = cell end
		end
	else
		cell.BackgroundTransparency = .62
		cell.BackgroundColor3 = base
		G.round(cell,7)
	end
	G.gradient(cell,Color3.fromRGB(255,242,218),Color3.fromRGB(175,166,159),Color3.fromRGB(247,225,193),if slot then 0 else 90)
	if slot or class then
		local parts = string.split(caption,"\n")
		local icon = G.seal(cell,if slot then "Slot" else parts[1],.095,.78)
		if slot then
			Art.frieze(cell,order)
			label(icon,string.format("%02d",order),.13,.22,.74,.56,28).Font = Enum.Font.GothamMedium
			G.shape(cell,uv(.178,.5),UDim2.new(0,1,.56,0),G.bronze)
		end
		local t = label(cell,parts[1],.21,if parts[2] then .06 else .15,.74,if parts[2] then .46 else .7,26)
		t.TextXAlignment = Enum.TextXAlignment.Left
		if parts[2] then
			local info = label(cell,parts[2],.21,.50,.76,.41,19)
			info.TextXAlignment = Enum.TextXAlignment.Left
			info.TextColor3 = Color3.fromRGB(239,217,184)
		end
	elseif mantle then
		local cap = label(cell,caption,.34,.16,.38,.68,28)
		cap.TextColor3 = Color3.fromRGB(255,246,230)
		for _,dir in {-1,1} do
			local fold = G.shape(cell,uv(.342+dir*.012,.51),uv(.019,.39),G.ivory,-dir*14)
			G.round(fold,3)
		end
		if caption==color then label(cell,"✓",.88,.15,.1,.7,26).Font=Enum.Font.GothamBold end
	elseif caption~="" then
		local title = if caption=="Back" then "←   Back" elseif primary then "✦   "..caption.."   ✦" else caption
		local t = label(cell,title,.04,.11,.92,.78,if activate then 24 else 19)
		t.TextWrapped = true
	end
	layout()
	return cell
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
	local stats = line("",2,58,nil,nil)
	for i, abbr in {"STR","VIG","DEX","CRT","END","INT","RES"} do
		local tile = G.shape(stats,uv((i-.5)/7,.5),UDim2.new(1/7,-4,.94,0),Color3.fromRGB(53,43,34))
		G.round(tile,6)
		label(tile,abbr,.05,.06,.90,.4,15).TextColor3 = gold
		label(tile,tostring(preset.stats[i]),.05,.45,.90,.5,23)
	end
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
		local text = if saved then `{saved.class}    ·    Level {saved.level}\n{saved.shrine}    /    {saved.essence} Essence` else "+   New game"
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
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local parent = player:WaitForChild("PlayerGui")
	veil = Art.mount(janitor,screen,parent)
	local blocker = G.shape(screen,uv(.5,.5),uv(1,1),ink)
	blocker.Active,blocker.BackgroundTransparency = true,1
	panel = G.shape(blocker,uv(.5,.5),uv(.9,.9),ink)
	panel.BackgroundTransparency = .065
	G.rim(panel,G.gold,2)
	G.round(panel,15)
	local inner = G.shape(panel,uv(.5,.5),UDim2.new(1,-10,1,-10),ink)
	inner.BackgroundTransparency = 1
	G.rim(inner,G.bronze).Transparency = .48
	G.round(inner,12)
	for _,y in {0,1} do G.rule(panel,y,.62) end
	for _,x in {0,1} do
		for _,y in {0,1} do
			local corner = G.shape(panel,UDim2.new(x,if x==0 then 8 else -8,y,if y==0 then 8 else -8),UDim2.fromOffset(8,8),gold,45)
			G.rim(corner,G.bronze)
		end
	end
	heading = label(panel,"",0,0,1,.12,46)
	heading.TextColor3 = G.gold
	strip = label(panel,"",0,.14,1,.06,16)
	strip.Font,strip.TextColor3 = Enum.Font.GothamMedium,sand
	rule = G.shape(panel,uv(.5,.15),UDim2.new(.78,0,0,1),gold)
	rule.BackgroundTransparency=1
	G.rule(rule,.5,1)
	crest = G.shape(panel,uv(.5,0),UDim2.fromOffset(13,13),G.bronze,45)
	G.rim(crest,G.gold,2)
	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency, body.BorderSizePixel, body.ScrollBarThickness = 1,0,4
	body.ScrollBarImageColor3 = gold
	body.Position, body.Size = UDim2.fromOffset(18,90),UDim2.new(1,-28,1,-100)
	body.CanvasSize, body.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	body.Parent = panel
	stack = Instance.new("UIListLayout")
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stack.SortOrder, stack.Parent = Enum.SortOrder.LayoutOrder,body
	local padding = Instance.new("UIPadding")
	padding.PaddingTop,padding.PaddingBottom = UDim.new(0,3),UDim.new(0,3)
	padding.Parent = body
	headerBack = Instance.new("TextButton")
	headerBack.Text,headerBack.Font,headerBack.TextSize = "Back",Enum.Font.Antique,15
	headerBack.Size,headerBack.Position = UDim2.fromOffset(48,44),UDim2.fromOffset(10,8)
	G.button(headerBack)
	headerBack.Parent = panel
	janitor:Add(headerBack.Activated:Connect(function()
		if back and not busy then back() end
	end))
	screen.Parent = parent
	janitor:Add(screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	layout()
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
