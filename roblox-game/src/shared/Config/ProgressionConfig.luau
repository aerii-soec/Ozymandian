--!strict
-- Essence, death and respawn numbers. Pure data.

local ProgressionConfig = {}

ProgressionConfig.Reward = { dummy = 25, husk = 120, boss = 2000 }
ProgressionConfig.RespawnDelay = 4
ProgressionConfig.RecoverRadius = 7 -- studs from the dropped essence
ProgressionConfig.RestRange = 16 -- server tolerance around a monolith prompt

export type Monolith = { id: string, title: string, x: number, z: number }

-- Respawn points. All sit on level sand (see WorldConfig.flats).
local monoliths: { Monolith } = {
	{ id = "Threshold", title = "Threshold Monolith", x = 16, z = 10 },
	{ id = "CourtGate", title = "Monolith of the Court", x = -20, z = -50 },
	{ id = "Pilgrim", title = "Pilgrim's Monolith", x = 180, z = -70 },
	{id="Colossi",title="Broken Colossi",x=-206,z=-12},
	{id="Bones",title="Bone Dunes",x=-221,z=128},
	{id="Glass",title="Glass Ravines",x=194,z=252},
	{id="Sanctum",title="Buried Sanctum",x=-16,z=279},
	{id="Canal",title="Inner Empire Canal",x=-440,z=-38},
	-- one shrine just inside each outer region
	{ id = "Aethelgard", title = "Monolith of Aethelgard", x = -640, z = 0 },
	{ id = "Forges", title = "Monolith of the First Kiln", x = 640, z = 0 },
	{ id = "Orrery", title = "Scribes' Monolith", x = 0, z = 640 },
	{ id = "Necropolis", title = "Monolith of the Eclipse", x = 0, z = -640 },
}
ProgressionConfig.Monoliths = monoliths

function ProgressionConfig.monolith(id: string): Monolith
	for _, monolith in monoliths do
		if monolith.id == id then
			return monolith
		end
	end
	return monoliths[1]
end

return ProgressionConfig
