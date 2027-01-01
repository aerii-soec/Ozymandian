--!strict
-- Target choice and camera framing, free of engine state.

local LockMath = {}

export type Framing = { position: Vector3, lookAt: Vector3 }

-- Nearest candidate within range that passes `visible`.
function LockMath.nearest(origin: Vector3, points: { Vector3 }, range: number, visible: ((number) -> boolean)?): number?
	local best: number? = nil
	local bestDistance = range
	for i, point in points do
		local distance = (point - origin).Magnitude
		if distance <= bestDistance and (not visible or visible(i)) then
			best, bestDistance = i, distance
		end
	end
	return best
end

-- Camera behind the player on the far side from the target, aimed at the bisector of
-- (player, target) so that both stay on screen.
function LockMath.frame(player: Vector3, target: Vector3): Framing
	local pivot = player + Vector3.new(0, 1.5, 0)
	local delta = target - pivot
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local distance = flat.Magnitude
	local forward = if distance > 0.5 then flat / distance else Vector3.new(0, 0, -1)
	local back = math.clamp(13 + math.max(0, delta.Y - distance * 0.4) * 0.6, 13, 28)
	local position = pivot - forward * back + Vector3.new(0, 4.5, 0)
	local look = (pivot - position).Unit + (target - position).Unit
	return { position = position, lookAt = position + look.Unit * 10 }
end

local COMPASS = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }

-- Compass name of the direction from `from` to `to` (north is -Z).
function LockMath.bearing(from: Vector3, to: Vector3): string
	local angle = math.atan2(to.X - from.X, from.Z - to.Z)
	return COMPASS[(math.floor(angle / (math.pi / 4) + 0.5) % 8) + 1]
end

return LockMath
