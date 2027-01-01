--!strict
-- The five regions of the overworld. Pure data (no engine types), so it runs headless in tests.
-- The map is a plus shape: the original desert in the middle, one 1024-stud region on each side.

export type RegionId = string

export type EnemyEntry = {
	id: string,
	name: string,
	color: { number },
	health: number,
	damage: number,
	poise: number,
	reward: number,
	perChunk: number,
}

export type HarvestEntry = {
	id: string,
	name: string,
	color: { number },
	essence: number,
	perChunk: number,
	respawn: number, -- seconds
}

export type Region = {
	id: RegionId,
	displayName: string,
	subtitle: string,
	volumeName: string, -- Part under workspace.OzRegionVolumes that bounds the region
	minX: number,
	maxX: number,
	minZ: number,
	maxZ: number,
	unlocked: boolean, -- initial state; SpatialGridService:SetRegionUnlocked changes it at runtime
	surface: string, -- Enum.Material names for the terrain
	bedrock: string,
	surfaceColor: { number },
	enemies: { EnemyEntry },
	harvestables: { HarvestEntry },
}

local function enemy(id: string, name: string, color: { number }, health: number, damage: number, poise: number, reward: number): EnemyEntry
	return { id = id, name = name, color = color, health = health, damage = damage, poise = poise, reward = reward, perChunk = 1 }
end

local function harvest(id: string, name: string, color: { number }, essence: number): HarvestEntry
	return { id = id, name = name, color = color, essence = essence, perChunk = 2, respawn = 240 }
end

local list: { Region } = {
	{
		id = "Region1_Desolation",
		displayName = "THE WASTES OF DESOLATION",
		subtitle = "Nothing beside remains",
		volumeName = "RegionVolume_Region1_Desolation",
		minX = -512, maxX = 512, minZ = -512, maxZ = 512,
		unlocked = true,
		surface = "Sand", bedrock = "Sandstone", surfaceColor = { 206, 170, 112 },
		enemies = { enemy("dune_husk", "Dune Husk", { 122, 102, 74 }, 120, 16, 36, 110) },
		harvestables = { harvest("desert_relic", "Desert Relics", { 232, 190, 96 }, 60) },
	},
	{
		id = "Region2_Gardens",
		displayName = "THE SUNKEN GARDENS OF AETHELGARD",
		subtitle = "Where the rain forgot to stop",
		volumeName = "RegionVolume_Region2_Gardens",
		minX = -1536, maxX = -512, minZ = -512, maxZ = 512,
		unlocked = false,
		surface = "LeafyGrass", bedrock = "Mud", surfaceColor = { 66, 104, 82 },
		enemies = {
			enemy("bog_revenant", "Bog Revenant", { 62, 112, 88 }, 160, 20, 44, 170),
			enemy("spore_tender", "Spore Tender", { 122, 156, 96 }, 120, 24, 30, 160),
		},
		harvestables = { harvest("sunken_relic", "Sunken Relics", { 80, 220, 180 }, 90) },
	},
	{
		id = "Region3_Forges",
		displayName = "THE CALCIFIED FORGES OF HUBRIS",
		subtitle = "The kilns still remember his name",
		volumeName = "RegionVolume_Region3_Forges",
		minX = 512, maxX = 1536, minZ = -512, maxZ = 512,
		unlocked = false,
		surface = "Basalt", bedrock = "Basalt", surfaceColor = { 66, 58, 56 },
		enemies = {
			enemy("slag_thrall", "Slag Thrall", { 96, 70, 62 }, 200, 26, 55, 220),
			enemy("kiln_warden", "Kiln Warden", { 188, 92, 40 }, 240, 30, 70, 260),
		},
		harvestables = { harvest("ember_core", "Ember Cores", { 255, 120, 40 }, 130) },
	},
	{
		id = "Region4_Orrery",
		displayName = "THE GRAND ORRERY OF SCRIBES",
		subtitle = "Every hour accounted for, but one",
		volumeName = "RegionVolume_Region4_Orrery",
		minX = -512, maxX = 512, minZ = 512, maxZ = 1536,
		unlocked = false,
		surface = "Slate", bedrock = "Slate", surfaceColor = { 52, 50, 88 },
		enemies = {
			enemy("brass_scribe", "Brass Scribe", { 176, 140, 70 }, 220, 30, 55, 300),
			enemy("hour_wisp", "Hour Wisp", { 110, 120, 210 }, 150, 34, 30, 280),
		},
		harvestables = { harvest("chrono_shard", "Chrono Shards", { 140, 170, 255 }, 180) },
	},
	{
		id = "Region5_Necropolis",
		displayName = "THE NECROPOLIS OF THE COLOSSUS",
		subtitle = "Look on my works, and despair",
		volumeName = "RegionVolume_Region5_Necropolis",
		minX = -512, maxX = 512, minZ = -1536, maxZ = -512,
		unlocked = false,
		surface = "Asphalt", bedrock = "Basalt", surfaceColor = { 34, 30, 28 },
		enemies = {
			enemy("throne_guard", "Throne Guard", { 40, 34, 28 }, 300, 36, 80, 420),
			enemy("gilded_mourner", "Gilded Mourner", { 190, 156, 64 }, 220, 40, 45, 400),
		},
		harvestables = { harvest("throne_fragment", "Throne Fragments", { 240, 200, 80 }, 260) },
	},
}

local RegionDatabase = {}
RegionDatabase.List = list
RegionDatabase.Extent = 1536 -- the overworld spans [-Extent, Extent]; the corners are outside every region
RegionDatabase.Default = "Region1_Desolation"

function RegionDatabase.get(id: string): Region?
	for _, region in list do
		if region.id == id then
			return region
		end
	end
	return nil
end

-- The region containing a point. `margin` requires the point to be that far inside (for hysteresis).
function RegionDatabase.at(x: number, z: number, margin: number?): Region?
	local m = margin or 0
	for _, region in list do
		if x >= region.minX + m and x < region.maxX - m and z >= region.minZ + m and z < region.maxZ - m then
			return region
		end
	end
	return nil
end

return RegionDatabase
