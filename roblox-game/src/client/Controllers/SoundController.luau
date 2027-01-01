--!strict
-- Plays layered cues from Roblox library assets, positionally or in the listener's head.
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(ReplicatedStorage.Ozymandian.Shared.Config.AssetIds)

local SoundController = {}

function SoundController.play(cue: string, position: Vector3?, pitch: number?)
	local layers = Assets.Sounds[cue]
	if not layers then
		return
	end
	local parent: Instance = SoundService
	local anchor: Part? = nil
	if position then
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.Size = Vector3.one * 0.2
		p.CFrame = CFrame.new(position)
		p.Parent = workspace
		Debris:AddItem(p, 5)
		anchor = p
		parent = p
	end
	for _, def in layers do
		local sound = Instance.new("Sound")
		sound.SoundId = def.id
		sound.Volume = def.volume
		sound.PlaybackSpeed = def.speed * (pitch or 1) * (0.95 + math.random() * 0.1)
		sound.RollOffMinDistance = 16
		sound.RollOffMaxDistance = 160
		sound.Parent = parent
		sound:Play()
		if not anchor then
			Debris:AddItem(sound, 5)
		end
	end
end

local preload: thread? = nil

function SoundController.Init()
	preload = task.spawn(function()
		local ids: { string } = {}
		for _, layers in Assets.Sounds do
			for _, def in layers do
				table.insert(ids, def.id)
			end
		end
		pcall(function()
			ContentProvider:PreloadAsync(ids)
		end)
	end)
end

function SoundController.Start() end

function SoundController.Destroy()
	local thread = preload
	if thread then
		preload = nil
		pcall(task.cancel, thread)
	end
end

return SoundController
