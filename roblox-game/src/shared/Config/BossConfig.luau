--!strict
-- Ozymandias, the Colossus. All encounter tuning. Pure data.

export type Shape = "Arc" | "Circle" | "Line"

export type Step = {
	shape: Shape,
	windup: number,
	radius: number, -- Arc / Circle radius, Line length
	angle: number, -- Arc only (degrees)
	width: number, -- Line only
	damage: number,
	poise: number,
	guard: number,
	unblockable: boolean,
	unparryable: boolean,
	pose: string, -- BossAnimator pose family
}

export type Move = {
	name: string,
	state: "TelegraphedAttack" | "AoESlam",
	minPhase: number,
	maxPhase: number,
	maxRange: number, -- preferred distance to start the move
	weight: number,
	recovery: number,
	cooldown: number,
	shockwave: boolean,
	eruption: boolean, -- circles placed under every player instead of the boss
	steps: { Step },
}

local function step(shape: Shape, pose: string, windup: number, radius: number, extra: { angle: number?, width: number?, damage: number, unblockable: boolean? }): Step
	local unblockable = extra.unblockable == true
	return {
		shape = shape,
		pose = pose,
		windup = windup,
		radius = radius,
		angle = extra.angle or 360,
		width = extra.width or 0,
		damage = extra.damage,
		poise = 100,
		guard = 35,
		unblockable = unblockable,
		unparryable = unblockable,
	}
end

local Boss = {}

Boss.Name = "OZYMANDIAS"
Boss.Title = "The Colossus"
Boss.Health = 1400
Boss.Poise = 260
Boss.PoiseReset = 6
Boss.StunDuration = 4
Boss.StunDamageMultiplier = 1.4
Boss.ParryPoiseDamage = 110
Boss.PhaseTwoAt = 0.5
Boss.TransitionDuration = 3.5
Boss.DetectDuration = 1.2
Boss.ArenaRadius = 58
Boss.ResetAfterEmpty = 6
Boss.RespawnAfter = 30
Boss.WalkSpeed = { 10, 15 }
Boss.AttackGap = { 1.1, 0.45 } -- seconds between moves, per phase
Boss.PhaseTwoWindupScale = 0.85
Boss.Shockwave = { speed = 38, maxRadius = 42, thickness = 3.5, damage = 18 }

local moves: { Move } = {
	{
		name = "Sweeping Cleave", state = "TelegraphedAttack", minPhase = 1, maxPhase = 2, maxRange = 15, weight = 4,
		recovery = 1.1, cooldown = 0, shockwave = false, eruption = false,
		steps = { step("Arc", "Sweep", 1.1, 18, { angle = 150, damage = 26 }) },
	},
	{
		name = "Crushing Verdict", state = "TelegraphedAttack", minPhase = 1, maxPhase = 2, maxRange = 20, weight = 3,
		recovery = 1.4, cooldown = 3, shockwave = false, eruption = false,
		steps = { step("Line", "Overhead", 1.35, 26, { width = 8, damage = 38 }) },
	},
	{
		name = "Fall of Kings", state = "AoESlam", minPhase = 1, maxPhase = 1, maxRange = 14, weight = 2,
		recovery = 1.8, cooldown = 9, shockwave = false, eruption = false,
		steps = { step("Circle", "Slam", 1.6, 17, { damage = 34, unblockable = true }) },
	},
	{
		name = "Twin Decree", state = "TelegraphedAttack", minPhase = 2, maxPhase = 2, maxRange = 16, weight = 4,
		recovery = 1.2, cooldown = 4, shockwave = false, eruption = false,
		steps = {
			step("Arc", "Sweep", 0.95, 19, { angle = 160, damage = 24 }),
			step("Arc", "Backhand", 0.6, 19, { angle = 160, damage = 24 }),
			step("Line", "Overhead", 0.85, 27, { width = 9, damage = 34 }),
		},
	},
	{
		name = "Despair, Ye Mighty", state = "AoESlam", minPhase = 2, maxPhase = 2, maxRange = 18, weight = 3,
		recovery = 2.0, cooldown = 10, shockwave = true, eruption = false,
		steps = { step("Circle", "Slam", 1.5, 18, { damage = 36, unblockable = true }) },
	},
	{
		name = "Lone and Level Sands", state = "AoESlam", minPhase = 2, maxPhase = 2, maxRange = 60, weight = 2,
		recovery = 1.2, cooldown = 8, shockwave = false, eruption = true,
		steps = {
			step("Circle", "Raise", 1.2, 7, { damage = 22, unblockable = true }),
			step("Circle", "Raise", 0.9, 7, { damage = 22, unblockable = true }),
			step("Circle", "Raise", 0.9, 7, { damage = 22, unblockable = true }),
		},
	},
}
Boss.Moves = moves

return Boss
