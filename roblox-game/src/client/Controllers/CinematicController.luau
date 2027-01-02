--!strict
-- The camera sequencer. Letterbox, title cards, cubic Bezier camera moves, and "holds" that frame a
-- speaker or an inscription. While anything here is active, combat input and walking are suspended
-- (the server separately protects the player where it matters).
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Types = require(Shared.Types.DialogueTypes)
local Janitor = require(Shared.Util.Janitor)
local StoryKit = require(script.Parent.UI.StoryKit)
local LockOnController = require(script.Parent.LockOnController)
local SoundController = require(script.Parent.SoundController)

export type Shot = {
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	lookFrom: Vector3,
	lookTo: Vector3,
	duration: number,
	fov: number,
	title: string?,
	subtitle: string?,
	voice: string?,
}

type Sequence = { shots: { Shot }, done: (() -> ())?, onShot: ((Shot) -> ())? }

local BINDING = "OzCinematic"
local SINK = "OzCinematicSink"
local BAR = 0.11

local player = Players.LocalPlayer
local janitor = Janitor.new()
local gui: ScreenGui
local top: Frame
local bottom: Frame
local title: TextLabel
local subtitle: TextLabel
local skipButton: TextButton
local queue: { Sequence } = {}
local current: Sequence? = nil
local index = 0
local elapsed = 0
local holds: { [string]: CFrame } = {}
local holdOrder: { string } = {}
local locked = false
local hidden: { ScreenGui } = {}

local savedCamera, film, animate, acknowledged
local stage = Janitor.new()
local CinematicController = {}

function CinematicController.isActive(): boolean
	return locked
end

function CinematicController.isPlaying(): boolean
	return current ~= nil
end

local function bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: number): Vector3
	local u = 1 - t
	return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end
CinematicController.bezier = bezier

local function fade(label: TextLabel, visible: boolean)
	TweenService:Create(label, TweenInfo.new(0.8), {
		TextTransparency = if visible then 0 else 1, TextStrokeTransparency = if visible then 0.5 else 1,
	}):Play()
end

local function bars(show: boolean)
	local height = if show then BAR else 0
	local info = TweenInfo.new(0.5, Enum.EasingStyle.Sine)
	TweenService:Create(top, info, { Size = UDim2.fromScale(1, height) }):Play()
	TweenService:Create(bottom, info, { Size = UDim2.fromScale(1, height), Position = UDim2.fromScale(0, 1 - height) }):Play()
end

local function lock()
	if locked then
		return
	end
	locked = true
	local cam = workspace.CurrentCamera
	if cam then savedCamera = {cam.CameraType,cam.CameraSubject,cam.FieldOfView} end
	player:SetAttribute("OZ_Cinematic", true)
	LockOnController.release()
	gui.Enabled = true
	bars(true)
	-- The HUD steps out of the frame.
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for _, child in (if playerGui then playerGui:GetChildren() else {}) do
		if child:IsA("ScreenGui") and child.Enabled and child:GetAttribute("OZ_Story") ~= true then
			if child.Name ~= "OzCharacters" and string.sub(child.Name, 1, 2) == "Oz" then
				child.Enabled = false
				table.insert(hidden, child)
			end
		end
	end
	ContextActionService:BindActionAtPriority(SINK, function(_, state, input)
		if state == Enum.UserInputState.Begin and current and input
			and (input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonB) then
			CinematicController.skip()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 20,
		Enum.KeyCode.Space, Enum.KeyCode.X, Enum.KeyCode.E, Enum.KeyCode.Q, Enum.KeyCode.Tab, Enum.KeyCode.R, Enum.KeyCode.F,
		Enum.KeyCode.G, Enum.KeyCode.C, Enum.KeyCode.I, Enum.KeyCode.M, Enum.KeyCode.J, Enum.KeyCode.LeftShift,
		Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonR1,
		Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR3)
end

local function unlock()
	if not locked or current or #holdOrder > 0 then
		return
	end
	locked = false
	player:SetAttribute("OZ_Cinematic", nil)
	ContextActionService:UnbindAction(SINK)
	bars(false)
	skipButton.Visible = false
	title.TextTransparency, subtitle.TextTransparency = 1, 1
	title.TextStrokeTransparency, subtitle.TextStrokeTransparency = 1, 1
	for _, screen in hidden do
		screen.Enabled = true
	end
	table.clear(hidden)
	local camera = workspace.CurrentCamera
	if camera and savedCamera then
		camera.CameraType = savedCamera[1]
		if savedCamera[2] and savedCamera[2].Parent then camera.CameraSubject = savedCamera[2] end
		camera.FieldOfView = savedCamera[3]
	end
end

local function beginShot(sequence: Sequence)
	local shot = sequence.shots[index]
	elapsed = 0
	title.Text = shot.title or ""
	subtitle.Text = shot.subtitle or ""
	title.TextTransparency, subtitle.TextTransparency = 1, 1
	fade(title, shot.title ~= nil)
	fade(subtitle, shot.subtitle ~= nil)
	if shot.title then
		SoundController.play("Title")
	end
	if sequence.onShot then
		sequence.onShot(shot)
	end
end

local function nextSequence()
	current = table.remove(queue, 1)
	local sequence = current
	if not sequence then
		skipButton.Visible = false
		unlock()
		return
	end
	lock()
	skipButton.Visible = true
	index = 1
	beginShot(sequence)
end

local function finish()
	local sequence = current
	current = nil
	title.Text, subtitle.Text = "", ""
	if sequence and sequence.done then
		sequence.done()
	end
	if not current then
		nextSequence()
	end
end

function CinematicController.play(shots: { Shot }, done: (() -> ())?, onShot: ((Shot) -> ())?)
	table.insert(queue, { shots = shots, done = done, onShot = onShot })
	if not current then
		nextSequence()
	end
end

-- Ends the running sequence at once (its completion callback still runs).
function CinematicController.skip()
	if current then
		finish()
	end
end

-- Keeps the camera on a composed view until released.
function CinematicController.hold(tag: string, view: CFrame)
	if not holds[tag] then
		table.insert(holdOrder, tag)
	end
	holds[tag] = view
	lock()
end

function CinematicController.release(tag: string)
	if not holds[tag] then
		return
	end
	holds[tag] = nil
	local at = table.find(holdOrder, tag)
	if at then
		table.remove(holdOrder, at)
	end
	unlock()
end

function CinematicController.cancel()
	stage:Cleanup()
	film,animate = nil,nil
	table.clear(queue)
	current = nil
	table.clear(holds)
	table.clear(holdOrder)
	unlock()
end

-- A view of `focus` from the side the viewer is standing on.
function CinematicController.framing(focus: Vector3, from: Vector3, distance: number, height: number): CFrame
	local away = (from - focus) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.5 then away.Unit else Vector3.new(0, 0, 1)
	return CFrame.lookAt(focus + away * distance + Vector3.new(0, height, 0), focus)
end

local function viewer(): Vector3
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else Vector3.zero
end

-- Short in-world moments the server asks for.
function CinematicController.cue(cue: Types.CinematicCue)
	local focus = cue.focus
	local away = (viewer() - focus) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.5 then away.Unit else Vector3.new(0, 0, 1)
	local side = Vector3.new(-away.Z, 0, away.X)
	local function up(y: number): Vector3
		return Vector3.new(0, y, 0)
	end
	local function one(near: number, far: number, sweep: number, height: number, duration: number): Shot
		return {
			p0 = focus + away * far + up(2), p1 = focus + away * far + side * sweep + up(3),
			p2 = focus + away * near + side * sweep + up(height), p3 = focus + away * near + up(height),
			lookFrom = focus, lookTo = focus + up(1.5), duration = duration, fov = 60,
			title = cue.title, subtitle = cue.subtitle,
		}
	end
	local shot: Shot
	if cue.id == "BossIntro" then
		shot = one(17, 34, 14, 7, 3.4)
		SoundController.play("Roar")
	elseif cue.id == "BossDefeat" then
		shot = one(24, 14, -10, 12, 3)
		SoundController.play("Victory")
	elseif cue.id == "Monolith" then
		shot = one(12, 16, 12, 4, 2.6)
		SoundController.play("Chime")
	elseif cue.id == "Invasion" then
		shot = one(9, 16, 4, 3, 3)
		SoundController.play("Roar")
	else -- Fog
		shot = one(44, 58, 6, 14, 2.4)
		SoundController.play("Whisper")
	end
	CinematicController.play({ shot },function()
		task.spawn(function() require(Shared.Network.NetworkBridge).call("EndCue",{id=cue.id}) end)
	end)
end

local function poll()
	local token = player:GetAttribute("OZ_Film")
	if token == film then return end
	if film then CinematicController.cancel() end
	if not token then acknowledged = nil return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local origin = player:GetAttribute("OZ_Focus")
	if not root or not origin or not hum or hum.Health<=0 or acknowledged==token then return end
	local selectGui = player.PlayerGui:FindFirstChild("OzCharacters")
	if selectGui and selectGui.Enabled then return end
	CinematicController.cancel()
	film = token
	local set = stage:Add(Instance.new("Folder"))
	set.Name,set.Parent = "Memory",workspace
	local fields = string.split(token,"/")
	local ok,shots,motion,marker = pcall(function()
		return require(script.Parent.FilmStage).make(set,fields[1],fields[2]=="short",origin,stage)
	end)
	if not ok then
		warn("Film fallback", shots)
		stage:Cleanup()
		local p = root.Position+Vector3.new(3,3,7)
		shots = {{duration=3,p0=p,p1=p,p2=p,p3=p,lookFrom=root.Position,lookTo=root.Position,fov=60,title="Memory obscured"}}
	end
	animate = motion
	CinematicController.play(shots,function()
		stage:Cleanup()
		animate,acknowledged = nil,token
		task.spawn(function() require(Shared.Network.NetworkBridge).call("EndCue",{id=token}) end)
	end,marker)
end

local function render(dt: number)
	poll()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local sequence = current
	if sequence then
		local shot = sequence.shots[index]
		elapsed += dt
		local t = math.clamp(elapsed / shot.duration, 0, 1)
		local eased = TweenService:GetValue(t, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		local position = bezier(shot.p0, shot.p1, shot.p2, shot.p3, eased)
		local aim = shot.lookFrom:Lerp(shot.lookTo, eased)
		local fov = shot.fov
		if animate then
			-- Actors follow shot time independently of the eased camera rail.
			local ok, eye, subject, lens = pcall(animate, index, eased, math.min(elapsed, shot.duration))
			if not ok then
				warn("Film presentation failed", index, eye)
				finish()
				return
			elseif eye then
				position, aim, fov = eye, subject, lens
			end
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(position, aim)
		camera.FieldOfView = fov
		if t >= 1 then
			if index < #sequence.shots then
				index += 1
				beginShot(sequence)
			else
				finish()
			end
		end
		return
	end
	local tag = holdOrder[#holdOrder]
	if tag then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = camera.CFrame:Lerp(holds[tag], 1 - math.exp(-6 * dt))
		camera.FieldOfView = 60
	end
end

function CinematicController.Init()
	gui = janitor:Add(StoryKit.screen("OzCinema", 8))
	gui:SetAttribute("OZ_Story", true)
	top = StoryKit.frame(gui, UDim2.fromScale(1, 0), UDim2.new(), Color3.new(0, 0, 0))
	bottom = StoryKit.frame(gui, UDim2.fromScale(1, 0), UDim2.fromScale(0, 1), Color3.new(0, 0, 0))
	title = StoryKit.text(gui, UDim2.fromScale(0.9, 0.1), UDim2.fromScale(0.05, 0.14), 40)
	title.TextColor3 = StoryKit.GOLD
	subtitle = StoryKit.text(gui, UDim2.fromScale(0.84, 0.20), UDim2.fromScale(0.08, 0.66), 22, Enum.Font.Fondamento)
	title.TextTransparency, subtitle.TextTransparency = 1, 1
	subtitle.TextWrapped,subtitle.TextScaled,title.TextScaled = true,true,true
	skipButton = StoryKit.button(gui, "Skip", UDim2.fromOffset(90, 44), UDim2.new(1, -104, 1, -48), 16)
	skipButton.Visible = false
	gui.Parent = player:WaitForChild("PlayerGui")
end

function CinematicController.Start()
	RunService:BindToRenderStep(BINDING, Enum.RenderPriority.Camera.Value + 2, render)
	janitor:Add(function()
		RunService:UnbindFromRenderStep(BINDING)
		CinematicController.cancel()
	end)
	janitor:Add(skipButton.Activated:Connect(CinematicController.skip))
	janitor:Add(player.CharacterAdded:Connect(CinematicController.cancel))
end

function CinematicController.Destroy()
	janitor:Cleanup()
end

return CinematicController
