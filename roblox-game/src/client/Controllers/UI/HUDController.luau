--!strict
-- The diegetic HUD: ghosting vitals, posture, essence, boss bar, equipment d-pad, status trackers,
-- banners and damage numbers.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local GhostBar = require(Shared.UI.GhostBar)
local ItemDatabase = require(Shared.Data.ItemDatabase)
local Types = require(Shared.Types.GameTypes)
local StoryConfig = require(Shared.Config.StoryConfig)
local HUDLayout = require(script.Parent.HUDLayout)

local G = require(script.Parent.Gilt)
local healthLabel: TextLabel
local levelLabel: TextLabel
local PANEL = Color3.fromRGB(16, 13, 10)
local TRIM = Color3.fromRGB(122, 100, 66)
local PARCHMENT = Color3.fromRGB(228, 212, 178)
local GHOST = Color3.fromRGB(226, 190, 74)

type Bar = { frame: Frame, fill: Frame, ghost: Frame, state: GhostBar.Ghost }

local player = Players.LocalPlayer
local janitor = Janitor.new()
local gui: ScreenGui
local scales: { UIScale } = {}
local health: Bar
local stamina: Bar
local mana: Bar
local manaLabel: TextLabel
local poise: Bar
local posture: Frame
local postureFill: Frame
local bossGroup: CanvasGroup
local bossBar: Bar
local bossPosture: Frame
local bossName: TextLabel
local bossPhase: TextLabel
local banner: TextLabel
local essenceLabel: TextLabel
local statusLabel: TextLabel
local slots: { [string]: TextLabel } = {}
local bossShown = false
local shownBoss: string? = nil
local bannerToken = 0
local essenceShown, essenceTarget = 0, 0
local combatState = "Idle"
local riposte = false
local unmet: { string } = {}

local HudController = {}

local function frame(parent: Instance, size: UDim2, position: UDim2, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = position
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function outline(parent: Instance)
	local stroke = Instance.new("UIStroke")
	stroke.Color = TRIM
	stroke.Thickness = 1
	stroke.Parent = parent
end

local function text(parent: Instance, size: UDim2, position: UDim2, textSize: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = position
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Antique
	l.TextSize = textSize
	l.TextColor3 = PARCHMENT
	l.TextStrokeTransparency = 0.5
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = ""
	l.Parent = parent
	return l
end

local function bar(parent: Instance, size: UDim2, position: UDim2, color: Color3): Bar
	local back = frame(parent, size, position, PANEL)
	outline(back)
	G.round(back,5)
	local ghost = frame(back, UDim2.fromScale(1, 1), UDim2.new(), GHOST)
	local fill = frame(back, UDim2.fromScale(1, 1), UDim2.new(), color)
	G.round(fill,5)
	G.round(ghost,5)
	G.gradient(fill,Color3.fromRGB(255,255,255),Color3.fromRGB(237,231,230),Color3.fromRGB(170,153,149))
	return { frame = back, fill = fill, ghost = ghost, state = GhostBar.new() }
end

local function draw(b: Bar, dt: number)
	GhostBar.step(b.state, dt)
	b.fill.Size = UDim2.fromScale(b.state.shown, 1)
	b.ghost.Size = UDim2.fromScale(b.state.trail, 1)
end

function HudController.vitals(hp: number, maxHp: number, sta: number, poiseValue: number, maxSta: number?)
	local maxPoise = player:GetAttribute("OZ_MaxPoise")
	local poiseMax = if type(maxPoise) == "number" then maxPoise else Config.Poise.max
	GhostBar.set(health.state, hp / math.max(1, maxHp))
	healthLabel.Text = `HP   {math.round(hp)} / {math.round(maxHp)}`
	local available = player:GetAttribute("OZ_Mana") or 0
	local maximum = player:GetAttribute("OZ_MaxMana") or 1
	GhostBar.set(mana.state, available / math.max(1, maximum))
	local caption = `MP   {math.round(available)} / {math.round(maximum)}`
	if manaLabel.Text ~= caption then manaLabel.Text = caption end
	GhostBar.set(stamina.state, sta / math.max(1, maxSta or Config.Stamina.max))
	GhostBar.set(poise.state, poiseValue / math.max(1, poiseMax))
	-- Posture also grows from the centre of the screen as it is damaged, and hides while intact.
	local damage = math.clamp(1 - poiseValue / poiseMax, 0, 1)
	posture.Visible = damage > 0.01
	postureFill.Size = UDim2.fromScale(damage, 1)
	postureFill.BackgroundColor3 = Color3.fromRGB(232, 196, 96):Lerp(Color3.fromRGB(224, 70, 40), damage)
end

function HudController.setState(state: string, canRiposte: boolean)
	combatState, riposte = state, canRiposte
end

function HudController.banner(message: string, color: Color3, seconds: number)
	bannerToken += 1
	local token = bannerToken
	banner.Text = message
	banner.TextColor3 = color
	banner.TextTransparency = 1
	TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	task.delay(seconds, function()
		if token == bannerToken then
			TweenService:Create(banner, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function HudController.number(position: Vector3, message: string, color: Color3, big: boolean?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(position + Vector3.new(math.random() * 2 - 1, math.random(), math.random() * 2 - 1))
	anchor.Parent = workspace
	Debris:AddItem(anchor, 1)

	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(200, 44)
	board.AlwaysOnTop = true
	board.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = if big then 30 else 21
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.3
	label.Text = message
	label.Parent = board

	TweenService:Create(board, TweenInfo.new(0.85, Enum.EasingStyle.Quad), { StudsOffset = Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(label, TweenInfo.new(0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.45),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end

local function showBoss(show: boolean)
	if show == bossShown then
		return
	end
	bossShown = show
	if show then
		bossGroup.Visible = true
	end
	local tween = TweenService:Create(bossGroup, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		GroupTransparency = if show then 0 else 1,
	})
	tween.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed and not bossShown then
			bossGroup.Visible = false
		end
	end)
	tween:Play()
end

local function onBoss(p: Bridge.BossPayload)
	if p.type == "Status" then
		-- Fades in on passing the fog gate, or as soon as a boss engages you.
		local passed = p.name == StoryConfig.Colossus.name and player:GetAttribute("OZ_PassedFog") == true
		local show = p.state ~= "Dead" and (p.engaged == true or passed)
		-- A distant boss must not take the bar away from the one you are fighting.
		if not show and p.name ~= shownBoss then
			return
		end
		shownBoss = p.name
		showBoss(show)
		bossName.Text = `{p.name}, {p.title}`
		bossPhase.Text = if p.state == "VulnerableStun" then "POSTURE BROKEN" elseif p.phase == 2 then "PHASE II" else ""
		bossBar.fill.BackgroundColor3 = if p.phase == 2 then Color3.fromRGB(196, 78, 24) else Color3.fromRGB(150, 34, 28)
		GhostBar.set(bossBar.state, (p.health or 0) / math.max(1, p.maxHealth or 1))
		bossPosture.Size = UDim2.fromScale(math.clamp(1 - (p.poise or 0) / math.max(1, p.maxPoise or 1), 0, 1), 1)
	elseif p.type == "Phase" then
		HudController.banner("THE SANDS RISE", Color3.fromRGB(230, 150, 70), 2.5)
	elseif p.type == "Defeated" then
		showBoss(false)
		HudController.banner("COLOSSUS FELLED", Color3.fromRGB(240, 210, 120), 4)
	elseif p.type == "Reset" then
		showBoss(false)
		bossBar.state = GhostBar.new()
	end
end

-- Bottom-left d-pad: art above, off hand left, main hand right, consumable below.
local function onProfile(snapshot: Types.ProfileSnapshot)
	local data, derived = snapshot.data, snapshot.derived
	essenceTarget = data.Essence
	levelLabel.Text = `Lv.\n{data.Level}`
	local function named(uid: string?): string
		for _, slot in data.Inventory do
			if slot.uid == uid then
				local item = ItemDatabase.get(slot.itemId)
				return if item then item.name else "-"
			end
		end
		return "-"
	end
	local art = "-"
	for _, slot in data.Inventory do
		local item = ItemDatabase.get(slot.itemId)
		if slot.uid == data.Equipment.MainHand and item and item.weapon then
			art = item.weapon.artName .. (if derived.artMana > 0 then ` · {derived.artMana} MP` else "")
		end
	end
	slots.Art.Text = art
	slots.Secondary.Text = named(data.Equipment.OffHand)
	slots.Primary.Text = named(data.Equipment.MainHand)
	slots.Primary.TextColor3 = if derived.weaponMet then PARCHMENT else Color3.fromRGB(226, 96, 72)
	slots.Consumable.Text = `Vial  ×{data.FlaskCharges}`
	table.clear(unmet)
	for _, slot in derived.unmet do
		table.insert(unmet, slot)
	end
end

-- Active conditions, most urgent first.
local function statuses(): string
	local list = {}
	if combatState == "Staggered" then
		table.insert(list, "STAGGERED")
	elseif combatState == "Drinking" then
		table.insert(list, "DRINKING")
	end
	if riposte then
		table.insert(list, "REBUKE READY")
	end
	if player:GetAttribute("OZ_Tier") == "Overloaded" then
		table.insert(list, "OVERLOADED")
	end
	if #unmet > 0 then
		table.insert(list, "REQUIREMENTS UNMET")
	end
	local role = player:GetAttribute("OZ_Role")
	if role == "Host" then
		table.insert(list, "HOSTING")
	elseif role == "CoOpPhantom" then
		table.insert(list, "PHANTOM")
	elseif role == "Invader" then
		table.insert(list, "INVADING")
	end
	if player:GetAttribute("OZ_Resting") then
		table.insert(list, "RESTING")
	end
	return table.concat(list, "  ·  ")
end

local function step(dt: number)
	draw(health, dt)
	draw(stamina, dt)
	draw(mana, dt)
	draw(poise, dt)
	draw(bossBar, dt)
	essenceShown += (essenceTarget - essenceShown) * math.min(1, dt * 8)
	if math.abs(essenceTarget - essenceShown) < 1 then
		essenceShown = essenceTarget
	end
	essenceLabel.Text = `◆   Essence   {math.floor(essenceShown)}`
	statusLabel.Text = statuses()
end

local function panel(name: string, isTouch: boolean): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	table.insert(scales, HUDLayout.apply(f, name, isTouch))
	f.Parent = gui
	return f
end

local function slot(parent: Instance, name: string, x: number, y: number): TextLabel
	local box = G.shape(parent,UDim2.fromOffset(x,y),UDim2.fromOffset(75,75),PANEL,45)
	box.BackgroundTransparency = .22
	G.round(box,9)
	G.rim(box)
	local key = text(parent, UDim2.fromOffset(56,20), UDim2.fromOffset(x-28,y-25), 17)
	key.TextXAlignment = Enum.TextXAlignment.Center
	key.TextColor3 = G.gold
	local label = text(parent, UDim2.fromOffset(60,31), UDim2.fromOffset(x-30,y-5), 13)
	label.Font = Enum.Font.GothamMedium
	label.TextWrapped = true
	G.fit(label,12,9)
	label.TextXAlignment = Enum.TextXAlignment.Center
	slots[name] = label
	return key
end

function HudController.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "OzHud"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	janitor:Add(gui)
	local isTouch = G.small(gui)
	table.clear(scales)

	local vitals = panel("Vitals", isTouch)
	local mount = G.shape(vitals,UDim2.fromOffset(128,27),UDim2.fromOffset(208,48),PANEL)
	mount.BackgroundTransparency=.2
	G.round(mount,11)
	G.rim(mount)
	local seal = G.shape(vitals,UDim2.fromOffset(27,27),UDim2.fromOffset(40,40),PANEL,45)
	G.round(seal,6)
	G.rim(seal,G.gold,1.5)
	levelLabel = text(vitals,UDim2.fromOffset(44,40),UDim2.fromOffset(5,7),16)
	levelLabel.TextColor3,levelLabel.TextXAlignment = G.gold,Enum.TextXAlignment.Center
	levelLabel.Text = "Lv.\n–"
	health = bar(vitals,UDim2.fromOffset(165,16),UDim2.fromOffset(60,8),Color3.fromRGB(205,58,44))
	mana = bar(vitals,UDim2.fromOffset(165,16),UDim2.fromOffset(60,28),Color3.fromRGB(55,152,205))
	local function counter(b:Bar): TextLabel
		local l = text(b.frame,UDim2.fromScale(1,1),UDim2.new(),14)
		l.TextXAlignment = Enum.TextXAlignment.Center
		l.Font = Enum.Font.GothamMedium
		return l
	end
	healthLabel,manaLabel = counter(health),counter(mana)
	stamina = bar(vitals,UDim2.fromOffset(165,5),UDim2.fromOffset(60,49),Color3.fromRGB(131,191,99))
	poise = bar(vitals,UDim2.fromOffset(130,3),UDim2.fromOffset(60,57),Color3.fromRGB(208,177,104))
	statusLabel = text(vitals,UDim2.fromOffset(230,19),UDim2.fromOffset(0,64),15)
	statusLabel.TextColor3 = G.gold
	G.fit(statusLabel,16)

	local essence = panel("Essence", isTouch)
	essence.BackgroundColor3,essence.BackgroundTransparency = PANEL,.29
	G.round(essence,13)
	G.rim(essence,G.bronze)
	essenceLabel = text(essence,UDim2.new(1,-8,1,0),UDim2.fromOffset(4,0),16)
	essenceLabel.TextXAlignment = Enum.TextXAlignment.Center
	essenceLabel.TextColor3 = G.ivory
	G.fit(essenceLabel,16)

	local equipment = panel("Equipment", isTouch)
	local art, guard = slot(equipment,"Art",110,51), slot(equipment,"Secondary",51,110)
	local strike, heal = slot(equipment,"Primary",169,110), slot(equipment,"Consumable",110,169)
	local function labels()
		local preferred = UserInputService.PreferredInput
		if preferred == Enum.PreferredInput.Gamepad then
			art.Text, guard.Text, strike.Text, heal.Text = "LT", "LB", "RB", "Y"
		elseif preferred == Enum.PreferredInput.Touch or (not preferred and isTouch) then
			art.Text, guard.Text, strike.Text, heal.Text = "ART", "BLOCK", "ATTACK", "VIAL"
		else
			art.Text, guard.Text, strike.Text, heal.Text = "F", "RMB", "LMB", "G"
		end
	end
	labels()
	janitor:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(labels))

	posture = frame(gui, UDim2.new(), UDim2.new(), PANEL)
	table.insert(scales, HUDLayout.apply(posture, "Posture", isTouch))
	posture.Visible = false
	postureFill = frame(posture, UDim2.fromScale(0, 1), UDim2.fromScale(0.5, 0), TRIM)
	postureFill.AnchorPoint = Vector2.new(0.5, 0)

	bossGroup = Instance.new("CanvasGroup")
	bossGroup.BackgroundTransparency = 1
	table.insert(scales, HUDLayout.apply(bossGroup, "Boss", isTouch))
	bossGroup.GroupTransparency = 1
	bossGroup.Visible = false
	bossGroup.Parent = gui
	bossName = text(bossGroup, UDim2.new(0.75, 0, 0, 26), UDim2.fromOffset(3, 0), 22)
	bossPhase = text(bossGroup, UDim2.new(0.25, -3, 0, 26), UDim2.fromScale(0.75, 0), 17)
	bossPhase.TextXAlignment = Enum.TextXAlignment.Right
	bossBar = bar(bossGroup, UDim2.new(1, -6, 0, 14), UDim2.fromOffset(3, 30), Color3.fromRGB(150, 34, 28))
	local track = frame(bossGroup, UDim2.new(1, -6, 0, 4), UDim2.fromOffset(3, 50), PANEL)
	bossPosture = frame(track, UDim2.fromScale(0, 1), UDim2.new(), Color3.fromRGB(232, 190, 90))

	banner = text(gui, UDim2.new(.48,0,.079,0), UDim2.new(.26,0,.72,0), 38)
	G.fit(banner,38)
	local function layout()
		local compact = G.small(gui)
		HUDLayout.position(vitals,"Vitals",compact)
		HUDLayout.position(essence,"Essence",compact)
		HUDLayout.position(equipment,"Equipment",compact)
		HUDLayout.position(posture,"Posture",compact)
		HUDLayout.position(bossGroup,"Boss",compact)
		equipment.Visible = not G.touch() and gui.AbsoluteSize.Y >= 415
		statusLabel.Position = UDim2.fromOffset(0,if compact then 99 else 64)
		local size = gui.AbsoluteSize
		local factor = HUDLayout.scale(size.X,size.Y,compact)
		for _,scale in scales do scale.Scale=factor end
		if compact and not player:GetAttribute("OZ_Encounter") then
			posture.Position = UDim2.new(.5,0,1,-10)
		end
		if compact then
			banner.Position,banner.Size = UDim2.new(.32,0,1,-78),UDim2.new(.36,0,0,26)
			essence.Position = UDim2.fromOffset(7,math.floor(64*factor)+8)
		else
			banner.Position,banner.Size = UDim2.fromScale(.26,.72),UDim2.fromScale(.48,.079)
		end
	end
	layout()
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	janitor:Add(player:GetAttributeChangedSignal("OZ_Encounter"):Connect(layout))
	janitor:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout))
	banner.TextXAlignment = Enum.TextXAlignment.Center
	banner.TextTransparency = 1
	banner.TextStrokeTransparency = 1
end

function HudController.Start()
	janitor:Add(Bridge.onBoss(onBoss))
	janitor:Add(Bridge.onProfile(onProfile))
	janitor:Add(RunService.RenderStepped:Connect(step))
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health,false)
	end)
	-- The first snapshot may have been sent before this connection existed.
	janitor:Add(task.spawn(function()
		local snapshot = Bridge.getProfile()
		if snapshot then
			onProfile(snapshot)
		end
	end))
end

function HudController.Destroy()
	janitor:Cleanup()
end

return HudController
