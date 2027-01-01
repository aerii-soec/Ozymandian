--!strict
-- Plays what the server decides: in-world cinematic cues, then for an ending the cutscene, the credits
-- and the request to wake again.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Endings = require(Shared.Data.EndingCutscenes)
local Types = require(Shared.Types.DialogueTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local CinematicController = require(script.Parent.CinematicController)
local CreditsRollUI = require(script.Parent.UI.CreditsRollUI)
local SoundController = require(script.Parent.SoundController)

local janitor = Janitor.new()
local grade = Janitor.new() -- colour grade and voice of the running ending

local EndingController = {}

local function restore()
	grade:Cleanup()
	CinematicController.release("ending")
end

local function play(payload: Types.StoryPayload)
	local ending = Endings.get(payload.id or "")
	local stats = payload.stats
	local anchor = payload.focus
	if not ending or not stats or not anchor then
		return
	end
	CinematicController.cancel()
	grade:Cleanup()

	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "OzEndingGrade"
	tint.Parent = Lighting
	grade:Add(tint)
	local clock = Lighting.ClockTime
	local color = Color3.fromRGB(ending.tint[1], ending.tint[2], ending.tint[3])
	local length = 0
	local shots: { CinematicController.Shot } = {}
	for _, frame in ending.shots do
		length += frame.duration
		table.insert(shots, {
			p0 = anchor + frame.p0, p1 = anchor + frame.p1, p2 = anchor + frame.p2, p3 = anchor + frame.p3,
			lookFrom = anchor + frame.lookFrom, lookTo = anchor + frame.lookTo, duration = frame.duration, fov = frame.fov,
			title = frame.title, subtitle = frame.narration, voice = frame.voice,
		})
	end
	TweenService:Create(tint, TweenInfo.new(6), { TintColor = color, Saturation = -0.15, Contrast = 0.15 }):Play()
	local sky = TweenService:Create(Lighting, TweenInfo.new(length), { ClockTime = ending.clockTime })
	sky:Play()
	grade:Add(function()
		sky:Cancel() -- a skipped cutscene must not leave the sky still turning
		Lighting.ClockTime = clock
	end)

	local flags = payload.flags or {}
	CinematicController.play(shots, function()
		CinematicController.hold("ending", CinematicController.framing(anchor + Vector3.new(0, 6, 0), anchor + Vector3.new(0, 0, 40), 30, 8))
		CreditsRollUI.show(ending.id, stats, flags, function()
			restore()
			janitor:Add(task.spawn(Bridge.storyAction, "Continue", nil, nil), nil, "continue")
		end)
	end, function(shot)
		SoundController.play("Whisper")
		local asset = shot.voice and Endings.VoiceAssets[shot.voice]
		if asset then
			local sound = Instance.new("Sound")
			sound.SoundId = asset
			sound.Parent = SoundService
			sound:Play()
			grade:Add(sound, nil, "voice")
		end
	end)
end

local function onStory(payload: Types.StoryPayload)
	if payload.kind == "Cinematic" and payload.cue then
		CinematicController.cue(payload.cue)
	elseif payload.kind == "Ending" then
		play(payload)
	elseif payload.kind == "Resume" then
		CreditsRollUI.hide()
		CinematicController.cancel()
		grade:Cleanup()
	end
end

function EndingController.Init() end

function EndingController.Start()
	janitor:Add(Bridge.onStory(onStory))
	janitor:Add(grade)
end

function EndingController.Destroy()
	restore()
	janitor:Cleanup()
end

return EndingController
