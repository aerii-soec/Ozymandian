--!strict
-- Locomotion and dodge tuning per equip-load tier. Pure data.
local Types = require(script.Parent.Parent.Types.GameTypes)

export type Profile = {
	walk: number, -- studs / s
	sprint: number,
	canSprint: boolean,
	canSlide: boolean,
	staminaRegen: number, -- multiplier
	dodgeCost: number,
	dodgeDuration: number, -- whole action, including recovery
	dodgeTravel: number, -- seconds spent moving
	dodgeDistance: number,
	iStart: number, -- invulnerability window; iStart == iEnd means none
	iEnd: number,
}

local tiers: { [Types.EquipLoadTier]: Profile } = {
	Light = {
		walk = 17, sprint = 30, canSprint = true, canSlide = true, staminaRegen = 1.1,
		dodgeCost = 18, dodgeDuration = 0.54, dodgeTravel = 0.42, dodgeDistance = 15, iStart = 0.06, iEnd = 0.42,
	},
	Medium = {
		walk = 16, sprint = 28, canSprint = true, canSlide = true, staminaRegen = 1,
		dodgeCost = 20, dodgeDuration = 0.6, dodgeTravel = 0.45, dodgeDistance = 13, iStart = 0.08, iEnd = 0.40,
	},
	Heavy = {
		walk = 14, sprint = 24, canSprint = true, canSlide = true, staminaRegen = 0.85,
		dodgeCost = 26, dodgeDuration = 0.76, dodgeTravel = 0.5, dodgeDistance = 9.5, iStart = 0.14, iEnd = 0.36,
	},
	-- A laboured side-step: no invulnerability, no sprint.
	Overloaded = {
		walk = 9, sprint = 9, canSprint = false, canSlide = false, staminaRegen = 0.6,
		dodgeCost = 30, dodgeDuration = 0.85, dodgeTravel = 0.35, dodgeDistance = 4, iStart = 0, iEnd = 0,
	},
}

local EquipLoadConfig = {}
EquipLoadConfig.Tiers = tiers

-- weight / capacity: <= light -> Light, <= medium -> Medium, <= heavy -> Heavy, else Overloaded
EquipLoadConfig.Thresholds = { light = 0.3, medium = 0.7, heavy = 1.0 }

-- A dodge with no movement input is a shorter hop away from where you face.
EquipLoadConfig.BackstepDistance = 0.65

return EquipLoadConfig
