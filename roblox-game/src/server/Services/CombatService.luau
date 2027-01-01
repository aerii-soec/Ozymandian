--!strict
-- Server authority: state machines, hit registration, damage, posture and replication.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local SM = require(Shared.Combat.CharacterStateMachine)
local Hitbox = require(Shared.Combat.HitboxService)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local Types = require(Shared.Types.GameTypes)
local Factions = require(Shared.Multiplayer.Factions)
local LagCompensation = require(Shared.Multiplayer.LagCompensation)
local Formulas = require(Shared.Stats.Formulas)
local StoryConfig = require(Shared.Config.StoryConfig)
local MasteryService = require(script.Parent.MasteryService)
local Guard = require(script.Parent.Parent.Security.AntiExploitGuard)

export type Combatant = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	player: Player?,
	machine: SM.Machine?,
	-- Non state-machine targets (the boss) resolve incoming hits themselves.
	receive: ((attacker: Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3) -> ())?,
	onParried: ((defender: Combatant) -> ())?,
	role: Factions.Role, -- players
	session: string?,
	seeded: boolean, -- enemies only: also hostile to invaders
	defense: number,
	impact: number, -- posture / guard multiplier; 0.2 with an unmet weapon
	shield: boolean, -- false when the shield's requirements are not met
	history: LagCompensation.History,
	reach: number,
	damageMultiplier: number,
	derived: Types.DerivedStats?,
	contributors: { [Player]: boolean }, -- everyone who damaged this enemy
	hits: { [Model]: boolean }, -- whitelist: one registration per target per swing
	swingId: number,
	sweptTo: number,
	ack: number,
	dirty: boolean,
	rejected: boolean,
	lastSync: number,
	snapshot: string,
}

local combatants: { [Model]: Combatant } = {}
local byPlayer: { [Player]: Combatant } = {}
local janitor = Janitor.new()
local defeatedListeners: { (Combatant, number) -> () } = {}
local damagedListeners: { (Combatant, Combatant) -> () } = {}

local CombatService = {}

local function emit(kind: string, position: Vector3, attacker: Model?, target: Model?, amount: number?, heavy: boolean?)
	local action = attacker and attacker:GetAttribute("OZ_Action")
	Bridge.replicateHit({ kind = kind, position = position, attacker = attacker, target = target, amount = amount,
		heavy = heavy, action = if type(action) == "string" then action else nil })
end
CombatService.emit = emit

local function publish(c: Combatant, m: SM.Machine, previous: SM.State)
	local model = c.model
	model:SetAttribute("OZ_State", m.state)
	model:SetAttribute("OZ_Action", m.action)
	model:SetAttribute("OZ_Startup", m.startup)
	model:SetAttribute("OZ_Charging", m.charging)
	local dodging = m.state == "Dodging"
	local airDash = dodging and c.humanoid.FloorMaterial == Enum.Material.Air and m.action ~= "Slide"
	model:SetAttribute("OZ_Dir", if dodging then m.dir else nil)
	model:SetAttribute("OZ_AirDash", airDash)
	if dodging then model:SetAttribute("OZ_Tier", m.tier) end
	model:SetAttribute("OZ_Seq", m.seq) -- set last: clients react to this
	c.dirty = true

	if m.state == "Dodging" and previous ~= m.state then
		if c.player then
			Guard.burst(c.player, 1.2)
		end
		Bridge.replicateHit({ kind = "Roll", position = c.root.Position, attacker = model,
			action = m.action, direction = m.dir, airDash = airDash }, c.player)
	end
end

function CombatService.register(model: Model, player: Player?): Combatant?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return nil
	end
	local c: Combatant = {
		model = model, humanoid = humanoid, root = root, player = player, machine = nil,
		receive = nil, onParried = nil, role = "Solo", session = nil, seeded = false, defense = 0, impact = 1,
		shield = true, history = {},
		reach = Config.Weapon.fallbackReach, damageMultiplier = 1, contributors = {}, hits = {}, swingId = 0, sweptTo = 0,
		ack = 0, dirty = true, rejected = false, lastSync = 0, snapshot = "",
	}
	combatants[model] = c
	CollectionService:AddTag(model, "OZ_Combatant")
	return c
end

function CombatService.giveMachine(c: Combatant, tier: Types.EquipLoadTier?, maxStamina: number?)
	local machine = SM.new(os.clock(), tier, maxStamina)
	machine.onChanged = function(m, previous)
		publish(c, m, previous)
	end
	c.machine = machine
	publish(c, machine, "Idle")
end

-- Hibernation: forget a combatant without discarding its state.
function CombatService.suspend(c: Combatant)
	combatants[c.model] = nil
end

function CombatService.resume(c: Combatant)
	combatants[c.model] = c
end

-- Regional hazards (Eclipse Surge, Dust of Ages) empower every enemy that strikes a player.
local threatScale: ((attacker: Combatant, victim: Combatant) -> number)? = nil
function CombatService.setThreatScale(scale: ((attacker: Combatant, victim: Combatant) -> number)?)
	threatScale = scale
end

function CombatService.unregister(model: Model)
	local c = combatants[model]
	combatants[model] = nil
	if c and c.player and byPlayer[c.player] == c then
		byPlayer[c.player] = nil
	end
end

function CombatService.setPlayerCombatant(player: Player, c: Combatant)
	byPlayer[player] = c
end

function CombatService.combatantOf(player: Player): Combatant?
	return byPlayer[player]
end

function CombatService.onDefeated(listener: (Combatant, number) -> ())
	table.insert(defeatedListeners, listener)
end

-- Called once by whoever owns an enemy's death.
function CombatService.defeated(enemy: Combatant, reward: number)
	for _, listener in defeatedListeners do
		task.spawn(listener, enemy, reward)
	end
end

function CombatService.onDamaged(listener: (Combatant, Combatant) -> ()): () -> ()
	table.insert(damagedListeners, listener)
	return function()
		local index = table.find(damagedListeners, listener)
		if index then
			table.remove(damagedListeners, index)
		end
	end
end

local function side(c: Combatant): Factions.Side
	return { isPlayer = c.player ~= nil, role = c.role, session = c.session, seeded = c.seeded }
end

function CombatService.canDamage(attacker: Combatant, victim: Combatant): boolean
	return Factions.canDamage(side(attacker), side(victim))
end

-- The living players this enemy is allowed to fight.
function CombatService.targetsFor(enemy: Combatant): { Combatant }
	local list: { Combatant } = {}
	for _, c in byPlayer do
		if c.humanoid.Health > 0 and CombatService.canDamage(enemy, c) then
			table.insert(list, c)
		end
	end
	return list
end

-- Everyone who shares this player's essence and aggro: the session, minus invaders.
function CombatService.allies(player: Player): { Player }
	local mine = byPlayer[player]
	local list: { Player } = { player }
	if mine and mine.session and mine.role ~= "Invader" then
		for other, c in byPlayer do
			if other ~= player and c.session == mine.session and c.role ~= "Invader" then
				table.insert(list, other)
			end
		end
	end
	return list
end

function CombatService.alivePlayers(): { Combatant }
	local list: { Combatant } = {}
	for _, c in byPlayer do
		if c.humanoid.Health > 0 then
			table.insert(list, c)
		end
	end
	return list
end

function CombatService.allModels(): { Instance }
	local list: { Instance } = {}
	for model in combatants do
		table.insert(list, model)
	end
	return list
end

-- The highest journey among the players fighting together.
local function cycleOf(player: Player): number
	local highest = 0
	for _, ally in CombatService.allies(player) do
		local cycle = ally:GetAttribute("OZ_Cycle")
		if type(cycle) == "number" then
			highest = math.max(highest, cycle)
		end
	end
	return highest
end

-- The one place damage and posture are applied.
function CombatService.dealDamage(attacker: Combatant, victim: Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3?)
	if victim.humanoid.Health <= 0 or not CombatService.canDamage(attacker, victim) then
		return
	end
	-- A fighter watching an arrival or an ending cannot be struck.
	local safeUntil = victim.model:GetAttribute("OZ_SafeUntil")
	if type(safeUntil) == "number" and os.clock() < safeUntil then
		return
	end
	-- New Game+: enemies hit harder and take proportionally more killing.
	if attacker.player and not victim.player then
		local scale = StoryConfig.cycleMultiplier(cycleOf(attacker.player))
		if scale > 1 then
			hit = table.clone(hit)
			hit.damage = math.max(1, math.floor(hit.damage / scale))
		end
	elseif victim.player and not attacker.player then
		local scale = StoryConfig.cycleMultiplier(cycleOf(victim.player))
		if scale > 1 then
			hit = table.clone(hit)
			hit.damage *= scale
		end
	end
	if threatScale and victim.player and not attacker.player then
		local scale = threatScale(attacker, victim)
		if scale ~= 1 then
			hit = table.clone(hit)
			hit.damage *= scale
		end
	end
	local initial = victim.humanoid.Health
	local function credit()
		local owner, stats = attacker.player, attacker.derived
		if owner and stats and not victim.player then
			MasteryService.record(victim.model, victim.humanoid, owner, stats.weaponClass, initial - victim.humanoid.Health)
		end
	end
	local where = position or (victim.root.Position + Vector3.new(0, 1, 0))
	local now = os.clock()
	if attacker.machine then
		attacker.machine.lastCombat = now
	end
	if attacker.player and not victim.player then
		victim.contributors[attacker.player] = true
	end
	for _, listener in damagedListeners do
		task.spawn(listener, victim, attacker)
	end
	if victim.receive then
		victim.receive(attacker, hit, heavy, where)
		credit()
		return
	end
	local m = victim.machine
	if not m then
		return
	end

	local player = victim.player
	local ping = if player then player:GetNetworkPing() else 0
	local facing = Hitbox.isFacing(victim.root, attacker.root.Position, Config.Block.arc)
	local shield = victim.shield and victim.model:FindFirstChild("OzShield") ~= nil
	local outcome, damage = SM.resolveHit(m, hit, now, facing, ping, shield)
	damage = Formulas.mitigate(damage, if hit.magic and victim.derived then victim.derived.resistance else victim.defense)

	if damage > 0 then
		victim.humanoid:TakeDamage(damage)
		credit()
	end
	victim.dirty = true

	if outcome == "Evaded" then
		emit("Evade", where, attacker.model, victim.model)
	elseif outcome == "Parried" then
		emit("Parry", where, attacker.model, victim.model)
		local callback = attacker.onParried
		if callback then
			callback(victim)
		elseif attacker.machine then
			SM.stagger(attacker.machine, now, Config.Parry.attackerStagger)
		end
	elseif outcome == "Blocked" then
		emit("Block", where, attacker.model, victim.model, damage)
	elseif outcome == "GuardBroken" then
		emit("GuardBreak", where, attacker.model, victim.model, damage)
	elseif outcome == "Hit" or outcome == "Staggered" then
		emit("Hit", where, attacker.model, victim.model, damage, heavy)
		if outcome == "Staggered" then
			emit("Stagger", where + Vector3.new(0, 1.5, 0), attacker.model, victim.model)
		end
	end
end

local function committedHit(c: Combatant, other: Combatant, hit: SM.HitInfo, heavy: boolean, point: Vector3, action: string)
	local stats = c.derived
	if stats and action ~= "Rebuke" and action ~= "Riposte" and other.model:GetAttribute("OZ_BossState") ~= "Staggered"
		and math.random() < stats.critChance then
		hit = table.clone(hit)
		hit.damage = math.floor(hit.damage * stats.critMultiplier)
	end
	CombatService.dealDamage(c, other, hit, heavy, point)
end

-- Server-owned starter shots. Aim follows the character (lock-on turns it); never accept a target ID.
local function shoot(c: Combatant, family: string, hit: SM.HitInfo, action: string)
	local start = c.root.Position + Vector3.new(0, 0.55, 0)
	local forward = c.root.CFrame.LookVector
	local dir, best = forward, 0.965
	local ignore = CombatService.allModels()
	for _, other in combatants do
		if other.player or other.humanoid.Health <= 0 or not CombatService.canDamage(c, other) then continue end
		local delta = other.root.Position - start
		if delta.Magnitude < 0.1 or delta.Magnitude > 85 then continue end
		local dot = forward:Dot(delta.Unit)
		if dot > best and Hitbox.hasLineOfSight(start, other.root.Position, ignore) then
			best, dir = dot, delta.Unit
		end
	end
	local bolt = Instance.new("Part")
	bolt.Name = "OzShot"
	bolt.Size = if family == "Bow" then Vector3.new(0.09,0.09,2.5) else Vector3.new(0.38,0.38,1.4)
	bolt.Color = if family == "Staff" then Color3.fromRGB(110,214,255) else Color3.fromRGB(255,176,70)
	bolt.Material = Enum.Material.Neon
	bolt.Anchored, bolt.CanCollide, bolt.CanQuery, bolt.CanTouch = true, false, false, false
	bolt.CFrame = CFrame.lookAt(start, start + dir)
	bolt.Parent = workspace
	local traveled = 0
	local conn: RBXScriptConnection
	local function stop()
		conn:Disconnect()
		bolt:Destroy()
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		if not bolt.Parent or combatants[c.model] ~= c or c.humanoid.Health <= 0 then stop() return end
		local from = start + dir * traveled
		local distance = math.min(85 - traveled, dt * 108)
		local target: Combatant? = nil
		local nearest = distance
		for _, other in combatants do
			if other.player or other.humanoid.Health <= 0 or not CombatService.canDamage(c, other) then continue end
			local delta = other.root.Position - from
			local t = math.clamp(delta:Dot(dir), 0, nearest)
			local radius = math.clamp(other.root.Size.Magnitude * 0.5, 2.2, 6)
			if (delta - dir * t).Magnitude <= radius then target, nearest = other, t end
		end
		local point = from + dir * nearest
		local exclude = CombatService.allModels()
		if not Hitbox.hasLineOfSight(from, point, exclude) then stop() return end
		if target then
			stop()
			if Hitbox.hasLineOfSight(from, target.root.Position, exclude) then
				committedHit(c, target, hit, false, point, action)
			end
			return
		end
		traveled += distance
		if traveled >= 85 then stop() else bolt.CFrame = CFrame.lookAt(point, point + dir) end
	end)
end

local function resolveSwing(c: Combatant, m: SM.Machine, now: number, dt: number)
	if m.swingId ~= c.swingId then
		c.swingId = m.swingId
		c.sweptTo = 0
		table.clear(c.hits)
	end
	local alpha = SM.activeAlpha(m, now, dt)
	local action = m.action
	if not alpha or alpha <= 0 or not action or c.sweptTo >= 1 then
		return
	end
	local attack = Config.Attacks[action]
	local stats = c.derived
	if stats and action == m.art then
		local family = stats.weaponClass
		local cost = stats.artMana
		if c.sweptTo == 0 and cost > 0 and c.player then
			local mana = c.player:GetAttribute("OZ_Mana") or 0
			if mana < cost then c.sweptTo = 1 return end
			c.player:SetAttribute("OZ_Mana", mana - cost)
		end
		if family == "Bow" or family == "Staff" or family == "Catalyst" then
			c.sweptTo = 1
			local scale = if family == "Bow" then stats.damageMultiplier else stats.magicMultiplier
			shoot(c, family, { damage = math.floor(29 * scale), poise = 15 * c.impact, guard = 10,
				magic = family ~= "Bow", unblockable = false, unparryable = false }, action)
			return
		end
	end
	-- Other players hear the cut when the blade starts moving. A cancelled
	-- windup stays silent and the owner already plays the predicted swing.
	if c.sweptTo == 0 and alpha > 0 then
		Bridge.replicateHit({ kind = "Swing", action = action, position = c.root.Position,
			attacker = c.model, heavy = attack.heavy }, c.player)
	end

	local targets: { Model } = {}
	local rivals: { Combatant } = {}
	for model, other in combatants do
		if other ~= c and not c.hits[model] and other.humanoid.Health > 0 and CombatService.canDamage(c, other) then
			if other.player then
				table.insert(rivals, other)
			else
				table.insert(targets, model)
			end
		end
	end
	local from = c.sweptTo
	local found = Hitbox.sweep(c.root, attack, c.reach, from, alpha, targets)
	c.sweptTo = alpha

	local hit: SM.HitInfo = {
		damage = math.max(1, math.floor(Config.damage(m.motion) * c.damageMultiplier)),
		poise = attack.poise * c.impact,
		guard = attack.guard * c.impact,
		unblockable = false,
		unparryable = false,
	}

	if stats and stats.weaponClass == "Mace" and action == m.art then
		hit.damage = math.floor(hit.damage * 0.8 + 12 * stats.magicMultiplier)
	end
	local ignore = CombatService.allModels()
	for model, part in found do
		local other = combatants[model]
		if not other then
			continue
		end
		-- Distance sanity: the touched part must be plausibly within weapon range.
		local gap = (part.Position - c.root.Position).Magnitude - part.Size.Magnitude / 2
		if gap > c.reach + attack.reachBonus + 2 then
			continue
		end
		if not Hitbox.hasLineOfSight(c.root.Position, part.Position, ignore) then
			continue
		end
		c.hits[model] = true
		local contact = part.Position:Lerp(c.root.Position, math.min(0.5, 1.5 / math.max(1, (part.Position - c.root.Position).Magnitude)))
		committedHit(c, other, hit, attack.heavy, contact, action)
		if not SM.isAttacking(m) then
			return -- interrupted by a parry
		end
	end

	-- PvP is lag compensated: test against where the target was on the attacker's screen.
	local player = c.player
	if not player or #rivals == 0 then
		return
	end
	local when = LagCompensation.rewindTime(now, player:GetNetworkPing())
	local look = c.root.CFrame.LookVector
	local flat = math.max(1e-3, math.sqrt(look.X * look.X + look.Z * look.Z))
	for _, other in rivals do
		local x, y, z = LagCompensation.sample(other.history, when)
		if not x or not y or not z then
			continue
		end
		local origin = c.root.Position
		if math.abs(y - origin.Y) <= 7 and LagCompensation.inSwing(x - origin.X, z - origin.Z, look.X / flat, look.Z / flat,
			c.reach + attack.reachBonus, attack.yawFrom, attack.yawTo, from, alpha)
			and Hitbox.hasLineOfSight(origin, other.root.Position, ignore) then
			c.hits[other.model] = true
			CombatService.dealDamage(c, other, hit, attack.heavy, Vector3.new(x, y + 1, z))
			if not SM.isAttacking(m) then
				return
			end
		end
	end
end

local function sync(c: Combatant, m: SM.Machine, now: number)
	local player = c.player
	if not player then
		return
	end
	local health = math.ceil(c.humanoid.Health)
	local snapshot = `{math.floor(m.stamina)}:{math.floor(m.poise)}:{health}:{m.maxStamina}`
	if not c.dirty and (snapshot == c.snapshot or now - c.lastSync < 0.1) then
		return
	end
	Bridge.syncState(player, {
		state = m.state, action = m.action, duration = m.duration, stamina = m.stamina, maxStamina = m.maxStamina, poise = m.poise,
		health = c.humanoid.Health, maxHealth = c.humanoid.MaxHealth, ack = c.ack,
		riposte = math.max(0, m.rebukeUntil - now), rejected = c.rejected,
	})
	c.dirty, c.rejected, c.lastSync, c.snapshot = false, false, now, snapshot
end

local function step(dt: number)
	local now = os.clock()
	for model, c in combatants do
		if not model:IsDescendantOf(workspace) then
			combatants[model] = nil
			continue
		end
		local m = c.machine
		if not m then
			continue
		end
		local velocity = c.root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		if SM.step(m, now, dt, velocity.Magnitude > 2) then
			c.rejected = true
			c.dirty = true
		end
		if c.player then
			local p = c.root.Position
			LagCompensation.push(c.history, now, p.X, p.Y, p.Z)
			resolveSwing(c, m, now, dt)
		end
		sync(c, m, now)
	end
end

-- Remotes are created here; player lifecycle and intent intake live in CharacterService.
function CombatService.Init()
	Bridge.Init()
end

function CombatService.Start()
	janitor:Add(RunService.Heartbeat:Connect(step))
end

function CombatService.sync(c: Combatant)
	local m = c.machine
	if m then
		sync(c, m, os.clock())
	end
end

function CombatService.Destroy()
	janitor:Cleanup()
	table.clear(combatants)
	table.clear(byPlayer)
	table.clear(defeatedListeners)
	table.clear(damagedListeners)
	threatScale = nil
end

return CombatService
