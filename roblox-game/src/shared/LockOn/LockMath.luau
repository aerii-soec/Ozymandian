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

export type Target = {
	point: Vector3,
	range: number, -- acquire distance along the ground
	bonus: number, -- subtracted from the score (bosses)
}

-- Signed ground-plane angle in degrees between the camera's facing and `point`: positive is to the right.
function LockMath.screenAngle(eye: Vector3, look: Vector3, point: Vector3): number
	local fx, fz = look.X, look.Z
	local tx, tz = point.X - eye.X, point.Z - eye.Z
	local f, t = math.sqrt(fx * fx + fz * fz), math.sqrt(tx * tx + tz * tz)
	if f < 1e-4 or t < 1e-4 then
		return 0
	end
	fx, fz, tx, tz = fx / f, fz / f, tx / t, tz / t
	local dot = math.clamp(fx * tx + fz * tz, -1, 1)
	local side = fx * tz - fz * tx -- facing -Z, +X is to the right
	local angle = math.deg(math.acos(dot))
	return if side < 0 then -angle else angle
end

-- Lowest score wins: 0.6 * (screen angle / cone) + 0.4 * (distance / range) - bonus.
-- `visible` (a raycast) is only asked about targets that would otherwise win.
function LockMath.best(
	origin: Vector3, eye: Vector3, look: Vector3, targets: { Target }, cone: number, visible: ((number) -> boolean)?
): number?
	local scored: { { index: number, score: number } } = {}
	for i, target in targets do
		local dx, dz = target.point.X - origin.X, target.point.Z - origin.Z
		local distance = math.sqrt(dx * dx + dz * dz)
		local angle = math.abs(LockMath.screenAngle(eye, look, target.point))
		if distance <= target.range and angle <= cone then
			table.insert(scored, { index = i, score = 0.6 * angle / cone + 0.4 * distance / target.range - target.bonus })
		end
	end
	table.sort(scored, function(a: any, b: any)
		return a.score < b.score
	end)
	for _, entry in scored do
		if not visible or visible(entry.index) then
			return entry.index
		end
	end
	return nil
end

-- The next target across the screen from `current`, in `direction` (1 = right, -1 = left).
function LockMath.adjacent(
	eye: Vector3, current: Vector3, points: { Vector3 }, direction: number, visible: ((number) -> boolean)?
): number?
	local look = current - eye
	local best: number? = nil
	local bestAngle = 120
	for i, point in points do
		local angle = LockMath.screenAngle(eye, look, point) * direction
		if angle > 0.5 and angle < bestAngle and (not visible or visible(i)) then
			best, bestAngle = i, angle
		end
	end
	return best
end

local COMPASS = { "north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west" }

-- Compass name of the direction from `from` to `to` (north is -Z).
function LockMath.bearing(from: Vector3, to: Vector3): string
	local angle = math.atan2(to.X - from.X, from.Z - to.Z)
	return COMPASS[(math.floor(angle / (math.pi / 4) + 0.5) % 8) + 1]
end

return LockMath
