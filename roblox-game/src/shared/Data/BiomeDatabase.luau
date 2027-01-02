--!strict
-- Look and sound of each region. Pure data: colours are {r, g, b}; the client converts them.
-- Sounds use engine files or the Roblox-owned library, pitched to taste. Replace the ids with
-- bespoke audio or skybox textures whenever you have them.

export type RGB = { number }

export type Particles = {
	texture: "Spark" | "Smoke",
	color: RGB,
	size: number,
	rate: number,
	speed: number,
	drift: { number }, -- acceleration
	lifetime: number,
	opacity: number, -- 0 invisible .. 1 solid
	glow: number, -- LightEmission
}

export type Loop = { id: string, volume: number, speed: number }
export type Pulse = { id: string, volume: number, speed: number, interval: number, jitter: number }

export type Biome = {
	-- blended numbers
	clockTime: number,
	brightness: number,
	exposure: number,
	density: number,
	offset: number,
	glare: number,
	haze: number,
	contrast: number,
	saturation: number,
	gradeBrightness: number,
	bloom: number,
	bloomThreshold: number,
	sunRays: number,
	blur: number,
	shimmer: number, -- heat distortion strength (depth of field and blur wobble)
	starCount: number,
	sunSize: number,
	-- blended colours
	ambient: RGB,
	outdoorAmbient: RGB,
	shiftTop: RGB, -- rim light
	shiftBottom: RGB,
	atmosphere: RGB,
	decay: RGB,
	tint: RGB,
	-- swapped, not blended
	skybox: string?, -- asset id applied to all six faces; nil keeps the procedural sky
	celestial: boolean,
	reverb: string, -- Enum.ReverbType name
	particles: Particles,
	ambience: Loop,
	pulse: Pulse?,
}

local WIND = "rbxasset://sounds/action_falling.ogg"

local biomes: { [string]: Biome } = {}

-- Keep limestone trails and gold telegraphs distinct even in direct afternoon sun.
biomes.Region1_Desolation = {
	clockTime = 15.1, brightness = 2, exposure = -0.37, density = 0.24, offset = 0.1, glare = 0.18, haze = 1.25,
	contrast = 0.04, saturation = -0.12, gradeBrightness = 0, bloom = 0.08, bloomThreshold = 2, sunRays = 0.035,
	blur = 0, shimmer = 0.28, starCount = 1000, sunSize = 26,
	ambient = { 100, 91, 95 }, outdoorAmbient = { 132, 123, 116 }, shiftTop = { 29, 19, 10 }, shiftBottom = { 16, 10, 7 },
	atmosphere = { 226, 184, 122 }, decay = { 168, 106, 58 }, tint = { 255, 248, 237 },
	celestial = true, reverb = "NoReverb",
	particles = { texture = "Spark", color = { 222, 188, 132 }, size = 0.18, rate = 22, speed = 16, drift = { 6, -0.4, 1.5 }, lifetime = 2, opacity = 0.7, glow = 0 },
	ambience = { id = WIND, volume = 0.1, speed = 0.55 },
}

-- Teal-emerald grade, wet ground mist, dripping cavern reverb, bioluminescent bloom.
biomes.Region2_Gardens = {
	clockTime = 17.9, brightness = 1.6, exposure = 0, density = 0.46, offset = 0, glare = 0, haze = 2.6,
	contrast = 0.12, saturation = 0.12, gradeBrightness = -0.02, bloom = 1.1, bloomThreshold = 0.9, sunRays = 0.04,
	blur = 1, shimmer = 0, starCount = 500, sunSize = 12,
	ambient = { 46, 96, 88 }, outdoorAmbient = { 66, 124, 112 }, shiftTop = { 90, 220, 180 }, shiftBottom = { 20, 60, 50 },
	atmosphere = { 108, 166, 150 }, decay = { 30, 80, 70 }, tint = { 196, 255, 232 },
	celestial = true, reverb = "Cave",
	particles = { texture = "Smoke", color = { 150, 210, 196 }, size = 7, rate = 9, speed = 1, drift = { 0.4, 0, 0.2 }, lifetime = 6, opacity = 0.16, glow = 0.2 },
	ambience = { id = "rbxasset://sounds/action_swim.mp3", volume = 0.08, speed = 0.35 },
	pulse = { id = "rbxassetid://12222054", volume = 0.18, speed = 2.2, interval = 1.4, jitter = 1.6 },
}

-- Ash-choked grey sky, ember-orange rim light, floating cinders.
biomes.Region3_Forges = {
	clockTime = 16.8, brightness = 1.5, exposure = -0.05, density = 0.44, offset = 0.05, glare = 0, haze = 3.4,
	contrast = 0.18, saturation = -0.28, gradeBrightness = -0.03, bloom = 0.7, bloomThreshold = 1.1, sunRays = 0.02,
	blur = 0, shimmer = 0.45, starCount = 0, sunSize = 8,
	ambient = { 80, 66, 62 }, outdoorAmbient = { 108, 100, 98 }, shiftTop = { 255, 118, 36 }, shiftBottom = { 130, 40, 10 },
	atmosphere = { 130, 124, 122 }, decay = { 104, 66, 48 }, tint = { 255, 226, 208 },
	celestial = false, reverb = "StoneCorridor",
	particles = { texture = "Spark", color = { 255, 130, 40 }, size = 0.32, rate = 34, speed = 4, drift = { 1.5, 2.4, 0.5 }, lifetime = 4, opacity = 0.95, glow = 1 },
	ambience = { id = WIND, volume = 0.12, speed = 0.3 },
}

-- Deep indigo void, brass specular highlights, dust motes, metronome tick.
biomes.Region4_Orrery = {
	clockTime = 0.4, brightness = 2.2, exposure = 0.25, density = 0.24, offset = 0, glare = 0, haze = 0.6,
	contrast = 0.2, saturation = 0.08, gradeBrightness = 0, bloom = 0.8, bloomThreshold = 1, sunRays = 0,
	blur = 0, shimmer = 0, starCount = 5000, sunSize = 0,
	ambient = { 56, 52, 112 }, outdoorAmbient = { 82, 78, 150 }, shiftTop = { 232, 186, 92 }, shiftBottom = { 40, 30, 90 },
	atmosphere = { 52, 44, 112 }, decay = { 22, 16, 60 }, tint = { 222, 218, 255 },
	celestial = true, reverb = "Hallway",
	particles = { texture = "Spark", color = { 236, 204, 130 }, size = 0.14, rate = 18, speed = 0.4, drift = { 0, 0.05, 0 }, lifetime = 7, opacity = 0.8, glow = 0.7 },
	ambience = { id = WIND, volume = 0.03, speed = 0.22 },
	pulse = { id = "rbxassetid://12221976", volume = 0.22, speed = 0.8, interval = 1, jitter = 0 },
}

-- Permanent eclipse rim-light, black-and-gold grade, cosmic wind.
biomes.Region5_Necropolis = {
	clockTime = 18.05, brightness = 1.3, exposure = -0.1, density = 0.36, offset = 0.25, glare = 0.6, haze = 1.2,
	contrast = 0.34, saturation = -0.4, gradeBrightness = -0.05, bloom = 0.9, bloomThreshold = 1.05, sunRays = 0.22,
	blur = 0, shimmer = 0, starCount = 3000, sunSize = 55,
	ambient = { 40, 32, 16 }, outdoorAmbient = { 62, 50, 24 }, shiftTop = { 255, 196, 60 }, shiftBottom = { 0, 0, 0 },
	atmosphere = { 40, 30, 18 }, decay = { 212, 158, 44 }, tint = { 255, 220, 150 },
	celestial = true, reverb = "Arena",
	particles = { texture = "Spark", color = { 255, 206, 90 }, size = 0.2, rate = 14, speed = 9, drift = { -5, 0.6, -2 }, lifetime = 3, opacity = 0.75, glow = 0.9 },
	ambience = { id = WIND, volume = 0.34, speed = 0.18 },
}

local BiomeDatabase = {}
BiomeDatabase.Biomes = biomes
BiomeDatabase.BlendSeconds = 3

function BiomeDatabase.get(regionId: string): Biome
	return biomes[regionId] or biomes.Region1_Desolation
end

return BiomeDatabase
