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
local lost, destroyed = ProfileSchema.die(profile, 9, 9, 9)
check(lost == 0 and destroyed == 500 and not profile.DeathMarker.Exists, "a second death destroys the bloodstain for good")
profile.Essence = 500
ProfileSchema.die(profile, 1, 2, 3)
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
check((broken.Equipment :: any).Armor == nil and broken.Equipment.Chest == nil and broken.Equipment.OffHand == nil and broken.Equipment.MainHand == "i1", "equipment repaired")
check(not broken.DeathMarker.Exists, "corrupt marker discarded")
local v2 = ProfileSchema.template() :: any
v2.Version, v2.Quest, v2.Essence = 2, nil, 77
ProfileSchema.sanitize(v2)
check(v2.Version == ProfileSchema.Version and v2.Essence == 77 and v2.Quest.cycle == 0 and next(v2.Quest.kills) == nil, "a version 2 save gains an empty quest log")
v2.Quest = { flags = { a = true, b = 5 }, counters = { n = -3 }, cycle = 99.5 }
ProfileSchema.sanitize(v2)
check(v2.Quest.flags.a == true and v2.Quest.flags.b == nil and v2.Quest.counters.n == 0 and v2.Quest.cycle == 99 and v2.Quest.deaths == 0, "a damaged quest log is repaired")
check(ProfileSchema.isFromFuture({ Version = ProfileSchema.Version + 1 }) and not ProfileSchema.isFromFuture({}), "newer saves are detected")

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

---------------------------------------------------------------- phases 4 and 5
do
	local data = ProfileSchema.template()
	ProfileSchema.grantStarter(data)
	local sword = ProfileSchema.addItem(data, "colossus_greatsword")
	assert(sword)
	check(ProfileSchema.equip(data, sword.uid), "unmet gear can still be worn")
	local weak = Formulas.derive(data)
	check(not weak.weaponMet and table.find(weak.unmet, "MainHand") ~= nil, "24 STR / 16 DEX requirement is reported")
	data.Stats.Strength, data.Stats.Dexterity = 14, 6
	local strong = Formulas.derive(data)
	check(strong.weaponMet and strong.attackSpeed > weak.attackSpeed, "meeting requirements restores swing speed")
	data.Stats.Strength, data.Stats.Dexterity = 13, 6
	local near = Formulas.derive(data)
	check(math.abs(near.damageMultiplier / strong.damageMultiplier - 0.2) < 0.01, "failing requirements removes 80% effectiveness")

	check(Formulas.levelCost(1) == 50 and Formulas.levelCost(4) == 400, "cost = base * level ^ exponent")
	data = ProfileSchema.template()
	data.Essence = 60
	check(ProfileSchema.levelUp(data, "Vigor") and data.Essence == 10 and data.Level == 2, "level up spends essence")
	local ok, why = ProfileSchema.levelUp(data, "Vigor")
	check(not ok and why == "NotEnoughEssence", "cannot level without essence")
	check(Formulas.derive(data).maxHealth == 108, "vigor raises health")

	ProfileSchema.grantStarter(data)
	local a = ProfileSchema.addItem(data, "sun_relic")
	local b = ProfileSchema.addItem(data, "scarab_relic")
	assert(a and b)
	ProfileSchema.equip(data, a.uid)
	ProfileSchema.equip(data, b.uid)
	check(data.Equipment.Accessory1 == a.uid and data.Equipment.Accessory2 == b.uid, "two relic slots fill in order")
	check(Formulas.derive(data).maxHealth == 148 and Formulas.derive(data).maxStamina == 120, "relics change derived stats")
	check(not ProfileSchema.equip(data, a.uid), "one relic cannot be worn twice")
	local worn, reason = ProfileSchema.deposit(data, a.uid)
	check(not worn and reason == "Equipped", "equipped items cannot be stored")
	ProfileSchema.unequip(data, "Accessory1")
	check(ProfileSchema.deposit(data, a.uid) and #data.Storage == 1 and ProfileSchema.withdraw(data, a.uid) and #data.Storage == 0, "storage round trip")

	local old = ProfileSchema.template() :: any
	ProfileSchema.grantStarter(old)
	old.Version, old.Storage, old.FlaskCharges = 1, nil, nil
	old.Equipment.Armor, old.Equipment.Body = old.Equipment.Body, nil
	ProfileSchema.sanitize(old)
	check(old.Equipment.Body ~= nil and old.Equipment.Armor == nil and old.FlaskCharges == 3, "version 1 saves migrate")
end

do
	local function player(role, session) return { isPlayer = true, role = role, session = session } end
	local enemy = { isPlayer = false }
	local host, phantom, invader = player("Host", "w1"), player("CoOpPhantom", "w1"), player("Invader", "w1")
	check(not Factions.canDamage(phantom, host) and not Factions.canDamage(host, phantom), "phantoms cannot hurt the host")
	check(Factions.canDamage(invader, host) and Factions.canDamage(invader, phantom) and Factions.canDamage(phantom, invader), "invader fights the world")
	check(not Factions.canDamage(invader, enemy) and not Factions.canDamage(enemy, invader), "invader is neutral to enemies")
	check(Factions.canDamage(enemy, { isPlayer = true, role = "Invader", session = "w1" }) == false
		and Factions.canDamage({ isPlayer = false, seeded = true }, invader), "seeded enemies turn on invaders")
	check(not Factions.canDamage(player("Solo"), player("Solo")), "no PvP outside a session")
	check(not Factions.canDamage(invader, player("Host", "w2")), "worlds do not bleed into each other")
	check(Factions.hasRoom({ "Host", "CoOpPhantom" }, "CoOpPhantom") and not Factions.hasRoom({ "Host", "CoOpPhantom", "CoOpPhantom" }, "CoOpPhantom")
		and not Factions.hasRoom({ "Host", "Invader" }, "Invader"), "capacity: 1 host, 2 phantoms, 1 invader")
end

do
	local history = {}
	for i = 0, 20 do
		LagCompensation.push(history, i * 0.1, i, 0, 0)
	end
	local x = LagCompensation.sample(history, 1.55)
	check(x and math.abs(x - 15.5) < 1e-6 and #history <= 12, "history interpolates and stays bounded")
	check(LagCompensation.rewindTime(10, 5) == 10 - LagCompensation.MaxRewind, "a huge ping cannot rewind further than the cap")
	check(LagCompensation.inSwing(0, -4, 0, -1, 7, -75, 70, 0, 1), "target ahead is inside the swing")
	check(not LagCompensation.inSwing(0, 4, 0, -1, 7, -75, 70, 0, 1), "target behind is not")
	check(not LagCompensation.inSwing(0, -20, 0, -1, 7, -75, 70, 0, 1), "target out of reach is not")
	check(LagCompensation.inSwing(-3, -2, 0, -1, 7, -75, 70, 0.6, 1) and not LagCompensation.inSwing(-3, -2, 0, -1, 7, -75, 70, 0, 0.2),
		"the swept part of the arc matters")
end

do
	local m = SM.new(0)
	SM.stagger(m, 0, 1)
	check(IntegrityRules.rejectReason(m, "Light", 0.1) == "Stagger", "attacks during stagger are rejected")
	check(IntegrityRules.rejectReason(m, "BlockEnd", 0.1) == nil, "releases are always accepted")
	m = SM.new(0)
	SM.send(m, "Light", nil, 0)
	check(IntegrityRules.rejectReason(m, "Light", 0.42) == "Recovery", "early recovery rejects an animation cancel")
	check(IntegrityRules.rejectReason(m, "Light", 0.6) == nil, "the buffer window is still honoured")
	local times, flooded = {}, false
	for i = 1, 40 do flooded = IntegrityRules.attackFlood(times, i * 0.02) or flooded end
	check(flooded, "rapid-fire attack packets are detected")
	check(IntegrityRules.maxDistance(28, 0.5) < 30, "speed limit has bounded slack")

	m = SM.new(0)
	m.flask, m.art = 1, "ArtGale"
	check(SM.send(m, "Heal", nil, 0) == "Executed" and m.state == "Drinking" and m.flask == 0, "drinking spends a vial")
	check(not SM.canStart(m, "Dodge", 0.3), "drinking cannot be cancelled")
	SM.step(m, 1.3, 0.1, false)
	check(m.state == "Idle" and SM.send(m, "Heal", nil, 1.4) ~= "Executed", "no vial, no drink")
	m = SM.new(0)
	m.art = "ArtGale"
	check(SM.send(m, "Art", nil, 0) == "Executed" and m.action == "ArtGale" and m.stamina == 72, "weapon art")
	local slow, fast = SM.new(0), SM.new(0)
	slow.speed = 0.6
	SM.send(slow, "Light", nil, 0)
	SM.send(fast, "Light", nil, 0)
	check(slow.duration > fast.duration * 1.6 and slow.startup > fast.startup, "unmet requirements slow the animation")
end

do
	local g = GhostBar.new()
	GhostBar.set(g, 0.5)
	GhostBar.step(g, 0.2)
	check(g.trail == 1 and g.shown < 1, "the ghost waits behind the damage")
	for _ = 1, 100 do GhostBar.step(g, 0.05) end
	check(g.trail == 0.5 and g.shown == 0.5, "then drains to it")
	check(Targeting.score(0, -5, 0, -1, 10) ~= nil and Targeting.score(0, 5, 0, -1, 10) == nil, "must face what you use")
	check(Targeting.score(0, -15, 0, -1, 10) == nil and Targeting.score(0, 2, 0, -1, 10) ~= nil, "range, and point-blank")
end

-- Phase 15 fixtures use detached data, never a live store.
do
	local old = ProfileSchema.template()
	ProfileSchema.grantStarter(old)
	old.Version, old.Essence, old.Stats.Strength = 3, 321, 38
	old.CurrentMonolith, old.Inventory[1].upgradeLevel = "Forges", 4
	old.Stats.Critical, old.Stats.Intelligence = nil, nil
	old.DeathMarker = {Exists=true, LostEssenceAmount=78, Position={640,2,0}}
	old.Quest.flags.mika_paid = true
	old.Progression.bossesDefeated.khem_ra = true
	local account = assert(AccountSchema.load(old))
	local legacy = account.Slots["1"]
	check(old.Version == 3 and account.Version == 4 and account.MigratedFrom == 3, "migration is isolated")
	check(legacy.ClassId == "Legacy" and legacy.Level == 39 and not ProfileSchema.levelUp(legacy,"Vigor"), "over-cap progress frozen")
	check(legacy.CurrentMonolith == "Forges" and legacy.DeathMarker.LostEssenceAmount == 78
		and legacy.Quest.flags.mika_paid and legacy.Inventory[1].upgradeLevel == 4, "legacy gameplay state retained")
	check(not AccountSchema.load({Version=5}) and not AccountSchema.load({Version=4}), "future and damaged envelopes rejected")
	local again = assert(AccountSchema.load(account))
	check(#again.Slots["1"].Inventory == #old.Inventory and not again.Slots["2"], "idempotent migration")
	for _, id in ClassDatabase.Order do
		local fresh = AccountSchema.template()
		check(AccountSchema.create(fresh,3,id,"Ochre"), "create " .. id)
		local slot = fresh.Slots["3"]
		local sum = 0
		for _, value in slot.Baseline do sum += value end
		local stats = Formulas.derive(slot)
		check(sum == 80 and slot.Level == 1 and #stats.unmet == 0 and stats.tier ~= "Overloaded", "legal starter " .. id)
		check(not AccountSchema.create(fresh,3,id,"Wine"), "no duplicate " .. id)
	end
	check(AccountSchema.create(account,2,"Wizard","Indigo") and AccountSchema.create(account,3,"Hunter","Wine"), "three slots")
	local wizard = account.Slots["2"]
	wizard.Essence = 999999
	for _ = 1,29 do assert(ProfileSchema.levelUp(wizard,"Critical")) end
	check(wizard.Level == 30 and not ProfileSchema.levelUp(wizard,"Intelligence"), "29 investments")
	local balance = wizard.Essence
	assert(ProfileSchema.respec(wizard))
	check(not ProfileSchema.respec(wizard) and wizard.Unspent == 29 and wizard.Level == 30, "cannot refund twice")
	local before = Formulas.derive(wizard)
	assert(ProfileSchema.levelUp(wizard,"Intelligence"))
	check(wizard.Essence == balance and Formulas.derive(wizard).maxMana > before.maxMana, "reallocate without minting currency")
	local staff = "glass_apprentice_staff"
	check(not Mastery.allowed(wizard,staff,1) and wizard.Mastery.Staff.rank == 5, "affinity does not skip gates")
	for i, threshold in Mastery.Thresholds do
		wizard.Mastery.Staff.rank = threshold
		check(Mastery.allowed(wizard,staff,i) == (i ~= 4), "mastery threshold " .. i)
	end
	wizard.DiscoveredLocations.Obelisk = true
	check(Mastery.allowed(wizard,staff,4) and not Mastery.allowed(wizard,"rite_of_embers",4), "signature needs correct equipped item")
	check(not AccountSchema.remove(account,2,account.Revision-1) and AccountSchema.remove(account,2,account.Revision), "deletion uses current revision")
	check(not account.Slots["2"] and account.Slots["1"].Essence == 321 and account.Slots["3"].Mastery.Staff.rank == 1, "independent slots")
end

print(`{passed} checks passed`)
