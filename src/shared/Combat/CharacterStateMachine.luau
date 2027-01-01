--!strict
-- Deterministic combat rules shared by client prediction and server authority.
-- Time is always passed in, and there are no Instances, so the whole file runs headless.
local Config = require(script.Parent.Parent.Config.CombatConfig)

export type State =
	"Idle" | "Walking" | "Sprinting" | "LightAttackCombo" | "HeavyAttack" | "DodgeRoll" | "Slide"
	| "Parry" | "Block" | "BlockStun" | "Staggered" | "Dead"

export type Intent =
	"Light" | "HeavyStart" | "HeavyRelease" | "Dodge" | "Slide" | "BlockStart" | "BlockEnd"
	| "SprintStart" | "SprintEnd"

export type Buffered = { intent: Intent, dir: any, expires: number, released: boolean }

export type Machine = {
	state: State,
	enteredAt: number,
	duration: number,
	action: string?,
	startup: number,
	motion: number,
	charging: boolean,
	dir: any, -- Vector3 in game
	seq: number, -- increments on every state change
	swingId: number, -- increments on every new swing (hit whitelist key)
	combo: number,
	comboExpire: number,
	rebukeUntil: number,
	stamina: number,
	poise: number,
	lastSpend: number,
	lastPoiseHit: number,
	lastCombat: number,
	sprintHeld: boolean,
	blockHeld: boolean,
	blockStart: number,
	lastBlockEnd: number,
	parryArmed: boolean,
	buffer: Buffered?,
	onChanged: ((Machine, State) -> ())?,
}

export type HitInfo = {
	damage: number,
	poise: number,
	guard: number,
	unblockable: boolean,
	unparryable: boolean,
}

export type Outcome = "Evaded" | "Parried" | "Blocked" | "GuardBroken" | "Hit" | "Staggered" | "Ignored"

local SM = {}

local LOCOMOTION: { [string]: boolean } = { Idle = true, Walking = true, Sprinting = true }

function SM.isLocomotion(state: State): boolean
	return LOCOMOTION[state] == true
end

function SM.new(now: number): Machine
	return {
		state = "Idle", enteredAt = now, duration = 0, action = nil, startup = 0, motion = 1,
		charging = false, dir = nil, seq = 0, swingId = 0, combo = 0, comboExpire = 0, rebukeUntil = 0,
		stamina = Config.Stamina.max, poise = Config.Poise.max,
		lastSpend = -100, lastPoiseHit = -100, lastCombat = -100,
		sprintHeld = false, blockHeld = false, blockStart = -100, lastBlockEnd = -100, parryArmed = false,
		buffer = nil, onChanged = nil,
	}
end

function SM.enter(m: Machine, state: State, now: number, duration: number?, action: string?, charging: boolean?)
	local previous = m.state
	m.state = state
	m.enteredAt = now
	m.duration = duration or 0
	m.action = action
	m.charging = charging == true
	m.seq += 1
	local callback = m.onChanged
	if callback then
		callback(m, previous)
	end
end

function SM.elapsed(m: Machine, now: number): number
	return now - m.enteredAt
end

function SM.isAttacking(m: Machine): boolean
	return (m.state == "LightAttackCombo" or m.state == "HeavyAttack") and not m.charging
end

-- Progress (0..1) through the active window, or nil when the weapon is not live.
function SM.activeAlpha(m: Machine, now: number, slack: number?): number?
	if not SM.isAttacking(m) or not m.action then
		return nil
	end
	local attack = Config.Attacks[m.action]
	local t = now - m.enteredAt - m.startup
	if t < 0 or t > attack.active + (slack or 0) then
		return nil
	end
	return math.clamp(t / attack.active, 0, 1)
end

function SM.canStart(m: Machine, intent: Intent, now: number): boolean
	local state = m.state
	if state == "Dead" or state == "Staggered" then
		return false
	end
	if intent == "HeavyStart" and now <= m.rebukeUntil
		and (state == "Parry" or state == "Block" or state == "BlockStun" or LOCOMOTION[state]) then
		return true
	end
	if LOCOMOTION[state] then
		return intent ~= "Slide" or (m.sprintHeld and state == "Sprinting")
	end
	if state == "Parry" or state == "Block" then
		return intent == "Dodge"
	end
	if state == "Slide" then
		return intent == "Light" and now - m.enteredAt > 0.3
	end
	if SM.isAttacking(m) and m.action then
		local attack = Config.Attacks[m.action]
		local elapsed = now - m.enteredAt
		if intent == "Dodge" and elapsed <= Config.EarlyDodgeCancel then
			return true
		end
		local chainAt = m.startup + attack.active + attack.recovery * Config.Combo.cancelPoint
		return elapsed >= chainAt and (intent == "Light" or intent == "Dodge")
	end
	return false
end

local function spend(m: Machine, amount: number, now: number)
	m.stamina = math.max(0, m.stamina - amount)
	m.lastSpend = now
end

local function startSwing(m: Machine, state: State, name: string, startup: number, motion: number, now: number)
	m.startup = startup
	m.motion = motion
	m.swingId += 1
	SM.enter(m, state, now, Config.total(Config.Attacks[name], startup), name)
end

local function execute(m: Machine, intent: Intent, dir: any, now: number): boolean
	if not SM.canStart(m, intent, now) then
		return false
	end
	if intent ~= "BlockStart" and m.stamina <= 0 then
		return false
	end

	if intent == "Light" then
		local chaining = m.state == "LightAttackCombo" or now <= m.comboExpire
		m.combo = if chaining then m.combo % Config.Combo.length + 1 else 1
		local name = "Light" .. m.combo
		local attack = Config.Attacks[name]
		spend(m, attack.stamina, now)
		startSwing(m, "LightAttackCombo", name, attack.startup, attack.motion, now)
	elseif intent == "HeavyStart" then
		m.combo = 0
		if now <= m.rebukeUntil then
			m.rebukeUntil = 0
			local attack = Config.Attacks.Rebuke
			spend(m, attack.stamina, now)
			startSwing(m, "HeavyAttack", "Rebuke", attack.startup, attack.motion, now)
		else
			local attack = Config.Attacks.Heavy
			spend(m, attack.stamina, now)
			m.startup = attack.startup
			SM.enter(m, "HeavyAttack", now, Config.Heavy.maxCharge, "Heavy", true)
		end
	elseif intent == "Dodge" then
		m.combo = 0
		spend(m, Config.Stamina.dodge, now)
		m.dir = dir
		SM.enter(m, "DodgeRoll", now, Config.Dodge.duration)
	elseif intent == "Slide" then
		spend(m, Config.Stamina.slide, now)
		m.dir = dir
		SM.enter(m, "Slide", now, Config.Slide.duration)
	elseif intent == "BlockStart" then
		m.blockStart = now
		m.parryArmed = now - m.lastBlockEnd >= Config.Parry.rearm -- mashing never parries
		SM.enter(m, "Parry", now, Config.Parry.window)
	else
		return false
	end
	return true
end

local function releaseHeavy(m: Machine, now: number)
	if not (m.state == "HeavyAttack" and m.charging) then
		return
	end
	local held = now - m.enteredAt
	local base = Config.Attacks.Heavy
	local startup = math.max(Config.Heavy.minRelease, base.startup - held)
	local charge = math.clamp((held - base.startup) / (Config.Heavy.maxCharge - base.startup), 0, 1)
	startSwing(m, "HeavyAttack", "Heavy", startup, base.motion + Config.Heavy.bonusMotion * charge, now)
end

-- Single entry point for input. Illegal-now actions go into a one-slot buffer (newest wins).
function SM.send(m: Machine, intent: Intent, dir: any, now: number): "Executed" | "Buffered" | "Ignored"
	if m.state == "Dead" then
		return "Ignored"
	end
	if intent == "SprintStart" or intent == "SprintEnd" then
		m.sprintHeld = intent == "SprintStart"
		return "Executed"
	end
	if intent == "HeavyRelease" then
		local queued = m.buffer
		if queued and queued.intent == "HeavyStart" then
			queued.released = true
		else
			releaseHeavy(m, now)
		end
		return "Executed"
	end
	if intent == "BlockEnd" then
		if m.blockHeld then
			m.blockHeld = false
			m.lastBlockEnd = now
		end
		local queued = m.buffer
		if queued and queued.intent == "BlockStart" then
			m.buffer = nil
		end
		-- A tapped parry still plays out its window; a lingering block drops at once.
		if m.state == "Block" then
			SM.enter(m, "Idle", now)
		end
		return "Executed"
	end

	if intent == "BlockStart" then
		m.blockHeld = true
	end
	if execute(m, intent, dir, now) then
		m.buffer = nil
		return "Executed"
	end
	m.buffer = { intent = intent, dir = dir, expires = now + Config.Buffer, released = false }
	return "Buffered"
end

function SM.stagger(m: Machine, now: number, duration: number)
	if m.state == "Dead" then
		return
	end
	m.buffer = nil
	m.combo = 0
	m.rebukeUntil = 0
	m.poise = Config.Poise.max
	SM.enter(m, "Staggered", now, duration)
end

function SM.kill(m: Machine, now: number)
	m.buffer = nil
	SM.enter(m, "Dead", now)
end

-- Advance timers, buffer and resources. Returns the intent that expired unexecuted, if any.
function SM.step(m: Machine, now: number, dt: number, moving: boolean): Intent?
	if m.state == "Dead" then
		return nil
	end
	local elapsed = now - m.enteredAt
	local state = m.state

	if state == "HeavyAttack" and m.charging then
		if elapsed >= Config.Heavy.maxCharge then
			releaseHeavy(m, now)
		end
	elseif state == "LightAttackCombo" or state == "HeavyAttack" then
		if elapsed >= m.duration then
			m.comboExpire = now + Config.Combo.resetAfter
			SM.enter(m, "Idle", now)
		end
	elseif state == "Parry" then
		if elapsed >= m.duration then
			SM.enter(m, if m.blockHeld then "Block" else "Idle", now)
		end
	elseif state == "BlockStun" then
		if elapsed >= m.duration then
			m.parryArmed = false
			SM.enter(m, if m.blockHeld then "Block" else "Idle", now)
		end
	elseif state == "DodgeRoll" or state == "Slide" or state == "Staggered" then
		if elapsed >= m.duration then
			SM.enter(m, "Idle", now)
		end
	end

	if SM.isLocomotion(m.state) then
		local goal: State = "Idle"
		if moving then
			goal = if m.sprintHeld and m.stamina > 0 then "Sprinting" else "Walking"
		end
		if goal ~= m.state then
			SM.enter(m, goal, now)
		end
	end

	local expired: Intent? = nil
	local queued = m.buffer
	if queued then
		if now > queued.expires then
			m.buffer = nil
			expired = queued.intent
		elseif execute(m, queued.intent, queued.dir, now) then
			m.buffer = nil
			if queued.released then
				releaseHeavy(m, now)
			end
		end
	elseif m.blockHeld and SM.isLocomotion(m.state) then
		-- Block still held after an action: return to guard (never re-arms a parry).
		m.blockStart = now
		m.parryArmed = false
		SM.enter(m, "Block", now)
	end

	local inCombat = now - m.lastCombat < Config.CombatTimeout
	if m.state == "Sprinting" and inCombat then
		spend(m, Config.Stamina.sprint * dt, now)
	elseif (SM.isLocomotion(m.state) or m.state == "Block") and now - m.lastSpend >= Config.Stamina.delay then
		local rate = if m.state == "Block" then Config.Stamina.blockRegen else Config.Stamina.regen
		m.stamina = math.min(Config.Stamina.max, m.stamina + rate * dt)
	end
	if m.poise < Config.Poise.max and now - m.lastPoiseHit >= Config.Poise.resetTimeout then
		m.poise = Config.Poise.max
	end
	return expired
end

-- Server-side hit resolution. Mutates the victim machine and returns the health damage to apply.
function SM.resolveHit(m: Machine, hit: HitInfo, now: number, facingOk: boolean, ping: number, hasShield: boolean): (Outcome, number)
	if m.state == "Dead" then
		return "Ignored", 0
	end
	if m.state == "DodgeRoll" then
		local t = now - m.enteredAt
		if t >= Config.Dodge.iStart and t <= Config.Dodge.iEnd then
			return "Evaded", 0
		end
	end
	m.lastCombat = now

	local guarding = (m.state == "Parry" or m.state == "Block" or m.state == "BlockStun") and facingOk
	if guarding and not hit.unblockable then
		local bonus = math.clamp(ping, 0, Config.Parry.maxPingBonus)
		if m.parryArmed and not hit.unparryable and now - m.blockStart <= Config.Parry.window + bonus then
			m.rebukeUntil = now + Config.Parry.rebukeWindow + 0.15 + bonus
			return "Parried", 0
		end
		if m.state == "BlockStun" or now - m.blockStart >= Config.Block.raise then
			local reduction = if hasShield then Config.Block.shieldReduction else Config.Block.weaponReduction
			spend(m, hit.guard * (if hasShield then 1 else Config.Block.weaponCostMult), now)
			local chip = math.floor(hit.damage * (1 - reduction) + 1e-6) -- 20 * (1 - 0.9) is 1.999...
			if m.stamina <= 0 then
				SM.stagger(m, now, Config.Stagger.guardBreak)
				return "GuardBroken", chip
			end
			m.rebukeUntil = now + Config.Parry.rebukeWindow + bonus
			SM.enter(m, "BlockStun", now, Config.Block.stun)
			return "Blocked", chip
		end
	end

	m.poise -= hit.poise
	m.lastPoiseHit = now
	if m.poise <= 0 then
		SM.stagger(m, now, Config.Stagger.duration)
		return "Staggered", hit.damage
	end
	return "Hit", hit.damage
end

return SM
