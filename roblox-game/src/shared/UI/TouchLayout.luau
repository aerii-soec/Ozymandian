--!strict
-- Touch button placement: centre offsets from the bottom-right safe corner, in unscaled pixels.

export type Spot = { id: string, label: string, x: number, y: number, size: number, combat: boolean }

local function spot(id: string, label: string, x: number, y: number, size: number, combat: boolean): Spot
	return { id = id, label = label, x = x, y = y, size = size, combat = combat }
end

local TouchLayout = {}

-- Common movement stays under the thumb as combat and context actions appear.
local spots: { Spot } = {
	spot("Jump", "JUMP", -31, -31, 49, false),
	spot("Roll", "ROLL", -85, -31, 49, false),
	spot("Sprint", "RUN", -139, -31, 46, false),
	spot("Slide", "SLIDE", -191, -31, 46, true),
	spot("Lock", "LOCK", -31, -85, 46, false),
	spot("Attack", "HIT", -85, -85, 54, true),
	spot("Block", "GUARD", -139, -85, 46, true),
	spot("Heavy", "HEAVY", -191, -85, 46, true),
	spot("Examine", "USE", -31, -139, 48, false),
	spot("Art", "ART", -85, -139, 46, true),
	spot("Vial", "VIAL", -139, -139, 46, true),
}
TouchLayout.Spots = spots

function TouchLayout.scale(width: number, height: number): number
	return math.clamp(math.min(width/750, height/366), .91, 1.18)
end

return TouchLayout
