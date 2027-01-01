--!strict
-- Code-built voxel creatures. A bone is a list of solids described in studs (rig space, -Z forward);
-- the solids are filled with cubes, hollowed, greedy-merged and welded to one anchored pivot per
-- bone, so posing a colossus costs a handful of CFrame writes. Later solids paint over earlier ones.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VoxelMesher = require(ReplicatedStorage.Ozymandian.Shared.World.VoxelMesher)

export type Solid = {
	shape: "Box" | "Ellipsoid" | "Capsule",
	a: Vector3, -- centre (Box, Ellipsoid) or start (Capsule)
	b: Vector3, -- size (Box, Ellipsoid) or end (Capsule)
	r: number, -- Capsule radius at `a`
	r2: number, -- Capsule radius at `b`
	color: Color3,
}

-- Exact parts for details thinner than a cube: eyes, runes, teeth, blade edges.
export type Detail = { size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType? }

export type BoneSpec = { name: string, pivot: Vector3, solids: { Solid }, details: { Detail } }

export type Bone = { part: BasePart, pivot: Vector3 }

export type Rig = {
	model: Model,
	root: BasePart,
	rootOffset: Vector3,
	bones: { [string]: Bone },
	cubes: { BasePart },
}

local VoxelRig = {}

function VoxelRig.box(center: Vector3, size: Vector3, color: Color3): Solid
	return { shape = "Box", a = center, b = size, r = 0, r2 = 0, color = color }
end

function VoxelRig.ball(center: Vector3, size: Vector3, color: Color3): Solid
	return { shape = "Ellipsoid", a = center, b = size, r = 0, r2 = 0, color = color }
end

function VoxelRig.limb(from: Vector3, to: Vector3, r: number, r2: number, color: Color3): Solid
	return { shape = "Capsule", a = from, b = to, r = r, r2 = r2, color = color }
end

function VoxelRig.detail(size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Detail
	return { size = size, cframe = cframe, color = color, material = material or Enum.Material.Neon }
end

-- A strip between two rig-space points. Width runs across the strip, depth along its normal.
-- A wedge tapers toward the second point (local -Z).
function VoxelRig.strip(a: Vector3, b: Vector3, width: number, depth: number, color: Color3,
	material: Enum.Material, tapered: boolean?): Detail
	local back = (a - b).Unit
	local axis = if math.abs(back.Y) > 0.98 then Vector3.zAxis else Vector3.yAxis
	local right = axis:Cross(back).Unit
	local frame = CFrame.fromMatrix((a + b) / 2, right, back:Cross(right), back)
	local piece = VoxelRig.detail(Vector3.new(width, depth, (b - a).Magnitude), frame, color, material)
	if tapered then
		piece.shape = Enum.PartType.Wedge
	end
	return piece
end

local function bounds(solid: Solid): (Vector3, Vector3)
	local a, b = solid.a, solid.b
	if solid.shape == "Capsule" then
		local r = math.max(solid.r, solid.r2)
		local reach = Vector3.new(r, r, r)
		return a:Min(b) - reach, a:Max(b) + reach
	end
	return a - b / 2, a + b / 2
end

local function contains(solid: Solid, x: number, y: number, z: number): boolean
	local a, b = solid.a, solid.b
	if solid.shape == "Box" then
		return math.abs(x - a.X) <= b.X / 2 and math.abs(y - a.Y) <= b.Y / 2 and math.abs(z - a.Z) <= b.Z / 2
	elseif solid.shape == "Ellipsoid" then
		return ((x - a.X) / (b.X / 2)) ^ 2 + ((y - a.Y) / (b.Y / 2)) ^ 2 + ((z - a.Z) / (b.Z / 2)) ^ 2 <= 1
	end
	local dx, dy, dz = b.X - a.X, b.Y - a.Y, b.Z - a.Z
	local length = dx * dx + dy * dy + dz * dz
	local t = if length > 0 then math.clamp(((x - a.X) * dx + (y - a.Y) * dy + (z - a.Z) * dz) / length, 0, 1) else 0
	local r = solid.r + (solid.r2 - solid.r) * t
	return (x - a.X - dx * t) ^ 2 + (y - a.Y - dy * t) ^ 2 + (z - a.Z - dz * t) ^ 2 <= r * r
end

local SHADES = { 0, -0.09, 0.07 }

local function shade(color: Color3, amount: number): Color3
	if amount >= 0 then
		return color:Lerp(Color3.new(1, 1, 1), amount)
	end
	return color:Lerp(Color3.new(0, 0, 0), -amount)
end

local function block(size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.Massless = true
	part.Size = size
	part.Color = color
	part.Material = material
	return part
end

local function attach(bone: Bone, part: BasePart, offset: CFrame, home: CFrame, parent: Instance)
	part.CFrame = home * CFrame.new(bone.pivot) * offset
	local weld = Instance.new("Weld")
	weld.Part0 = bone.part
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = parent
end

local function fill(spec: BoneSpec, cube: number, bone: Bone, home: CFrame, parent: Instance, cubes: { BasePart })
	if #spec.solids == 0 then
		return
	end
	local low: Vector3, high: Vector3 = bounds(spec.solids[1])
	for _, solid in spec.solids do
		local from, to = bounds(solid)
		low, high = low:Min(from) :: Vector3, high:Max(to) :: Vector3
	end
	local minX, minY, minZ = low.X, low.Y, low.Z
	local span = high - low
	local nx, ny, nz = math.ceil(span.X / cube), math.ceil(span.Y / cube), math.ceil(span.Z / cube)
	local palette: { Color3 } = {}
	local grid: { [number]: number } = {}
	for z = 0, nz - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				local px, py, pz = minX + (x + 0.5) * cube, minY + (y + 0.5) * cube, minZ + (z + 0.5) * cube
				for i = #spec.solids, 1, -1 do
					local solid = spec.solids[i]
					if contains(solid, px, py, pz) then
						-- weathered patches, three cubes wide, deterministic
						local patch = (math.floor(x / 3) * 7 + math.floor(y / 2) * 13 + math.floor(z / 3) * 5) % #SHADES
						local color = shade(solid.color, SHADES[patch + 1])
						local key = table.find(palette, color)
						if not key then
							table.insert(palette, color)
							key = #palette
						end
						grid[x + nx * (y + ny * z)] = key
						break
					end
				end
			end
		end
	end
	local function at(x: number, y: number, z: number): number?
		if x < 0 or y < 0 or z < 0 or x >= nx or y >= ny or z >= nz then
			return nil
		end
		return grid[x + nx * (y + ny * z)]
	end
	local boxes = VoxelMesher.mesh(nx, ny, nz, function(x, y, z)
		local key = at(x, y, z)
		if key and at(x - 1, y, z) and at(x + 1, y, z) and at(x, y - 1, z) and at(x, y + 1, z) and at(x, y, z - 1) and at(x, y, z + 1) then
			return nil -- never seen
		end
		return key
	end)
	for _, b in boxes do
		local size = Vector3.new(b.w, b.h, b.d) * cube
		local centre = Vector3.new(minX, minY, minZ) + Vector3.new(b.x, b.y, b.z) * cube + size / 2
		local part = block(size, palette[b.key], Enum.Material.Sandstone)
		part.Name = "Voxel"
		attach(bone, part, CFrame.new(centre - spec.pivot), home, parent)
		table.insert(cubes, part)
	end
end

-- `home` is the rig origin on the ground; `rootOffset` is where blades and lock-on aim.
function VoxelRig.build(name: string, home: CFrame, cube: number, rootOffset: Vector3, specs: { BoneSpec }, health: number): Rig
	local model = Instance.new("Model")
	model.Name = name

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Anchored = true
	root.CanCollide = false
	root.Transparency = 1
	root.Size = Vector3.new(6, 6, 6)
	root.CFrame = home * CFrame.new(rootOffset)
	root.Parent = model

	local rig: Rig = { model = model, root = root, rootOffset = rootOffset, bones = {}, cubes = {} }
	for _, spec in specs do
		local pivot = Instance.new("Part")
		pivot.Name = "Bone_" .. spec.name -- never "Head" or "Torso": Humanoids claim those
		pivot.Anchored = true
		pivot.CanCollide = false
		pivot.CanQuery = false
		pivot.Transparency = 1
		pivot.Size = Vector3.one
		pivot.CFrame = home * CFrame.new(spec.pivot)
		pivot.Parent = model
		local bone: Bone = { part = pivot, pivot = spec.pivot }
		rig.bones[spec.name] = bone
		fill(spec, cube, bone, home, model, rig.cubes)
		for _, detail in spec.details do
			local part = block(detail.size, detail.color, detail.material)
			part.Name = "Detail"
			part.CanQuery = false -- decorative trim cannot extend combat reach
			if detail.shape then
				part.Shape = detail.shape
			end
			attach(bone, part, CFrame.new(-spec.pivot) * detail.cframe, home, model)
			table.insert(rig.cubes, part)
		end
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.MaxHealth = health
	humanoid.Health = health
	humanoid.Parent = model

	model.PrimaryPart = root
	return rig
end

-- `frame` is the rig origin this instant; `poses` rotate or shift bones about their pivots.
function VoxelRig.pose(rig: Rig, frame: CFrame, poses: { [string]: CFrame })
	rig.root.CFrame = frame * CFrame.new(rig.rootOffset)
	for name, bone in rig.bones do
		local pose = poses[name]
		local base = frame * CFrame.new(bone.pivot)
		bone.part.CFrame = if pose then base * pose else base
	end
end

return VoxelRig
