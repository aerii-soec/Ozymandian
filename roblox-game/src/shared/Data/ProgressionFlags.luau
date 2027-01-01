--!strict
-- The progression schema: every story flag, the region unlock graph, and repair rules.
-- Pure data and pure functions (no engine types), so it runs headless.

export type BossId =
	"khem_ra" | "ankh_vor" | "vespera" | "thalor" | "malok" | "glass_weaver"
	| "orren" | "archivist" | "triumvirate" | "phidias" | "ozymandias"

export type RegionKey = "Region1" | "Region2" | "Region3" | "Region4" | "Region5"
export type MovementId = "dash" | "airDash" | "wallRun" | "grapple"

export type BossFlags = {
	khem_ra: boolean,
	ankh_vor: boolean,
	vespera: boolean,
	thalor: boolean,
	malok: boolean,
	glass_weaver: boolean,
	orren: boolean,
	archivist: boolean,
	triumvirate: boolean,
	phidias: boolean,
	ozymandias: boolean,
}

export type RegionFlags = {
	Region1: boolean,
	Region2: boolean,
	Region3: boolean,
	Region4: boolean,
	Region5: boolean,
}

export type MovementFlags = {
	dashUnlocked: boolean,
	airDashUnlocked: boolean,
	wallRunUnlocked: boolean,
	grappleUnlocked: boolean,
}

export type Progression = {
	bossesDefeated: BossFlags,
	regionsUnlocked: RegionFlags,
	monolithsAttuned: { [string]: boolean },
	loreFragmentsCollected: { [string]: boolean },
	movementUnlocks: MovementFlags,
	endingChosen: string, -- "" until an ending is taken
}

-- What a client is told about itself (lore and monoliths already travel with the profile).
export type Replica = {
	bossesDefeated: BossFlags,
	regionsUnlocked: RegionFlags,
	movementUnlocks: MovementFlags,
	endingChosen: string,
}

local ProgressionFlags = {}

local bossIds: { BossId } = {
	"khem_ra", "ankh_vor", "vespera", "thalor", "malok", "glass_weaver",
	"orren", "archivist", "triumvirate", "phidias", "ozymandias",
}
ProgressionFlags.BossIds = bossIds

local regionKeys: { RegionKey } = { "Region1", "Region2", "Region3", "Region4", "Region5" }
ProgressionFlags.RegionKeys = regionKeys

-- Short progression keys to RegionDatabase ids.
local regionIds: { [string]: string } = {
	Region1 = "Region1_Desolation",
	Region2 = "Region2_Gardens",
	Region3 = "Region3_Forges",
	Region4 = "Region4_Orrery",
	Region5 = "Region5_Necropolis",
}
ProgressionFlags.RegionIds = regionIds

-- The region unlock graph: which kill opens which region.
local unlockGraph: { [string]: RegionKey } = {
	ankh_vor = "Region2",
	thalor = "Region3",
	glass_weaver = "Region4",
	archivist = "Region5",
}
ProgressionFlags.UnlockGraph = unlockGraph

local movementKeys: { [string]: string } = {
	dash = "dashUnlocked",
	airDash = "airDashUnlocked",
	wallRun = "wallRunUnlocked",
	grapple = "grappleUnlocked",
}
ProgressionFlags.MovementKeys = movementKeys

function ProgressionFlags.isBossId(id: string): boolean
	return table.find(bossIds, id :: any) ~= nil
end

-- Accepts "Region2" or "Region2_Gardens".
function ProgressionFlags.regionKey(regionId: string): RegionKey?
	for _, key in regionKeys do
		if regionId == key or regionIds[key] == regionId then
			return key
		end
	end
	return nil
end

function ProgressionFlags.template(): Progression
	return {
		bossesDefeated = {
			khem_ra = false, ankh_vor = false, vespera = false, thalor = false, malok = false, glass_weaver = false,
			orren = false, archivist = false, triumvirate = false, phidias = false, ozymandias = false,
		},
		regionsUnlocked = { Region1 = true, Region2 = false, Region3 = false, Region4 = false, Region5 = false },
		monolithsAttuned = {},
		loreFragmentsCollected = {},
		movementUnlocks = { dashUnlocked = false, airDashUnlocked = false, wallRunUnlocked = false, grappleUnlocked = false },
		endingChosen = "",
	}
end

local function flags(source: unknown, defaults: any): any
	local result = table.clone(defaults)
	if type(source) == "table" then
		for key in defaults do
			if (source :: any)[key] == true then
				result[key] = true
			end
		end
	end
	return result
end

local function set(source: unknown): { [string]: boolean }
	local result: { [string]: boolean } = {}
	if type(source) == "table" then
		for key, value in source :: any do
			if type(key) == "string" and value == true then
				result[key] = true
			end
		end
	end
	return result
end

-- Repairs anything missing or mistyped, and enforces the unlock graph. Idempotent.
function ProgressionFlags.sanitize(raw: unknown): Progression
	local data: any = if type(raw) == "table" then raw else {}
	local base = ProgressionFlags.template()
	local result: Progression = {
		bossesDefeated = flags(data.bossesDefeated, base.bossesDefeated),
		regionsUnlocked = flags(data.regionsUnlocked, base.regionsUnlocked),
		monolithsAttuned = set(data.monolithsAttuned),
		loreFragmentsCollected = set(data.loreFragmentsCollected),
		movementUnlocks = flags(data.movementUnlocks, base.movementUnlocks),
		endingChosen = if type(data.endingChosen) == "string" then data.endingChosen else "",
	}
	-- Recover the full Sand-Strider reward from an older or partially saved victory.
	if result.bossesDefeated.khem_ra or result.movementUnlocks.dashUnlocked then
		result.movementUnlocks.dashUnlocked = true
		result.movementUnlocks.airDashUnlocked = true
	end
	for bossId, region in unlockGraph do
		if (result.bossesDefeated :: any)[bossId] then
			(result.regionsUnlocked :: any)[region] = true
		end
	end
	return result
end

-- "bossesDefeated.khem_ra", "movementUnlocks.dashUnlocked", "endingChosen", ...
function ProgressionFlags.has(data: Progression, path: string): boolean
	local node: any = data
	for _, part in string.split(path, ".") do
		if type(node) ~= "table" then
			return false
		end
		node = node[part]
	end
	return node == true or (type(node) == "string" and node ~= "")
end

-- New Game+: the story starts over; what the body has learned and what was found stays.
function ProgressionFlags.newJourney(data: Progression)
	local base = ProgressionFlags.template()
	data.bossesDefeated = base.bossesDefeated
	data.regionsUnlocked = base.regionsUnlocked
	data.monolithsAttuned = {}
end

return ProgressionFlags
