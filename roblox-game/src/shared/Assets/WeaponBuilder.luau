--!strict
-- Builds weapons, shields and training dummies from native instances (carried over from the FIX place).

local Builder = {}

local function part(props: { [string]: any }, class: string?): BasePart
	local p = Instance.new(class or "Part") :: any
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		p[key] = value
	end
	return p
end

local function weld(root: BasePart, p: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
end

local function attach(parent: BasePart, name: string, position: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = position
	a.Parent = parent
	return a
end

local BRONZE = Color3.fromRGB(176, 132, 72)
local LEATHER = Color3.fromRGB(70, 45, 30)
local GLOW = Color3.fromRGB(255, 196, 90)

-- Blade proportions per weapon class: length, width, thickness, blade colour.
local CLASSES: { [string]: { length: number, width: number, depth: number, color: Color3 } } = {
	Staff = {length=3.7,width=0.18,depth=0.18,color=LEATHER},
	Bow = {length=1.9,width=0.15,depth=0.16,color=LEATHER},
	Mace = {length=2.1,width=0.22,depth=0.22,color=LEATHER},
	Catalyst = {length=1.2,width=0.24,depth=0.24,color=BRONZE},
	Blade = { length = 3.4, width = 0.42, depth = 0.12, color = Color3.fromRGB(205, 205, 210) },
	Dagger = { length = 1.8, width = 0.34, depth = 0.1, color = Color3.fromRGB(214, 186, 128) },
	Spear = { length = 4.4, width = 0.22, depth = 0.22, color = Color3.fromRGB(150, 112, 70) },
	Great = { length = 4.8, width = 0.85, depth = 0.26, color = Color3.fromRGB(148, 132, 108) },
}

-- The blade runs along +Y from the grip; the shape follows the weapon class.
function Builder.buildSword(character: Model, class: string?): Model?
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then return nil end
	local isR6 = hand.Name == "Right Arm"
	local grip = hand.CFrame * CFrame.new(0, if isR6 then -1 else -0.1, 0) * CFrame.Angles(math.rad(-90), 0, 0)

	local model = Instance.new("Model")
	model.Name = "OzWeapon"

	local function add(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, class: string?): BasePart
		local p = part({ Name = name, Size = size, CFrame = grip * offset, Color = color, Material = material }, class)
		weld(hand :: BasePart, p)
		p.Parent = model
		return p
	end

	add("Grip", Vector3.new(0.22, 1.1, 0.22), CFrame.new(0, 0, 0), LEATHER, Enum.Material.Fabric)
	add("Pommel", Vector3.new(0.36, 0.36, 0.36), CFrame.new(0, -0.7, 0) * CFrame.Angles(0, 0, math.rad(45)), BRONZE, Enum.Material.Metal)
	add("Guard", Vector3.new(0.3, 0.22, 1.3), CFrame.new(0, 0.62, 0), BRONZE, Enum.Material.Metal)
	local shape = CLASSES[class or "Blade"] or CLASSES.Blade
	local length, width, depth = shape.length, shape.width, shape.depth
	local centre = 0.73 + length / 2
	local blade = add("Blade", Vector3.new(depth, length, width), CFrame.new(0, centre, 0), shape.color, Enum.Material.Metal)
	local endY = centre + length / 2
	if class == "Bow" then
		blade.Transparency = 1
		for _, sign in {-1,1} do
			add("Limb",Vector3.new(0.18,2.1,0.18),CFrame.new(0,sign*1.37,0.28)*CFrame.Angles(sign*0.27,0,0),LEATHER,Enum.Material.Wood)
			add("Nock",Vector3.new(0.12,0.86,0.12),CFrame.new(0,sign*2.70,0.84)*CFrame.Angles(sign*0.78,0,0),BRONZE,Enum.Material.Metal)
		end
		add("String",Vector3.new(0.03,6,0.03),CFrame.new(0,0,1.14),GLOW,Enum.Material.Fabric)
	elseif class == "Mace" or class == "Staff" or class == "Catalyst" then
		local tint = if class == "Staff" then Color3.fromRGB(114,217,255) else GLOW
		add("Core",Vector3.one*0.58,CFrame.new(0,endY,0)*CFrame.Angles(0.75,0,0.75),tint,Enum.Material.Neon)
		for i = 1, 6 do
			local angle = CFrame.Angles(0,i*math.pi/3,0)
			add("Fin",Vector3.new(0.12,if class=="Staff" then 1.45 else 0.92,0.24),
				CFrame.new(0,endY,0)*angle*CFrame.new(0,0,0.42)*CFrame.Angles(if class=="Mace" then 0 else 0.28,0,0),BRONZE,Enum.Material.Metal)
		end
		if class == "Staff" then
			add("Heel",Vector3.new(0.18,2,0.18),CFrame.new(0,-1.6,0),LEATHER,Enum.Material.Wood)
		end
	else
		add("Fuller", Vector3.new(depth + 0.03, length * 0.88, 0.08), CFrame.new(0, centre - length * 0.05, 0), GLOW, Enum.Material.Neon)
		-- Two wedges form the pointed tip.
		local tipY = centre + length / 2 + 0.27
		add("TipA", Vector3.new(depth, 0.55, width / 2), CFrame.new(0, tipY, -width / 4), shape.color, Enum.Material.Metal, "WedgePart")
		add("TipB", Vector3.new(depth, 0.55, width / 2), CFrame.new(0, tipY, width / 4) * CFrame.Angles(0, math.pi, 0), shape.color, Enum.Material.Metal, "WedgePart")
	
	end
	-- Raycast damage points along the blade (blade-local space).
	for i = 1, 6 do
		attach(blade, "DmgPoint" .. i, Vector3.new(0, -length / 2 + 0.1 + (i - 1) * (length + 0.1) / 5, 0))
	end
	local base = attach(blade, "TrailBase", Vector3.new(0, -length * 0.35, 0))
	local tip = attach(blade, "TrailTip", Vector3.new(0, length * 0.65, 0))

	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = base
	trail.Attachment1 = tip
	trail.Lifetime = 0.18
	trail.LightEmission = 1
	trail.Color = ColorSequence.new(GLOW, Color3.fromRGB(255, 255, 255))
	trail.Transparency = NumberSequence.new(0.25, 1)
	trail.Enabled = false
	trail.Parent = blade

	local beam = Instance.new("Beam")
	beam.Name = "EdgeGlow"
	beam.Attachment0 = base
	beam.Attachment1 = tip
	beam.Width0 = 0.5
	beam.Width1 = 0.15
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Color = ColorSequence.new(GLOW)
	beam.Transparency = NumberSequence.new(0.8)
	beam.Enabled = class ~= "Bow"
	beam.Parent = blade

	model.Parent = character
	return model
end

-- Round shield on the outer side of the left forearm.
function Builder.buildShield(character: Model): Model?
	local arm = (character:FindFirstChild("LeftLowerArm") or character:FindFirstChild("Left Arm")) :: BasePart?
	if not arm then return nil end
	local isR6 = arm.Name == "Left Arm"
	local mount = arm.CFrame * CFrame.new(-(arm.Size.X / 2 + 0.16), if isR6 then -0.4 else 0, 0)

	local model = Instance.new("Model")
	model.Name = "OzShield"
	local function disc(name: string, thickness: number, diameter: number, x: number, color: Color3, material: Enum.Material)
		local p = part({
			Name = name, Shape = Enum.PartType.Cylinder, Size = Vector3.new(thickness, diameter, diameter),
			CFrame = mount * CFrame.new(x, 0, 0), Color = color, Material = material,
		})
		weld(arm :: BasePart, p)
		p.Parent = model
	end
	disc("Face", 0.2, 2.5, 0, LEATHER, Enum.Material.Wood)
	disc("Rim", 0.1, 2.75, 0.03, BRONZE, Enum.Material.Metal)
	disc("Boss", 0.25, 0.8, -0.15, BRONZE, Enum.Material.Metal)
	disc("Sigil", 0.06, 0.35, -0.3, GLOW, Enum.Material.Neon)
	model.Parent = character
	return model
end

function Builder.equip(character: Model, withShield: boolean)
	local old = character:FindFirstChild("OzWeapon")
	if old then old:Destroy() end
	Builder.buildSword(character)
	if withShield then Builder.buildShield(character) end
end

-- Primitive training dummy with an anchored root.
function Builder.buildDummy(name: string, cframe: CFrame, color: Color3): Model
	local model = Instance.new("Model")
	model.Name = name
	local root = part({ Name = "HumanoidRootPart", Size = Vector3.new(2, 2, 1), Transparency = 1, Anchored = true, CFrame = cframe })
	root.Parent = model
	-- A single cosmetic pivot above the post lets the torso, head and eyes
	-- follow a telegraph or recoil together. Server volumes stay at rest.
	local torso: BasePart? = nil
	local function limb(limbName: string, size: Vector3, offset: Vector3, c: Color3, shape: Enum.PartType?)
		local p = part({ Name = limbName, Size = size, CFrame = cframe * CFrame.new(offset), Color = c,
			Material = Enum.Material.Sandstone, CanQuery = true, Shape = shape or Enum.PartType.Block })
		if limbName == "Torso" then
			torso = p
			local hinge = Instance.new("Motor6D")
			hinge.Name = "OzRecoil"
			hinge.Part0, hinge.Part1 = root, p
			hinge.C0, hinge.C1 = CFrame.new(0, -1, 0), CFrame.new(0, -1, 0)
			hinge.Parent = root
		else
			weld(if limbName == "Post" then root else (torso or root), p)
		end
		p.Parent = model
	end
	limb("Torso", Vector3.new(2, 2.2, 1.1), Vector3.new(0, 0, 0), color)
	limb("Head", Vector3.new(1.3, 1.3, 1.3), Vector3.new(0, 1.8, 0), color, Enum.PartType.Ball)
	limb("Post", Vector3.new(0.6, 2, 0.6), Vector3.new(0, -2, 0), LEATHER)
	limb("Eyes", Vector3.new(0.7, 0.15, 0.1), Vector3.new(0, 1.9, -0.65), GLOW)
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = 300
	humanoid.Health = 300
	humanoid.DisplayName = name
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

-- Size armour against actual avatar parts. No attachments are generated for talismans.
function Builder.dress(character: Model, worn: {[string]: string}, tint: Color3)
	local id = worn.Chest or ""
	local key = table.concat({id, worn.Helm or "", worn.Gauntlets or "", worn.Greaves or "", tostring(tint)}, "|")
	local old = character:FindFirstChild("OzAttire")
	if old and old:GetAttribute("Kit") == key then return end
	if old then old:Destroy() end
	local kit = Instance.new("Model")
	kit.Name = "OzAttire"
	kit:SetAttribute("Kit", key)
	local metal = id == "body_legion" or id:find("plate") ~= nil or id == "legion_mail"
	local fabric = if id == "body_scholar" then Color3.fromRGB(41,55,85) elseif id == "body_sanctum" then Color3.fromRGB(223,202,156)
		elseif metal then Color3.fromRGB(87,77,64) else LEATHER
	local function fit(name: string, r6: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material)
		local limb = character:FindFirstChild(name) or character:FindFirstChild(r6)
		if not limb or not limb:IsA("BasePart") then return end
		local p = part({Name=name, Size=limb.Size * size + Vector3.one*0.06, CFrame=limb.CFrame*offset, Color=color, Material=material})
		weld(limb,p)
		p.Parent = kit
	end
	if id ~= "" then
		fit("UpperTorso","Torso",Vector3.new(1,0.94,1),CFrame.identity,fabric,if metal then Enum.Material.Metal else Enum.Material.Fabric)
		fit("UpperTorso","Torso",Vector3.new(1.08,0.18,1.11),CFrame.new(0,0.25,0),tint,Enum.Material.Fabric)
		fit("LowerTorso","Torso",Vector3.new(1.06,0.26,1.1),CFrame.new(0,-0.16,0),BRONZE,Enum.Material.Metal)
	end
	for _, side in {"Left","Right"} do
		if id ~= "" then
			fit(side.."UpperArm",side.." Arm",Vector3.new(1.15,0.4,1.12),CFrame.new(0,0.32,0),if metal then BRONZE else tint,if metal then Enum.Material.Metal else Enum.Material.Fabric)
			if id == "body_scholar" or id == "body_sanctum" then
				fit(side.."UpperLeg",side.." Leg",Vector3.new(1.01,1,1.09),CFrame.identity,fabric,Enum.Material.Fabric)
			end
		end
		if worn.Gauntlets then fit(side.."LowerArm",side.." Arm",Vector3.new(1.05,0.72,1.05),CFrame.identity,BRONZE,Enum.Material.Metal) end
		if worn.Greaves then fit(side.."LowerLeg",side.." Leg",Vector3.new(1.05,0.85,1.05),CFrame.identity,BRONZE,Enum.Material.Metal) end
	end
	if worn.Helm then fit("Head","Head",Vector3.new(1,0.42,1.1),CFrame.new(0,0.43,0),BRONZE,Enum.Material.Metal) end
	kit.Parent = character
end

return Builder
