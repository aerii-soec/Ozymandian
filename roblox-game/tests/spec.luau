-- Headless rules tests. Run with: python3 tests/run.py  (needs the `luau` CLI)
local now = 0
local DT = 1 / 60
local passed = 0

local function check(condition: any, name: string)
	if not condition then
		error("FAILED: " .. name, 2)
	end
	passed += 1
end

local function run(m, seconds: number, moving: boolean?)
	local stop = now + seconds
	while now < stop - 1e-9 do
		now += DT
		SM.step(m, now, DT, moving == true)
	end
end

local function fresh()
	now = 100
	return SM.new(now)
end

local function hit(damage: number?, poise: number?, unblockable: boolean?)
	return { damage = damage or 20, poise = poise or 20, guard = 10, unblockable = unblockable == true, unparryable = unblockable == true }
end

-- 3-chain combo with a cadence window
local m = fresh()
check(SM.send(m, "Light", nil, now) == "Executed" and m.action == "Light1", "first light")
check(SM.send(m, "Light", nil, now) == "Buffered", "early press is buffered")
run(m, 0.75 - 0.2)
check(SM.send(m, "Light", nil, now) ~= "Ignored", "press during endlag")
run(m, 0.15)
check(m.action == "Light2", "buffered input chains into Light2")
run(m, 0.62)
SM.send(m, "Light", nil, now)
check(m.action == "Light3", "third hit")
run(m, 1.15)
check(m.state == "Idle", "returns to idle")
SM.send(m, "Light", nil, now)
check(m.action == "Light1", "combo wraps after three")
m = fresh()
SM.send(m, "Light", nil, now)
run(m, 0.75 + 0.6)
SM.send(m, "Light", nil, now)
check(m.action == "Light1", "cadence window expires")

-- buffer expiry
m = fresh()
SM.send(m, "HeavyStart", nil, now)
SM.send(m, "HeavyRelease", nil, now)
run(m, 0.2)
SM.send(m, "Dodge", nil, now)
local expired
for _ = 1, 30 do
	now += DT
	expired = SM.step(m, now, DT, false) or expired
end
check(expired == "Dodge" and m.state == "HeavyAttack", "stale buffered input expires")

-- roll queued in endlag, and i-frames
m = fresh()
SM.send(m, "Light", nil, now)
run(m, 0.5)
SM.send(m, "Dodge", nil, now)
run(m, 0.15)
check(m.state == "DodgeRoll", "roll buffered out of attack recovery")
local outcome, damage = SM.resolveHit(m, hit(), now + 0.15, true, 0, true)
check(outcome == "Evaded" and damage == 0, "i-frames evade")
outcome = SM.resolveHit(m, hit(), m.enteredAt + 0.5, true, 0, true)
check(outcome == "Hit", "recovery of the roll is vulnerable")

-- early cancel
m = fresh()
SM.send(m, "Light", nil, now)
run(m, 0.05)
check(SM.send(m, "Dodge", nil, now) == "Executed", "startup can be cancelled early")

-- parry window, lingering block, anti-mash
m = fresh()
SM.send(m, "BlockStart", nil, now)
check(m.state == "Parry", "block starts in parry window")
outcome, damage = SM.resolveHit(m, hit(), now + 0.1, true, 0, true)
check(outcome == "Parried" and damage == 0, "parry inside window")
check(m.rebukeUntil > now, "parry opens rebuke")
SM.send(m, "HeavyStart", nil, now + 0.15)
check(m.action == "Rebuke", "heavy after parry is a rebuke")

m = fresh()
SM.send(m, "BlockStart", nil, now)
run(m, 0.4)
check(m.state == "Block", "held guard lingers")
outcome, damage = SM.resolveHit(m, hit(), now, true, 0, true)
check(outcome == "Blocked" and damage == 2 and m.state == "BlockStun", "late block chips 10%")
run(m, 0.3)
check(m.state == "Block", "returns to guard after block stun")

m = fresh()
SM.send(m, "BlockStart", nil, now)
SM.send(m, "BlockEnd", nil, now + 0.02)
check(m.state == "Parry", "tap still plays its parry window")
SM.send(m, "BlockStart", nil, now + 0.1)
run(m, 0.3)
SM.send(m, "BlockEnd", nil, now)
SM.send(m, "BlockStart", nil, now + 0.05)
outcome = SM.resolveHit(m, hit(), now + 0.08, true, 0, true)
check(outcome ~= "Parried", "mashing cannot parry")

m = fresh()
SM.send(m, "BlockStart", nil, now)
outcome = SM.resolveHit(m, hit(20, 20, true), now + 0.05, true, 0, true)
check(outcome == "Hit", "unblockable ignores guard")
m = fresh()
SM.send(m, "BlockStart", nil, now)
outcome = SM.resolveHit(m, hit(), now + 0.05, false, 0, true)
check(outcome == "Hit", "no guard from behind")

-- guard break
m = fresh()
SM.send(m, "BlockStart", nil, now)
run(m, 0.4)
m.stamina = 5
outcome = SM.resolveHit(m, hit(), now, true, 0, true)
check(outcome == "GuardBroken" and m.state == "Staggered", "guard break")

-- poise, stagger, timeout reset
m = fresh()
outcome = SM.resolveHit(m, hit(10, 60), now, true, 0, true)
check(outcome == "Hit" and m.poise == 40, "poise damage")
outcome = SM.resolveHit(m, hit(10, 60), now + 0.5, true, 0, true)
check(outcome == "Staggered" and m.state == "Staggered" and m.poise == 100, "poise break")
check(SM.send(m, "Dodge", nil, now + 0.6) == "Buffered", "no acting while staggered")
m = fresh()
SM.resolveHit(m, hit(10, 60), now, true, 0, true)
run(m, 4.1)
check(m.poise == 100, "poise resets on timeout")

-- charge scales damage and auto releases
m = fresh()
SM.send(m, "HeavyStart", nil, now)
check(m.charging, "charging")
run(m, 1.25)
check(not m.charging and m.motion > 2.4, "full charge auto releases")

-- stamina
m = fresh()
SM.send(m, "Dodge", nil, now)
check(m.stamina == 80, "roll cost")
run(m, 2)
check(m.stamina == 100, "regenerates after delay")
m.stamina = 0
check(SM.send(m, "Light", nil, now) == "Buffered", "no stamina no attack")

-- locomotion, death
m = fresh()
SM.send(m, "SprintStart", nil, now)
run(m, 0.1, true)
check(m.state == "Sprinting", "sprinting")
SM.send(m, "SprintEnd", nil, now)
run(m, 0.1, true)
check(m.state == "Walking", "walking")
SM.kill(m, now)
check(SM.send(m, "Light", nil, now) == "Ignored", "dead is dead")

-- active window only while swinging
m = fresh()
SM.send(m, "Light", nil, now)
check(SM.activeAlpha(m, now + 0.1) == nil, "windup is not live")
check(SM.activeAlpha(m, now + 0.33) ~= nil, "active is live")
check(SM.activeAlpha(m, now + 0.5) == nil, "recovery is not live")

-- telegraph geometry (look = -Z)
check(Geometry.inArc(0, -10, 0, -1, 18, 150), "arc front")
check(not Geometry.inArc(0, 10, 0, -1, 18, 150), "arc behind")
check(Geometry.inLine(3, -20, 0, -1, 26, 8), "line inside")
check(not Geometry.inLine(5, -20, 0, -1, 26, 8), "line beside")
check(Geometry.inCircle(3, 4, 5) and not Geometry.inCircle(4, 4, 5), "circle")
check(Geometry.ringCrossed(20, 19.5, 20.2, 3.5) and not Geometry.ringCrossed(30, 19.5, 20.2, 3.5), "ring")

-- camera spring settles and stays stable through a frame spike
local s = Spring.new(420, 0.28)
Spring.impulse(s, 10)
Spring.step(s, 0.5)
for _ = 1, 240 do
	Spring.step(s, DT)
end
check(math.abs(s.position) < 1e-3, "spring settles")

-- boss data sanity
for _, move in Boss.Moves do
	check(#move.steps > 0 and move.weight > 0, move.name)
	for _, st in move.steps do
		check(st.windup * Boss.PhaseTwoWindupScale >= 0.5, move.name .. " stays readable in phase two")
	end
end

print(`{passed} checks passed`)
