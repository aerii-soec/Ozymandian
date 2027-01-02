--!strict
-- Sky, haze, colour grade, blowing sand and wind, with a shared sandstorm cycle.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Assets = require(Shared.Config.AssetIds)
local DuneMath = require(Shared.World.DuneMath)
local Janitor = require(Shared.Util.Janitor)

local janitor = Janitor.new()
local atmosphere: Atmosphere
local grade: ColorCorrectionEffect
local source: Part
local grains: ParticleEmitter
local clouds: ParticleEmitter
local wind: Sound
local ChapterSound=require(Shared.Config.ChapterSound)
local player=game:GetService("Players").LocalPlayer
local score: Sound
local lastDistrict,lastKey
local density = 1

local AtmosphereController = {}

local function emitter(texture: string, size: NumberSequence, opacity: number, lifetime: NumberRange, speed: NumberRange): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = ColorSequence.new(Color3.fromRGB(222, 188, 132))
	e.Size = size
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, opacity),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = lifetime
	e.Speed = speed
	e.EmissionDirection = Enum.NormalId.Right
	e.SpreadAngle = Vector2.new(8, 8)
	e.Acceleration = Vector3.new(6, -0.4, 1.5)
	e.Rate = 0
	e.Parent = source
	return e
end

function AtmosphereController.Init()
	atmosphere = janitor:Add(Instance.new("Atmosphere"))
	atmosphere.Color = Color3.fromRGB(226, 190, 140)
	atmosphere.Decay = Color3.fromRGB(150, 100, 70)
	atmosphere.Glare = 0.4
	atmosphere.Parent = Lighting

	local sky = janitor:Add(Instance.new("Sky"))
	sky.SunAngularSize = 26
	sky.StarCount = 3000
	sky.Parent = Lighting

	grade = janitor:Add(Instance.new("ColorCorrectionEffect"))
	grade.Name = "OzGrade"
	grade.Parent = Lighting

	local rays = janitor:Add(Instance.new("SunRaysEffect"))
	rays.Intensity = 0.08
	rays.Parent = Lighting

	source = janitor:Add(Instance.new("Part"))
	source.Name = "OzSandWind"
	source.Anchored = true
	source.CanCollide = false
	source.CanQuery = false
	source.CanTouch = false
	source.Transparency = 1
	source.Size = Vector3.new(30, 24, 90)
	source.Parent = workspace

	grains = emitter(Assets.Textures.Spark, NumberSequence.new(0.18), 0.3, NumberRange.new(1.5, 2.5), NumberRange.new(14, 22))
	clouds = emitter(Assets.Textures.Smoke, NumberSequence.new(5, 12), 0.86, NumberRange.new(3, 5), NumberRange.new(8, 14))

	score=janitor:Add(Instance.new("Sound"))
	score.Name,score.Looped,score.Volume,score.Parent="Chapter score",true,.25,SoundService
	wind = janitor:Add(Instance.new("Sound"))
	wind.Name = "OzWind"
	wind.SoundId = Assets.WindLoop
	wind.Looped = true
	wind.PlaybackSpeed = 0.55
	wind.Volume = 0.1
	wind.Parent = SoundService

	-- phones get half the particles
	density = if UserInputService.TouchEnabled then 0.5 else 1
end

local function update()
	local storm = DuneMath.storm(workspace:GetServerTimeNow())
	atmosphere.Density = 0.28 + storm * 0.3
	atmosphere.Haze = 1.6 + storm * 5
	atmosphere.Offset = 0.15
	grade.Contrast = 0.08 - storm * 0.06
	grade.Saturation = -0.06 - storm * 0.2
	grains.Rate = (25 + storm * 260) * density
	clouds.Rate = (2 + storm * 34) * density
	local district=player:GetAttribute("OZ_District") or "Threshold Camp"
	local film=player:GetAttribute("OZ_Film")
	local hero=player.Character
	local mix,key,volume=ChapterSound.mix(district,film,player:GetAttribute("OZ_Arena") or (hero and hero:GetAttribute("OZ_State")=="LightAttacking"))
	wind.PlaybackSpeed,wind.Volume=mix[1],(mix[2]+storm*.5)*volume
	if district~=lastDistrict and not film then
		lastDistrict=district
		require(script.Parent.SoundController).play(mix[3],nil,mix[1]+.5)
	end
	if lastKey~=key then
		lastKey=key
		score:Stop()
		local track=ChapterSound.score[key]
		if track and track~="" then score.SoundId=track score:Play() end
	end
	local camera = workspace.CurrentCamera
	if camera then
		-- upwind of the viewer, so the sand blows across the screen
		source.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(-42, 2, 0))
	end
end

-- All five stanzas: the sky turns to a long red dusk.
function AtmosphereController.climax()
	local slow = TweenInfo.new(8, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, slow, { ClockTime = 17.9 }):Play()
	TweenService:Create(grade, slow, { TintColor = Color3.fromRGB(255, 214, 196) }):Play()
end

function AtmosphereController.Start()
	wind:Play()
	janitor:Add(RunService.Heartbeat:Connect(update))
end

function AtmosphereController.Destroy()
	janitor:Cleanup()
end

return AtmosphereController
