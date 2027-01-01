--!strict
-- Pure planar tests for telegraph shapes. (dx, dz) = target - origin, (lx, lz) = unit look vector.

local Geometry = {}

function Geometry.inCircle(dx: number, dz: number, radius: number): boolean
	return dx * dx + dz * dz <= radius * radius
end

function Geometry.inArc(dx: number, dz: number, lx: number, lz: number, radius: number, angle: number): boolean
	local distance = math.sqrt(dx * dx + dz * dz)
	if distance > radius then
		return false
	end
	if distance < 0.01 then
		return true
	end
	return (dx * lx + dz * lz) / distance >= math.cos(math.rad(angle / 2))
end

function Geometry.inLine(dx: number, dz: number, lx: number, lz: number, length: number, width: number): boolean
	local along = dx * lx + dz * lz
	local across = math.abs(dx * -lz + dz * lx)
	return along >= 0 and along <= length and across <= width / 2
end

-- True when an expanding ring front passed over `distance` between two radii.
function Geometry.ringCrossed(distance: number, previous: number, current: number, thickness: number): boolean
	return distance <= current and distance > previous - thickness
end

return Geometry
