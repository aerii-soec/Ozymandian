--!strict
-- Ozymandias, the Colossus. A single Heartbeat-driven state machine; no blocking loops.
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Boss = require(Shared.Config.BossConfig)
local Geometry = require(Shared.Combat.Geometry)
local Hitbox = require(Shared.Combat.HitboxService)
local SM = require(Shared.Combat.CharacterStateMachine)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local CombatService = require(script.Parent.CombatService)
local ArenaBuilder = require(script.Parent.ArenaBuilder)
local BossRig = require(script.Parent.BossRig)
local CollisionService = require(script.Parent.CollisionService)
local Progression = require(Shared.Config.ProgressionConfig)

export type BossState =
	"Idle" | "DetectTarget" | "ClosingDistance" | "TelegraphedAttack" | "AoESlam"
	| "PhaseTransition" | "VulnerableStun" | "Dead"

type Zone = { shape: Boss.Shape, cframe: CFrame }

type Boss_ = {
	combatant: CombatService.Combatant,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	align: AlignOrientation,
	janitor: Janitor.Janitor,
	state: BossState,
	since: number,
	phase: number,
	poise: number,
	lastPoiseHit: number,
	target: CombatService.Combatant?,
	move: Boss.Move?,
	stepIndex: number,
	stepStart: number,
	struck: boolean,
	zones: { Zone },
	nextMoveAt: number,
	cooldowns: { [string]: number },
	emptySince: number?,
	waypoints: { PathWaypoint },
	waypoint: number,
	lastPath: number,
	pathBusy: boolean,
	wave: { origin: Vector3, radius: number, hit: { [Model]: boolean } }?,
	dirty: boolean,
	lastStatus: number,
	lastStep: number,
}

local BossAIService = {}

local arena: ArenaBuilder.Arena
local boss: Boss_? = nil
local random = Random.new()
local janitor = Janitor.new()

local FLAT = Vector3.new(1, 0, 1)

local function groundOf(position: Vector3): Vector3
	return Vector3.new(position.X, arena.center.Y + 0.25, position.Z)
end

local function inArena(c: CombatService.Combatant): boolean
	return ((c.root.Position - arena.center) * FLAT).Magnitude <= Boss.ArenaRadius
end

local function challengers(): { CombatService.Combatant }
	local list: { CombatService.Combatant } = {}
	for _, c in CombatService.alivePlayers() do
		-- The Colossus ignores invaders: they are neutral to world enemies.
		if c.role ~= "Invader" and inArena(c) then
			table.insert(list, c)
		end
	end
	return list
end

local function setState(b: Boss_, state: BossState, pose: string?, windup: number?)
	b.state = state
	b.since = os.clock()
	b.dirty = true
	local model = b.model
	model:SetAttribute("OZ_BossPose", pose or "")
	model:SetAttribute("OZ_BossWindup", windup or 0)
	model:SetAttribute("OZ_BossStart", workspace:GetServerTimeNow())
	model:SetAttribute("OZ_BossState", state)
end

local function face(b: Boss_, point: Vector3)
	local look = (point - b.root.Position) * FLAT
	if look.Magnitude > 0.1 then
		b.align.CFrame = CFrame.lookAt(Vector3.zero, look)
	end
end

local function stopMoving(b: Boss_)
	b.humanoid:MoveTo(b.root.Position)
	table.clear(b.waypoints)
end

local function setDust(enabled: boolean)
	for _, emitter in arena.dust do
		emitter.Enabled = enabled
	end
end

local function broadcast(b: Boss_)
	for _, player in game:GetService("Players"):GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local near = root ~= nil and root:IsA("BasePart") and ((root.Position - arena.center) * FLAT).Magnitude <= Boss.ArenaRadius
		Bridge.syncBoss({
			type = "Status", name = Boss.Name, title = Boss.Title,
			engaged = near and b.state ~= "Idle" and b.state ~= "Dead",
			health = b.humanoid.Health, maxHealth = b.humanoid.MaxHealth,
			poise = b.poise, maxPoise = Boss.Poise, phase = b.phase, state = b.state,
		}, player)
	end
end

local function beginStun(b: Boss_)
	b.move = nil
	b.wave = nil
	stopMoving(b)
	b.poise = Boss.Poise
	setState(b, "VulnerableStun", "Stun", Boss.StunDuration)
	Bridge.syncBoss({ type = "Strike", shape = "None", duration = 0 }) -- clear telegraphs
	CombatService.emit("Stagger", b.root.Position + Vector3.new(0, 8, 0), nil, b.model)
end

local function damagePoise(b: Boss_, amount: number)
	if b.state == "VulnerableStun" or b.state == "PhaseTransition" or b.state == "Dead" then
		return
	end
	b.poise -= amount
	b.lastPoiseHit = os.clock()
	b.dirty = true
	if b.poise <= 0 then
		beginStun(b)
	end
end

local function beginPhaseTwo(b: Boss_)
	b.phase = 2
	b.move = nil
	b.wave = nil
	b.poise = Boss.Poise
	stopMoving(b)
	setState(b, "PhaseTransition", "Roar", Boss.TransitionDuration)
	setDust(true)
	Bridge.syncBoss({ type = "Strike", shape = "None", duration = 0 })
	Bridge.syncBoss({ type = "Phase", phase = 2, duration = Boss.TransitionDuration })
end

local spawnBoss: () -> ()

local function die(b: Boss_)
	b.move = nil
	b.wave = nil
	b.root.Anchored = true
	setState(b, "Dead", "Dead", 2)
	setDust(false)
	CombatService.unregister(b.model)
	CombatService.defeated(b.combatant, Progression.Reward.boss)
	Bridge.syncBoss({ type = "Strike", shape = "None", duration = 0 })
	Bridge.syncBoss({ type = "Defeated", name = Boss.Name })
	broadcast(b)
	boss = nil
	b.janitor:Cleanup()
	janitor:Add(task.delay(Boss.RespawnAfter, function()
		b.model:Destroy()
		spawnBoss()
	end), nil, "respawn")
end

-- Incoming player damage (registered as the combatant's `receive`).
local function receive(b: Boss_, attacker: CombatService.Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3)
	if b.state == "Dead" then
		return
	end
	if b.state == "PhaseTransition" then
		CombatService.emit("Evade", position, attacker.model, b.model)
		return
	end
	local stunned = b.state == "VulnerableStun"
	local damage = math.floor(hit.damage * (if stunned then Boss.StunDamageMultiplier else 1))
	local health = math.max(0, b.humanoid.Health - damage)
	if b.phase == 1 then
		-- Phase two can never be skipped by a burst of damage.
		health = math.max(health, math.floor(Boss.Health * Boss.PhaseTwoAt))
	end
	b.humanoid.Health = health
	b.dirty = true
	CombatService.emit("Hit", position, attacker.model, b.model, damage, heavy)

	if health <= 0 then
		die(b)
	elseif b.phase == 1 and health <= Boss.Health * Boss.PhaseTwoAt then
		beginPhaseTwo(b)
	else
		if b.state == "Idle" then
			b.target = attacker
			setState(b, "DetectTarget", "Detect", Boss.DetectDuration)
		end
		damagePoise(b, hit.poise)
	end
end

local function chooseMove(b: Boss_, distance: number): Boss.Move?
	local now = os.clock()
	local options: { Boss.Move } = {}
	local total = 0
	for _, move in Boss.Moves do
		if b.phase >= move.minPhase and b.phase <= move.maxPhase and distance <= move.maxRange
			and now >= (b.cooldowns[move.name] or 0) then
			table.insert(options, move)
			total += move.weight
		end
	end
	local roll = random:NextNumber() * total
	for _, move in options do
		roll -= move.weight
		if roll <= 0 then
			return move
		end
	end
	return options[1]
end

-- Place the danger zones and show them; damage only lands when the windup elapses.
local function beginStep(b: Boss_, move: Boss.Move)
	local data = move.steps[b.stepIndex]
	local windup = data.windup * (if b.phase == 2 then Boss.PhaseTwoWindupScale else 1)
	local target = b.target
	if target then
		face(b, target.root.Position)
	end
	local look = b.align.CFrame.LookVector
	local base = groundOf(b.root.Position)

	table.clear(b.zones)
	if move.eruption then
		for _, c in challengers() do
			local spot = groundOf(c.root.Position)
			table.insert(b.zones, { shape = data.shape, cframe = CFrame.lookAt(spot, spot + look) })
		end
	else
		table.insert(b.zones, { shape = data.shape, cframe = CFrame.lookAt(base, base + look) })
	end

	b.stepStart = os.clock()
	b.struck = false
	setState(b, move.state, data.pose, windup)
	for _, zone in b.zones do
		Bridge.syncBoss({
			type = "Telegraph", move = move.name, shape = zone.shape, cframe = zone.cframe,
			radius = data.radius, angle = data.angle, width = data.width, duration = windup,
			unblockable = data.unblockable,
		})
	end
end

local function strike(b: Boss_, move: Boss.Move)
	local data = move.steps[b.stepIndex]
	b.struck = true
	for _, c in challengers() do
		local p = c.root.Position
		if p.Y - arena.center.Y > 12 then
			continue
		end
		for _, zone in b.zones do
			local origin, look = zone.cframe.Position, zone.cframe.LookVector
			local dx, dz = p.X - origin.X, p.Z - origin.Z
			local inside
			if zone.shape == "Circle" then
				inside = Geometry.inCircle(dx, dz, data.radius + 0.75)
			elseif zone.shape == "Arc" then
				inside = Geometry.inArc(dx, dz, look.X, look.Z, data.radius + 0.75, data.angle)
			else
				inside = Geometry.inLine(dx, dz, look.X, look.Z, data.radius + 0.75, data.width + 1.5)
			end
			if inside then
				CombatService.dealDamage(b.combatant, c, {
					damage = data.damage, poise = data.poise, guard = data.guard,
					unblockable = data.unblockable, unparryable = data.unparryable,
				}, true)
				break -- one registration per target per strike
			end
		end
		if b.move ~= move then
			return -- a parry broke the boss's poise mid-strike
		end
	end
	for _, zone in b.zones do
		Bridge.syncBoss({
			type = "Strike", shape = zone.shape, cframe = zone.cframe, radius = data.radius,
			angle = data.angle, width = data.width, duration = 0.3,
		})
	end
	if move.shockwave then
		local origin = groundOf(b.root.Position)
		b.wave = { origin = origin, radius = data.radius, hit = {} }
		Bridge.syncBoss({ type = "Shockwave", cframe = CFrame.new(origin), radius = data.radius, width = Boss.Shockwave.maxRadius, speed = Boss.Shockwave.speed })
	end
end

-- The ring after a phase-two slam. Only dodge i-frames get you through it.
local function stepWave(b: Boss_, dt: number)
	local wave = b.wave
	if not wave then
		return
	end
	local previous = wave.radius
	wave.radius += Boss.Shockwave.speed * dt
	for _, c in challengers() do
		local distance = ((c.root.Position - wave.origin) * FLAT).Magnitude
		if not wave.hit[c.model] and Geometry.ringCrossed(distance, previous, wave.radius, Boss.Shockwave.thickness) then
			wave.hit[c.model] = true
			CombatService.dealDamage(b.combatant, c, {
				damage = Boss.Shockwave.damage, poise = 60, guard = 30, unblockable = true, unparryable = true,
			}, true)
		end
	end
	if wave.radius >= Boss.Shockwave.maxRadius then
		b.wave = nil
	end
end

local function computePath(b: Boss_, goal: Vector3)
	b.pathBusy = true
	b.lastPath = os.clock()
	task.spawn(function()
		local path = PathfindingService:CreatePath({ AgentRadius = 4, AgentHeight = 18, AgentCanJump = false })
		local ok = pcall(function()
			path:ComputeAsync(groundOf(b.root.Position), goal)
		end)
		if ok and path.Status == Enum.PathStatus.Success then
			b.waypoints = path:GetWaypoints()
			b.waypoint = 2
		else
			table.clear(b.waypoints)
		end
		b.pathBusy = false
	end)
end

local function chase(b: Boss_, target: CombatService.Combatant)
	local goal = groundOf(target.root.Position)
	face(b, target.root.Position)
	local direct = (target.root.Position - b.root.Position).Magnitude < 30
		and Hitbox.hasLineOfSight(b.root.Position, target.root.Position, CombatService.allModels())
	if direct then
		table.clear(b.waypoints)
		b.humanoid:MoveTo(target.root.Position)
		return
	end
	if not b.pathBusy and os.clock() - b.lastPath > 0.6 then
		computePath(b, goal)
	end
	local point = b.waypoints[b.waypoint]
	if point and ((point.Position - b.root.Position) * FLAT).Magnitude < 4 then
		b.waypoint += 1
		point = b.waypoints[b.waypoint]
	end
	-- Raycast / pathing fallback: walk straight at the target when no path exists.
	b.humanoid:MoveTo(if point then point.Position else target.root.Position)
	if point then
		face(b, point.Position)
	end
end

local function nearest(b: Boss_, list: { CombatService.Combatant }): CombatService.Combatant?
	local best: CombatService.Combatant? = nil
	local bestDistance = math.huge
	for _, c in list do
		local distance = (c.root.Position - b.root.Position).Magnitude
		if distance < bestDistance then
			best, bestDistance = c, distance
		end
	end
	return best
end

local function reset(b: Boss_)
	Bridge.syncBoss({ type = "Strike", shape = "None", duration = 0 })
	Bridge.syncBoss({ type = "Reset" })
	setDust(false)
	CombatService.unregister(b.model)
	b.janitor:Cleanup()
	b.model:Destroy()
	boss = nil
	spawnBoss()
end

local function update(b: Boss_, dt: number)
	local now = os.clock()
	local elapsed = now - b.since
	local list = challengers()

	if b.state ~= "Idle" then
		if #list == 0 then
			local since = b.emptySince or now
			b.emptySince = since
			if now - since >= Boss.ResetAfterEmpty then
				reset(b)
				return
			end
		else
			b.emptySince = nil
		end
	end

	local target = b.target
	if not target or target.humanoid.Health <= 0 or not inArena(target) then
		target = nearest(b, list)
		b.target = target
	end

	if b.poise < Boss.Poise and now - b.lastPoiseHit > Boss.PoiseReset then
		b.poise = Boss.Poise
		b.dirty = true
	end
	stepWave(b, dt)

	local state = b.state
	if state == "Idle" then
		if target then
			setState(b, "DetectTarget", "Detect", Boss.DetectDuration)
		end
	elseif state == "DetectTarget" then
		if target then
			face(b, target.root.Position)
		end
		if elapsed >= Boss.DetectDuration then
			b.nextMoveAt = now
			setState(b, "ClosingDistance", "Walk")
		end
	elseif state == "ClosingDistance" then
		if not target then
			stopMoving(b)
			return
		end
		b.humanoid.WalkSpeed = Boss.WalkSpeed[b.phase]
		local distance = ((target.root.Position - b.root.Position) * FLAT).Magnitude
		local move = if now >= b.nextMoveAt then chooseMove(b, distance) else nil
		if move then
			stopMoving(b)
			b.move = move
			b.stepIndex = 1
			beginStep(b, move)
		elseif distance > 11 then
			chase(b, target)
		else
			stopMoving(b)
			face(b, target.root.Position)
		end
	elseif state == "TelegraphedAttack" or state == "AoESlam" then
		local move = b.move
		if not move then
			setState(b, "ClosingDistance", "Walk")
			return
		end
		local data = move.steps[b.stepIndex]
		local windup = data.windup * (if b.phase == 2 then Boss.PhaseTwoWindupScale else 1)
		local since = now - b.stepStart
		if not b.struck and since >= windup then
			strike(b, move)
		elseif b.struck and b.stepIndex < #move.steps and since >= windup + 0.25 then
			b.stepIndex += 1
			beginStep(b, move)
		elseif b.struck and b.stepIndex >= #move.steps and since >= windup + move.recovery then
			b.cooldowns[move.name] = now + move.cooldown
			b.nextMoveAt = now + Boss.AttackGap[b.phase]
			b.move = nil
			setState(b, "ClosingDistance", "Walk")
		end
	elseif state == "PhaseTransition" then
		if elapsed >= Boss.TransitionDuration then
			b.nextMoveAt = now + 0.3
			setState(b, "ClosingDistance", "Walk")
		end
	elseif state == "VulnerableStun" then
		if elapsed >= Boss.StunDuration then
			b.nextMoveAt = now + 0.5
			setState(b, "ClosingDistance", "Walk")
		end
	end
end

function spawnBoss()
	local home = CFrame.new(arena.center + Vector3.new(0, BossRig.HipHeight + 3.2, -24)) * CFrame.Angles(0, math.pi, 0)
	local model, humanoid, root = BossRig.Build(Boss.Name, home, Boss.Health)
	CollectionService:AddTag(model, "OZ_Boss")
	model:SetAttribute("OZ_BossId", "colossus")
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	model.Parent = workspace
	root:SetNetworkOwner(nil)

	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = math.huge
	align.Responsiveness = 18
	align.CFrame = home.Rotation
	align.Parent = root

	local combatant = CombatService.register(model, nil)
	assert(combatant, "boss rig is missing a Humanoid or root")
	CollectionService:RemoveTag(model, "OZ_Combatant") -- posed by BossAnimator instead

	local b: Boss_ = {
		combatant = combatant, model = model, humanoid = humanoid, root = root, align = align,
		janitor = Janitor.new(), state = "Idle", since = os.clock(), phase = 1, poise = Boss.Poise, lastPoiseHit = 0,
		target = nil, move = nil, stepIndex = 1, stepStart = 0, struck = false, zones = {},
		nextMoveAt = 0, cooldowns = {}, emptySince = nil, waypoints = {}, waypoint = 1, lastPath = 0,
		pathBusy = false, wave = nil, dirty = true, lastStatus = 0, lastStep = 0,
	}
	combatant.receive = function(attacker, hit, heavy, position)
		receive(b, attacker, hit, heavy, position)
	end
	combatant.onParried = function()
		damagePoise(b, Boss.ParryPoiseDamage)
	end
	CollisionService.assign(model, CollisionService.Enemies, b.janitor)
	boss = b
	setState(b, "Idle", "Idle")
end

function BossAIService.Init()
	if not Release.legacyCourt then
		return
	end
	local spawnPad = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local origin = if spawnPad then Vector3.new(spawnPad.Position.X, 0, spawnPad.Position.Z) else Vector3.zero
	arena = ArenaBuilder.Build(origin + Vector3.new(0, 0, -124), Boss.ArenaRadius)
end

function BossAIService.Start()
	if not Release.legacyCourt then
		return
	end
	spawnBoss()
	janitor:Add(RunService.Heartbeat:Connect(function(dt)
		local b = boss
		if not b then
			return
		end
		update(b, dt)
		if boss ~= b then
			return
		end
		local now = os.clock()
		if (b.dirty and now - b.lastStatus > 0.08) or now - b.lastStatus > 0.5 then
			b.dirty = false
			b.lastStatus = now
			broadcast(b)
		end
	end))
end

function BossAIService.Destroy()
	janitor:Cleanup()
	local b = boss
	if b then
		boss = nil
		b.janitor:Cleanup()
		CombatService.unregister(b.model)
		b.model:Destroy()
	end
end

function BossAIService.isAlive(): boolean
	local b = boss
	return b ~= nil and b.state ~= "Dead"
end

return BossAIService
