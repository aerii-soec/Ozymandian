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
check(expired == "Dodge" and m.state == "HeavyAttacking", "stale buffered input expires")

-- roll queued in endlag, and i-frames
m = fresh()
SM.send(m, "Light", nil, now)
run(m, 0.5)
SM.send(m, "Dodge", nil, now)
run(m, 0.15)
check(m.state == "Dodging", "roll buffered out of attack recovery")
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
check(m.state == "Parrying", "block starts in parry window")
outcome, damage = SM.resolveHit(m, hit(), now + 0.1, true, 0, true)
check(outcome == "Parried" and damage == 0, "parry inside window")
check(m.rebukeUntil > now, "parry opens rebuke")
SM.send(m, "HeavyStart", nil, now + 0.15)
check(m.action == "Rebuke", "heavy after parry is a rebuke")

m = fresh()
SM.send(m, "BlockStart", nil, now)
run(m, 0.4)
check(m.state == "Blocking", "held guard lingers")
outcome, damage = SM.resolveHit(m, hit(), now, true, 0, true)
check(outcome == "Blocked" and damage == 2 and m.state == "Blocking" and m.action == "Stun", "late block chips 10%")
run(m, 0.3)
check(m.state == "Blocking", "returns to guard after block stun")

m = fresh()
SM.send(m, "BlockStart", nil, now)
SM.send(m, "BlockEnd", nil, now + 0.02)
check(m.state == "Parrying", "tap still plays its parry window")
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
check(m.gait == "Sprint", "sprinting")
SM.send(m, "SprintEnd", nil, now)
run(m, 0.1, true)
check(m.gait == "Walk", "walking")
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

-- equip load tiers and derived stats
check(Formulas.tier(15, 50) == "Light" and Formulas.tier(15.1, 50) == "Medium", "light boundary")
check(Formulas.tier(35, 50) == "Medium" and Formulas.tier(50, 50) == "Heavy" and Formulas.tier(50.1, 50) == "Overloaded", "heavy boundaries")
check(Formulas.effective(20) == 20 and Formulas.effective(40) == 30 and Formulas.effective(60) == 35, "diminishing returns")

-- weight changes the dodge
local function dodge(tier)
	local w = SM.new(now, tier)
	SM.send(w, "Dodge", {}, now)
	return w
end
local heavy, over = dodge("Heavy"), dodge("Overloaded")
check(heavy.stamina == 74 and heavy.duration > dodge("Light").duration, "heavy rolls cost more and recover slower")
check(SM.resolveHit(heavy, hit(), now + 0.1, true, 0, true) == "Hit", "heavy i-frames start late")
check(over.action == "Stumble" and SM.resolveHit(over, hit(), now + 0.2, true, 0, true) == "Hit", "overloaded has no i-frames")
m = SM.new(now, "Medium")
SM.send(m, "Dodge", nil, now)
check(m.action == "Backstep", "no direction is a backstep")
m = SM.new(now, "Overloaded")
SM.send(m, "SprintStart", nil, now)
run(m, 0.1, true)
check(m.gait == "Walk", "overloaded cannot sprint")
m = SM.new(now, "Medium", 160)
check(m.stamina == 160, "endurance raises the stamina cap")
SM.setLoad(m, "Light", 100)
check(m.stamina == 100 and m.tier == "Light", "load change clamps stamina")

-- profile rules
local profile = ProfileSchema.template()
ProfileSchema.grantStarter(profile)
ProfileSchema.grantStarter(profile)
check(#profile.Inventory == 5 and Formulas.derive(profile).tier == "Medium", "starter kit granted once")
check(ProfileSchema.die(profile, 1, 2, 3) == 0 and not profile.DeathMarker.Exists, "dying with nothing leaves no marker")
ProfileSchema.addEssence(profile, 500)
check(ProfileSchema.die(profile, 1, 2, 3) == 500 and profile.Essence == 0, "death moves essence to the marker")
check(ProfileSchema.die(profile, 9, 9, 9) == 0 and profile.DeathMarker.Position[1] == 1, "empty death keeps the marker")
ProfileSchema.addEssence(profile, 40)
ProfileSchema.die(profile, 4, 5, 6)
check(profile.DeathMarker.LostEssenceAmount == 40, "a second loss replaces the marker")
check(ProfileSchema.recover(profile) == 40 and ProfileSchema.recover(profile) == 0 and profile.Essence == 40, "recovery pays once")

local broken: any = ProfileSchema.template()
broken.Essence = 0 / 0
broken.Stats = { Vigor = -4, Strength = "9" }
broken.Inventory = { { uid = "i1", itemId = "ruin_sword", quantity = 99 }, { uid = "i1", itemId = "ruin_sword" }, { uid = "i7", itemId = "cheat" }, 5 }
broken.Equipment = { Armor = "i1", OffHand = "i404" }
broken.DeathMarker = { Position = { 1 }, LostEssenceAmount = 10, Exists = true }
ProfileSchema.sanitize(broken)
check(broken.Essence == 0 and broken.Stats.Vigor == 0 and broken.Stats.Strength == 0 and broken.Level == 1, "bad numbers repaired")
check(#broken.Inventory == 1 and broken.Inventory[1].quantity == 1 and broken.NextUid == 2, "duplicate and unknown items dropped")
check(broken.Equipment.Armor == nil and broken.Equipment.OffHand == nil and broken.Equipment.MainHand == "i1", "equipment repaired")
check(not broken.DeathMarker.Exists, "corrupt marker discarded")
check(ProfileSchema.isFromFuture({ Version = 2 }) and not ProfileSchema.isFromFuture({}), "newer saves are detected")

-- validators and rate limiting
local shape = Guard.shape({ n = Guard.integer(0, 10), s = Guard.optional(Guard.string(4)) })
check(shape({ n = 3 }) and shape({ n = 3, s = "abcd" }), "valid payloads pass")
check(not shape({ n = 3.5 }) and not shape({ n = 0 / 0 }) and not shape({ n = math.huge }) and not shape({ n = 3, x = 1 })
	and not shape({ n = 3, s = "abcde" }) and not shape("n") and not shape(setmetatable({ n = 1 }, {})), "hostile payloads fail")
local limiter = RateLimiter.new()
local allowed = 0
for _ = 1, 20 do
	if limiter:allow("p", "c", { rate = 2, burst = 5 }, 0) then allowed += 1 end
end
check(allowed == 5, "burst is capped")
check(limiter:allow("p", "c", { rate = 2, burst = 5 }, 1) and limiter:allow("q", "c", { rate = 2, burst = 5 }, 0), "refills, per player")

-- janitor
local order = {}
local j = Janitor.new()
j:Add(function() table.insert(order, 1) end)
j:Add({ Destroy = function() table.insert(order, 2) end })
j:Add(function() error("boom") end)
j:Add(function() table.insert(order, 9) end, nil, "slot")
j:Add(function() table.insert(order, 3) end, nil, "slot")
local realWarn = warn
warn = function() end
j:Destroy()
warn = realWarn
j:Add(function() table.insert(order, 4) end)
check(table.concat(order) == "93214", "newest first, survives errors, no leaks after destroy")

print(`{passed} checks passed`)
