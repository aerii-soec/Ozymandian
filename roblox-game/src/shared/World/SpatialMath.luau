--!strict
-- Pure maths for the open world: chunk addressing, LOD tiers, Bézier easing, compass bearings.

export type Tier = "Dormant" | "Ambient" | "Active"

local SpatialMath = {}

SpatialMath.ChunkSize = 256
SpatialMath.ActiveRange = 100
SpatialMath.DormantRange = 300
SpatialMath.Hysteresis = 20 -- studs a player must back off before a chunk is demoted

function SpatialMath.chunkOf(x: number, z: number): (number, number)
	return math.floor(x / SpatialMath.ChunkSize), math.floor(z / SpatialMath.ChunkSize)
end

function SpatialMath.key(cx: number, cz: number): string
	return `{cx}:{cz}`
end

-- Horizontal distance from a point to the nearest point of a chunk (0 inside it).
function SpatialMath.distanceToChunk(cx: number, cz: number, x: number, z: number): number
	local size = SpatialMath.ChunkSize
	local dx = math.max(cx * size - x, 0, x - (cx + 1) * size)
	local dz = math.max(cz * size - z, 0, z - (cz + 1) * size)
	return math.sqrt(dx * dx + dz * dz)
end

-- Promotion is immediate; demotion waits for the extra hysteresis so borders do not flicker.
function SpatialMath.tierFor(distance: number, previous: Tier?): Tier
	local slack = SpatialMath.Hysteresis
	local activeAt = SpatialMath.ActiveRange + (if previous == "Active" then slack else 0)
	local dormantAt = SpatialMath.DormantRange + (if previous == "Active" or previous == "Ambient" then slack else 0)
	if distance < activeAt then
		return "Active"
	elseif distance <= dormantAt then
		return "Ambient"
	end
	return "Dormant"
end

-- Deterministic 0..1 sequence (Park-Miller), so a chunk always holds the same spawn points.
function SpatialMath.random(seed: number): () -> number
	local state = math.floor(math.abs(seed)) % 2147483646 + 1
	return function(): number
		state = (state * 48271) % 2147483647
		return (state - 1) / 2147483646
	end
end

function SpatialMath.chunkSeed(cx: number, cz: number): number
	return (cx + 64) * 7919 + (cz + 64) * 104729
end

-- Cubic Bézier ease with control values (0, 0, 1, 1): zero slope at both ends.
function SpatialMath.bezier(t: number): number
	local x = math.clamp(t, 0, 1)
	local u = 1 - x
	return 3 * u * x * x + x * x * x
end

-- Compass bearing in degrees: 0 = north (-Z), 90 = east (+X).
function SpatialMath.bearing(dx: number, dz: number): number
	return math.deg(math.atan2(dx, -dz)) % 360
end

-- Signed shortest turn from `heading` to `bearing`, in (-180, 180].
function SpatialMath.relative(bearing: number, heading: number): number
	local d = (bearing - heading) % 360
	return if d > 180 then d - 360 else d
end

return SpatialMath
