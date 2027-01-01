--!strict
-- Numbers for the story systems: the Sunken Throne, the three lesser bosses and New Game+.

local BossConfig = require(script.Parent.BossConfig)

local StoryConfig = {}

StoryConfig.Throne = { x = 0, z = -216 }
StoryConfig.NgScale = 0.4 -- enemy health and damage per cycle
StoryConfig.MaxCycle = 7

function StoryConfig.cycleMultiplier(cycle: number): number
	return 1 + StoryConfig.NgScale * math.clamp(cycle, 0, StoryConfig.MaxCycle)
end

export type Move = {
	name: string,
	shape: string, -- Circle | Arc | Line
	radius: number,
	angle: number, -- Arc, degrees
	width: number, -- Line
	windup: number,
	recovery: number,
	damage: number,
	guard: number,
	maxRange: number,
	unblockable: boolean,
}

export type Warden = {
	id: string,
	name: string,
	title: string,
	x: number,
	z: number,
	arena: number, -- radius
	health: number,
	speed: number,
	poise: number,
	reward: number, -- essence
	remembrance: string,
	color: { number },
	glow: { number },
	intro: string,
	moves: { Move },
}

local function move(name: string, shape: string, radius: number, angle: number, width: number, windup: number,
	recovery: number, damage: number, maxRange: number, unblockable: boolean?): Move
	return {
		name = name, shape = shape, radius = radius, angle = angle, width = width, windup = windup,
		recovery = recovery, damage = damage, guard = damage, maxRange = maxRange, unblockable = unblockable == true,
	}
end

local wardens: { Warden } = {
	{
		id = "magister", name = "Ilsabet", title = "Magister of Glass", x = 120, z = 262, arena = 28,
		health = 700, speed = 11, poise = 90, reward = 1500, remembrance = "rem_magister",
		color = { 120, 150, 168 }, glow = { 150, 230, 255 }, intro = "\"Please. I have not finished checking the figures.\"",
		moves = {
			move("Refraction", "Line", 22, 0, 5, 0.9, 1.0, 24, 22),
			move("Shard Fan", "Arc", 11, 140, 0, 0.75, 0.9, 20, 10),
			move("Falling Sky", "Circle", 11, 0, 0, 1.25, 1.4, 34, 12, true),
		},
	},
	{
		id = "hierophant", name = "Ankhet", title = "Sunwright Hierophant", x = -185, z = 188, arena = 26,
		health = 850, speed = 9, poise = 110, reward = 1800, remembrance = "rem_hierophant",
		color = { 190, 128, 50 }, glow = { 255, 190, 70 }, intro = "\"Come closer. It is warm in here. There is room.\"",
		moves = {
			move("Censer Sweep", "Arc", 10, 180, 0, 0.8, 0.9, 24, 9),
			move("Noon Pillar", "Circle", 9, 0, 0, 1.0, 1.0, 30, 10),
			move("Devotion", "Circle", 15, 0, 0, 1.5, 1.8, 40, 12, true),
		},
	},
	{
		id = "warden", name = "Nahum", title = "Warden of the Long Silence", x = 222, z = -178, arena = 26,
		health = 950, speed = 13, poise = 120, reward = 2200, remembrance = "rem_warden",
		color = { 74, 70, 66 }, glow = { 200, 200, 220 }, intro = "\"...is it... is somebody... what HOUR is it?\"",
		moves = {
			move("Crier's Bell", "Circle", 10, 0, 0, 0.85, 0.8, 28, 9),
			move("Long Call", "Line", 24, 0, 6, 1.05, 1.1, 32, 24),
			move("Backhand Hour", "Arc", 10, 220, 0, 0.6, 0.7, 22, 9),
		},
	},
}
StoryConfig.Wardens = wardens

-- The Colossus lives in BossAIService; this is what the story needs to know about him.
StoryConfig.Colossus = { id = "colossus", name = BossConfig.Name, title = "The Colossus", remembrance = "rem_colossus" }

StoryConfig.Brethren = { { x = 130, z = -76 }, { x = 130, z = -94 } }

return StoryConfig
