--!strict
-- Rewind for PvP: a short position history per player and a mathematical swing test against it.
-- Pure: positions are anything with X / Y / Z.
local LagCompensation = {}

LagCompensation.Keep = 1 -- seconds of history
LagCompensation.MaxRewind = 0.3 -- never trust a ping further back than this
LagCompensation.Interpolation = 0.05 -- client render delay

export type Sample = { t: number, x: number, y: number, z: number }
export type History = { Sample }

function LagCompensation.push(history: History, t: number, x: number, y: number, z: number)
	table.insert(history, { t = t, x = x, y = y, z = z })
	while #history > 1 and history[1].t < t - LagCompensation.Keep do
		table.remove(history, 1)
	end
end

-- Interpolated position at time t, clamped to the ends of the history.
function LagCompensation.sample(history: History, t: number): (number?, number?, number?)
	local count = #history
	if count == 0 then
		return nil, nil, nil
	end
	for i = count, 1, -1 do
		local a = history[i]
		if a.t <= t then
			local b = history[i + 1]
			if not b then
				return a.x, a.y, a.z
			end
			local k = (t - a.t) / math.max(1e-6, b.t - a.t)
			return a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k
		end
	end
	local first = history[1]
	return first.x, first.y, first.z
end

function LagCompensation.rewindTime(now: number, ping: number): number
	return now - math.clamp(ping + LagCompensation.Interpolation, 0, LagCompensation.MaxRewind)
end

-- Is a target (offset from the attacker, dx/dz) inside the part of the swing between two alphas?
-- look is the attacker's flat facing. Yaw is positive to the left, matching CombatConfig.
function LagCompensation.inSwing(
	dx: number, dz: number, lookX: number, lookZ: number,
	range: number, yawFrom: number, yawTo: number, fromAlpha: number, toAlpha: number
): boolean
	local distance = math.sqrt(dx * dx + dz * dz)
	if distance > range + 1.5 then
		return false
	end
	if distance < 1 then
		return true
	end
	local forward = dx * lookX + dz * lookZ
	local left = dx * lookZ - dz * lookX
	local yaw = math.deg(math.atan2(left, forward))
	local a = yawFrom + (yawTo - yawFrom) * fromAlpha
	local b = yawFrom + (yawTo - yawFrom) * toAlpha
	local slack = 12 + math.deg(math.atan2(1.2, distance)) -- blade width and target body
	return yaw >= math.min(a, b) - slack and yaw <= math.max(a, b) + slack
end

return LagCompensation
