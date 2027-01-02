--!strict
-- Exploration tuning. Pure data (plain numbers), so it runs headless in tests.

local WorldConfig = {}

-- The desert covers [-half, half] on X and Z.
-- `surfaceLift`: Roblox draws smooth terrain about this many studs ABOVE the filled part of a voxel
-- column (a top cell filled to y = 0 renders at y = +2). The writer subtracts it.
-- `courtSink`: how far the sand sits below y = 0 under the court floor, so it never pokes through.
WorldConfig.Terrain = { half = 512, voxel = 4, floor = -16, ceiling = 40, height = 22, seed = 13.7, surfaceLift = 2, courtSink = 0.5 }

-- Where the Colossus' court sits (matches BossAIService: spawn + (0, 0, -124)).
WorldConfig.Arena = { x = 0, z = -124, radius = 58 }

-- The story boss arenas in the Wastes. Terrain is levelled under them.
local bossArenas: { [string]: { x: number, z: number, radius: number } } = {
	GatesOfDustArena = { x = 300, z = 150, radius = 56 },
	BoneDunesArena = { x = -330, z = 90, radius = 64 },
}
WorldConfig.BossArenas = bossArenas

export type Site = { id: string, x: number, z: number }

-- All five stand on level ground; each front faces the spawn.
local sites: { Site } = {
	{ id = "Legs", x = -165, z = -40 },
	{ id = "Visage", x = -110, z = 160 },
	{ id = "Colonnade", x = 205, z = -95 },
	{ id = "Pedestal", x = 105, z = 75 },
	{ id = "Obelisk", x = 45, z = 265 },
}
WorldConfig.Sites = sites

-- Circles of level sand: { x, z, radius }. Dunes rise over `blend` studs outside them.
WorldConfig.Blend = 50
function WorldConfig.flats(): { { number } }
	local list = {
		{ 0, 0, 48 },
		{ WorldConfig.Arena.x, WorldConfig.Arena.z, WorldConfig.Arena.radius + 20 },
	}
	for _,pad in {{-206,-12,24},{-221,128,25},{194,252,25},{-16,279,28},{-440,-38,26},
		{180,-70,25},{220,65,85},{-92,330,114},{166,331,62},{-305,213,55},{-335,-180,42}} do
		table.insert(list,pad)
	end
	for _, site in sites do
		table.insert(list, { site.x, site.z, 42 })
	end
	for _, arena in WorldConfig.BossArenas do
		table.insert(list, { arena.x, arena.z, arena.radius + 16 })
	end
	-- The Sunken Throne and the three lesser boss courts.
	table.insert(list, { 0, -212, 44 })
	table.insert(list, { 120, 262, 34 })
	table.insert(list, { -185, 188, 32 })
	table.insert(list, { 222, -178, 32 })
	-- Level ground around the four outer monoliths.
	table.insert(list, { -640, 0, 40 })
	table.insert(list, { 640, 0, 40 })
	table.insert(list, { 0, 640, 40 })
	table.insert(list, { 0, -640, 40 })
	return list
end

WorldConfig.Lock = {
	acquire = 80, -- studs
	breakAt = 100,
	-- The court is 116 studs across and the Colossus waits at its far side, so it needs more reach.
	bossAcquire = 120,
	bossBreakAt = 135,
	losGrace = 0.8, -- seconds of blocked sight before the lock breaks
	cone = 35, -- degrees either side of screen centre
	bossBonus = 0.2, -- score advantage for the Colossus
	retargetDelay = 0.2, -- after the locked enemy dies
	retargetRange = 30,
	retargetCone = 60,
	switchCooldown = 0.25,
	mouseFlick = 70, -- pixels within a flick
	touchFlick = 90,
}

WorldConfig.Prompt = { distance = 16, hold = 0.6 }

-- Near a hostile or in an arena, show the additional touch attack buttons.
WorldConfig.CombatZone = { enemyRange = 14, courtMargin = 10 }

return WorldConfig
