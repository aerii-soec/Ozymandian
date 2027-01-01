--!strict
-- Minimal souls-like HUD: vitals, posture, boss bar, banners and floating damage numbers.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)

local PANEL = Color3.fromRGB(16, 13, 10)
local TRIM = Color3.fromRGB(122, 100, 66)
local PARCHMENT = Color3.fromRGB(228, 212, 178)

type Bar = { frame: Frame, fill: Frame, ghost: Frame, value: number, trail: number }

local janitor = Janitor.new()
local gui: ScreenGui
local health: Bar
local stamina: Bar
local posture: Frame
local postureFill: Frame
local bossGroup: CanvasGroup
local bossBar: Bar
local bossPosture: Frame
local bossName: TextLabel
local bossPhase: TextLabel
local banner: TextLabel
local bossShown = false
local bannerToken = 0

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
	local stroke = Instance.new("UIStroke")
	stroke.Color = TRIM
	stroke.Thickness = 1
	stroke.Parent = back
	local ghost = frame(back, UDim2.fromScale(1, 1), UDim2.new(), Color3.fromRGB(214, 176, 104))
	local fill = frame(back, UDim2.fromScale(1, 1), UDim2.new(), color)
	return { frame = back, fill = fill, ghost = ghost, value = 1, trail = 1 }
end

local function set(b: Bar, ratio: number)
	b.value = math.clamp(ratio, 0, 1)
	b.fill.Size = UDim2.fromScale(b.value, 1)
	if b.value > b.trail then
		b.trail = b.value
	end
end

function HudController.vitals(hp: number, maxHp: number, sta: number, poise: number, maxSta: number?)
	set(health, hp / math.max(1, maxHp))
	set(stamina, sta / math.max(1, maxSta or Config.Stamina.max))
	-- Posture grows from the centre as it is damaged, and hides while intact.
	local damage = math.clamp(1 - poise / Config.Poise.max, 0, 1)
	posture.Visible = damage > 0.01
	postureFill.Size = UDim2.fromScale(damage, 1)
	postureFill.BackgroundColor3 = Color3.fromRGB(232, 196, 96):Lerp(Color3.fromRGB(224, 70, 40), damage)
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
		bossGroup.Size = UDim2.new(0.2, 0, 0, 64)
	end
	local tween = TweenService:Create(bossGroup, TweenInfo.new(0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		GroupTransparency = if show then 0 else 1,
		Size = UDim2.new(if show then 0.56 else 0.4, 0, 0, 64),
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
		showBoss(p.engaged == true)
		bossName.Text = `{p.name}, {p.title}`
		bossPhase.Text = if p.state == "VulnerableStun" then "POSTURE BROKEN" elseif p.phase == 2 then "PHASE II" else ""
		set(bossBar, (p.health or 0) / math.max(1, p.maxHealth or 1))
		bossPosture.Size = UDim2.fromScale(math.clamp(1 - (p.poise or 0) / math.max(1, p.maxPoise or 1), 0, 1), 1)
	elseif p.type == "Phase" then
		HudController.banner("THE SANDS RISE", Color3.fromRGB(230, 150, 70), 2.5)
	elseif p.type == "Defeated" then
		showBoss(false)
		HudController.banner("COLOSSUS FELLED", Color3.fromRGB(240, 210, 120), 4)
	elseif p.type == "Reset" then
		showBoss(false)
		bossBar.trail = 1
	end
end

function HudController.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "OzHud"
	local touch = game:GetService("UserInputService").TouchEnabled
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	janitor:Add(gui)

	health = bar(gui, UDim2.new(0, 280, 0, 14), UDim2.fromOffset(20, 16), Color3.fromRGB(158, 40, 34))
	stamina = bar(gui, UDim2.new(0, 230, 0, 10), UDim2.fromOffset(20, 36), Color3.fromRGB(86, 146, 78))

	posture = frame(gui, UDim2.fromOffset(240, 6), UDim2.new(0.5, -120, 1, -96), PANEL)
	posture.Visible = false
	if touch then -- the bottom of the screen belongs to thumbs
		posture.Position = UDim2.new(0.5, -120, 0, 118)
	end
	postureFill = frame(posture, UDim2.fromScale(0, 1), UDim2.fromScale(0.5, 0), TRIM)
	postureFill.AnchorPoint = Vector2.new(0.5, 0)

	bossGroup = Instance.new("CanvasGroup")
	bossGroup.BackgroundTransparency = 1
	bossGroup.AnchorPoint = Vector2.new(0.5, 1)
	bossGroup.Position = if touch then UDim2.new(0.5, 0, 0, 48) else UDim2.new(0.5, 0, 1, -18)
	bossGroup.Size = UDim2.new(0.56, 0, 0, 64)
	bossGroup.GroupTransparency = 1
	bossGroup.Visible = false
	bossGroup.Parent = gui
	bossName = text(bossGroup, UDim2.new(0.75, 0, 0, 26), UDim2.fromOffset(3, 0), 22)
	bossPhase = text(bossGroup, UDim2.new(0.25, -3, 0, 26), UDim2.fromScale(0.75, 0), 17)
	bossPhase.TextXAlignment = Enum.TextXAlignment.Right
	bossBar = bar(bossGroup, UDim2.new(1, -6, 0, 14), UDim2.fromOffset(3, 30), Color3.fromRGB(150, 34, 28))
	local track = frame(bossGroup, UDim2.new(1, -6, 0, 4), UDim2.fromOffset(3, 50), PANEL)
	bossPosture = frame(track, UDim2.fromScale(0, 1), UDim2.new(), Color3.fromRGB(232, 190, 90))

	banner = text(gui, UDim2.new(1, 0, 0, 80), UDim2.new(0, 0, 0.34, 0), 58)
	banner.TextXAlignment = Enum.TextXAlignment.Center
	banner.TextTransparency = 1
	banner.TextStrokeTransparency = 1

	local hint = text(gui, UDim2.fromOffset(640, 20), UDim2.new(1, -650, 0, 12), 16)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	hint.Text = "Q lock · E examine · J journal · LMB combo · R heavy · RMB block · Space jump · X roll · Shift sprint · I gear"
	hint.Visible = not touch
	task.delay(20, function()
		TweenService:Create(hint, TweenInfo.new(2), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end

function HudController.Start()
	janitor:Add(Bridge.onBoss(onBoss))
	janitor:Add(RunService.RenderStepped:Connect(function(dt: number)
		for _, b in { health, stamina, bossBar } do
			b.trail += (b.value - b.trail) * math.min(1, dt * 2.5)
			b.ghost.Size = UDim2.fromScale(b.trail, 1)
		end
	end))
end

function HudController.Destroy()
	janitor:Cleanup()
end

return HudController
