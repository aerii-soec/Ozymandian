--!strict
-- Server authority: state machines, hit registration, damage, posture and replication.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local SM = require(Shared.Combat.CharacterStateMachine)
local Hitbox = require(Shared.Combat.HitboxService)
local Bridge = require(Shared.Network.NetworkBridge)
local Maid = require(Shared.Util.Maid)
local WeaponBuilder = require(Shared.Assets.WeaponBuilder)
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
local maid = Maid.new()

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

	if (m.state == "DodgeRoll" or m.state == "Slide") and previous ~= m.state then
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
		reach = Config.Weapon.fallbackReach, hits = {}, swingId = 0, sweptTo = 0,
		ack = 0, dirty = true, rejected = false, lastSync = 0, snapshot = "",
	}
	combatants[model] = c
	CollectionService:AddTag(model, "OZ_Combatant")
	return c
end

function CombatService.giveMachine(c: Combatant)
	local machine = SM.new(os.clock())
	machine.onChanged = function(m, previous)
		publish(c, m, previous)
	end
	c.machine = machine
	publish(c, machine, "Idle")
end

function CombatService.unregister(model: Model)
	combatants[model] = nil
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
			damage = Config.damage(m.motion), poise = attack.poise, guard = attack.guard,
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
	local snapshot = `{math.floor(m.stamina)}:{math.floor(m.poise)}:{health}`
	if not c.dirty and (snapshot == c.snapshot or now - c.lastSync < 0.1) then
		return
	end
	Bridge.syncState(player, {
		state = m.state, duration = m.duration, stamina = m.stamina, poise = m.poise,
		health = c.humanoid.Health, maxHealth = c.humanoid.MaxHealth, ack = c.ack,
		rebuke = math.max(0, m.rebukeUntil - now), rejected = c.rejected,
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
				Validation.movement(c.record, model, c.humanoid, c.root, now)
			end
		end
		sync(c, m, now)
	end
end

local function onCharacter(player: Player, character: Model)
	while not character:IsDescendantOf(workspace) do
		character.AncestryChanged:Wait()
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	character:WaitForChild(if humanoid.RigType == Enum.HumanoidRigType.R15 then "RightHand" else "Right Arm")
	task.wait(0.2) -- let avatar scaling settle before welding
	if player.Character ~= character then
		return
	end
	local regen = character:FindFirstChild("Health") -- default passive regeneration
	if regen then
		regen:Destroy()
	end
	humanoid.MaxHealth = Config.Health
	humanoid.Health = Config.Health
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.Move.jumpPower
	WeaponBuilder.equip(character, Config.HasShield)

	local c = CombatService.register(character, player)
	if not c then
		return
	end
	c.record = Validation.newRecord(root.Position, os.clock())
	c.reach = Hitbox.measureReach(character)
	byPlayer[player] = c
	CombatService.giveMachine(c)
	humanoid.Died:Connect(function()
		if c.machine then
			SM.kill(c.machine, os.clock())
			sync(c, c.machine, os.clock())
		end
	end)
end

local function onPlayer(player: Player)
	player.DevEnableMouseLock = false -- Shift is sprint, not shift-lock
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	player.CharacterRemoving:Connect(function(character)
		combatants[character] = nil
		byPlayer[player] = nil
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

local function onAction(player: Player, intent: unknown, dir: unknown, seq: unknown)
	local c = byPlayer[player]
	if not c or c.humanoid.Health <= 0 then
		return
	end
	local m, record = c.machine, c.record
	if not m or not record then
		return
	end
	local now = os.clock()
	local valid, direction, sequence = Validation.action(record, c.root, intent, dir, seq, now)
	if not valid then
		return
	end
	c.ack = math.max(c.ack, sequence)
	SM.send(m, valid, direction, now)
end

function CombatService.Init()
	Bridge.Init()
end

function CombatService.Start()
	maid:Give(Bridge.onAction(onAction))
	maid:Give(RunService.Heartbeat:Connect(step))
	maid:Give(Players.PlayerAdded:Connect(onPlayer))
	maid:Give(Players.PlayerRemoving:Connect(function(player)
		byPlayer[player] = nil
	end))
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

function CombatService.Destroy()
	maid:Clean()
end

return CombatService
