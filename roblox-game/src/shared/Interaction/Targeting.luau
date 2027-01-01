--!strict
-- Which interactable the player means: close enough, in front of them, nearest and most centred.
local Targeting = {}

Targeting.FacingCos = 0.35 -- about 70 degrees either side
Targeting.TouchingDistance = 3 -- standing on it: facing no longer matters

-- Lower is better; nil when it cannot be used. (dx, dz) runs from the player to the object.
function Targeting.score(dx: number, dz: number, lookX: number, lookZ: number, range: number): number?
	local distance = math.sqrt(dx * dx + dz * dz)
	if distance > range then
		return nil
	end
	local facing = 1
	local look = math.sqrt(lookX * lookX + lookZ * lookZ)
	if distance > Targeting.TouchingDistance and look > 0.05 then
		facing = (dx * lookX + dz * lookZ) / (distance * look)
		if facing < Targeting.FacingCos then
			return nil
		end
	end
	return distance + (1 - facing) * 6
end

return Targeting
