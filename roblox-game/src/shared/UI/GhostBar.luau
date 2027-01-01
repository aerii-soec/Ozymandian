--!strict
-- "Delayed damage ghosting": the trailing (yellow) value waits, then drains towards the real one.
export type Ghost = { value: number, trail: number, shown: number, hold: number }

local GhostBar = {}

GhostBar.Delay = 0.6 -- seconds before the ghost starts to drain
GhostBar.Drain = 0.55 -- bar-lengths per second
GhostBar.Follow = 14 -- how quickly the solid fill eases to its target

function GhostBar.new(): Ghost
	return { value = 1, trail = 1, shown = 1, hold = 0 }
end

function GhostBar.set(g: Ghost, ratio: number)
	local value = math.clamp(ratio, 0, 1)
	if value < g.value - 1e-4 then
		g.hold = GhostBar.Delay
	end
	g.value = value
end

function GhostBar.step(g: Ghost, dt: number)
	g.shown += (g.value - g.shown) * math.min(1, dt * GhostBar.Follow)
	if math.abs(g.shown - g.value) < 0.002 then
		g.shown = g.value
	end
	if g.trail <= g.value then
		g.trail = g.shown
		g.hold = 0
	elseif g.hold > 0 then
		g.hold -= dt
	else
		g.trail = math.max(g.value, g.trail - GhostBar.Drain * dt)
	end
end

return GhostBar
