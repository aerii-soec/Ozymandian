--!strict
-- The three lesser bosses (Magister, Hierophant, Warden), and the arrival cinematic for all four.
-- One Heartbeat state machine each; attacks are telegraphed on the same channel as the Colossus.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local StoryConfig = require(Shared.Config.StoryConfig)
local World = require(Shared.Config.WorldConfig)
local Geometry = require(Shared.Combat.Geometry)
local SM = require(Shared.Combat.CharacterStateMachine)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local CombatService = require(script.Parent.CombatService)
local CollisionService = require(script.Parent.CollisionService)

local RESPAWN = 45
local INTRO = 3.5
local RESET_AFTER = 6

type State = "Idle" | "Intro" | "Chase" | "Windup" | "Recover" | "Stunned" | "Dead"

type Boss = {
	spec: StoryConfig.Warden,
	center: Vector3,
	model: Model?,
	combatant: CombatService.Combatant?,
	state: State,
	since: number,
	duration: number,
	phase: number,
	poise: number,
	target: CombatService.Combatant?,
	move: StoryConfig.Move?,
	zone: CFrame,
	lastMove: number,
	emptySince: number?,
	lastStatus: number,
	janitor: Janitor.Janitor,
}

local janitor = Janitor.new()
local bosses: { Boss } = {}
local introduced: { [Player]: { [string]: boolean } } = {}
local watching: { [Player]: Boss } = {} -- whose bar each player currently sees

local WardenService = {}

local FLAT = Vector3.new(1, 0, 1)

local function part(model: Model, root: BasePart, name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = root.CFrame * offset
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
	return p
end

local function build(spec: StoryConfig.Warden, home: CFrame): (Model, Humanoid, BasePart)
	local model = Instance.new("Model")
	model.Name = spec.name
	model:SetAttribute("OZ_BossId", spec.id)
	local color = Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3])
	local glow = Color3.fromRGB(spec.glow[1], spec.glow[2], spec.glow[3])

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(4, 4, 2)
	root.CFrame = home
	root.Transparency = 1
	root.CanCollide = true
	root.Parent = model

	part(model, root, "Torso", Vector3.new(3.8, 4.4, 2), CFrame.new(0, 0.4, 0), color, Enum.Material.Sandstone)
	part(model, root, "Skirt", Vector3.new(3.4, 3, 2.4), CFrame.new(0, -3, 0), color, Enum.Material.Fabric)
	local head = part(model, root, "Head", Vector3.new(2.2, 2.2, 2.2), CFrame.new(0, 3.8, 0), color, Enum.Material.Sandstone)
	head.Shape = Enum.PartType.Ball
	part(model, root, "Eyes", Vector3.new(1.3, 0.24, 0.2), CFrame.new(0, 4, -1.05), glow, Enum.Material.Neon)
	for _, side in { -1, 1 } do
		part(model, root, "Arm", Vector3.new(1, 4, 1), CFrame.new(side * 2.5, 0.4, 0), color, Enum.Material.Sandstone)
	end
	if spec.id == "magister" then
		for i = 1, 5 do
			local angle = i * math.pi * 2 / 5
			local shard = part(model, root, "Shard", Vector3.new(0.3, 2, 0.8),
				CFrame.new(math.cos(angle) * 3.4, 3 + math.sin(angle) * 1.4, 1.6) * CFrame.Angles(0, 0, angle), glow, Enum.Material.Glass)
			shard.Transparency = 0.3
		end
	elseif spec.id == "hierophant" then
		local disc = part(model, root, "SunDisc", Vector3.new(0.3, 5, 5), CFrame.new(0, 4.4, 1.4) * CFrame.Angles(0, math.rad(90), 0),
			glow, Enum.Material.Neon)
		disc.Shape = Enum.PartType.Cylinder
		part(model, root, "Censer", Vector3.new(0.4, 7, 0.4), CFrame.new(3.4, 0.5, -0.6), glow, Enum.Material.Metal)
	else
		part(model, root, "Bell", Vector3.new(2.2, 2.4, 2.2), CFrame.new(3.4, -2, -0.4), Color3.fromRGB(122, 92, 48), Enum.Material.CorrodedMetal)
		part(model, root, "Hood", Vector3.new(2.8, 1, 2.8), CFrame.new(0, 5, 0.2), color, Enum.Material.Fabric)
	end
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 20
	light.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2.6
	humanoid.MaxHealth = spec.health
	humanoid.Health = spec.health
	humanoid.WalkSpeed = spec.speed
	humanoid.DisplayName = spec.name
	humanoid.Parent = model
	model.PrimaryPart = root
	return model, humanoid, root
end

local function challengers(boss: Boss): { CombatService.Combatant }
	local list = {}
	for _, c in CombatService.alivePlayers() do
		if c.role ~= "Invader" and ((c.root.Position - boss.center) * FLAT).Magnitude <= boss.spec.arena then
			table.insert(list, c)
		end
	end
	return list
end

local function set(boss: Boss, state: State, duration: number?)
	boss.state, boss.since, boss.duration = state, os.clock(), duration or 0
	local model = boss.model
	if model then
		model:SetAttribute("OZ_WardenState", state)
	end
end

local function status(boss: Boss, player: Player, engaged: boolean)
	local c = boss.combatant
	local health = if c then c.humanoid.Health else 0
	Bridge.syncBoss({
		type = "Status", name = boss.spec.name, title = boss.spec.title, engaged = engaged,
		health = health, maxHealth = boss.spec.health, poise = boss.poise, maxPoise = boss.spec.poise, phase = boss.phase,
		state = if boss.state == "Dead" then "Dead" elseif boss.state == "Stunned" then "VulnerableStun" else boss.state,
	}, player)
end

local function clearBars(boss: Boss)
	for player, watched in watching do
		if watched == boss then
			watching[player] = nil
			status(boss, player, false)
		end
	end
end

-- Once per player per visit to this server: camera on the arriving boss, and nobody can strike them meanwhile.
local function introduce(player: Player, c: CombatService.Combatant, id: string, focus: Vector3, title: string, line: string): boolean
	local seen = introduced[player] or {}
	introduced[player] = seen
	if seen[id] then
		return false
	end
	seen[id] = true
	c.model:SetAttribute("OZ_SafeUntil", os.clock() + INTRO + 0.5)
	Bridge.story(player, { kind = "Cinematic", cue = { id = "BossIntro", focus = focus, title = title, subtitle = line } })
	return true
end

local spawn: (Boss) -> ()

local function die(boss: Boss)
	local c, model = boss.combatant, boss.model
	if not c or not model then
		return
	end
	set(boss, "Dead")
	local earners = table.clone(c.contributors)
	CombatService.unregister(model)
	CombatService.defeated(c, boss.spec.reward)
	for player in earners do
		Bridge.story(player, {
			kind = "Cinematic",
			cue = { id = "BossDefeat", focus = c.root.Position, title = "REMEMBRANCE CLAIMED", subtitle = `{boss.spec.name}, {boss.spec.title}` },
		})
	end
	Bridge.syncBoss({ type = "Strike", shape = "None", duration = 0 })
	clearBars(boss)
	c.root.Anchored = true
	boss.janitor:Add(task.delay(3, function()
		model:Destroy()
	end), nil, "corpse")
	boss.janitor:Add(task.delay(RESPAWN, function()
		-- never reappear on top of someone
		while #challengers(boss) > 0 do
			task.wait(5)
		end
		spawn(boss)
	end), nil, "respawn")
end

local function receive(boss: Boss, attacker: CombatService.Combatant, hit: SM.HitInfo, heavy: boolean, position: Vector3)
	local c = boss.combatant
	if not c or boss.state == "Dead" then
		return
	end
	if boss.state == "Intro" then
		CombatService.emit("Evade", position, attacker.model, c.model)
		return
	end
	local damage = math.floor(hit.damage * (if boss.state == "Stunned" then 1.5 else 1))
	c.humanoid.Health = math.max(0, c.humanoid.Health - damage)
	CombatService.emit("Hit", position, attacker.model, c.model, damage, heavy)
	boss.target = boss.target or attacker
	if c.humanoid.Health <= 0 then
		die(boss)
		return
	end
	if boss.phase == 1 and c.humanoid.Health <= boss.spec.health / 2 then
		boss.phase = 2
		CombatService.emit("Stagger", c.root.Position + Vector3.new(0, 6, 0), nil, c.model)
	end
	if boss.state ~= "Stunned" then
		boss.poise -= hit.poise
		if boss.poise <= 0 then
			boss.poise = boss.spec.poise
			Bridge.syncBoss({ type = "Strike", shape = "None", duration = 0 })
			c.humanoid:MoveTo(c.root.Position)
			set(boss, "Stunned", 3.2)
		elseif boss.state == "Idle" then
			set(boss, "Chase")
		end
	end
end

function spawn(boss: Boss)
	boss.janitor:Cleanup()
	local spec = boss.spec
	local home = CFrame.new(boss.center + Vector3.new(0, 5, 0))
	local model, humanoid, root = build(spec, home)
	CollectionService:AddTag(model, "OZ_Boss")
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	model.Parent = workspace
	root:SetNetworkOwner(nil)
	local combatant = CombatService.register(model, nil)
	assert(combatant, "warden rig is missing a Humanoid or root")
	CollectionService:RemoveTag(model, "OZ_Combatant")
	combatant.receive = function(attacker, hit, heavy, position)
		receive(boss, attacker, hit, heavy, position)
	end
	combatant.onParried = function()
		boss.poise -= 35
	end
	CollisionService.assign(model, CollisionService.Enemies, boss.janitor)
	boss.model, boss.combatant = model, combatant
	boss.phase, boss.poise, boss.target, boss.move, boss.emptySince = 1, spec.poise, nil, nil, nil
	boss.janitor:Add(function()
		CombatService.unregister(model)
		model:Destroy()
	end)
	set(boss, "Idle")
	humanoid.AutoRotate = true
end

local function choose(boss: Boss, distance: number, now: number): StoryConfig.Move?
	local options: { StoryConfig.Move } = {}
	for _, move in boss.spec.moves do
		if distance <= move.maxRange then
			table.insert(options, move)
		end
	end
	if #options == 0 then
		return nil
	end
	boss.lastMove += 1
	return options[(boss.lastMove + math.floor(now)) % #options + 1]
end

local function begin(boss: Boss, c: CombatService.Combatant, move: StoryConfig.Move, target: CombatService.Combatant)
	boss.move = move
	local scale = if boss.phase == 2 then 0.75 else 1
	local look = (target.root.Position - c.root.Position) * FLAT
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, 1)
	local base = Vector3.new(c.root.Position.X, boss.center.Y + 0.25, c.root.Position.Z)
	-- The two "falling" circles land where the target stands; everything else is centred on the boss.
	if move.name == "Noon Pillar" or move.name == "Falling Sky" then
		base = Vector3.new(target.root.Position.X, base.Y, target.root.Position.Z)
	end
	boss.zone = CFrame.lookAt(base, base + look)
	c.root.CFrame = CFrame.lookAt(c.root.Position, c.root.Position + look)
	c.humanoid:MoveTo(c.root.Position)
	set(boss, "Windup", move.windup * scale)
	Bridge.syncBoss({
		type = "Telegraph", move = move.name, shape = move.shape, cframe = boss.zone, radius = move.radius,
		angle = move.angle, width = move.width, duration = move.windup * scale, unblockable = move.unblockable,
	})
end

local function strike(boss: Boss, c: CombatService.Combatant, move: StoryConfig.Move)
	local origin, look = boss.zone.Position, boss.zone.LookVector
	for _, other in challengers(boss) do
		local dx, dz = other.root.Position.X - origin.X, other.root.Position.Z - origin.Z
		local inside = if move.shape == "Circle" then Geometry.inCircle(dx, dz, move.radius + 0.75)
			elseif move.shape == "Arc" then Geometry.inArc(dx, dz, look.X, look.Z, move.radius + 0.75, move.angle)
			else Geometry.inLine(dx, dz, look.X, look.Z, move.radius + 0.75, move.width + 1.5)
		if inside then
			CombatService.dealDamage(c, other, {
				damage = move.damage, poise = move.damage, guard = move.guard,
				unblockable = move.unblockable, unparryable = move.unblockable,
			}, true)
		end
	end
	Bridge.syncBoss({
		type = "Strike", shape = move.shape, cframe = boss.zone, radius = move.radius, angle = move.angle,
		width = move.width, duration = 0.3,
	})
end

local function update(boss: Boss, now: number)
	local c = boss.combatant
	if not c or boss.state == "Dead" then
		return
	end
	local present = challengers(boss)
	local inside: { [Player]: boolean } = {}
	for _, challenger in present do
		local player = challenger.player :: Player
		inside[player] = true
		if introduce(player, challenger, boss.spec.id, c.root.Position, `{boss.spec.name}, {boss.spec.title}`, boss.spec.intro)
			and boss.state == "Idle" then
			set(boss, "Intro", INTRO)
		elseif boss.state == "Idle" then
			set(boss, "Chase")
		end
		if watching[player] ~= boss or now - boss.lastStatus >= 0.15 then
			watching[player] = boss
			status(boss, player, true)
		end
	end
	if now - boss.lastStatus >= 0.15 then
		boss.lastStatus = now
	end
	for player, watched in watching do
		if watched == boss and not inside[player] then
			watching[player] = nil
			status(boss, player, false)
		end
	end

	if #present == 0 then
		if boss.state ~= "Idle" then
			local since = boss.emptySince or now
			boss.emptySince = since
			if now - since > RESET_AFTER then
				Bridge.syncBoss({ type = "Strike", shape = "None", duration = 0 })
				c.humanoid.Health = boss.spec.health
				c.root.CFrame = CFrame.new(boss.center + Vector3.new(0, 5, 0))
				c.humanoid:MoveTo(c.root.Position)
				boss.phase, boss.poise, boss.emptySince = 1, boss.spec.poise, nil
				table.clear(c.contributors)
				set(boss, "Idle")
			end
		end
		return
	end
	boss.emptySince = nil

	local target = boss.target
	if not target or not table.find(present, target) then
		target = present[1]
		boss.target = target
	end
	local chosen = target :: CombatService.Combatant
	local elapsed = now - boss.since

	if boss.state == "Intro" or boss.state == "Stunned" or boss.state == "Recover" then
		if elapsed >= boss.duration then
			set(boss, "Chase")
		end
	elseif boss.state == "Windup" then
		local move = boss.move
		if move and elapsed >= boss.duration then
			strike(boss, c, move)
			set(boss, "Recover", move.recovery * (if boss.phase == 2 then 0.6 else 1))
		end
	elseif boss.state == "Chase" then
		local distance = ((chosen.root.Position - c.root.Position) * FLAT).Magnitude
		local move = if distance <= 8 or elapsed > 1.2 then choose(boss, distance, now) else nil
		if move then
			begin(boss, c, move, chosen)
		else
			c.humanoid:MoveTo(chosen.root.Position)
		end
	end
end

-- The Colossus is driven by BossAIService; only his arrival is staged here.
local function watchColossus()
	local colossus = workspace:FindFirstChild(StoryConfig.Colossus.name)
	local humanoid = colossus and colossus:FindFirstChildOfClass("Humanoid")
	local root = colossus and colossus:FindFirstChild("HumanoidRootPart")
	if not colossus or not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	for _, c in CombatService.alivePlayers() do
		local dx, dz = c.root.Position.X - World.Arena.x, c.root.Position.Z - World.Arena.z
		if c.player and c.role ~= "Invader" and math.sqrt(dx * dx + dz * dz) <= World.Arena.radius then
			introduce(c.player, c, StoryConfig.Colossus.id, root.Position,
				`{StoryConfig.Colossus.name}, {StoryConfig.Colossus.title}`, "\"Look on my works.\"")
		end
	end
end

-- True once this player has seen the Colossus arrive (so the fog can play its own transition).
function WardenService.hasMet(player: Player, id: string): boolean
	local seen = introduced[player]
	return seen ~= nil and seen[id] == true
end

-- A new journey sees every arrival again.
function WardenService.forget(player: Player)
	introduced[player] = nil
end

function WardenService.Init() end

function WardenService.Start()
	if not Release.wardens then
		return
	end
	for _, spec in StoryConfig.Wardens do
		local hit = workspace:Raycast(Vector3.new(spec.x, 60, spec.z), Vector3.new(0, -200, 0))
		local boss: Boss = {
			spec = spec, center = Vector3.new(spec.x, if hit then hit.Position.Y else 0, spec.z), model = nil, combatant = nil,
			state = "Idle", since = 0, duration = 0, phase = 1, poise = spec.poise, target = nil, move = nil,
			zone = CFrame.identity, lastMove = 0, emptySince = nil, lastStatus = 0, janitor = Janitor.new(),
		}
		table.insert(bosses, boss)
		spawn(boss)
	end
	janitor:Add(RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, boss in bosses do
			update(boss, now)
		end
		watchColossus()
	end))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		introduced[player] = nil
		watching[player] = nil
	end))
end

function WardenService.Destroy()
	janitor:Cleanup()
	for _, boss in bosses do
		boss.janitor:Destroy()
	end
	table.clear(bosses)
	table.clear(introduced)
	table.clear(watching)
end

return WardenService
