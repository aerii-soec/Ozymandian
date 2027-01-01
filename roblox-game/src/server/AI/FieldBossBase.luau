--!strict
-- A roaming field boss: an EnemyBase with its own rig and brain. No fog gate. It walks a spline
-- around its territory anchor, and if lured past the tether it retreats, untouchable, and heals.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Database = require(Shared.Data.FieldBossDatabase)
local DuneMath = require(Shared.World.DuneMath)
local SM = require(Shared.Combat.CharacterStateMachine)
local Services = script.Parent.Parent.Services
local EnemyBase = require(Services.EnemyBase)
local CombatService = require(Services.CombatService)

type Definition = Database.FieldBoss
type Piece = { part: BasePart, offset: CFrame, wave: number, orbit: number }
type Pending = { attack: Database.Attack, resolveAt: number, point: Vector3, forward: Vector3, markers: { Instance } }

type Brain = {
	def: Definition,
	pieces: { Piece },
	state: "Patrol" | "Engage" | "Retreat",
	progress: number, -- position along the patrol spline, in segments
	poise: number,
	staggeredUntil: number,
	nextAttack: number,
	attackIndex: number,
	pending: Pending?,
	last: number,
}

export type FieldBossEnemy = EnemyBase.Enemy

local FieldBossBase = setmetatable({}, { __index = EnemyBase })

local brains: { [EnemyBase.Enemy]: Brain } = {}
local rigs: { [Model]: { Piece } } = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

---------------------------------------------------------------- rigs

local function build(def: Definition, home: CFrame): Model
	local model = Instance.new("Model")
	model.Name = def.name
	local pieces: { Piece } = {}
	local body, glow = rgb(def.color), rgb(def.glow)

	local function add(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, wave: number?, orbit: number?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false -- the rig moves by CFrame; solid parts would trap players inside it
		part.Size = size
		part.Color = color
		part.Material = material
		part.CFrame = home * offset
		part.Parent = model
		table.insert(pieces, { part = part, offset = offset, wave = wave or 0, orbit = orbit or 0 })
		return part
	end

	local root = add("HumanoidRootPart", Vector3.new(4, 4, 4), CFrame.identity, body, Enum.Material.Slate)
	root.Transparency = 1

	local function eyes(y: number, z: number, spread: number)
		for _, side in { -1, 1 } do
			add("Eye", Vector3.new(0.8, 0.6, 0.4), CFrame.new(side * spread, y, z), glow, Enum.Material.Neon)
		end
	end

	if def.silhouette == "Serpent" then
		add("Head", Vector3.new(6, 5, 8), CFrame.new(0, 0.5, -3), body, Enum.Material.Sandstone)
		add("Jaw", Vector3.new(4.5, 1.2, 6), CFrame.new(0, -2.4, -4.5) * CFrame.Angles(math.rad(12), 0, 0), body, Enum.Material.Sandstone)
		eyes(1.8, -7.1, 1.8)
		for _, side in { -1, 1 } do
			add("Horn", Vector3.new(0.9, 0.9, 6), CFrame.new(side * 2.6, 3.4, -1) * CFrame.Angles(math.rad(22), side * 0.3, 0), glow, Enum.Material.Limestone)
		end
		for i = 1, 9 do
			local s = 5.6 - i * 0.4
			add("Coil" .. i, Vector3.new(s, s, 4.4), CFrame.new(0, -0.6, 1.5 + i * 3.6), body, Enum.Material.Sandstone, i)
			add("Fin" .. i, Vector3.new(0.4, s * 0.6, 2), CFrame.new(0, s * 0.6, 1.5 + i * 3.6), glow, Enum.Material.Slate, i)
		end
	elseif def.silhouette == "Hound" then
		add("Body", Vector3.new(6, 5, 11), CFrame.new(0, 1, 1), body, Enum.Material.Slate)
		add("Chest", Vector3.new(7, 6, 5), CFrame.new(0, 1.4, -3), body, Enum.Material.Slate)
		add("Head", Vector3.new(4, 4, 5), CFrame.new(0, 3.5, -7.5), body, Enum.Material.Slate)
		add("Maw", Vector3.new(2.8, 1.2, 4), CFrame.new(0, 1.4, -8.8) * CFrame.Angles(math.rad(14), 0, 0), body, Enum.Material.Slate)
		eyes(4.3, -10.1, 1.2)
		for _, x in { -2.8, 2.8 } do
			for _, z in { -3.5, 5 } do
				add("Leg", Vector3.new(1.6, 6, 1.9), CFrame.new(x, -2, z), body, Enum.Material.Slate)
			end
		end
		for i = 1, 6 do
			add("Spine" .. i, Vector3.new(0.6, 2.2 - i * 0.2, 0.9), CFrame.new(0, 4.3, -5 + i * 1.9), glow, Enum.Material.Neon)
		end
		add("Tail", Vector3.new(1.2, 1.2, 7), CFrame.new(0, 2.5, 9.5) * CFrame.Angles(math.rad(-20), 0, 0), body, Enum.Material.Slate, 2)
	elseif def.silhouette == "Colossus" then
		for _, x in { -3.5, 3.5 } do
			add("Leg", Vector3.new(4, 9, 4), CFrame.new(x, -4.5, 0), body, Enum.Material.Basalt)
		end
		add("Torso", Vector3.new(13, 11, 8), CFrame.new(0, 5, 0), body, Enum.Material.Basalt)
		add("Core", Vector3.new(4.5, 4.5, 1), CFrame.new(0, 5, -4.1), glow, Enum.Material.Neon)
		add("Head", Vector3.new(5, 4.5, 5), CFrame.new(0, 12.7, -1), body, Enum.Material.Basalt)
		eyes(13.2, -3.6, 1.3)
		for _, side in { -1, 1 } do
			add("Shoulder", Vector3.new(6, 5, 7), CFrame.new(side * 8.5, 9.5, 0), body, Enum.Material.CrackedLava)
			add("Arm", Vector3.new(3.6, 13, 3.6), CFrame.new(side * 9.5, 1, 0), body, Enum.Material.Basalt)
			add("Fist", Vector3.new(5, 5, 5), CFrame.new(side * 9.5, -6, -0.5), glow, Enum.Material.CrackedLava)
		end
	elseif def.silhouette == "Orrery" then
		local core = add("Core", Vector3.new(7, 7, 7), CFrame.identity, glow, Enum.Material.Neon)
		core.Shape = Enum.PartType.Ball
		core.Transparency = 0.15
		for ring, radius in { 7, 10, 13 } do
			for i = 1, 10 do
				local angle = i / 10 * math.pi * 2
				local tilt = CFrame.Angles(ring * 0.5, 0, ring * 0.35)
				add("Ring" .. ring, Vector3.new(1.1, 1.1, radius * 0.5),
					tilt * CFrame.Angles(0, angle, 0) * CFrame.new(radius, 0, 0), body, Enum.Material.Metal, 0, (4 - ring) * (if ring == 2 then -0.4 else 0.4))
			end
		end
		add("Hand", Vector3.new(0.6, 0.6, 14), CFrame.new(0, 0, -7), body, Enum.Material.Metal)
		-- the pendulum hangs within reach of a blade
		add("Rod", Vector3.new(0.8, 5, 0.8), CFrame.new(0, -4.5, 0), body, Enum.Material.Metal, 1)
		add("Bob", Vector3.new(4, 3, 4), CFrame.new(0, -7.2, 0), body, Enum.Material.Metal, 1)
	else
		add("Robe", Vector3.new(6, 14, 5), CFrame.new(0, -1, 0), body, Enum.Material.Fabric)
		add("Mantle", Vector3.new(10, 2.5, 6), CFrame.new(0, 6.5, 0), glow, Enum.Material.Metal)
		add("Mask", Vector3.new(3.4, 4.4, 3), CFrame.new(0, 10, -0.4), glow, Enum.Material.Metal)
		eyes(10.5, -2, 0.8)
		for i = -2, 2 do
			add("Crown", Vector3.new(0.6, 4 - math.abs(i), 0.6), CFrame.new(i * 1.1, 14 - math.abs(i) * 0.5, 0), glow, Enum.Material.Neon)
		end
		add("Crook", Vector3.new(0.7, 18, 0.7), CFrame.new(-6, 1, -1), glow, Enum.Material.Metal)
		add("Flail", Vector3.new(2.4, 2.4, 2.4), CFrame.new(6, -3, -1), body, Enum.Material.Metal, 2)
		add("Eclipse", Vector3.new(0.5, 9, 9), CFrame.new(0, 11, 3) * CFrame.Angles(0, math.rad(90), 0), body, Enum.Material.Slate).Shape =
			Enum.PartType.Cylinder
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.MaxHealth = def.health
	humanoid.Health = def.health
	humanoid.Parent = model

	model.PrimaryPart = root
	model:SetAttribute("OZ_FieldBoss", def.id)
	model:SetAttribute("OZ_Engaged", false)
	model:SetAttribute("OZ_Retreating", false)
	CollectionService:AddTag(model, "OZ_FieldBoss")
	rigs[model] = pieces
	return model
end

---------------------------------------------------------------- movement

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function anchorOf(def: Definition): Vector3
	return Vector3.new(def.anchor[1], 0, def.anchor[2])
end

-- Moves the whole rig so the root sits at (x, z) on the ground, facing `facing`.
local function place(brain: Brain, root: BasePart, x: number, z: number, facing: Vector3, now: number)
	local position = Vector3.new(x, DuneMath.height(x, z) + brain.def.hover, z)
	local look = flat(facing)
	local frame = if look.Magnitude > 0.01 then CFrame.lookAt(position, position + look) else CFrame.new(position)
	for _, piece in brain.pieces do
		local offset = piece.offset
		if piece.orbit ~= 0 then
			offset = CFrame.Angles(0, now * piece.orbit, 0) * offset
		elseif piece.wave ~= 0 then
			local phase = now * 2.4 - piece.wave * 0.7
			offset = CFrame.new(math.sin(phase) * 1.4, math.cos(phase) * 0.5, 0) * offset
		end
		piece.part.CFrame = if piece.part == root then frame else frame * offset
	end
end

local function moveToward(brain: Brain, root: BasePart, goal: Vector3, speed: number, dt: number, now: number)
	local delta = flat(goal - root.Position)
	local distance = delta.Magnitude
	if distance < 0.5 then
		place(brain, root, root.Position.X, root.Position.Z, root.CFrame.LookVector, now)
		return
	end
	local step = math.min(distance, speed * dt)
	local nextPosition = root.Position + delta.Unit * step
	place(brain, root, nextPosition.X, nextPosition.Z, delta, now)
end

-- Catmull-Rom through the closed loop of patrol waypoints.
local function splinePoint(def: Definition, progress: number): Vector3
	local points = def.waypoints
	local n = #points
	local i = math.floor(progress) % n
	local t = progress % 1
	local function at(k: number): Vector3
		local p = points[(k % n) + 1]
		return Vector3.new(def.anchor[1] + p[1], 0, def.anchor[2] + p[2])
	end
	local p0, p1, p2, p3 = at(i - 1), at(i), at(i + 1), at(i + 2)
	local t2, t3 = t * t, t * t * t
	return (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
end

---------------------------------------------------------------- attacks

local function clearPending(brain: Brain)
	local pending = brain.pending
	if pending then
		for _, marker in pending.markers do
			marker:Destroy()
		end
		brain.pending = nil
	end
end

local function marker(size: Vector3, cframe: CFrame, color: Color3, lifetime: number): Part
	local part = Instance.new("Part")
	part.Name = "OzBossTelegraph"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0.65
	part.Size = size
	part.CFrame = cframe
	part.Parent = workspace
	Debris:AddItem(part, lifetime + 0.5)
	return part
end

local function telegraph(brain: Brain, c: CombatService.Combatant, attack: Database.Attack, target: CombatService.Combatant, now: number)
	local half = brain.def.health * 0.5
	local windup = attack.windup * (if c.humanoid.Health < half then 0.8 else 1)
	local origin = c.root.Position
	local toTarget = flat(target.root.Position - origin)
	local forward = if toTarget.Magnitude > 0.1 then toTarget.Unit else c.root.CFrame.LookVector
	local point = if attack.shape == "Lunge" then target.root.Position else origin
	local y = DuneMath.height(point.X, point.Z) + 0.4
	local color = rgb(brain.def.glow)
	local markers: { Instance } = {}
	if attack.shape == "Sweep" then
		local angle = attack.angle or 120
		local base = Vector3.new(origin.X, y, origin.Z)
		local strips = math.max(3, math.floor(angle / 15))
		for i = 0, strips do
			local yaw = math.rad(-angle / 2 + angle * i / strips)
			local frame = CFrame.lookAt(base, base + forward) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, -attack.radius / 2)
			table.insert(markers, marker(Vector3.new(1.4, 0.3, attack.radius), frame, color, windup))
		end
	else
		local disc = marker(Vector3.new(0.3, attack.radius * 2, attack.radius * 2),
			CFrame.new(point.X, y, point.Z) * CFrame.Angles(0, 0, math.rad(90)), color, windup)
		disc.Shape = Enum.PartType.Cylinder
		table.insert(markers, disc)
	end
	brain.pending = { attack = attack, resolveAt = now + windup, point = point, forward = forward, markers = markers }
	CombatService.emit("Telegraph", origin + Vector3.new(0, 6, 0), c.model, c.model, windup)
end

local function resolve(brain: Brain, c: CombatService.Combatant, pending: Pending, now: number)
	local attack = pending.attack
	if attack.shape == "Lunge" then
		place(brain, c.root, pending.point.X, pending.point.Z, pending.forward, now)
	end
	local centre = if attack.shape == "Lunge" then pending.point else c.root.Position
	local cosine = math.cos(math.rad((attack.angle or 360) / 2))
	for _, other in CombatService.targetsFor(c) do
		local delta = flat(other.root.Position - centre)
		local inside = delta.Magnitude <= attack.radius
		if inside and attack.shape == "Sweep" and delta.Magnitude > 3 then
			inside = delta.Unit:Dot(pending.forward) >= cosine
		end
		if inside and math.abs(other.root.Position.Y - DuneMath.height(centre.X, centre.Z)) <= 14 then
			CombatService.dealDamage(c, other, {
				damage = attack.damage, poise = attack.poise, guard = 45,
				unblockable = attack.shape == "Slam", unparryable = true,
			}, true)
		end
	end
	CombatService.emit("Swing", centre, c.model, c.model, nil, true)
end

---------------------------------------------------------------- brain

local function retreat(enemy: EnemyBase.Enemy, brain: Brain, model: Model)
	brain.state = "Retreat"
	enemy.target = nil
	clearPending(brain)
	model:SetAttribute("OZ_Engaged", false)
	model:SetAttribute("OZ_Retreating", true)
end

local function restore(brain: Brain, c: CombatService.Combatant)
	brain.state = "Patrol"
	brain.poise = brain.def.poise
	brain.staggeredUntil = 0
	c.humanoid.Health = c.humanoid.MaxHealth
	table.clear(c.contributors)
	c.model:SetAttribute("OZ_Engaged", false)
	c.model:SetAttribute("OZ_Retreating", false)
end

local function acquire(enemy: EnemyBase.Enemy, brain: Brain, c: CombatService.Combatant): CombatService.Combatant?
	local foes = CombatService.targetsFor(c)
	local anchor = anchorOf(brain.def)
	local current = enemy.target
	if current and table.find(foes, current) and flat(current.root.Position - c.root.Position).Magnitude <= brain.def.aggro * 2 then
		return current
	end
	local best: CombatService.Combatant? = nil
	local bestDistance = brain.def.aggro
	for _, other in foes do
		local d = flat(other.root.Position - c.root.Position).Magnitude
		if d < bestDistance and flat(other.root.Position - anchor).Magnitude <= Database.Tether then
			best, bestDistance = other, d
		end
	end
	return best
end

local function think(enemy: EnemyBase.Enemy, now: number)
	local brain, c = brains[enemy], enemy.combatant
	if not brain or not c then
		return
	end
	local def = brain.def
	local dt = math.clamp(now - brain.last, 0, 0.3)
	brain.last = now
	local anchor = anchorOf(def)

	if brain.state ~= "Retreat" and flat(c.root.Position - anchor).Magnitude > Database.Tether then
		retreat(enemy, brain, c.model)
	end
	if brain.state == "Retreat" then
		enemy.target = nil
		moveToward(brain, c.root, anchor, def.speed * 2.5, dt, now)
		if flat(c.root.Position - anchor).Magnitude < 4 then
			restore(brain, c)
		end
		return
	end
	if now < brain.staggeredUntil then
		return
	end
	local pending = brain.pending
	if pending then
		if now >= pending.resolveAt then
			clearPending(brain)
			resolve(brain, c, pending, now)
		end
		return
	end

	local target = acquire(enemy, brain, c)
	enemy.target = target
	if not target then
		if brain.state == "Engage" then
			-- everyone fled or fell: go home and recover
			retreat(enemy, brain, c.model)
			return
		end
		-- advance along the spline no faster than the boss can walk
		local goal = splinePoint(def, brain.progress)
		if flat(goal - c.root.Position).Magnitude < 6 then
			brain.progress += 0.08
		end
		moveToward(brain, c.root, goal, def.speed * 0.5, dt, now)
		return
	end

	if brain.state ~= "Engage" then
		brain.state = "Engage"
		brain.nextAttack = now + 1.5
		c.model:SetAttribute("OZ_Engaged", true)
	end
	local delta = flat(target.root.Position - c.root.Position)
	local distance = delta.Magnitude
	local attack = def.attacks[brain.attackIndex]
	local reach = if attack.shape == "Lunge" then attack.radius * 3 else attack.radius * 0.75
	if now >= brain.nextAttack and distance <= reach then
		telegraph(brain, c, attack, target, now)
		brain.nextAttack = now + attack.windup + 1.6
		brain.attackIndex = brain.attackIndex % #def.attacks + 1
	elseif distance > 9 then
		moveToward(brain, c.root, target.root.Position, def.speed, dt, now)
	else
		place(brain, c.root, c.root.Position.X, c.root.Position.Z, delta, now)
	end
end

local function onSpawn(def: Definition, enemy: EnemyBase.Enemy, c: CombatService.Combatant)
	local previous = brains[enemy]
	if previous then
		clearPending(previous)
	end
	local brain: Brain = {
		def = def, pieces = rigs[c.model], state = "Patrol", progress = 0, poise = def.poise, staggeredUntil = 0,
		nextAttack = 0, attackIndex = 1, pending = nil, last = os.clock(),
	}
	rigs[c.model] = nil
	brains[enemy] = brain

	c.receive = function(attacker: CombatService.Combatant, hit: SM.HitInfo, heavy: boolean, where: Vector3)
		if brain.state == "Retreat" then
			CombatService.emit("Evade", where, attacker.model, c.model)
			return
		end
		c.humanoid:TakeDamage(hit.damage)
		brain.poise -= hit.poise
		CombatService.emit("Hit", where, attacker.model, c.model, hit.damage, heavy)
		if c.humanoid.Health <= 0 then
			clearPending(brain)
			c.model:SetAttribute("OZ_Engaged", false)
			return
		end
		if brain.poise <= 0 then
			brain.poise = def.poise
			brain.staggeredUntil = os.clock() + 3
			clearPending(brain)
			CombatService.emit("Stagger", where + Vector3.new(0, 2, 0), attacker.model, c.model)
		end
		if attacker.player and not enemy.target then
			enemy.target = attacker
		end
	end
end

function FieldBossBase.new(def: Definition): FieldBossEnemy
	local x, z = def.anchor[1], def.anchor[2]
	return EnemyBase.new({
		name = def.name,
		position = Vector3.new(x, 0, z),
		color = rgb(def.color),
		mobile = false,
		aggressive = true,
		autoRespawn = false,
		persistentDeath = true,
		reward = def.reward,
		damage = def.attacks[1].damage,
		poise = def.poise,
		builder = function(_spec, home)
			return build(def, home)
		end,
		controller = think,
		onSpawn = function(enemy, c)
			onSpawn(def, enemy, c)
		end,
		-- Nobody left to watch: snap home and heal rather than freeze half way.
		onSuspend = function(enemy)
			local brain, c = brains[enemy], enemy.combatant
			if brain and c then
				clearPending(brain)
				restore(brain, c)
				place(brain, c.root, x, z, c.root.CFrame.LookVector, os.clock())
			end
		end,
	}, DuneMath.height(x, z) + def.hover - 3)
end

function FieldBossBase.stateOf(enemy: EnemyBase.Enemy): string?
	local brain = brains[enemy]
	return if brain then brain.state else nil
end

function FieldBossBase.discard(enemy: EnemyBase.Enemy)
	local brain = brains[enemy]
	if brain then
		clearPending(brain)
		brains[enemy] = nil
	end
	EnemyBase.remove(enemy)
end

return FieldBossBase
