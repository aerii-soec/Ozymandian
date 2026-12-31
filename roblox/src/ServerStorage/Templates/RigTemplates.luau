--!strict
--[[
	RigTemplates.luau
	Procedural greybox M0 R15 player rig, Sweeper, moving NPC test targets,
	Large Boss Lock-On Target Fixture (T-04 / T-06), and M0 Validation Arena.
	Uses welded weapon models instead of Tool instances (Roblox Architecture.md).
	No external asset IDs are fabricated.
]]

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)

local RigTemplates = {}

local function ensureCollisionGroups()
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Players")
	end)
	pcall(function()
		PhysicsService:RegisterCollisionGroup("Enemies")
	end)
	-- Co-op Play and Rewards.md: "players do not block each other's movement"
	PhysicsService:CollisionGroupSetCollidable("Players", "Players", false)
	-- Prevent hard physical snagging between players & enemies while allowing floor/wall collision
	PhysicsService:CollisionGroupSetCollidable("Players", "Enemies", false)
end

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance, canCollide: boolean, canQuery: boolean): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = canCollide
	p.CanQuery = canQuery
	p.CanTouch = false
	p.Massless = not canCollide
	p.Parent = parent
	return p
end

local function connectMotor(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = c0
	m.C1 = c1
	m.Parent = part0
	return m
end

local function weldPart(part0: BasePart, part1: BasePart, offset: CFrame): WeldConstraint
	part1.CFrame = part0.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = part0
	w.Part1 = part1
	w.Parent = part1
	return w
end

function RigTemplates.buildPlayerRig(playerName: string, weaponId: string, spawnCFrame: CFrame): Model
	ensureCollisionGroups()

	local model = Instance.new("Model")
	model.Name = "Player_" .. playerName
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	-- Root collision box aligned to full R15 height (5.2 studs; bottom at -2.6 matches feet)
	local root = makePart("HumanoidRootPart", Vector3.new(2.0, 5.2, 1.4), Color3.fromRGB(160, 160, 160), model, true, false)
	root.Transparency = 0.85
	root.CollisionGroup = "Players"
	root.CustomPhysicalProperties = PhysicalProperties.new(1.0, 0.05, 0.0, 1.0, 0.0)
	root.CFrame = spawnCFrame
	model.PrimaryPart = root

	local lowerTorso = makePart("LowerTorso", Vector3.new(1.8, 0.9, 1.0), Color3.fromRGB(185, 165, 130), model, false, false)
	local upperTorso = makePart("UpperTorso", Vector3.new(2.0, 1.3, 1.1), Color3.fromRGB(195, 175, 140), model, false, false)
	local head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), Color3.fromRGB(220, 200, 170), model, false, false)

	local leftUpperArm = makePart("LeftUpperArm", Vector3.new(0.7, 1.0, 0.7), Color3.fromRGB(175, 155, 125), model, false, false)
	local leftLowerArm = makePart("LeftLowerArm", Vector3.new(0.65, 1.0, 0.65), Color3.fromRGB(165, 145, 115), model, false, false)
	local rightUpperArm = makePart("RightUpperArm", Vector3.new(0.7, 1.0, 0.7), Color3.fromRGB(175, 155, 125), model, false, false)
	local rightLowerArm = makePart("RightLowerArm", Vector3.new(0.65, 1.0, 0.65), Color3.fromRGB(165, 145, 115), model, false, false)

	local leftUpperLeg = makePart("LeftUpperLeg", Vector3.new(0.8, 1.2, 0.8), Color3.fromRGB(120, 105, 85), model, false, false)
	local leftLowerLeg = makePart("LeftLowerLeg", Vector3.new(0.75, 1.2, 0.75), Color3.fromRGB(100, 85, 70), model, false, false)
	local rightUpperLeg = makePart("RightUpperLeg", Vector3.new(0.8, 1.2, 0.8), Color3.fromRGB(120, 105, 85), model, false, false)
	local rightLowerLeg = makePart("RightLowerLeg", Vector3.new(0.75, 1.2, 0.75), Color3.fromRGB(100, 85, 70), model, false, false)

	connectMotor("Root", root, lowerTorso, CFrame.new(0, 0.45, 0), CFrame.new(0, 0, 0))
	connectMotor("Waist", lowerTorso, upperTorso, CFrame.new(0, 0.45, 0), CFrame.new(0, -0.65, 0))
	connectMotor("Neck", upperTorso, head, CFrame.new(0, 0.65, 0), CFrame.new(0, -0.6, 0))

	connectMotor("LeftShoulder", upperTorso, leftUpperArm, CFrame.new(-1.35, 0.4, 0), CFrame.new(0, 0.4, 0))
	connectMotor("LeftElbow", leftUpperArm, leftLowerArm, CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))
	connectMotor("RightShoulder", upperTorso, rightUpperArm, CFrame.new(1.35, 0.4, 0), CFrame.new(0, 0.4, 0))
	connectMotor("RightElbow", rightUpperArm, rightLowerArm, CFrame.new(0, -0.5, 0), CFrame.new(0, 0.5, 0))

	connectMotor("LeftHip", lowerTorso, leftUpperLeg, CFrame.new(-0.5, -0.45, 0), CFrame.new(0, 0.6, 0))
	connectMotor("LeftKnee", leftUpperLeg, leftLowerLeg, CFrame.new(0, -0.6, 0), CFrame.new(0, 0.6, 0))
	connectMotor("RightHip", lowerTorso, rightUpperLeg, CFrame.new(0.5, -0.45, 0), CFrame.new(0, 0.6, 0))
	connectMotor("RightKnee", rightUpperLeg, rightLowerLeg, CFrame.new(0, -0.6, 0), CFrame.new(0, 0.6, 0))

	-- Welded weapon & shield visuals (no Tool instances)
	local bladeLen = if weaponId == "Maul" then 5.2 else 3.8
	local bladeColor = if weaponId == "Maul" then Color3.fromRGB(115, 110, 105) else Color3.fromRGB(210, 215, 225)
	local weaponPart = makePart("WeaponVisual", Vector3.new(0.25, 0.25, bladeLen), bladeColor, model, false, false)
	weldPart(rightLowerArm, weaponPart, CFrame.new(0, -0.45, -bladeLen * 0.5))

	local shieldPart = makePart("ShieldVisual", Vector3.new(0.25, 1.8, 1.4), Color3.fromRGB(165, 130, 75), model, false, false)
	shieldPart.Transparency = if weaponId == "Maul" then 1 else 0
	weldPart(leftLowerArm, shieldPart, CFrame.new(-0.4, -0.2, -0.3))

	-- Humanoid + Animator for T-05 animation track lookup; state machine disabled so shared simulation owns motion
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.JumpHeight = 0
	humanoid.EvaluateStateMachine = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = humanoid

	-- Pre-wired Server Authority physics actuators on HumanoidRootPart
	local att = Instance.new("Attachment")
	att.Name = "RootAttachment"
	att.Parent = root

	local moveForce = Instance.new("VectorForce")
	moveForce.Name = "MoveForce"
	moveForce.Attachment0 = att
	moveForce.RelativeTo = Enum.ActuatorRelativeTo.World
	moveForce.ApplyAtCenterOfMass = true
	moveForce.Force = Vector3.zero
	moveForce.Parent = root

	local facingAlign = Instance.new("AlignOrientation")
	facingAlign.Name = "FacingAlign"
	facingAlign.Attachment0 = att
	facingAlign.Mode = Enum.OrientationAlignmentMode.OneAttachment
	facingAlign.AlignType = Enum.AlignType.AllAxes
	facingAlign.MaxTorque = 120000
	facingAlign.Responsiveness = 45
	facingAlign.RigidityEnabled = false
	facingAlign.CFrame = CFrame.identity
	facingAlign.Parent = root

	return model
end

function RigTemplates.buildSweeperModel(spawnPos: Vector3): Model
	ensureCollisionGroups()

	local model = Instance.new("Model")
	model.Name = "Sweeper_M0"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local root = makePart("HumanoidRootPart", Vector3.new(3.2, 5.5, 3.2), Color3.fromRGB(130, 115, 95), model, true, true)
	root.Anchored = true
	root.CollisionGroup = "Enemies"
	root.CFrame = CFrame.new(spawnPos)
	model.PrimaryPart = root

	local torso = makePart("StoneTorso", Vector3.new(3.4, 3.6, 2.2), Color3.fromRGB(150, 130, 105), model, false, false)
	weldPart(root, torso, CFrame.new(0, 0.5, 0))

	local head = makePart("StoneHead", Vector3.new(1.8, 1.8, 1.8), Color3.fromRGB(170, 150, 120), model, false, false)
	weldPart(root, head, CFrame.new(0, 3.2, 0))

	local glaive = makePart("BroomGlaive", Vector3.new(0.4, 0.4, 8.5), Color3.fromRGB(205, 165, 95), model, false, false)
	weldPart(root, glaive, CFrame.new(2.0, 0.6, -3.5))

	local aimPoint = Instance.new("Attachment")
	aimPoint.Name = "LockOnPoint"
	aimPoint.Position = Vector3.new(0, 1.2, 0)
	aimPoint.Parent = root

	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("EnemyKind", "Sweeper")
	model:SetAttribute("EnemyId", "Sweeper_M0")
	model:SetAttribute("HP", CombatConfig.Sweeper.BaseHP)
	model:SetAttribute("MaxHP", CombatConfig.Sweeper.BaseHP)
	model:SetAttribute("Fracture", 0)
	model:SetAttribute("MaxFracture", CombatConfig.Sweeper.BaseFracture)
	model:SetAttribute("SweeperState", "Idle")
	model:SetAttribute("SweeperPhase", "Idle")
	model:SetAttribute("SweeperAtkId", 0)
	model:SetAttribute("SweeperTargetId", 0)
	model:SetAttribute("SweeperPhaseStart", 0)
	model:SetAttribute("SweeperPhaseDur", 0)
	model:SetAttribute("Kneeling", false)
	model:SetAttribute("Dead", false)
	model:SetAttribute("EncounterPlayers", 1)

	return model
end

function RigTemplates.buildTestNpcModel(name: string, spawnPos: Vector3, patrolAxis: Vector3, patrolAmp: number): Model
	ensureCollisionGroups()

	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local root = makePart("HumanoidRootPart", Vector3.new(2.2, 5.0, 2.2), Color3.fromRGB(110, 145, 155), model, true, true)
	root.Anchored = true
	root.CollisionGroup = "Enemies"
	root.CFrame = CFrame.new(spawnPos)
	model.PrimaryPart = root

	local head = makePart("HeadMarker", Vector3.new(1.4, 1.4, 1.4), Color3.fromRGB(140, 185, 195), model, false, false)
	weldPart(root, head, CFrame.new(0, 3.0, 0))

	local aimPoint = Instance.new("Attachment")
	aimPoint.Name = "LockOnPoint"
	aimPoint.Position = Vector3.new(0, 1.0, 0)
	aimPoint.Parent = root

	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("IsTestNpc", true)
	model:SetAttribute("EnemyKind", "TestNpc")
	model:SetAttribute("EnemyId", name)
	model:SetAttribute("HP", 500)
	model:SetAttribute("MaxHP", 500)
	model:SetAttribute("Fracture", 0)
	model:SetAttribute("MaxFracture", 100)
	model:SetAttribute("Dead", false)
	model:SetAttribute("PatrolOrigin", spawnPos)
	model:SetAttribute("PatrolAxis", patrolAxis)
	model:SetAttribute("PatrolAmp", patrolAmp)

	return model
end

-- T-04 / T-06 Large Boss Lock-On Target Fixture (NOT The Surveyor encounter; validates multi-capsule & chest aim points)
function RigTemplates.buildBossLockOnFixture(spawnPos: Vector3): Model
	ensureCollisionGroups()

	local model = Instance.new("Model")
	model.Name = "LargeBossTargetFixture"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local root = makePart("HumanoidRootPart", Vector3.new(6.0, 14.0, 4.5), Color3.fromRGB(165, 125, 105), model, true, true)
	root.Anchored = true
	root.CollisionGroup = "Enemies"
	root.CFrame = CFrame.new(spawnPos)
	model.PrimaryPart = root

	local leftFoot = makePart("LeftFoot", Vector3.new(2.8, 5.0, 2.8), Color3.fromRGB(135, 100, 85), model, false, false)
	weldPart(root, leftFoot, CFrame.new(-3.2, -3.5, 0))

	local rightFoot = makePart("RightFoot", Vector3.new(2.8, 5.0, 2.8), Color3.fromRGB(135, 100, 85), model, false, false)
	weldPart(root, rightFoot, CFrame.new(3.2, -3.5, 0))

	local crown = makePart("ColossusCrown", Vector3.new(4.0, 3.0, 4.0), Color3.fromRGB(190, 150, 110), model, false, false)
	weldPart(root, crown, CFrame.new(0, 7.5, 0))

	local chestAim = Instance.new("Attachment")
	chestAim.Name = "BossAimChest"
	chestAim.Position = Vector3.new(0, 3.0, 0)
	chestAim.Parent = root

	local headAim = Instance.new("Attachment")
	headAim.Name = "BossAimHead"
	headAim.Position = Vector3.new(0, 6.8, 0)
	headAim.Parent = root

	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("IsBossFixture", true)
	model:SetAttribute("EnemyKind", "BossFixture")
	model:SetAttribute("EnemyId", "BossFixture_M0")
	model:SetAttribute("HP", 2000)
	model:SetAttribute("MaxHP", 2000)
	model:SetAttribute("Fracture", 0)
	model:SetAttribute("MaxFracture", 500)
	model:SetAttribute("Dead", false)

	return model
end

function RigTemplates.buildArenaAndFixtures(): Folder
	ensureCollisionGroups()

	local existing = workspace:FindFirstChild("M0_Arena")
	if existing then
		existing:Destroy()
	end

	local arena = Instance.new("Folder")
	arena.Name = "M0_Arena"
	arena.Parent = workspace

	-- Baseplate / Desert Greybox Floor
	local floor = makePart("DesertFloor", Vector3.new(280, 4, 280), Color3.fromRGB(214, 187, 138), arena, true, true)
	floor.Anchored = true
	floor.Material = Enum.Material.Sand
	floor.CFrame = CFrame.new(0, -2, 0)

	-- Soft Sand Hazard Zone (-25% move speed)
	local softSand = makePart("SoftSandZone", Vector3.new(26, 0.25, 26), Color3.fromRGB(192, 150, 96), workspace, false, false)
	softSand.Anchored = true
	softSand.Material = Enum.Material.Sand
	softSand.CFrame = CFrame.new(-32, 0.125, -18)

	-- Four Player Spawn Pads
	local spawnOffsets = {
		Vector3.new(-8, 4, 28),
		Vector3.new(-3, 4, 28),
		Vector3.new(3, 4, 28),
		Vector3.new(8, 4, 28),
	}
	for i, pos in spawnOffsets do
		local pad = makePart("Spawn_" .. tostring(i), Vector3.new(4, 0.3, 4), Color3.fromRGB(115, 165, 135), arena, true, true)
		pad.Anchored = true
		pad.CFrame = CFrame.new(pos.X, 0.15, pos.Z)
	end

	-- T-03 Wall Obstruction Fixtures (thin, thick, angled, moving)
	local walls = Instance.new("Folder")
	walls.Name = "WallFixtures"
	walls.Parent = arena

	local thinWall = makePart("ThinWall", Vector3.new(12, 8, 0.5), Color3.fromRGB(145, 135, 120), walls, true, true)
	thinWall.Anchored = true
	thinWall.CFrame = CFrame.new(-22, 4, 6)

	local thickWall = makePart("ThickWall", Vector3.new(12, 8, 6.0), Color3.fromRGB(125, 115, 100), walls, true, true)
	thickWall.Anchored = true
	thickWall.CFrame = CFrame.new(-22, 4, -8)

	local angledWall = makePart("AngledWall", Vector3.new(14, 8, 1.5), Color3.fromRGB(135, 125, 110), walls, true, true)
	angledWall.Anchored = true
	angledWall.CFrame = CFrame.new(22, 4, 4) * CFrame.Angles(0, math.rad(45), 0)

	local movingWall = makePart("MovingWall", Vector3.new(10, 7, 1.5), Color3.fromRGB(165, 125, 95), walls, true, true)
	movingWall.Anchored = true
	movingWall.CFrame = CFrame.new(22, 3.5, -14)
	movingWall:SetAttribute("MoveOrigin", Vector3.new(22, 3.5, -14))

	-- T-03 NPC Targets (Standing + 3 Moving)
	local enemiesFolder = Instance.new("Folder")
	enemiesFolder.Name = "M0_Enemies"
	enemiesFolder.Parent = workspace

	local dummy = RigTemplates.buildTestNpcModel("StandingDummy", Vector3.new(-10, 2.5, 4), Vector3.zero, 0)
	dummy.Parent = enemiesFolder

	local npcA = RigTemplates.buildTestNpcModel("MovingTarget_A", Vector3.new(-14, 2.5, -12), Vector3.new(1, 0, 0), 8)
	npcA.Parent = enemiesFolder

	local npcB = RigTemplates.buildTestNpcModel("MovingTarget_B", Vector3.new(12, 2.5, 12), Vector3.new(0, 0, 1), 10)
	npcB.Parent = enemiesFolder

	local npcC = RigTemplates.buildTestNpcModel("MovingTarget_C", Vector3.new(18, 2.5, -6), Vector3.new(0.7, 0, 0.7), 6)
	npcC.Parent = enemiesFolder

	-- T-06 Primary Encounter Enemy: Sweeper
	local sweeper = RigTemplates.buildSweeperModel(Vector3.new(0, 2.75, -16))
	sweeper.Parent = enemiesFolder

	-- T-04 / T-06 Large Boss Lock-On Target Fixture (placed for streaming & aim-point tests)
	local bossFixture = RigTemplates.buildBossLockOnFixture(Vector3.new(0, 7.0, -56))
	bossFixture.Parent = enemiesFolder

	return arena
end

return RigTemplates
