--!strict
-- A world enemy that can be reset: every monolith rest rebuilds all of them at home with no aggro.
-- (The Colossus is a boss, not an EnemyBase, so resting never brings it back.)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Hitbox = require(Shared.Combat.HitboxService)
local WeaponBuilder = require(Shared.Assets.WeaponBuilder)
local Janitor = require(Shared.Util.Janitor)
local CombatService = require(script.Parent.CombatService)
local CollisionService = require(script.Parent.CollisionService)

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
}

local AGGRO = 34
local LEASH = 70
local ATTACK_EVERY = 2.2
local WINDUP = 0.7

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
		humanoid.MaxHealth = 120
		humanoid.Health = 120
	end
	return model
end

local function spawnInto(enemy: Enemy)
	local spec = enemy.spec
	local model = build(spec, enemy.home)
	model.Parent = workspace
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
	if spec.mobile then
		local root = model.PrimaryPart
		if root then
			pcall(function()
				(root :: BasePart):SetNetworkOwner(nil)
			end)
		end
	end
	janitor:Add(c.humanoid.Died:Connect(function()
		CombatService.defeated(c, spec.reward)
		enemy.target, enemy.strikeAt = nil, nil
		janitor:Add(task.delay(3, function()
			if spec.autoRespawn then
				EnemyBase.reset(enemy)
			else
				janitor:Cleanup()
				enemy.model, enemy.combatant = nil, nil
			end
		end), nil, "corpse")
	end))
end

function EnemyBase.new(spec: Spec): Enemy
	local enemy: Enemy = {
		spec = spec, model = nil, combatant = nil, home = homeFor(spec), target = nil,
		nextAttack = 0, strikeAt = nil, strikeSeq = 0, janitor = Janitor.new(),
	}
	table.insert(enemies, enemy)
	spawnInto(enemy)
	return enemy
end

-- Back home, full health, no aggro.
function EnemyBase.reset(enemy: Enemy)
	enemy.janitor:Cleanup()
	enemy.model, enemy.combatant = nil, nil
	spawnInto(enemy)
end

function EnemyBase.resetAll()
	for _, enemy in enemies do
		EnemyBase.reset(enemy)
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
		if distanceTo(c, other) <= 8 and Hitbox.isFacing(c.root, other.root.Position, 110) then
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
		if mobile and homeward.Magnitude > 4 then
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

function EnemyBase.step()
	local now = os.clock()
	for _, enemy in enemies do
		update(enemy, now)
	end
end

function EnemyBase.destroyAll()
	for _, enemy in enemies do
		enemy.janitor:Destroy()
	end
	table.clear(enemies)
end

return EnemyBase
