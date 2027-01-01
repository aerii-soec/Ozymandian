--!strict
-- Pure movement maths used by the client controller.
local Shared = script.Parent.Parent
local EquipLoad = require(Shared.Config.EquipLoadConfig)
local Types = require(Shared.Types.GameTypes)

local Locomotion = {}

-- Which way a dodge goes relative to where the character faces. Ties favour forward / back.
function Locomotion.direction(lookX: number, lookZ: number, moveX: number, moveZ: number): Types.DodgeDirection
	local forward = moveX * lookX + moveZ * lookZ
	local right = moveZ * lookX - moveX * lookZ -- facing -Z, +X is right
	if math.abs(forward) >= math.abs(right) then
		return if forward >= 0 then "Forward" else "Back"
	end
	return if right > 0 then "Right" else "Left"
end

-- Speed `t` seconds into a dodge: linear ease-out whose integral is exactly the tier's distance.
function Locomotion.dodgeSpeed(tier: Types.EquipLoadTier, backstep: boolean, t: number): number
	local profile = EquipLoad.Tiers[tier]
	if t < 0 or t >= profile.dodgeTravel then
		return 0
	end
	local distance = profile.dodgeDistance * (if backstep then EquipLoad.BackstepDistance else 1)
	return 2 * distance / profile.dodgeTravel * (1 - t / profile.dodgeTravel)
end

return Locomotion
