--!strict
-- Release availability is independent of permanent player achievements and Studio flags.
local Regions = require(script.Parent.Parent.Data.RegionDatabase)
local Progression = require(script.Parent.ProgressionConfig)

local arenas: { [string]: string } = table.freeze({
	khem_ra = "GatesOfDustArena",
	ankh_vor = "BoneDunesArena",
})

local Release = {
	legacyCourt = false,
	wardens = false,
	fieldBosses = false,
	endings = false,
	invasions = false,
}

function Release.boss(id: string, arenaId: string?): boolean
	local expected = arenas[id]
	return expected ~= nil and (arenaId == nil or arenaId == expected)
end

function Release.region(id: string): boolean
	return id == "Region1_Desolation"
end

function Release.contains(x: number, z: number): boolean
	local region = Regions.at(x, z)
	return region ~= nil and Release.region(region.id)
end

function Release.monolith(id: string): boolean
	local site = Progression.monolith(id)
	return site.id == id and Release.contains(site.x, site.z) and Release.contains(site.x, site.z + 6)
end

-- Never rewrite an old checkpoint just because its region is temporarily unavailable.
function Release.spawn(id: string): Progression.Monolith
	return Progression.monolith(if Release.monolith(id) then id else "Threshold")
end

-- Recovery and its guide must agree for drops saved beyond a closed border.
function Release.recovery(x: number, y: number, z: number): Vector3
	if Release.contains(x, z) then
		return Vector3.new(x, y, z)
	end
	local camp = Progression.monolith("Threshold")
	return Vector3.new(camp.x - 6, 1.5, camp.z - 5)
end

return table.freeze(Release)
