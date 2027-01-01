--!strict
-- The five wandering field bosses. Pure data. Distances are studs, times are seconds.

export type Attack = {
	name: string,
	shape: "Slam" | "Sweep" | "Lunge",
	radius: number,
	angle: number?, -- degrees, Sweep only
	windup: number,
	damage: number,
	poise: number,
}

export type FieldBoss = {
	id: string,
	regionId: string,
	name: string,
	title: string,
	silhouette: "Serpent" | "Hound" | "Colossus" | "Orrery" | "Herald",
	color: { number },
	glow: { number },
	health: number,
	poise: number,
	reward: number,
	speed: number,
	hover: number, -- height of the root above the ground
	anchor: { number }, -- x, z
	waypoints: { { number } }, -- offsets from the anchor, walked as a closed spline
	aggro: number,
	cameraPull: number, -- extra camera distance while fighting
	attacks: { Attack },
}

-- Lured farther than this from its anchor, a field boss turns back, untouchable, and heals.
local TETHER = 350
local RESPAWN = 600

local function loop(r: number): { { number } }
	return { { r, 0 }, { r * 0.4, r * 0.8 }, { -r * 0.8, r * 0.5 }, { -r, -r * 0.3 }, { -r * 0.1, -r * 0.9 } }
end

local function attack(name: string, shape: "Slam" | "Sweep" | "Lunge", radius: number, windup: number, damage: number, angle: number?): Attack
	return { name = name, shape = shape, radius = radius, angle = angle, windup = windup, damage = damage, poise = damage * 1.4 }
end

local list: { FieldBoss } = {
	{
		id = "apep_sha", regionId = "Region1_Desolation", name = "Apep-Sha", title = "The Dune Leviathan",
		silhouette = "Serpent", color = { 176, 134, 82 }, glow = { 255, 190, 90 },
		health = 1600, poise = 260, reward = 1800, speed = 15, hover = 3.5, anchor = { -330, -320 }, waypoints = loop(100),
		aggro = 80, cameraPull = 16,
		attacks = {
			attack("Dune Breach", "Lunge", 13, 1.4, 38),
			attack("Tail Scythe", "Sweep", 22, 1.1, 30, 150),
			attack("Sand Eruption", "Slam", 18, 1.6, 34),
		},
	},
	{
		id = "charyb", regionId = "Region2_Gardens", name = "Charyb", title = "The Mire Hound",
		silhouette = "Hound", color = { 44, 88, 72 }, glow = { 110, 255, 200 },
		health = 2000, poise = 280, reward = 2400, speed = 20, hover = 5, anchor = { -1100, -40 }, waypoints = loop(120),
		aggro = 95, cameraPull = 14,
		attacks = {
			attack("Pounce", "Lunge", 11, 0.9, 34),
			attack("Rending Maw", "Sweep", 17, 0.8, 30, 100),
			attack("Mire Howl", "Slam", 24, 1.7, 28),
		},
	},
	{
		id = "cindrax", regionId = "Region3_Forges", name = "Cindrax", title = "The Molten Colossus",
		silhouette = "Colossus", color = { 62, 48, 46 }, glow = { 255, 108, 30 },
		health = 2800, poise = 420, reward = 3400, speed = 11, hover = 9, anchor = { 1100, 40 }, waypoints = loop(90),
		aggro = 90, cameraPull = 22,
		attacks = {
			attack("Anvil Fist", "Slam", 16, 1.5, 48),
			attack("Furnace Sweep", "Sweep", 24, 1.3, 40, 140),
			attack("Caldera Stomp", "Slam", 28, 2.1, 44),
		},
	},
	{
		id = "errant_hour", regionId = "Region4_Orrery", name = "The Errant Hour", title = "Unreckoned Time",
		silhouette = "Orrery", color = { 176, 140, 72 }, glow = { 150, 150, 255 },
		health = 3000, poise = 320, reward = 4200, speed = 16, hover = 9, anchor = { 0, 1100 }, waypoints = loop(130),
		aggro = 100, cameraPull = 20,
		attacks = {
			attack("Second Hand", "Sweep", 26, 1.0, 40, 60),
			attack("Stolen Moment", "Lunge", 12, 0.7, 36),
			attack("Midnight", "Slam", 30, 2.4, 55),
		},
	},
	{
		id = "nesut", regionId = "Region5_Necropolis", name = "Nesut", title = "Herald of the Throne",
		silhouette = "Herald", color = { 28, 24, 20 }, glow = { 255, 200, 70 },
		health = 4000, poise = 460, reward = 6000, speed = 14, hover = 8, anchor = { 0, -1100 }, waypoints = loop(110),
		aggro = 100, cameraPull = 20,
		attacks = {
			attack("Royal Decree", "Slam", 20, 1.3, 52),
			attack("Crook and Flail", "Sweep", 22, 1.0, 46, 160),
			attack("Herald's Charge", "Lunge", 14, 1.1, 50),
		},
	},
}

local FieldBossDatabase = {}
FieldBossDatabase.List = list
FieldBossDatabase.Tether = TETHER
FieldBossDatabase.RespawnSeconds = RESPAWN

function FieldBossDatabase.get(id: string): FieldBoss?
	for _, boss in list do
		if boss.id == id then
			return boss
		end
	end
	return nil
end

return FieldBossDatabase
