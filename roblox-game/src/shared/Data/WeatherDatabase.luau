--!strict
-- Per-region weather cycles, their look (modifiers layered on the biome) and gameplay hooks. Pure data.

export type HazardKind = "StaminaDrain" | "Rot" | "Burn" | "GravityStutter"

export type State = {
	id: string,
	name: string,
	duration: number, -- seconds
	-- visual modifiers, added to the region's biome
	density: number,
	haze: number,
	saturation: number,
	brightness: number,
	tint: { number }?, -- multiplied into the grade
	particleScale: number, -- rate multiplier
	particleColor: { number }?,
	speedScale: number,
	wind: number, -- extra wind loop volume
	-- gameplay
	hazard: HazardKind?,
	strength: number, -- scales the hazard
	enemyPower: number, -- enemy damage multiplier
	stormRadius: number?, -- storm-class: a roaming volume; the hazard only bites inside it
}

export type Cycle = {
	gear: string?, -- item id that counters every hazard of this region
	states: { State },
}

type Fields = { [string]: any }

local function state(id: string, name: string, duration: number, fields: Fields?): State
	local s: any = {
		id = id, name = name, duration = duration, density = 0, haze = 0, saturation = 0, brightness = 0,
		particleScale = 1, speedScale = 1, wind = 0, strength = 1, enemyPower = 1,
	}
	for key, value in (fields or {}) :: Fields do
		s[key] = value
	end
	return s :: State
end

local cycles: { [string]: Cycle } = {
	Region1_Desolation = {
		gear = "desert_headwrap",
		states = {
			state("CalmSun", "Calm Sun", 100),
			state("SandTide","Sand Tide / relics uncovered",55,{density=0.08,haze=1.6,wind=0.25,particleScale=2}),
			state("HeatMirage", "Heat Mirage", 60, { haze = 1.2, brightness = 0.4, particleScale = 0.6 }),
			state("Sandstorm", "Roaming Sandstorm", 70, { density = 0.14, haze = 3, saturation = -0.1,
				particleScale = 5, speedScale = 1.8, wind = 0.35, stormRadius = 170 }),
			state("GlassStorm", "Glass Storm", 50, { density = 0.18, haze = 3.5, saturation = -0.2,
				tint = { 230, 246, 255 }, particleScale = 7, particleColor = { 216, 240, 255 }, speedScale = 2.4, wind = 0.5,
				hazard = "StaminaDrain", stormRadius = 190 }),
		},
	},
	Region2_Gardens = {
		gear = "gardeners_rebreather",
		states = {
			state("HumidCalm", "Humid Calm", 100),
			state("SporeMist", "Spore Mist", 70, { density = 0.12, haze = 1.4, tint = { 226, 255, 200 },
				particleScale = 2.4, particleColor = { 190, 232, 120 } }),
			state("BlackRain", "Black Rain", 60, { density = 0.14, haze = 2, saturation = -0.3, brightness = -0.5,
				tint = { 170, 176, 190 }, particleScale = 6, particleColor = { 24, 20, 30 }, speedScale = 9, wind = 0.2,
				hazard = "Rot" }),
		},
	},
	Region3_Forges = {
		gear = "ashen_cloak",
		states = {
			state("AshenStillness", "Ashen Stillness", 90),
			state("EmberSquall", "Ember Squall", 60, { haze = 1, tint = { 255, 220, 190 }, particleScale = 3,
				speedScale = 2.2, wind = 0.2, hazard = "Burn", strength = 0.5 }),
			state("CinderGale", "Cinder Gale", 55, { density = 0.14, haze = 2.4, saturation = -0.1,
				tint = { 255, 200, 165 }, particleScale = 6, speedScale = 3.6, wind = 0.5, hazard = "Burn", stormRadius = 180 }),
		},
	},
	Region4_Orrery = {
		gear = "chrono_talisman",
		states = {
			state("ChronalStability", "Chronal Stability", 100),
			state("TemporalFlicker", "Temporal Flicker", 60, { brightness = 0.6, saturation = 0.15,
				tint = { 205, 225, 255 }, particleScale = 2, speedScale = 3 }),
			state("ParadoxStorm", "Paradox Storm", 55, { density = 0.14, haze = 2, saturation = 0.25,
				tint = { 220, 190, 255 }, particleScale = 5, particleColor = { 196, 150, 255 }, speedScale = 12, wind = 0.45,
				hazard = "GravityStutter", stormRadius = 190 }),
		},
	},
	-- No gear counters the Necropolis: it is gated by the story instead.
	Region5_Necropolis = {
		states = {
			state("DeadCalm", "Dead Calm", 100, { wind = -0.2 }),
			state("EclipseSurge", "Eclipse Surge", 60, { brightness = -0.5, saturation = -0.1, tint = { 255, 190, 110 },
				particleScale = 3, speedScale = 2, wind = 0.25, enemyPower = 1.25 }),
			state("DustOfAges", "Dust of Ages", 60, { density = 0.2, haze = 3, saturation = -0.2, particleScale = 5,
				particleColor = { 190, 170, 130 }, speedScale = 1.4, wind = 0.35, enemyPower = 1.4 }),
		},
	},
}

local WeatherDatabase = {}
WeatherDatabase.Cycles = cycles

function WeatherDatabase.cycle(regionId: string): Cycle
	return cycles[regionId] or cycles.Region1_Desolation
end

function WeatherDatabase.state(regionId: string, stateId: string?): State
	local cycle = WeatherDatabase.cycle(regionId)
	for _, candidate in cycle.states do
		if candidate.id == stateId then
			return candidate
		end
	end
	return cycle.states[1]
end

return WeatherDatabase
