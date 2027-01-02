--!strict
-- Only Roblox-owned library assets (creator "Roblox") and textures that ship inside the engine.

export type SoundDef = { id: string, volume: number, speed: number }

local function s(id: number, volume: number, speed: number): SoundDef
	return { id = "rbxassetid://" .. id, volume = volume, speed = speed }
end

local function builtin(file: string, volume: number, speed: number): SoundDef
	return { id = "rbxasset://sounds/" .. file, volume = volume, speed = speed }
end

local Assets = {}

-- Each cue is a list of layers played together.
local sounds: { [string]: { SoundDef } } = {
	Swing = { s(12222216, 0.5, 1) }, -- swordslash.wav
	HeavySwing = { s(12222208, 0.7, 0.75) }, -- swordlunge.wav
	KnifeCut = { s(12222216, 0.42, 1.25) },
	PoleSweep = { s(12222200, 0.42, 1.05), s(12222208, 0.24, 1.2) },
	GreatCut = { s(12222208, 0.56, 0.85), s(12222200, 0.32, 0.75) },
	Finisher = { s(12222216, 0.55, 0.9), s(12222200, 0.35, 0.74) },
	ChargeReady = { s(12222225, 0.38, 1.38), s(12221976, 0.26, 0.82) },
	Counter = { s(12222225, 0.44, 1.28), s(12222208, 0.48, 1.24) },
	SandCleave = { s(12222208, 0.58, 0.72), builtin("action_jump_land.mp3", 0.34, 0.7) },
	HammerRush = {s(12222200,.52,.66),s(12221984,.17,.74)},
	BowLoose = {s(12221976,.45,1.44),s(12222200,.47,1.78)},
	GlassCast = {s(12222005,.19,1.65),s(12222095,.42,1.61)},
	EmberCast = {s(12222200,.41,.84),builtin("impact_explosion_03.mp3",.18,1.65)},
	PiercingGale = { s(12222095, 0.49, 1.45), s(12222216, 0.41, 1.35) },
	StoneHit = { s(12221984, 0.52, 0.83), s(12222005, 0.18, 1.45) },
	WoodHit = { s(12222046, 0.44, 0.75), s(12221976, 0.3, 0.52) },
	FeatherHit = { s(12222046, 0.43, 1.18), builtin("action_get_up.mp3", 0.23, 1.32) },
	BodyThud = { builtin("action_jump_land.mp3", 0.56, 0.62) },
	Impact = { s(12222046, 0.6, 0.9) }, -- hit.wav
	HeavyImpact = { s(12221984, 0.9, 0.5), s(12222054, 0.5, 0.55) }, -- collide.wav + Kerplunk.wav (stone thud)
	Block = { s(12221984, 0.6, 1.1), s(12222225, 0.3, 0.8) },
	Parry = { s(12222225, 1, 1.7), s(12221976, 0.8, 0.7) }, -- unsheath.wav + clickfast.wav
	GuardBreak = { s(12222005, 0.7, 0.65) }, -- glassbreak.wav
	Slam = { s(12222030, 0.9, 1.3), s(12221984, 1, 0.35) }, -- HalloweenThunder.wav + collide.wav
	Dodge = { s(12222200, 0.5, 1.15) }, -- swoosh.wav
	Backstep = { builtin("action_jump.mp3", 0.32, 1.12) },
	Slide = { builtin("action_get_up.mp3", 0.42, 0.62), s(12222200, 0.24, 0.8) },
	AirDash = { s(12222095, 0.4, 1.34), s(12222200, 0.45, 1.32) },
	Evade = { s(12222200, 0.34, 1.7) },
	-- Sentry stone and steel, Scourge wingbeats and high metallic cries.
	StoneDraw = { s(12222225, 0.36, 0.52), s(12221984, 0.37, 0.45) },
	SandRumble = { builtin("impact_explosion_03.mp3", 0.33, 0.52), s(12222095, 0.31, 0.65) },
	SentrySlam = { builtin("impact_explosion_03.mp3", 0.63, 0.71), s(12221984, 0.56, 0.48) },
	Wingbeat = { s(12222200, 0.55, 0.58), builtin("action_get_up.mp3", 0.35, 0.91) },
	DiveWarning = { s(12222095, 0.63, 1.12), s(12222225, 0.33, 1.25) },
	DiveStrike = { builtin("impact_explosion_03.mp3", 0.46, 1.18), s(12222200, 0.51, 0.64) },
	FeatherVolley = { s(12222216, 0.36, 1.58), s(12222095, 0.4, 1.28) },
	Screech = { s(12222225, 0.49, 0.78), s(12222225, 0.3, 1.53), s(12222095, 0.33, 0.72) },
	Crumble = { builtin("impact_explosion_03.mp3", 0.51, 0.45), s(12222005, 0.24, 0.64) },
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
