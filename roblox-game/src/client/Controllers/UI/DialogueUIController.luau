--!strict
-- Letterboxed conversations: typewriter lines, voice hooks and branching choices. Also shows each NPC
-- only where they stand in this player's story.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local NPCs = require(Shared.Data.NPCDatabase)
local Types = require(Shared.Types.DialogueTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local StoryKit = require(script.Parent.StoryKit)
local CinematicController = require(script.Parent.Parent.CinematicController)
local SoundController = require(script.Parent.Parent.SoundController)

local KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5, [Enum.KeyCode.Six] = 6, [Enum.KeyCode.Seven] = 7, [Enum.KeyCode.Eight] = 8,
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local line = Janitor.new() -- the current node
local gui: ScreenGui
local speaker: TextLabel
local subtitle: TextLabel
local body: TextLabel
local choices: ScrollingFrame
local panel: Frame
local view: Types.DialogueView? = nil
local finishLine: (() -> ())? = nil
local typed = false
local busy = false
local voiceSound: Sound? = nil
local voiceListeners: { (key: string, text: string) -> () } = {}
local sinceVisibility = 1

local DialogueUIController = {}

-- Hook for a voice-over system: called once per line with its script key.
function DialogueUIController.onVoice(listener: (key: string, text: string) -> ()): () -> ()
	table.insert(voiceListeners, listener)
	return function()
		local at = table.find(voiceListeners, listener)
		if at then
			table.remove(voiceListeners, at)
		end
	end
end

function DialogueUIController.isOpen(): boolean
	return view ~= nil
end

local function stopVoice()
	local sound = voiceSound
	voiceSound = nil
	if sound then
		sound:Destroy()
	end
end

function DialogueUIController.close()
	if not view then
		return
	end
	view = nil
	line:Cleanup()
	stopVoice()
	gui.Enabled = false
	GuiService.SelectedObject = nil
	CinematicController.release("dialogue")
end

function DialogueUIController.choose(index: number)
	local current = view
	if not current or busy then
		return
	end
	if not typed then
		if finishLine then
			finishLine()
		end
		return
	end
	local option = current.choices[index]
	if not option or option.locked then
		return
	end
	busy = true
	SoundController.play("Journal")
	janitor:Add(task.spawn(function()
		Bridge.storyAction("Choose", option.id)
		busy = false
	end), nil, "choose")
end

local G = require(script.Parent.Gilt)
local function showChoices(current: Types.DialogueView)
	local first: TextButton? = nil
	for index, option in current.choices do
		local label = if option.locked then `{index}.  {option.text}  —  {option.hint or "locked"}` else `{index}.  {option.text}`
		local button = line:Add(StoryKit.button(choices, label, UDim2.new(1, -8, 0, 46), UDim2.new(), 18))
		button.LayoutOrder = index
		button.TextColor3 = if option.locked then StoryKit.FADED else StoryKit.PARCHMENT
		button.AutoButtonColor = not option.locked
		line:Add(button.Activated:Connect(function()
			DialogueUIController.choose(index)
		end))
		first = first or (if option.locked then nil else button)
	end
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = first
	end
end

local function playVoice(current: Types.DialogueView)
	for _, listener in table.clone(voiceListeners) do
		task.spawn(listener, current.voice, current.text)
	end
	stopVoice()
	local asset = NPCs.VoiceAssets[current.voice]
	if asset then
		local sound = Instance.new("Sound")
		sound.SoundId = asset
		sound.Parent = SoundService
		sound:Play()
		voiceSound = sound
	end
end

local function open(current: Types.DialogueView)
	line:Cleanup()
	view, typed = current, false
	gui.Enabled = true
	speaker.Text = current.speaker
	subtitle.Text = current.title

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local from = if root and root:IsA("BasePart") then root.Position else current.focus + Vector3.new(0, 0, 8)
	-- over the player's shoulder, looking slightly below the speaker so they sit above the text box
	local framed = CinematicController.framing(current.focus + Vector3.new(0, 1, 0), from, 10, 2)
	CinematicController.hold("dialogue", framed * CFrame.Angles(math.rad(-9), math.rad(6), 0))

	playVoice(current)
	finishLine = StoryKit.typewriter(line, body, current.text, 42, nil, function()
		typed = true
		showChoices(current)
	end)
end

local function onStory(payload: Types.StoryPayload)
	if payload.kind == "Dialogue" and payload.view then
		open(payload.view)
	elseif payload.kind == "DialogueEnd" or payload.kind == "Ending" then
		DialogueUIController.close()
	end
end

-- The server sets OZ_Npc_<id> to the spot that is current for this player; hide the rest locally.
local function refreshNpcs()
	local folder = workspace:FindFirstChild("OzNPCs")
	if not folder then
		return
	end
	for _, model in folder:GetChildren() do
		local id = model:GetAttribute("OZ_Npc")
		if type(id) ~= "string" then continue end
		local present = player:GetAttribute("OZ_Npc_" .. id) == model:GetAttribute("OZ_Spot")
		if model:GetAttribute("OZ_Shown") ~= present then
			model:SetAttribute("OZ_Shown", present)
			for _, part in model:GetChildren() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = if present then 0 else 1
					part.CanCollide = present and part.Name == "UpperTorso"
				end
			end
			local torso = model:FindFirstChild("UpperTorso")
			local tag = torso and torso:FindFirstChild("Nameplate")
			if tag and tag:IsA("BillboardGui") then
				tag.Enabled = present
			elseif torso and present then
				local board = Instance.new("BillboardGui")
				board.Name = "Nameplate"
				board.Size = UDim2.fromOffset(126, 21)
				board.StudsOffset = Vector3.new(0, 3.45, 0)
				board.MaxDistance = 40
				board.Parent = torso
				local profile = NPCs.Profiles[id :: string]
				local name = StoryKit.text(board, UDim2.fromScale(1, 1), UDim2.new(), 18)
				name.Text = profile.name
				G.fit(name,15)
				name.BackgroundColor3,name.BackgroundTransparency=G.ink,.27
				G.round(name,9)
				G.rim(name,G.bronze)
				name.TextStrokeTransparency = 0.4
			end
		end
	end
end

function DialogueUIController.Init()
	gui = janitor:Add(StoryKit.screen("OzDialogue", 10))
	gui:SetAttribute("OZ_Story", true)
	G.scrim(gui)
	panel = StoryKit.frame(gui, UDim2.new(.92,0,.52,0), UDim2.fromScale(.5,.98), StoryKit.PANEL,.06)
	panel.AnchorPoint=Vector2.new(.5,1)
	local bounds = Instance.new("UISizeConstraint")
	bounds.MaxSize=Vector2.new(818,390)
	bounds.Parent=panel
	local function layout()
		bounds.MinSize = Vector2.new(0,math.clamp(gui.AbsoluteSize.Y-12,0,246))
	end
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	StoryKit.stroke(panel)
	speaker = StoryKit.text(panel, UDim2.new(1, -32, 0, 24), UDim2.fromOffset(16, 6), 22)
	speaker.TextColor3 = StoryKit.GOLD
	speaker.TextXAlignment = Enum.TextXAlignment.Left
	subtitle = StoryKit.text(panel, UDim2.new(1, -32, 0, 16), UDim2.fromOffset(16, 30), 13)
	subtitle.TextColor3 = StoryKit.FADED
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	body = StoryKit.text(panel, UDim2.new(1, -32, .55, -52), UDim2.fromOffset(16, 50), 19)
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	choices = StoryKit.scroll(panel, UDim2.new(1, -24, .45, -8), UDim2.new(0, 12, .55, 0))
	G.fit(body,19,11)
	StoryKit.list(choices, 5)
	gui.Parent = player:WaitForChild("PlayerGui")
	layout()
	janitor:Add(line)
end

-- Local presentation only. Follow a visitor with the eyes and neck first,
-- then the waist and hips. Preserve the server's interaction anchor.
local rest=setmetatable({},{__mode="k"})
local function lookAtVisitor(model,now,dt)
	local base=model:FindFirstChild("HumanoidRootPart")
	local hero=player.Character
	local visitor=hero and hero:FindFirstChild("HumanoidRootPart")
	if not base or not visitor then return end
	local delta=base.CFrame:PointToObjectSpace(visitor.Position)
	local distance=delta.Magnitude
	if distance>55 then return end
	local home=rest[model]
	if not home then
		local motors={}
		local neutral={}
		for _,part in model:GetChildren() do
			local joint=part:FindFirstChildOfClass("Motor6D")
			if joint then
				motors[joint.Name]=joint
				neutral[joint.Name]=joint.C0
			end
		end
		if not motors.Root or not motors.Waist or not motors.Neck then return end
		home={motors=motors,neutral=neutral}
		rest[model]=home
	end
	local function pose(name,rotation,rate)
		local joint=home.motors[name]
		if not joint then return end
		joint.C0=joint.C0:Lerp(home.neutral[name]*rotation,1-math.exp(-rate*dt))
	end
	local attentive=view and (view.focus-base.Position).Magnitude<6
	local phase=now*1.65+base.Position.X
	local weight=math.clamp((16-distance)/4,0,1)
	local yaw=math.atan2(-delta.X,-delta.Z)*weight
	local pitch=math.clamp(math.atan2(delta.Y,math.max(distance,.1)),-.29,.3)*weight
	local glance=math.clamp(yaw,-.56,.56)
	local twist=math.clamp(yaw-glance,-.36,.36)
	local nod=if attentive then .069*math.sin(phase*3)-.09 else .025*math.cos(phase)
	pose("Root",CFrame.Angles(0,yaw-glance-twist,0),4.4)
	pose("Waist",CFrame.Angles(.018*math.sin(phase),twist,.012*math.cos(phase*.61)),6)
	pose("Neck",CFrame.Angles(nod+pitch,glance+.026*math.sin(phase),.023*math.sin(phase)),10)
	local id=model:GetAttribute("OZ_Npc")
	for _,side in {"Left","Right"} do
		if (id=="Mika" and side=="Right") or (id=="Kaelen" and side=="Left") then continue end
		local beat=if side=="Left" then phase else phase+2.3
		local gesture=if attentive then .5+.5*math.sin(beat*1.7) else 0
		pose(side.."Shoulder",CFrame.Angles(.029*math.sin(beat)+.14*gesture,0,0),6)
		pose(side.."Elbow",CFrame.Angles(.033*math.sin(beat-.48)+.42*gesture,0,0),5)
		pose(side.."Wrist",CFrame.Angles(-.18*gesture,0,.052*math.sin(beat-.85)),4)
	end
end

function DialogueUIController.Start()
	janitor:Add(RunService.PreSimulation:Connect(function(dt)
		local now=os.clock()
		local folder=workspace:FindFirstChild("OzNPCs")
		if folder then
			for _,npc in folder:GetChildren() do if npc:GetAttribute("OZ_Shown") then lookAtVisitor(npc,now,dt) end end
		end
		local objects=workspace:FindFirstChild("OzWorldObjects")
		local traveller=objects and objects:FindFirstChild("Traveller")
		if traveller and traveller:IsA("Model") then lookAtVisitor(traveller,now,dt) end
	end))
	janitor:Add(Bridge.onStory(onStory))
	janitor:Add(UserInputService.InputBegan:Connect(function(input)
		if not view then
			return
		end
		local number = KEYS[input.KeyCode]
		if number then
			DialogueUIController.choose(number)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if not typed and finishLine then
				finishLine()
			end
		elseif input.KeyCode == Enum.KeyCode.Backspace then
			DialogueUIController.close()
			janitor:Add(task.spawn(Bridge.storyAction, "Close", nil, nil), nil, "close")
		end
	end))
	janitor:Add(player.CharacterAdded:Connect(DialogueUIController.close))
	janitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		sinceVisibility += dt
		if sinceVisibility >= 0.2 then
			sinceVisibility = 0
			refreshNpcs()
		end
	end))
end

function DialogueUIController.Destroy()
	DialogueUIController.close()
	janitor:Cleanup()
	table.clear(voiceListeners)
end

return DialogueUIController
