--!strict
-- Every player-combat number lives here. Pure data: no Roblox types, so it is testable headless.

export type Attack = {
	startup: number,
	active: number,
	recovery: number,
	motion: number, -- damage multiplier
	stamina: number,
	poise: number, -- poise damage dealt
	guard: number, -- stamina cost to a blocker
	heavy: boolean,
	-- Server sweep volume, relative to the attacker root. Yaw: negative = right side, positive = left.
	yawFrom: number,
	yawTo: number,
	pitchFrom: number,
	pitchTo: number,
	reachBonus: number,
}

local Config = {}

Config.Health = 100
Config.HasShield = true
Config.Weapon = { base = 20, width = 2.4, height = 5, fallbackReach = 7, armLength = 2.1 }

local attacks: { [string]: Attack } = {
	Light1 = { startup = 0.25, active = 0.15, recovery = 0.35, motion = 1.0, stamina = 15, poise = 18, guard = 10, heavy = false, yawFrom = -75, yawTo = 70, pitchFrom = 0, pitchTo = 0, reachBonus = 0 },
	Light2 = { startup = 0.22, active = 0.15, recovery = 0.35, motion = 1.0, stamina = 15, poise = 18, guard = 10, heavy = false, yawFrom = 75, yawTo = -70, pitchFrom = 0, pitchTo = 0, reachBonus = 0 },
	Light3 = { startup = 0.34, active = 0.18, recovery = 0.6, motion = 1.45, stamina = 18, poise = 34, guard = 18, heavy = false, yawFrom = 0, yawTo = 0, pitchFrom = 65, pitchTo = -30, reachBonus = 0.5 },
	Heavy = { startup = 0.55, active = 0.18, recovery = 0.65, motion = 1.9, stamina = 28, poise = 55, guard = 26, heavy = true, yawFrom = -45, yawTo = 30, pitchFrom = 55, pitchTo = -30, reachBonus = 0.8 },
	Rebuke = { startup = 0.22, active = 0.18, recovery = 0.5, motion = 2.2, stamina = 22, poise = 60, guard = 30, heavy = true, yawFrom = -12, yawTo = 8, pitchFrom = 0, pitchTo = 0, reachBonus = 1.5 },
	-- Weapon arts
	ArtCleave = { startup = 0.45, active = 0.22, recovery = 0.7, motion = 2.4, stamina = 35, poise = 70, guard = 40, heavy = true, yawFrom = -110, yawTo = 110, pitchFrom = 0, pitchTo = 0, reachBonus = 2 },
	ArtGale = { startup = 0.3, active = 0.16, recovery = 0.55, motion = 1.8, stamina = 28, poise = 40, guard = 24, heavy = true, yawFrom = -6, yawTo = 6, pitchFrom = 0, pitchTo = 0, reachBonus = 3.5 },
}
Config.Attacks = attacks

-- Keep input/chain timing shared. Only the damage path depends on the equipped family.
local paths: {[string]: {[string]: Attack}} = {}
local function path(family:string, cuts:{{number}})
	local set: {[string]: Attack} = {}
	for i, a in cuts do
		local id = if i==4 then "Heavy" else "Light"..i
		local move = table.clone(attacks[id])
		move.yawFrom,move.yawTo,move.pitchFrom,move.pitchTo = a[1],a[2],a[3],a[4]
		move.reachBonus = a[5]
		set[id] = move
	end
	paths[family]=set
end

-- Yaw start/end, pitch start/end, extra reach. Blade retains the reference chain.
path("Dagger", {{-44,30,-18,18,0},{34,-38,12,-10,0},{-9,6,-6,6,.65},{-18,12,9,-6,.85}})
path("Spear", {{-7,6,-3,4,.65},{57,-61,5,-5,0},{-9,5,8,-5,1},{-4,4,0,0,1.4}})
path("Great", {{-92,81,22,-13,0},{77,-89,-16,17,0},{-16,14,69,-31,.5},{-97,97,16,-16,.6}})
path("Axe", {{-58,33,46,-23,0},{44,-63,-17,32,0},{-66,49,27,-17,.3},{-18,12,74,-35,.7}})
path("Warhammer", {{-26,14,58,-26,0},{68,-62,0,-12,0},{14,-12,74,-36,.45},{-5,6,78,-43,.75}})
path("Mace", {{-53,32,21,-14,0},{41,-29,33,-21,0},{-76,74,-8,8,.2},{-32,25,51,-32,.55}})

function Config.attack(class:string?, action:string): Attack
	local set = class and paths[class]
	return (set and set[action]) or attacks[action]
end

-- Basic shots use the existing stamina timeline. Arts and learned spells keep their MP gates.
local ranges: {[string]:number} = {Bow=85, Staff=76, Catalyst=56}
function Config.shotRange(class:string?, action:string?): number?
	if not class or not ranges[class] or not action then return nil end
	if action=="ArtGale" then return 85 end
	if action=="Heavy" then return math.min(85,ranges[class]+9) end
	if action=="Light1" or action=="Light2" or action=="Light3" then return ranges[class] end
	return nil
end

-- The Vial of Pure Sand: the healing charges that monoliths refill.
Config.Flask = { charges = 3, duration = 1.2, healAt = 0.7, heal = 0.45, walk = 6 }

Config.Heavy = { maxCharge = 1.2, minRelease = 0.12, bonusMotion = 0.6 }
Config.Combo = {
	length = 3,
	cancelPoint = 0.6, -- chain/roll opens in the last 40% of recovery
	resetAfter = 0.45, -- cadence window after returning to neutral
}
Config.Buffer = 0.3
Config.EarlyDodgeCancel = 0.1

Config.Stamina = { max = 100, regen = 40, blockRegen = 20, delay = 0.8, sprint = 8, dodge = 20, slide = 12 }
Config.Block = { raise = 0.12, arc = 130, shieldReduction = 0.9, weaponReduction = 0.5, weaponCostMult = 1.5, stun = 0.25 }
Config.Parry = { window = 0.18, rearm = 0.35, maxPingBonus = 0.1, attackerStagger = 1.0, rebukeWindow = 0.35 }
Config.Poise = { max = 100, resetTimeout = 4 }
Config.Stagger = { duration = 0.8, guardBreak = 1.2 }
Config.Dodge = { duration = 0.6, travel = 0.45, distance = 13, iStart = 0.08, iEnd = 0.40 }
Config.Slide = { duration = 0.7, startSpeed = 40, endSpeed = 16 }
Config.Move = { walk = 16, sprint = 28, block = 8, attack = 5, charge = 6, stagger = 0, jumpPower = 50 }
Config.Hitstop = 0.07
Config.CombatTimeout = 5

-- Share of the arm pose driven by the procedural swing on top of the Roblox tool animations.
Config.ProceduralArmWeight = 0.85

function Config.total(a: Attack, startup: number?): number
	return (startup or a.startup) + a.active + a.recovery
end

function Config.damage(motion: number): number
	return math.max(1, math.floor(Config.Weapon.base * motion))
end

return Config
