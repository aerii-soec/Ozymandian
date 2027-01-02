--!strict
-- The story boss framework. A BossBase is an EnemyBase (same registry, combat registration and
-- teardown) with its own rig and brain: intro, data-driven phases with invulnerable transitions,
-- posture, a scheduled-hazard timeline and a dust-dissolve death. Boss modules only supply a Script.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local BossDatabase = require(Shared.Data.BossDatabase)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local SM = require(Shared.Combat.CharacterStateMachine)
local Services = script.Parent.Parent.Services
local CombatService = require(Services.CombatService)
local EnemyBase = require(Services.EnemyBase)
local BossPhase = require(script.Parent.BossPhase)
local Types = require(script.Parent.BossTypes)
local VoxelRig = require(script.Parent.VoxelRig)

type Boss = Types.Boss

local BossBase = setmetatable({}, { __index = EnemyBase })

BossBase.IntroSeconds = 4.5
BossBase.TransitionSeconds = 3
BossBase.StaggerSeconds = 4
BossBase.StaggerBonus = 1.4 -- damage multiplier while posture is broken
BossBase.DissolveSeconds = 4.5
local POSTURE_DELAY = 3
local POSTURE_DECAY = 0.08 -- fraction of maximum per second
local STATUS_EVERY = 0.2

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
BossBase.flat = flat

local function setState(boss: Boss, state: Types.State)
	boss.state = state
	boss.since = os.clock()
	local combatant = boss.combatant
	if combatant then
		combatant.model:SetAttribute("OZ_BossState", state)
	end
end

function BossBase.invulnerable(boss: Boss): boolean
	return boss.state ~= "Fighting" and boss.state ~= "Staggered"
end

function BossBase.health(boss: Boss): (number, number)
	local combatant = boss.combatant
	if not combatant then
		return 0, boss.definition.health
	end
	return combatant.humanoid.Health, combatant.humanoid.MaxHealth
end

---------------------------------------------------------------- messages

local function thresholds(boss: Boss): { number }
	local list = {}
	for i = 2, #boss.machine.phases do
		table.insert(list, boss.machine.phases[i].threshold)
	end
	return list
end

local function payload(boss: Boss, kind: string): Bridge.EncounterPayload
	local health, maxHealth = BossBase.health(boss)
	local definition = boss.definition
	local phase = definition.phases[boss.machine.index]
	return {
		kind = kind, boss = definition.id, name = definition.name, epithet = definition.epithet,
		health = health, maxHealth = maxHealth, posture = boss.posture, maxPosture = definition.posture,
		phase = boss.machine.index, phaseName = if phase then phase.name else nil, thresholds = thresholds(boss),
		staggered = boss.state == "Staggered", invulnerable = BossBase.invulnerable(boss),
		music = if phase then phase.music else nil,
	}
end

-- Bar, title card and phase news go to the fighters; telegraphs go to everyone who might see them.
function BossBase.tell(boss: Boss, message: Bridge.EncounterPayload)
	for _, c in boss.arena.participants() do
		if c.player then
			Bridge.encounter(message, c.player)
		end
	end
end

function BossBase.show(boss: Boss, message: Bridge.EncounterPayload)
	message.boss = boss.definition.id
	BossBase.tell(boss,message)
end

---------------------------------------------------------------- timeline and strikes

-- Runs `run` after `delay` seconds of the fight. Dropped on phase change, reset and death.
function BossBase.after(boss: Boss, delay: number, run: () -> ())
	table.insert(boss.timers, { at = os.clock() + delay, run = run })
end

function BossBase.inZone(zone: Types.Zone, position: Vector3): boolean
	local offset = flat(position - zone.origin)
	if zone.kind == "Circle" then
		return offset.Magnitude <= zone.radius
	elseif zone.kind == "Outside" then
		return offset.Magnitude > zone.radius
	elseif zone.kind == "Arc" then
		local distance = offset.Magnitude
		if distance > zone.radius then
			return false
		end
		if distance < 4 then
			return true
		end
		local forward = flat(zone.forward or Vector3.new(0, 0, -1)).Unit
		return offset.Unit:Dot(forward) >= math.cos(math.rad((zone.angle or 90) / 2))
	end
	local along = flat((zone.finish or zone.origin) - zone.origin)
	local length = along:Dot(along)
	local t = if length > 0 then math.clamp(offset:Dot(along) / length, 0, 1) else 0
	return (offset - along * t).Magnitude <= zone.radius
end

-- Damages every player standing in `zone`. Pass `once` to hit each at most once across calls.
function BossBase.strike(boss: Boss, zone: Types.Zone, blow: Types.Blow, once: { [Model]: boolean }?)
	local combatant = boss.combatant
	if not combatant or boss.state == "Dying" or boss.state == "Dead" then
		return
	end
	local hit: SM.HitInfo = {
		magic = blow.magic, damage = blow.damage, poise = blow.poise, guard = 24,
		unblockable = blow.unblockable == true, unparryable = blow.unblockable == true,
	}
	-- "outside the ring" only ever means the challengers, never the whole desert
	local victims = boss.arena.participants()
	for _, other in victims do
		local position = other.root.Position
		if math.abs(position.Y - boss.arena.center.Y) <= 12 and BossBase.inZone(zone, position) and not (once and once[other.model]) then
			if once then
				once[other.model] = true
			end
			CombatService.dealDamage(combatant, other, hit, true, position)
		end
	end
end

---------------------------------------------------------------- movement

function BossBase.nearest(boss: Boss): (CombatService.Combatant?, number)
	local best: CombatService.Combatant? = nil
	local bestDistance = math.huge
	for _, c in boss.arena.participants() do
		if c.humanoid.Health > 0 then
			local distance = flat(c.root.Position - boss.position).Magnitude
			if distance < bestDistance then
				best, bestDistance = c, distance
			end
		end
	end
	return best, bestDistance
end

-- Keeps a point inside the arena, `margin` studs from the wall, on the floor.
function BossBase.contain(boss: Boss, point: Vector3, margin: number): Vector3
	local offset = flat(point - boss.arena.center)
	local limit = boss.arena.radius - margin
	if offset.Magnitude > limit then
		offset = offset.Unit * limit
	end
	return boss.arena.center + offset
end

function BossBase.face(boss: Boss, point: Vector3, alpha: number)
	local wanted = flat(point - boss.position)
	if wanted.Magnitude < 0.1 then
		return
	end
	local blended = boss.facing:Lerp(wanted.Unit, math.clamp(alpha, 0, 1))
	boss.facing = if blended.Magnitude > 0.05 then blended.Unit else wanted.Unit
end

function BossBase.moveToward(boss: Boss, goal: Vector3, speed: number, dt: number)
	local delta = flat(goal - boss.position)
	local distance = delta.Magnitude
	if distance > 0.2 then
		boss.position = BossBase.contain(boss, boss.position + delta.Unit * math.min(distance, speed * dt), 8)
	end
end

function BossBase.frame(boss: Boss): CFrame
	local origin = boss.position + Vector3.new(0, boss.altitude, 0)
	return CFrame.lookAt(origin, origin + boss.facing)
end

local function render(boss: Boss, now: number)
	local rig = boss.rig
	if rig then
		VoxelRig.pose(rig, BossBase.frame(boss), boss.script.pose(boss, now))
	end
end

---------------------------------------------------------------- damage and phases

local function clearFight(boss: Boss)
	boss.cast, boss.last = nil, nil
	table.clear(boss.timers)
end

local function stagger(boss: Boss)
	clearFight(boss)
	setState(boss, "Staggered")
	boss.altitude = 0
	BossBase.show(boss, { kind = "Clear" })
	local combatant = boss.combatant
	if combatant then
		CombatService.emit("Stagger", combatant.root.Position, nil, combatant.model)
	end
end

local function damagePosture(boss: Boss, amount: number)
	if boss.state ~= "Fighting" then
		return
	end
	boss.lastPostureHit = os.clock()
	boss.posture = math.min(boss.definition.posture, boss.posture + amount)
	if boss.posture >= boss.definition.posture then
		stagger(boss)
	end
end
BossBase.damagePosture = damagePosture

local Scenes = require(Services.Scenes)
local Films = require(Shared.Data.Films)
local function present(boss: Boss, beat: string, fallback: number): number
	local id=boss.definition.id..beat
	local rows=Films[id]
	if not rows then return fallback end
	local duration=0
	for _,row in rows do duration+=row[1] end
	local roster={}
	for _,c in boss.arena.participants() do
		if c.player then table.insert(roster,c.player) end
	end
	local group=Scenes.begin(roster,id,duration,boss.position,beat~="Defeat")
	boss.memory.scene=group
	boss.memory.length=if group.short then 2.5 else duration
	return boss.memory.length
end

local function ready(boss: Boss, elapsed: number, fallback: number): boolean
	local scene=boss.memory.scene
	return if scene then scene.finished else elapsed>=fallback
end

local function transition(boss: Boss, phase: Types.Phase)
	clearFight(boss)
	table.clear(boss.cooldowns)
	boss.posture = 0
	boss.altitude = 0
	setState(boss, "Transition")
	BossBase.show(boss, { kind = "Clear" })
	local message = payload(boss, "Phase")
	message.duration = present(boss,"Phase",BossBase.TransitionSeconds)
	message.position = boss.position
	BossBase.show(boss, message)
	boss.memory.resumePhase = phase.onEnter
end

local function receive(boss: Boss, attacker: CombatService.Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3)
	local combatant = boss.combatant
	if not combatant then
		return
	end
	if BossBase.invulnerable(boss) then
		CombatService.emit("Evade", position, attacker.model, combatant.model)
		return
	end
	local humanoid = combatant.humanoid
	local damage = hit.damage
	if boss.state == "Staggered" then
		damage *= BossBase.StaggerBonus
	end
	local floor = BossPhase.floor(boss.machine) * humanoid.MaxHealth
	damage = math.min(damage, humanoid.Health - floor)
	if damage > 0 then
		CombatService.emit("Hit", position, attacker.model, combatant.model, math.floor(damage), heavy)
		if attacker.player then CombatService.contribute(combatant,attacker.player,damage) end
		humanoid:TakeDamage(damage)
	end
	if humanoid.Health <= 0 then
		return
	end
	local phase = BossPhase.advance(boss.machine, humanoid.Health / humanoid.MaxHealth)
	if phase then
		transition(boss, phase)
	else
		damagePosture(boss, hit.poise)
	end
end

---------------------------------------------------------------- death

-- Everyone who hurt it, everyone in the arena, and their co-op allies.
local function fightersOf(boss: Boss): { Player }
	local set: { [Player]: boolean } = {}
	local combatant = boss.combatant
	if combatant then
		for player in combatant.contributors do
			set[player] = true
		end
	end
	for _, c in boss.arena.participants() do
		if c.player then
			set[c.player] = true
		end
	end
	for player in table.clone(set) do
		for _, ally in CombatService.allies(player) do
			set[ally] = true
		end
	end
	local list: { Player } = {}
	for player in set do
		table.insert(list, player)
	end
	return list
end

local function die(boss: Boss)
	if boss.state == "Dying" or boss.state == "Dead" then
		return
	end
	local fighters = fightersOf(boss)
	clearFight(boss)
	setState(boss, "Dying")
	if boss.script.onReset then
		boss.script.onReset(boss)
	end
	boss.altitude = 0
	BossBase.show(boss, { kind = "Clear" })
	local message = payload(boss, "Death")
	message.duration = BossBase.DissolveSeconds
	present(boss,"Defeat",BossBase.DissolveSeconds)
	message.position = boss.position
	message.target = if boss.rig then boss.rig.model else nil
	BossBase.show(boss, message)
	for _, c in boss.arena.participants() do
		c.model:SetAttribute("OZ_SafeUntil", os.clock() + BossBase.DissolveSeconds)
	end

	local steps = 15
	local every = BossBase.DissolveSeconds / steps
	for i = 1, steps do
		boss.janitor:Add(task.delay(i * every, function()
			local rig = boss.rig
			if rig then
				boss.altitude = -6 * i / steps -- the body slumps into the sand as it turns to dust
				for index, part in rig.cubes do
					-- crumble in scattered patches rather than fading as one
					local lead = (index * 7) % 5
					part.Transparency = math.clamp((i - lead) / (steps - 5), 0, 1)
				end
				VoxelRig.pose(rig, BossBase.frame(boss), boss.script.pose(boss, os.clock()))
			end
			if i < steps then
				return
			end
			setState(boss, "Dead")
			for _, listener in table.clone(boss.defeatedListeners) do
				task.defer(listener, boss, fighters) -- it destroys this janitor
			end
		end))
	end
end

---------------------------------------------------------------- brain

local function status(boss: Boss, now: number)
	if now - boss.lastStatus >= STATUS_EVERY then
		boss.lastStatus = now
		BossBase.tell(boss, payload(boss, "Bar"))
	end
end

local function runTimers(boss: Boss, now: number)
	local due: { () -> () } = {}
	for i = #boss.timers, 1, -1 do
		if now >= boss.timers[i].at then
			table.insert(due, 1, boss.timers[i].run)
			table.remove(boss.timers, i)
		end
	end
	for _, run in due do
		run()
	end
end

local function fight(boss: Boss, now: number, dt: number)
	if boss.posture > 0 and now - boss.lastPostureHit > POSTURE_DELAY then
		boss.posture = math.max(0, boss.posture - boss.definition.posture * POSTURE_DECAY * dt)
	end
	if boss.script.ambient then
		boss.script.ambient(boss, now, dt)
	end
	runTimers(boss, now)
	if boss.state ~= "Fighting" then
		return
	end
	local cast = boss.cast
	if cast then
		local elapsed = now - cast.since
		if cast.move.tick then
			cast.move.tick(boss, elapsed, dt)
		end
		if elapsed >= cast.move.duration and boss.cast == cast then
			boss.cast = nil
			boss.altitude = 0
			boss.cooldowns[cast.move.name] = now + cast.move.cooldown
			boss.nextCast = now + BossPhase.current(boss.machine).gap
		end
		return
	end
	boss.script.idle(boss, now, dt)
	if now < boss.nextCast then
		return
	end
	local target, distance = BossBase.nearest(boss)
	if not target then
		return
	end
	local move = BossPhase.choose(boss.machine, distance, boss.cooldowns, boss.last, now, math.random())
	if move then
		boss.cast = { move = move, since = now }
		boss.last = move
		move.start(boss, target)
	end
end

-- The EnemyBase controller: called at 30 Hz while the boss lives.
local function think(boss: Boss, now: number)
	local dt = math.clamp(now - boss.lastStep, 0, 0.1)
	boss.lastStep = now
	local elapsed = now - boss.since
	if boss.state == "Intro" then
		if boss.definition.id=="ankh_vor" then
			local rise=math.clamp((elapsed/(boss.memory.length or 34)-.45)*3,0,1)
			boss.altitude=-19*(1-rise)^2+math.sin(math.pi*rise)*6
		end
		if ready(boss,elapsed,BossBase.IntroSeconds) then
			boss.altitude=0
			boss.nextCast = now + 0.8
			setState(boss, "Fighting")
		end
	elseif boss.state == "Transition" then
		if ready(boss,elapsed,BossBase.TransitionSeconds) then
			if boss.memory.resumePhase then boss.memory.resumePhase(boss) boss.memory.resumePhase=nil end
			boss.nextCast = now + 0.6
			setState(boss, "Fighting")
		end
	elseif boss.state == "Staggered" then
		if boss.script.ambient then
			boss.script.ambient(boss, now, dt)
		end
		if elapsed >= BossBase.StaggerSeconds then
			boss.posture = 0
			boss.nextCast = now + 0.8
			setState(boss, "Fighting")
		end
	elseif boss.state == "Fighting" then
		fight(boss, now, dt)
	end
	render(boss, now)
	if boss.state ~= "Dormant" then
		status(boss, now)
	end
end

---------------------------------------------------------------- lifecycle

local function home(boss: Boss)
	boss.position = boss.arena.center
	boss.altitude = 0
	boss.facing = boss.arena.entrance or Vector3.new(0, 0, 1)
	boss.posture = 0
	boss.nextCast = 0
	table.clear(boss.cooldowns)
	table.clear(boss.memory)
	BossPhase.reset(boss.machine)
	clearFight(boss)
end

-- Spawns the boss, dormant, at the centre of its arena.
function BossBase.new(definitionScript: Types.Script, arena: Types.Arena): Boss
	local definition = BossDatabase.get(definitionScript.id)
	assert(definition, `no BossDatabase entry for {definitionScript.id}`)
	assert(#definition.phases == #definitionScript.phases, `{definition.id}: script and database disagree on phases`)
	local boss: Boss = {
		definition = definition, script = definitionScript, arena = arena, enemy = nil, combatant = nil, rig = nil,
		state = "Dormant", since = os.clock(), machine = BossPhase.new(definitionScript.phases), posture = 0,
		lastPostureHit = 0, position = arena.center, altitude = 0, facing = Vector3.new(0, 0, 1), cast = nil,
		last = nil, cooldowns = {}, nextCast = 0, timers = {}, memory = {}, lastStep = os.clock(), lastStatus = 0,
		janitor = Janitor.new(), defeatedListeners = {},
	}
	home(boss)
	boss.enemy = EnemyBase.new({
		name = definition.name, position = arena.center, color = Color3.new(1, 1, 1),
		mobile = false, aggressive = true, autoRespawn = false, noReset = true, persistentDeath = true,
		corpseDelay = 120, reward = definition.rewards.essence, damage = 0, poise = 0, maxHealth = definition.health,
		builder = function(_, _)
			local rig = definitionScript.build(BossBase.frame(boss), definition.health)
			boss.rig = rig
			rig.model:SetAttribute("OZ_StoryBoss", definition.id)
			CollectionService:AddTag(rig.model, "OZ_StoryBoss")
			VoxelRig.pose(rig, BossBase.frame(boss), definitionScript.pose(boss, os.clock()))
			return rig.model
		end,
		controller = function(_, now)
			think(boss, now)
		end,
		-- Runs before EnemyBase connects its own death handler, so contributors are still intact here.
		onSpawn = function(enemy, combatant)
			boss.combatant = combatant
			combatant.receive = function(attacker, hit, heavy, position)
				receive(boss, attacker, hit, heavy, position)
			end
			combatant.onParried = function()
				damagePosture(boss, definition.posture * 0.2)
			end
			enemy.janitor:Add(combatant.humanoid.Died:Connect(function()
				die(boss)
			end))
		end,
	}, arena.center.Y - 3)
	return boss
end

-- The fog gate has closed behind a challenger: title card, cinematic hook, then the fight.
function BossBase.engage(boss: Boss)
	if boss.state ~= "Dormant" then
		local message = payload(boss, "Intro") -- a late ally gets the card too
		message.duration = BossBase.IntroSeconds
		BossBase.tell(boss, message)
		return
	end
	setState(boss, "Intro")
	boss.lastStep = os.clock()
	local target = BossBase.nearest(boss)
	if target then
		BossBase.face(boss, target.root.Position, 1)
	end
	local message = payload(boss, "Intro")
	message.duration = present(boss,"Intro",BossBase.IntroSeconds)
	message.target = if boss.rig then boss.rig.model else nil
	BossBase.tell(boss, message)
	if boss.script.onIntro then
		boss.script.onIntro(boss)
	end
end

-- The challengers are gone: full health, first phase, home position.
function BossBase.rest(boss: Boss)
	if boss.state == "Dying" or boss.state == "Dead" then
		return
	end
	if boss.script.onReset then
		boss.script.onReset(boss)
	end
	home(boss)
	setState(boss, "Dormant")
	BossBase.show(boss, { kind = "Clear" })
	BossBase.show(boss, { kind = "Hide" })
	if boss.enemy then
		EnemyBase.reset(boss.enemy)
	end
end

function BossBase.onDefeated(boss: Boss, listener: (Boss, { Player }) -> ())
	table.insert(boss.defeatedListeners, listener)
end

function BossBase.discard(boss: Boss)
	if boss.script.onReset then
		boss.script.onReset(boss)
	end
	table.clear(boss.timers)
	table.clear(boss.defeatedListeners)
	boss.janitor:Destroy()
	if boss.enemy then
		EnemyBase.remove(boss.enemy)
		boss.enemy = nil
	end
	boss.combatant, boss.rig = nil, nil
end

return BossBase
