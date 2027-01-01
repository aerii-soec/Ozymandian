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
local Validation = require(script.Parent.ValidationService)

export type Combatant = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	player: Player?,
	machine: SM.Machine?,
	-- Non state-machine targets (the boss) resolve incoming hits themselves.
	receive: ((attacker: Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3) -> ())?,
	onParried: ((defender: Combatant) -> ())?,
	record: Validation.Record?,
	reach: number,
	damageMultiplier: number,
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

local CombatService = {}

local function emit(kind: string, position: Vector3, attacker: Model?, target: Model?, amount: number?, heavy: boolean?)
	Bridge.replicateHit({ kind = kind, position = position, attacker = attacker, target = target, amount = amount, heavy = heavy })
end
CombatService.emit = emit

local function publish(c: Combatant, m: SM.Machine, previous: SM.State)
	local model = c.model
	model:SetAttribute("OZ_State", m.state)
	model:SetAttribute("OZ_Action", m.action)
	model:SetAttribute("OZ_Startup", m.startup)
	model:SetAttribute("OZ_Charging", m.charging)
	if m.dir then
		model:SetAttribute("OZ_Dir", m.dir)
	end
	model:SetAttribute("OZ_Seq", m.seq) -- set last: clients react to this
	c.dirty = true

	if m.state == "Dodging" and previous ~= m.state then
		if c.record then
			c.record.burstUntil = os.clock() + 1.2
		end
		emit("Roll", c.root.Position, model, nil, nil, false)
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
		receive = nil, onParried = nil, record = nil,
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

-- The one place damage and posture are applied.
function CombatService.dealDamage(attacker: Combatant, victim: Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3?)
	if victim.humanoid.Health <= 0 then
		return
	end
	local where = position or (victim.root.Position + Vector3.new(0, 1, 0))
	local now = os.clock()
	if attacker.machine then
		attacker.machine.lastCombat = now
	end
	if attacker.player and not victim.player then
		victim.contributors[attacker.player] = true
	end
	if victim.receive then
		victim.receive(attacker, hit, heavy, where)
		return
	end
	local m = victim.machine
	if not m then
		return
	end

	local player = victim.player
	local ping = if player then player:GetNetworkPing() else 0
	local facing = Hitbox.isFacing(victim.root, attacker.root.Position, Config.Block.arc)
	local shield = victim.model:FindFirstChild("OzShield") ~= nil
	local outcome, damage = SM.resolveHit(m, hit, now, facing, ping, shield)

	if damage > 0 then
		victim.humanoid:TakeDamage(damage)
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

local function resolveSwing(c: Combatant, m: SM.Machine, now: number, dt: number)
	if m.swingId ~= c.swingId then
		c.swingId = m.swingId
		c.sweptTo = 0
		table.clear(c.hits)
		local heavy = m.action ~= nil and Config.Attacks[m.action].heavy
		Bridge.replicateHit({ kind = "Swing", position = c.root.Position, attacker = c.model, heavy = heavy }, c.player)
	end
	local alpha = SM.activeAlpha(m, now, dt)
	local action = m.action
	if not alpha or not action or c.sweptTo >= 1 then
		return
	end
	local attack = Config.Attacks[action]

	local targets: { Model } = {}
	for model, other in combatants do
		if other ~= c and not other.player and not c.hits[model] and other.humanoid.Health > 0 then
			table.insert(targets, model)
		end
	end
	local found = Hitbox.sweep(c.root, attack, c.reach, c.sweptTo, alpha, targets)
	c.sweptTo = alpha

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
		CombatService.dealDamage(c, other, {
			damage = math.floor(Config.damage(m.motion) * c.damageMultiplier), poise = attack.poise, guard = attack.guard,
			unblockable = false, unparryable = false,
		}, attack.heavy, contact)
		if not SM.isAttacking(m) then
			break -- interrupted by a parry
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
			resolveSwing(c, m, now, dt)
			if c.record and c.humanoid.Health > 0 then
				Validation.movement(c.record, model, c.humanoid, c.root, m.tier, now)
			end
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
end

return CombatService
