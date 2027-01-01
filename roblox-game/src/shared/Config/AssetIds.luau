--!strict
-- Only Roblox-owned library assets (creator "Roblox") and textures that ship inside the engine.

export type SoundDef = { id: string, volume: number, speed: number }

local function s(id: number, volume: number, speed: number): SoundDef
	return { id = "rbxassetid://" .. id, volume = volume, speed = speed }
end

local Assets = {}

-- Each cue is a list of layers played together.
local sounds: { [string]: { SoundDef } } = {
	Swing = { s(12222216, 0.5, 1) }, -- swordslash.wav
	HeavySwing = { s(12222208, 0.7, 0.75) }, -- swordlunge.wav
	Impact = { s(12222046, 0.6, 0.9) }, -- hit.wav
	HeavyImpact = { s(12221984, 0.9, 0.5), s(12222054, 0.5, 0.55) }, -- collide.wav + Kerplunk.wav (stone thud)
	Block = { s(12221984, 0.6, 1.1), s(12222225, 0.3, 0.8) },
	Parry = { s(12222225, 1, 1.7), s(12221976, 0.8, 0.7) }, -- unsheath.wav + clickfast.wav
	GuardBreak = { s(12222005, 0.7, 0.65) }, -- glassbreak.wav
	Slam = { s(12222030, 0.9, 1.3), s(12221984, 1, 0.35) }, -- HalloweenThunder.wav + collide.wav
	Dodge = { s(12222200, 0.5, 1.15) }, -- swoosh.wav
	Windup = { s(12222095, 0.6, 0.55) }, -- Rocket whoosh 01.wav
	Roar = { s(12222030, 1, 0.45) },
	Footstep = { s(12221984, 0.45, 0.4) },
	Victory = { s(12222253, 0.6, 0.8) }, -- victory.wav
	-- story cues, re-pitched from the same library
	Inscribe = { s(12221984, 0.3, 1.9), s(12222200, 0.2, 0.5) },
	Whisper = { s(12222200, 0.4, 0.35) },
	Chime = { s(12222225, 0.5, 0.6) },
	Title = { s(12222030, 0.5, 0.6) },
	Murmur = { s(12221976, 0.18, 0.45) },
}
Assets.Sounds = sounds

local r15: { [string]: string } = {
	Hold = "rbxassetid://507768375",
	Slash = "rbxassetid://522635514",
	Lunge = "rbxassetid://522638767",
}
local r6: { [string]: string } = {
	Hold = "",
	Slash = "rbxassetid://129967390",
	Lunge = "rbxassetid://129967478",
}
Assets.Animations = { R15 = r15, R6 = r6 }

-- Flesh: hit.wav pitched up over a soft splash. Blunt: collide.wav dropped low.
Assets.Sounds.Flesh = { s(12222046, 0.6, 1.05), s(12222054, 0.25, 1.4) }
Assets.Sounds.Blunt = { s(12221984, 0.9, 0.6), s(12222046, 0.4, 0.5) }
Assets.Sounds.Journal = { s(12221976, 0.5, 0.8) } -- clickfast.wav
Assets.Sounds.LockOn = { s(12221976, 0.5, 1.5) }
Assets.Sounds.Discover = { s(12222225, 0.6, 0.5), s(12222200, 0.4, 0.6) } -- unsheath + swoosh

-- Ships inside the engine; looped and pitched down it reads as desert wind.
Assets.WindLoop = "rbxasset://sounds/action_falling.ogg"

Assets.Textures = {
	Spark = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
}

return Assets
