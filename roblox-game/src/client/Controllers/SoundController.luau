--!strict
-- Independent voice budgets keep a crowd of impacts from cutting off UI or story cues.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Ozymandian.Shared
local Assets = require(Shared.Config.AssetIds)
local Presentation = require(Shared.Config.CombatPresentation)

local SoundController = {}
type Voice = { sound: Sound, anchor: Part?, started: number }
local world: { Voice } = {}
local interface: { Voice } = {}
local group: SoundGroup? = nil
local preload: thread? = nil
local RANGE = 165
local silentOpening = false

-- Discard old one-shots, including menu sounds still loading. Never queue
-- missed effects for playback when the player skips or returns to the world.
function SoundController.silenceOpening(silent: boolean)
	silentOpening = silent
	if silent then
		for _, pool in {world, interface} do
			for _, voice in pool do voice.sound:Stop() end
		end
	end
end

local function reserve(spatial: boolean, now: number): Voice
	local pool = if spatial then world else interface
	local capacity = if spatial then 28 else 8
	local oldest = pool[1]
	for _, voice in pool do
		-- Allow a newly started layer time to load even if IsPlaying is still false.
		if now - voice.started > 0.18 and not voice.sound.IsPlaying then
			return voice
		end
		if voice.started < oldest.started then oldest = voice end
	end
	if #pool >= capacity then return oldest end
	local sound = Instance.new("Sound")
	sound.SoundGroup = group
	sound.RollOffMinDistance = 16
	sound.RollOffMaxDistance = RANGE
	local anchor: Part? = nil
	if spatial then
		local p = Instance.new("Part")
		p.Name = "OzAudio"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.one * 0.2
		p.Parent = workspace
		anchor = p
	end
	sound.Parent = anchor or SoundService
	local voice: Voice = { sound = sound, anchor = anchor, started = now }
	table.insert(pool, voice)
	return voice
end

function SoundController.play(cue: string, position: Vector3?, pitch: number?)
	if silentOpening then return end
	local layers = Assets.Sounds[cue]
	if not layers then return end
	local camera = workspace.CurrentCamera
	if position and camera and (position - camera.CFrame.Position).Magnitude > RANGE then return end
	local now = os.clock()
	-- Vary a whole cue together to preserve the tuning between layers.
	local speed = (pitch or 1) * (if position then 0.965 + math.random() * 0.07 else 1)
	for _, def in layers do
		local voice = reserve(position ~= nil, now)
		local sound = voice.sound
		sound:Stop()
		voice.started = now
		if position and voice.anchor then voice.anchor.Position = position end
		sound.Name = cue
		if sound.SoundId ~= def.id then sound.SoundId = def.id end
		sound.Volume = def.volume
		sound.PlaybackSpeed = def.speed * speed
		sound:Play()
	end
end

function SoundController.swing(attacker: Model?, position: Vector3, action: string?, heavy: boolean)
	local class = attacker and attacker:GetAttribute("OZ_WeaponClass")
	local cue, pitch = Presentation.swing(class, action, heavy)
	SoundController.play(cue, position, pitch)
end

function SoundController.Init()
	local effects = Instance.new("SoundGroup")
	effects.Name = "OzEffects"
	effects.Volume = 0.85
	effects.Parent = SoundService
	group = effects
	preload = task.spawn(function()
		local ids: { string } = {}
		local seen: { [string]: boolean } = {}
		for _, layers in Assets.Sounds do
			for _, def in layers do
				if not seen[def.id] then
					seen[def.id] = true
					table.insert(ids, def.id)
				end
			end
		end
		pcall(function() ContentProvider:PreloadAsync(ids) end)
	end)
end

function SoundController.Start() end

function SoundController.Destroy()
	if preload then pcall(task.cancel, preload) end
	preload = nil
	for _, voice in world do
		if voice.anchor then voice.anchor:Destroy() end
	end
	for _, voice in interface do voice.sound:Destroy() end
	table.clear(world)
	table.clear(interface)
	if group then group:Destroy() end
	group = nil
end

return SoundController
