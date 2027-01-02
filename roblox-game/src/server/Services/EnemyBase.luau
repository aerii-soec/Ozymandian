--!strict
-- Public hostiles have individual respawn timers. Horn reserves wait off the field.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Hitbox = require(Shared.Combat.HitboxService)
local WeaponBuilder = require(Shared.Assets.WeaponBuilder)
local Janitor = require(Shared.Util.Janitor)
local CombatService = require(script.Parent.CombatService)
local CollisionService = require(script.Parent.CollisionService)
local SpatialMath = require(Shared.World.SpatialMath)

export type Spec = {
	name: string,
	position: Vector3,
	color: Color3,
	mobile: boolean,
	aggressive: boolean,
	autoRespawn: boolean, -- training dummies come back on their own
	reward: number,
	damage: number,
	poise: number,
	maxHealth: number?,
	patrol: number?, -- ambient wander radius around home
	persistentDeath: boolean?, -- a monolith rest does not bring it back once slain
	noReset: boolean?, -- a rest never touches it; its owner resets it (story bosses)
	respawn:number?,
	reserveFor:string?,
	corpseDelay: number?, -- seconds the body stays before it is removed
	-- Overrides used by subclasses (see Server/AI/FieldBossBase).
	builder: ((spec: Spec, home: CFrame) -> Model)?,
	controller: ((enemy: Enemy, now: number) -> ())?,
	onSpawn: ((enemy: Enemy, combatant: CombatService.Combatant) -> ())?,
	onSuspend: ((enemy: Enemy) -> ())?,
}

export type Enemy = {
	spec: Spec,
	model: Model?,
	combatant: CombatService.Combatant?,
	home: CFrame,
	target: CombatService.Combatant?,
	nextAttack: number,
	strikeAt: number?,
	strikeSeq: number,
	janitor: Janitor.Janitor,
	tier: SpatialMath.Tier,
	nextThink: number,
	nextWander: number,
	respawnAt:number?,
	slain: boolean,
	homeParent: Instance?,
}

local AGGRO = 34
local LEASH = 70
local ATTACK_EVERY = 2.2
local WINDUP = 0.7
local ACTIVE_STEP = 1 / 30
local AMBIENT_STEP = 0.25

local enemies: { Enemy } = {}

local EnemyBase = {}

local function homeFor(spec: Spec): CFrame
	local ground = workspace:Raycast(spec.position + Vector3.new(0, 50, 0), Vector3.new(0, -200, 0))
	local y = if ground then ground.Position.Y else 0
	return CFrame.new(spec.position.X, y + 3, spec.position.Z) * CFrame.Angles(0, math.pi, 0)
end

local function build(spec: Spec, home: CFrame): Model
	local model = WeaponBuilder.buildDummy(spec.name, home, spec.color)
	if spec.mobile then
		local root = model.PrimaryPart :: BasePart
		root.Anchored = false
		root.CanCollide = true
		root.Massless = false
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		humanoid.RigType = Enum.HumanoidRigType.R15
		humanoid.HipHeight = 2
		humanoid.WalkSpeed = 10
		humanoid.MaxHealth = spec.maxHealth or 120
		humanoid.Health = spec.maxHealth or 120
	end
	return model
end

-- Hibernation: the model leaves the world (no physics, no replication) and combat forgets it.
local function suspend(enemy: Enemy)
	local model, c = enemy.model, enemy.combatant
	if not model or not c or not model.Parent or c.humanoid.Health <= 0 then
		return
	end
	enemy.target, enemy.strikeAt = nil, nil
	local onSuspend = enemy.spec.onSuspend
	if onSuspend then
		onSuspend(enemy)
	end
	enemy.homeParent = model.Parent
	CombatService.suspend(c)
	model.Parent = nil
end

local function resume(enemy: Enemy)
	local model, c = enemy.model, enemy.combatant
	if not model or not c or model.Parent then
		return
	end
	model.Parent = enemy.homeParent or workspace
	CombatService.resume(c)
	if enemy.spec.mobile and model.PrimaryPart and not model.PrimaryPart.Anchored then
		local root = model.PrimaryPart :: BasePart
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
end

local function spawnInto(enemy: Enemy)
	local spec = enemy.spec
	local model = if spec.builder then spec.builder(spec, enemy.home) else build(spec, enemy.home)
	-- All or nothing on clients, so a half-streamed rig is never animated or locked on to.
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	model.Parent = workspace
	if spec.mobile or spec.persistentDeath then
		local at = enemy.home.Position
		model:SetAttribute("OZ_MasterySource", `{spec.name}/{math.round(at.X)}/{math.round(at.Z)}`)
	end
	local c = CombatService.register(model, nil)
	if not c then
		return
	end
	CombatService.giveMachine(c)
	enemy.model, enemy.combatant, enemy.target, enemy.strikeAt = model, c, nil, nil
	enemy.nextAttack = os.clock() + ATTACK_EVERY
	local janitor = enemy.janitor
	janitor:Add(function()
		CombatService.unregister(model)
		model:Destroy()
	end)
	CollisionService.assign(model, CollisionService.Enemies, janitor)
	if spec.mobile and model.PrimaryPart and not model.PrimaryPart.Anchored then
		local root = model.PrimaryPart
		if root then
			pcall(function()
				(root :: BasePart):SetNetworkOwner(nil)
			end)
		end
	end
	if spec.onSpawn then
		spec.onSpawn(enemy, c)
	end
	janitor:Add(c.humanoid.Died:Connect(function()
		enemy.slain = true
		if spec.respawn then enemy.respawnAt=os.clock()+spec.respawn end
		CombatService.defeated(c, spec.reward)
		enemy.target, enemy.strikeAt = nil, nil
		janitor:Add(task.delay(spec.corpseDelay or 3, function()
			if spec.autoRespawn then
				EnemyBase.reset(enemy)
			else
				janitor:Cleanup()
				enemy.model, enemy.combatant = nil, nil
			end
		end), nil, "corpse")
	end))
end

function EnemyBase.new(spec: Spec, groundY: number?): Enemy
	local enemy: Enemy = {
		spec = spec, model = nil, combatant = nil,
		home = if groundY then CFrame.new(spec.position.X, groundY + 3, spec.position.Z) else homeFor(spec), target = nil,
		tier = "Active", nextThink = 0, nextWander = 0, slain = false, homeParent = nil,
		nextAttack = 0, strikeAt = nil, strikeSeq = 0, janitor = Janitor.new(),
	}
	table.insert(enemies, enemy)
	if not spec.reserveFor then spawnInto(enemy) end
	return enemy
end

-- Only a successfully completed horn action may call an unspent reserve.
function EnemyBase.muster(squad:string,origin:Vector3,radius:number,params:RaycastParams)
	for _,enemy in enemies do
		if enemy.spec.reserveFor~=squad or enemy.model or enemy.slain or enemy.tier=="Dormant" then continue end
		local delta=enemy.home.Position-origin
		if delta.Magnitude<=radius and not workspace:Raycast(origin,delta,params) then spawnInto(enemy) end
	end
end

-- Back home, full health, no aggro.
function EnemyBase.reset(enemy: Enemy)
	enemy.janitor:Cleanup()
	enemy.model, enemy.combatant = nil, nil
	enemy.respawnAt=nil
	enemy.slain = false
	if enemy.spec.reserveFor then return end
	spawnInto(enemy)
	if enemy.tier == "Dormant" then
		suspend(enemy)
	end
end

function EnemyBase.resetAll()
	for _, enemy in enemies do
		if not enemy.spec.noReset and not (enemy.spec.persistentDeath and enemy.slain) then
			EnemyBase.reset(enemy)
		end
	end
end

-- Permanently takes an enemy out of the world (it will not come back on a rest).
function EnemyBase.remove(enemy: Enemy)
	local index = table.find(enemies, enemy)
	if index then
		table.remove(enemies, index)
		enemy.janitor:Destroy()
		enemy.model, enemy.combatant = nil, nil
	end
end

function EnemyBase.all(): { Enemy }
	return enemies
end

-- Whoever hits it draws its attention; a session shares that, since any ally in range is fair game.
function EnemyBase.provoke(victim: CombatService.Combatant, attacker: CombatService.Combatant)
	if victim.model:GetAttribute("OZ_Hostile") then return end
	for _, enemy in enemies do
		if enemy.combatant == victim and attacker.player then
			enemy.target = attacker
		end
	end
end

local function distanceTo(c: CombatService.Combatant, other: CombatService.Combatant): number
	return (other.root.Position - c.root.Position).Magnitude
end

local function acquire(enemy: Enemy, c: CombatService.Combatant): CombatService.Combatant?
	local spec = enemy.spec
	local range = if spec.mobile then AGGRO else 10
	local foes = CombatService.targetsFor(c)
	local current = enemy.target
	if current and table.find(foes, current) and distanceTo(c, current) <= (if spec.mobile then AGGRO * 1.5 else range) then
		return current
	end
	local best: CombatService.Combatant? = nil
	local bestDistance = range
	for _, other in foes do
		local d = distanceTo(c, other)
		if d < bestDistance then
			best, bestDistance = other, d
		end
	end
	return best
end

local function strike(enemy: Enemy, c: CombatService.Combatant)
	local m = c.machine
	if not m or m.seq ~= enemy.strikeSeq or c.humanoid.Health <= 0 then
		return -- interrupted by stagger or death
	end
	for _, other in CombatService.targetsFor(c) do
		if distanceTo(c, other) <= 8 and Hitbox.hasLineOfSight(c.root.Position,other.root.Position,CombatService.allModels()) and Hitbox.isFacing(c.root, other.root.Position, 110) then
			CombatService.dealDamage(c, other, {
				damage = enemy.spec.damage, poise = enemy.spec.poise, guard = 20, unblockable = false, unparryable = false,
			}, false)
			if (m.state :: string) == "Staggered" then
				break -- parried
			end
		end
	end
end

local function update(enemy: Enemy, now: number)
	local c = enemy.combatant
	if not c or c.humanoid.Health <= 0 or not enemy.spec.aggressive then
		return
	end
	local m = c.machine
	if not m then
		return
	end
	local controller = enemy.spec.controller
	if controller then
		controller(enemy, now)
		return
	end
	local strikeAt = enemy.strikeAt
	if strikeAt then
		if now >= strikeAt then
			enemy.strikeAt = nil
			strike(enemy, c)
		end
		return
	end
	if m.state ~= "Idle" then
		return
	end
	local mobile = enemy.spec.mobile
	local homeward = (c.root.Position - enemy.home.Position) * Vector3.new(1, 0, 1)
	if mobile and homeward.Magnitude > LEASH then
		enemy.target = nil
		c.humanoid.Health = c.humanoid.MaxHealth
		c.humanoid:MoveTo(enemy.home.Position)
		return
	end
	local target = acquire(enemy, c)
	enemy.target = target
	if not target then
		local patrol = enemy.spec.patrol
		if mobile and patrol then
			if now >= enemy.nextWander then
				enemy.nextWander = now + 4 + math.random() * 4
				local angle = math.random() * math.pi * 2
				c.humanoid:MoveTo(enemy.home.Position + Vector3.new(math.cos(angle) * patrol, 0, math.sin(angle) * patrol))
			end
		elseif mobile and homeward.Magnitude > 4 then
			c.humanoid:MoveTo(enemy.home.Position)
		end
		return
	end
	local distance = distanceTo(c, target)
	if mobile and distance > 6 then
		c.humanoid:MoveTo(target.root.Position)
		return
	end
	if mobile then
		c.humanoid:MoveTo(c.root.Position)
	end
	local look = (target.root.Position - c.root.Position) * Vector3.new(1, 0, 1)
	if now < enemy.nextAttack or look.Magnitude < 0.1 or distance >= 10 then
		return
	end
	c.root.CFrame = CFrame.lookAt(c.root.Position, c.root.Position + look)
	enemy.strikeSeq = m.seq
	enemy.strikeAt = now + WINDUP
	enemy.nextAttack = now + ATTACK_EVERY
	CombatService.emit("Telegraph", c.root.Position + Vector3.new(0, 3.5, 0), c.model, c.model, WINDUP)
end

-- Called by SpatialGridService. Dormant: paused and out of the world. Ambient: 4 Hz. Active: 30 Hz.
function EnemyBase.setTier(enemy: Enemy, tier: SpatialMath.Tier)
	local previous = enemy.tier
	if previous == tier then
		return
	end
	enemy.tier = tier
	if tier == "Dormant" then
		suspend(enemy)
	else
		if previous == "Dormant" then
			resume(enemy)
		end
		enemy.nextThink = 0
	end
end

function EnemyBase.step()
	local now = os.clock()
	for _, enemy in enemies do
		if enemy.respawnAt and now>=enemy.respawnAt and enemy.tier~="Dormant" then
			local clear=true
			for _,c in CombatService.alivePlayers() do
				if (c.root.Position-enemy.home.Position).Magnitude<24 then clear=false break end
			end
			if clear then EnemyBase.reset(enemy) else enemy.respawnAt=now+8 end
		end
		local tier = if enemy.target then "Active" else enemy.tier
		if enemy.model and tier ~= "Dormant" and now >= enemy.nextThink then
			-- a little slack, so a 60 Hz Heartbeat lands on every second frame rather than every third
			enemy.nextThink = now + (if tier == "Active" then ACTIVE_STEP else AMBIENT_STEP) - 0.004
			update(enemy, now)
		end
	end
end

function EnemyBase.destroyAll()
	for _, enemy in enemies do
		enemy.janitor:Destroy()
	end
	table.clear(enemies)
end

return EnemyBase
