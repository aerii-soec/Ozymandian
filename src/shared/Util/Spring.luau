--!strict
-- Damped harmonic oscillator, integrated in fixed sub-steps so frame spikes stay stable.

export type Spring = {
	position: number,
	velocity: number,
	target: number,
	stiffness: number,
	damping: number, -- damping ratio: 1 = critical
}

local Spring = {}

function Spring.new(stiffness: number, damping: number): Spring
	return { position = 0, velocity = 0, target = 0, stiffness = stiffness, damping = damping }
end

function Spring.impulse(s: Spring, velocity: number)
	s.velocity += velocity
end

function Spring.step(s: Spring, dt: number): number
	local remaining = math.min(dt, 0.1)
	local friction = 2 * s.damping * math.sqrt(s.stiffness)
	while remaining > 0 do
		local h = math.min(remaining, 1 / 240)
		s.velocity += (s.stiffness * (s.target - s.position) - friction * s.velocity) * h
		s.position += s.velocity * h
		remaining -= h
	end
	return s.position
end

return Spring
