--!strict
-- The Colossus: an 18-stud stone king with Motor6D joints that clients pose procedurally.

local SANDSTONE = Color3.fromRGB(176, 142, 98)
local SLATE = Color3.fromRGB(86, 78, 70)
local BRONZE = Color3.fromRGB(140, 96, 58)
local EYES = Color3.fromRGB(255, 170, 50)

local BossRig = {}

BossRig.HipHeight = 6

local function piece(model: Model, name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(position)
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = model
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local function joint(name: string, parent: BasePart, child: BasePart, pivot: Vector3)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = parent
	motor.Part1 = child
	motor.C0 = parent.CFrame:ToObjectSpace(CFrame.new(pivot))
	motor.C1 = child.CFrame:ToObjectSpace(CFrame.new(pivot))
	motor.Parent = parent
end

-- Built around the origin facing -Z, then pivoted to `home`.
function BossRig.Build(name: string, home: CFrame, health: number): (Model, Humanoid, BasePart)
	local model = Instance.new("Model")
	model.Name = name

	local root = piece(model, "HumanoidRootPart", Vector3.new(6, 6, 4), Vector3.zero, SLATE, Enum.Material.Slate)
	root.Transparency = 1
	root.CanCollide = true
	root.Massless = false

	local pelvis = piece(model, "Pelvis", Vector3.new(6, 2, 3.6), Vector3.new(0, -2, 0), BRONZE, Enum.Material.CorrodedMetal)
	weld(root, pelvis)

	local torso = piece(model, "Torso", Vector3.new(8, 6, 4.4), Vector3.new(0, 2, 0), SANDSTONE, Enum.Material.Sandstone)
	joint("Waist", root, torso, Vector3.new(0, -1, 0))
	local collar = piece(model, "Collar", Vector3.new(8.6, 1.2, 5), Vector3.new(0, 4.6, 0), BRONZE, Enum.Material.CorrodedMetal)
	weld(torso, collar)
	local heart = piece(model, "Heart", Vector3.new(1.6, 1.6, 0.4), Vector3.new(0, 2.4, -2.25), EYES, Enum.Material.Neon)
	weld(torso, heart)

	local head = piece(model, "Head", Vector3.new(3.4, 3.8, 3.4), Vector3.new(0, 7.1, 0), SANDSTONE, Enum.Material.Sandstone)
	joint("Neck", torso, head, Vector3.new(0, 5.2, 0))
	for _, part in {
		piece(model, "Crown", Vector3.new(4.4, 1.4, 4), Vector3.new(0, 9.4, 0), BRONZE, Enum.Material.CorrodedMetal),
		piece(model, "NemesL", Vector3.new(0.8, 4.4, 3), Vector3.new(-2.1, 6.8, 0.3), BRONZE, Enum.Material.CorrodedMetal),
		piece(model, "NemesR", Vector3.new(0.8, 4.4, 3), Vector3.new(2.1, 6.8, 0.3), BRONZE, Enum.Material.CorrodedMetal),
		piece(model, "Beard", Vector3.new(0.9, 2.2, 0.7), Vector3.new(0, 4.9, -1.9), SLATE, Enum.Material.Basalt),
		piece(model, "EyeL", Vector3.new(0.8, 0.3, 0.2), Vector3.new(-0.7, 7.5, -1.75), EYES, Enum.Material.Neon),
		piece(model, "EyeR", Vector3.new(0.8, 0.3, 0.2), Vector3.new(0.7, 7.5, -1.75), EYES, Enum.Material.Neon),
	} do
		weld(head, part)
	end

	for _, side in { { "Right" :: any, 1 :: any }, { "Left" :: any, -1 :: any } } do
		local label, x = (side[1] :: any) :: string, (side[2] :: any) :: number
		local arm = piece(model, label .. "Arm", Vector3.new(2.4, 9, 2.4), Vector3.new(x * 5.4, 0, 0), SANDSTONE, Enum.Material.Sandstone)
		joint(label .. "Shoulder", torso, arm, Vector3.new(x * 5.4, 4, 0))
		local pauldron = piece(model, label .. "Pauldron", Vector3.new(3.4, 2, 3.4), Vector3.new(x * 5.4, 4.2, 0), SLATE, Enum.Material.Basalt)
		weld(arm, pauldron)

		local leg = piece(model, label .. "Leg", Vector3.new(2.6, 6, 3), Vector3.new(x * 1.8, -6, 0), SANDSTONE, Enum.Material.Sandstone)
		joint(label .. "Hip", root, leg, Vector3.new(x * 1.8, -3, 0))

		if label == "Right" then
			local haft = piece(model, "Haft", Vector3.new(0.9, 0.9, 12), Vector3.new(x * 5.4, -4, -5), BRONZE, Enum.Material.CorrodedMetal)
			local maul = piece(model, "MaulHead", Vector3.new(3.6, 4.6, 3.6), Vector3.new(x * 5.4, -4, -11), SLATE, Enum.Material.Basalt)
			local rune = piece(model, "Rune", Vector3.new(3.7, 0.4, 3.7), Vector3.new(x * 5.4, -4, -11), EYES, Enum.Material.Neon)
			for _, part in { haft, maul, rune } do
				part.CanQuery = false -- the weapon is not a hurtbox
			end
			weld(arm, haft)
			weld(arm, maul)
			weld(arm, rune)
		end
	end

	local light = Instance.new("PointLight")
	light.Color = EYES
	light.Range = 18
	light.Parent = heart

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.HipHeight = BossRig.HipHeight
	humanoid.MaxHealth = health
	humanoid.Health = health
	humanoid.AutoRotate = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model
	for _, state in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Jumping, Enum.HumanoidStateType.Climbing } do
		humanoid:SetStateEnabled(state, false)
	end

	model.PrimaryPart = root
	model:PivotTo(home)
	return model, humanoid, root
end

return BossRig
