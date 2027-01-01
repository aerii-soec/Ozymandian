--!strict
-- Exploration tuning. Pure data (plain numbers), so it runs headless in tests.

local WorldConfig = {}

-- The desert covers [-half, half] on X and Z.
WorldConfig.Terrain = { half = 512, voxel = 4, floor = -16, ceiling = 40, height = 22, seed = 13.7 }

-- Where the Colossus' court sits (matches BossAIService: spawn + (0, 0, -124)).
WorldConfig.Arena = { x = 0, z = -124, radius = 58 }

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
	for _, site in sites do
		table.insert(list, { site.x, site.z, 42 })
	end
	return list
end

WorldConfig.Lock = {
	acquire = 80, -- studs
	breakAt = 100,
	losGrace = 0.8, -- seconds of blocked sight before the lock breaks
}

WorldConfig.Prompt = { distance = 16, hold = 0.6 }

-- Near an enemy or inside the court, Space rolls; elsewhere it jumps.
WorldConfig.CombatZone = { enemyRange = 14, courtMargin = 10 }

return WorldConfig
