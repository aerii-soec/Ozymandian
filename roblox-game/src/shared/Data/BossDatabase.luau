--!strict
-- Every main story boss. Pure data (no engine types), so it runs headless.
-- `implemented` marks the bosses that exist in the world today; Phase 13+ flips it and adds a module
-- under Server/AI/Bosses. Music ids are empty until audio is uploaded: an empty id plays nothing.
local ProgressionFlags = require(script.Parent.ProgressionFlags)

export type BossId = ProgressionFlags.BossId

export type Phase = {
	threshold: number, -- entered when health fraction falls to this (phase 1 is 1)
	name: string,
	music: string,
}

export type Rewards = { essence: number, items: { string } }
export type Unlocks = { regions: { string }, movement: { ProgressionFlags.MovementId } }

export type Boss = {
	id: BossId,
	name: string,
	epithet: string,
	health: number,
	posture: number,
	region: ProgressionFlags.RegionKey,
	arenaId: string,
	phases: { Phase },
	rewards: Rewards,
	unlocks: Unlocks,
	implemented: boolean,
}

local function phases(id: string, names: { string }, thresholds: { number }): { Phase }
	local list: { Phase } = {}
	for i, threshold in thresholds do
		table.insert(list, { threshold = threshold, name = names[i] or `Phase {i}`, music = "" })
	end
	return list
end

local function boss(
	id: BossId, name: string, epithet: string, health: number, region: ProgressionFlags.RegionKey, arenaId: string,
	names: { string }, thresholds: { number }, essence: number, movement: { ProgressionFlags.MovementId }?
): Boss
	local opens = ProgressionFlags.UnlockGraph[id]
	return {
		id = id,
		name = name,
		epithet = epithet,
		health = health,
		posture = math.floor(health * 0.16),
		region = region,
		arenaId = arenaId,
		phases = phases(id, names, thresholds),
		rewards = { essence = essence, items = {} },
		unlocks = { regions = if opens then { opens :: string } else {}, movement = movement or {} },
		implemented = false,
	}
end

local list: { Boss } = {
	boss("khem_ra", "KHEM-RA", "The Boundless Sentry", 1500, "Region1", "GatesOfDustArena",
		{ "The Long Watch", "Boundless Wrath" }, { 1, 0.6 }, 2500, { "dash" }),
	boss("ankh_vor", "ANKH-VOR", "Scourge of the Dune-Sea", 1900, "Region1", "BoneDunesArena",
		{ "The Circling", "The Screaming Sky" }, { 1, 0.7 }, 3500),
	boss("vespera", "VESPERA", "The Drowned Cantor", 2300, "Region2", "FloodedChoirArena",
		{ "Vespers", "The Flood Hymn" }, { 1, 0.5 }, 4500),
	boss("thalor", "THALOR", "Warden of the Sunken Root", 2800, "Region2", "RootThroneArena",
		{ "The Rooted", "The Uprooted" }, { 1, 0.55 }, 5500),
	boss("malok", "MALOK", "The Cinder Tyrant", 3200, "Region3", "FirstKilnArena",
		{ "Banked Coals", "Open Furnace" }, { 1, 0.5 }, 6500),
	boss("glass_weaver", "THE GLASS-WEAVER", "Spinner of Mirrored Sands", 3500, "Region3", "MirrorFoundryArena",
		{ "The Loom", "The Shattering", "A Thousand Selves" }, { 1, 0.66, 0.33 }, 7500),
	boss("orren", "ORREN", "The Unwound Horologist", 3900, "Region4", "StoppedHourArena",
		{ "Measured Time", "Borrowed Time" }, { 1, 0.5 }, 8500),
	boss("archivist", "THE ARCHIVIST", "Keeper of the Last Word", 4300, "Region4", "InfiniteStacksArena",
		{ "The Index", "The Redaction", "The Final Page" }, { 1, 0.65, 0.3 }, 9500),
	boss("triumvirate", "THE TRIUMVIRATE", "Three Who Would Be King", 5000, "Region5", "ThreeCrownsArena",
		{ "Council", "Betrayal", "Sole Heir" }, { 1, 0.66, 0.33 }, 11000),
	boss("phidias", "PHIDIAS", "The Hand That Carved the King", 5400, "Region5", "SculptorsHallArena",
		{ "The Chisel", "The Masterwork" }, { 1, 0.5 }, 13000),
	boss("ozymandias", "OZYMANDIAS", "King of Kings", 6500, "Region5", "ThroneOfDustArena",
		{ "Look on My Works", "Despair" }, { 1, 0.5 }, 20000),
}

local byId: { [string]: Boss } = {}
for _, entry in list do
	byId[entry.id] = entry
end
byId.khem_ra.implemented = true
byId.ankh_vor.implemented = true
byId.ozymandias.implemented = true -- the Colossus court (BossAIService) reports its kill here

local BossDatabase = {}
BossDatabase.List = list

function BossDatabase.get(id: string): Boss?
	return byId[id]
end

-- The boss whose death opens `region`, if any.
function BossDatabase.gatekeeper(region: ProgressionFlags.RegionKey): Boss?
	for bossId, opens in ProgressionFlags.UnlockGraph do
		if opens == region then
			return byId[bossId]
		end
	end
	return nil
end

-- "KHEM-RA — The Boundless Sentry"
function BossDatabase.title(id: string): string
	local entry = byId[id]
	return if entry then `{entry.name} — {entry.epithet}` else id
end

return BossDatabase
