--!strict
-- Story boss HUD: name and epithet, health with a ghost trail and phase notches, the posture bar,
-- and the title card with its short camera move when the fog gate closes behind you.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Bridge = require(Shared.Network.NetworkBridge)
local BossDatabase = require(Shared.Data.BossDatabase)
local Janitor = require(Shared.Util.Janitor)
local G = require(script.Parent.Gilt)
local HUDLayout = require(script.Parent.HUDLayout)
local HudController = require(script.Parent.HUDController)
local CameraController = require(script.Parent.Parent.CameraController)

local GOLD = Color3.fromRGB(214, 176, 104)
local PARCHMENT = Color3.fromRGB(238, 224, 192)
local INK = Color3.fromRGB(18, 14, 10)
local CAMERA_SECONDS = 3.4
local INTRO_CAMERA = "OzStoryBossCamera"
local GHOST_RATE = 0.35 -- fraction of the bar per second

local player = Players.LocalPlayer
local janitor = Janitor.new()
local card = Janitor.new() -- the title card and camera move

local panel: Frame
local title: TextLabel
local status: TextLabel
local track: Frame
local fill: Frame
local ghost: Frame
local posture: Frame
local notches: Frame
local cardName: TextLabel
local cardLine: Frame
local cardEpithet: TextLabel
local cardRoot: Frame
local scale: UIScale
local music: Sound

local shown: string? = nil
local health, trail = 1, 1
local notchKey = ""
local cameraHeld = false

local BossHUDController = {}

local function frame(parent: Instance, position: UDim2, size: UDim2, color: Color3, transparency: number): Frame
	local f = Instance.new("Frame")
	f.Position = position
	f.Size = size
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function label(parent: Instance, position: UDim2, size: UDim2, text: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Position = position
	l.Size = size
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Garamond
	l.TextSize = text
	l.TextColor3 = color
	l.TextStrokeColor3 = INK
	l.TextStrokeTransparency = 0.35
	l.Text = ""
	l.Parent = parent
	return l
end

---------------------------------------------------------------- camera and title card

local function releaseCamera()
	if cameraHeld then
		cameraHeld = false
		RunService:UnbindFromRenderStep(INTRO_CAMERA)
		player:SetAttribute("OZ_Cinematic", nil)
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
		end
	end
end

-- Swings from over the player's shoulder up to the boss and hands control back.
local function frameBoss(model: Model)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local mine = character and character:FindFirstChild("HumanoidRootPart")
	local theirs = model.PrimaryPart
	if not camera or not mine or not mine:IsA("BasePart") or not theirs or player:GetAttribute("OZ_Cinematic") then
		return
	end
	local from = mine.Position
	local toBoss = (theirs.Position - from) * Vector3.new(1, 0, 1)
	if toBoss.Magnitude < 1 then
		return
	end
	local direction = toBoss.Unit
	-- Look up from the sand. Show the sword in profile and leave room for the upper wings.
	local bird = model:GetAttribute("OZ_StoryBoss") == "ankh_vor"
	local side = direction:Cross(Vector3.yAxis)
	local aspect = camera.ViewportSize.X / math.max(camera.ViewportSize.Y, 1)
	local distance = math.clamp((if bird then 50 else 43) / aspect, 36, 53)
	local focus = theirs.Position + Vector3.new(0, if bird then 4 else 9, 0)
	local start = CFrame.lookAt(from - direction * 7 + side * 4 + Vector3.new(0, 1, 0), focus)
	local finish = CFrame.lookAt(theirs.Position - direction * distance + side * (if bird then 10 else 13), focus)
	cameraHeld = true
	player:SetAttribute("OZ_Cinematic", true)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = start
	local began = os.clock()
	RunService:BindToRenderStep(INTRO_CAMERA, Enum.RenderPriority.Camera.Value + 4, function()
		if not cameraHeld then
			return
		end
		local t = math.clamp((os.clock() - began) / (CAMERA_SECONDS * 0.8), 0, 1)
		camera.CFrame = start:Lerp(finish, t * t * (3 - 2 * t))
		if os.clock() - began >= CAMERA_SECONDS then
			releaseCamera()
		end
	end)
end

local function fadeCard(visible: boolean)
	local to = if visible then 0 else 1
	local info = TweenInfo.new(0.8)
	TweenService:Create(cardName, info, { TextTransparency = to, TextStrokeTransparency = if visible then 0.3 else 1 }):Play()
	TweenService:Create(cardEpithet, info, { TextTransparency = to, TextStrokeTransparency = if visible then 0.3 else 1 }):Play()
	TweenService:Create(cardLine, info, { BackgroundTransparency = to, Size = UDim2.new(if visible then 0.4 else 0, 0, 0, 2) }):Play()
end

local function titleCard(id: string, duration: number)
	local entry = BossDatabase.get(id)
	if not entry then
		return
	end
	card:Cleanup()
	releaseCamera()
	cardName.Text = entry.name
	cardEpithet.Text = `— {entry.epithet} —`
	cardRoot.Visible = true
	fadeCard(true)
	card:Add(task.delay(duration - 0.9, fadeCard, false), nil, "fade")
	card:Add(task.delay(duration, function()
		cardRoot.Visible = false
	end), nil, "hide")
end

---------------------------------------------------------------- bar

local function setNotches(thresholds: { number })
	local key = table.concat(thresholds, ",")
	if key == notchKey then
		return
	end
	notchKey = key
	notches:ClearAllChildren()
	for _, threshold in thresholds do
		local notch = frame(notches, UDim2.new(threshold, -1, 0, -3), UDim2.new(0, 3, 1, 6), GOLD, 0)
		notch.Name = "Notch"
		notch.ZIndex = 4
	end
end

local function playMusic(id: string?)
	if not id or id == "" then
		music:Stop()
		music.SoundId = ""
	elseif music.SoundId ~= id then
		music.SoundId = id
		music:Play()
	end
end

local function hide()
	shown = nil
	panel.Visible = false
	CameraController.setPull(0)
	cardRoot.Visible = false
	card:Cleanup()
	releaseCamera()
	playMusic(nil)
end

local function bar(p: Bridge.EncounterPayload)
	local fraction = math.clamp((p.health or 0) / math.max(1, p.maxHealth or 1), 0, 1)
	if shown ~= p.boss then
		shown = p.boss
		trail = fraction
	end
	health = fraction
	panel.Visible = true
	CameraController.setPull(8) -- step back from a colossus
	title.Text = `{p.name}  ·  {p.epithet}`
	fill.Size = UDim2.fromScale(fraction, 1)
	fill.BackgroundColor3 = if p.invulnerable then Color3.fromRGB(112, 104, 100)
		elseif (p.phase or 1) > 1 then Color3.fromRGB(190, 76, 26) else Color3.fromRGB(150, 36, 28)
	local broken = p.staggered == true
	posture.Size = UDim2.fromScale(if broken then 1 else math.clamp((p.posture or 0) / math.max(1, p.maxPosture or 1), 0, 1), 1)
	posture.BackgroundColor3 = if broken then Color3.fromRGB(255, 240, 170) else GOLD
	status.Text = if broken then "POSTURE BROKEN" else string.upper(p.phaseName or "")
	setNotches(p.thresholds or {})
	playMusic(p.music)
end

local function onEncounter(p: Bridge.EncounterPayload)
	if p.kind == "Bar" or p.kind == "Phase" then
		bar(p)
	elseif p.kind == "Intro" and p.boss then
		bar(p)
		if require(Shared.Data.Films)[p.boss.."Intro"] then return end
		titleCard(p.boss, p.duration or 4.5)
		if p.target then
			frameBoss(p.target)
		end
	elseif p.kind == "Death" and p.boss == shown then
		bar(p)
		releaseCamera()
		playMusic(nil)
	elseif p.kind == "Felled" then
		hide()
		HudController.banner(`{p.name} FELLED`, Color3.fromRGB(240, 210, 120), 4)
	elseif p.kind == "Hide" and p.boss == shown then
		hide()
	end
end

function BossHUDController.Init()
	local gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzBossHUD"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	panel = frame(gui, UDim2.new(), UDim2.new(), INK, 1)
	scale = HUDLayout.apply(panel,"Boss",G.small(gui))
	local function layout()
		local size = gui.AbsoluteSize
		local small = G.small(gui)
		HUDLayout.position(panel,"Boss",small)
		scale.Scale = HUDLayout.scale(size.X,size.Y,small)
		if small then
			local lane = G.lane(gui)
			panel.Size = UDim2.fromOffset(math.clamp(lane,172,390)/scale.Scale,60)
			if lane<172 then panel.Position = UDim2.new(.5,0,0,54) end
		end
	end
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	janitor:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout))
	panel.Visible = false
	title = label(panel, UDim2.fromOffset(0, 6), UDim2.new(0.65, 0, 0, 22), 20, PARCHMENT)
	title.TextScaled = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	status = label(panel, UDim2.new(0.67, 0, 0, 6), UDim2.new(0.33, 0, 0, 22), 15, GOLD)
	status.TextScaled = true
	status.TextXAlignment = Enum.TextXAlignment.Right
	track = frame(panel, UDim2.fromOffset(0, 32), UDim2.new(1, 0, 0, 12), INK, 0.15)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(110, 90, 58)
	stroke.Thickness = 1.5
	stroke.Parent = track
	ghost = frame(track, UDim2.new(), UDim2.fromScale(1, 1), PARCHMENT, 0.35)
	fill = frame(track, UDim2.new(), UDim2.fromScale(1, 1), Color3.fromRGB(150, 36, 28), 0)
	fill.ZIndex = 2
	notches = frame(track, UDim2.new(), UDim2.fromScale(1, 1), INK, 1)
	notches.ZIndex = 3
	local postureTrack = frame(panel, UDim2.new(0.15, 0, 0, 49), UDim2.new(0.7, 0, 0, 5), INK, 0.35)
	posture = frame(postureTrack, UDim2.fromScale(0.5, 0), UDim2.fromScale(0, 1), GOLD, 0)
	posture.AnchorPoint = Vector2.new(0.5, 0)
	posture.Position = UDim2.fromScale(0.5, 0)

	cardRoot = frame(gui, UDim2.fromScale(0, 0.58), UDim2.fromScale(1, 0.2), INK, 1)
	cardRoot.Visible = false
	cardName = label(cardRoot, UDim2.new(), UDim2.fromScale(1, 0.55), 58, PARCHMENT)
	cardName.TextScaled = true
	cardLine = frame(cardRoot, UDim2.fromScale(0.5, 0.6), UDim2.new(0, 0, 0, 2), GOLD, 1)
	cardLine.AnchorPoint = Vector2.new(0.5, 0)
	cardEpithet = label(cardRoot, UDim2.fromScale(0, 0.66), UDim2.fromScale(1, 0.24), 26, GOLD)
	cardName.TextTransparency, cardEpithet.TextTransparency = 1, 1

	music = janitor:Add(Instance.new("Sound"))
	music.Name = "OzBossMusic"
	music.Looped = true
	music.Volume = 0.5
	music.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
end

function BossHUDController.Start()
	janitor:Add(Bridge.onEncounter(onEncounter))
	janitor:Add(player.CharacterRemoving:Connect(hide))
	janitor:Add(RunService.Heartbeat:Connect(function(dt)
		if not panel.Visible then
			return
		end
		trail = math.max(health, trail - GHOST_RATE * dt)
		ghost.Size = UDim2.fromScale(trail, 1)
	end))
end

function BossHUDController.Destroy()
	card:Cleanup()
	releaseCamera()
	janitor:Cleanup()
	shown, notchKey = nil, ""
end

return BossHUDController
