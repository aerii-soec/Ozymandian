--!strict
-- Touch button placement: centre offsets from the bottom-right safe corner, in unscaled pixels.

export type Spot = { id: string, label: string, x: number, y: number, size: number, combat: boolean }

local function spot(id: string, label: string, x: number, y: number, size: number, combat: boolean): Spot
	return { id = id, label = label, x = x, y = y, size = size, combat = combat }
end

local TouchLayout = {}

local spots: { Spot } = {
	spot("Jump", "JUMP", -52, -52, 80, false),
	spot("Sprint", "SPRINT", -140, -44, 68, false),
	spot("Lock", "LOCK", -48, -138, 68, false),
	spot("Examine", "EXAMINE", -130, -122, 72, false),
	spot("Attack", "ATTACK", -222, -50, 72, true),
	spot("Block", "BLOCK", -214, -132, 64, true),
	spot("Heavy", "HEAVY", -294, -94, 64, true),
	spot("Roll", "ROLL", -126, -206, 64, false),
	spot("Slide", "SLIDE", -46, -218, 64, true),
	spot("Art", "ART", -296, -176, 60, true),
	spot("Vial", "VIAL", -208, -208, 60, true),
	spot("Worlds", "WORLDS", -298, -28, 54, false),
}
TouchLayout.Spots = spots

-- Keeps the cluster usable on small phones and not tiny on tablets.
function TouchLayout.scale(width: number, height: number): number
	return math.clamp(math.min(width, height) / 450, 0.75, 1.3)
end

return TouchLayout
