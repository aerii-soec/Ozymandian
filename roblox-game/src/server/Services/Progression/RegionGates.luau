--!strict
-- The physical side of region gating: a wall of standing sand along each locked border of the
-- Wastes, with a sealed stone gate where the road crosses. West is the Inner Empire Canal.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Janitor = require(Shared.Util.Janitor)

local SIDES = {
	{ region = "Region2_Gardens", x = -512, z = 0, alongX = false, name = "THE INNER EMPIRE CANAL" },
	{ region = "Region3_Forges", x = 512, z = 0, alongX = false, name = "THE KILN ROAD" },
	{ region = "Region4_Orrery", x = 0, z = 512, alongX = true, name = "THE SCRIBES' STAIR" },
	{ region = "Region5_Necropolis", x = 0, z = -512, alongX = true, name = "THE ECLIPSE CAUSEWAY" },
}

local HEIGHT = 120
local GATE = 30

local seals: { [string]: { Instance } } = {}

local RegionGates = {}

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

function RegionGates.build(janitor: Janitor.Janitor)
	local folder = janitor:Add(Instance.new("Folder"))
	folder.Name = "OzRegionGates"
	folder.Parent = workspace
	for _, side in SIDES do
		local turn = if side.alongX then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
		local origin = CFrame.new(side.x, 0, side.z) * turn -- local +Z runs along the border
		local stone = Color3.fromRGB(150, 122, 86)
		for _, sign in { -1, 1 } do
			part(folder, "Pylon", Vector3.new(10, 44, 10), origin * CFrame.new(0, 22, sign * (GATE / 2 + 5)), stone, Enum.Material.Sandstone)
			part(folder, "PylonCap", Vector3.new(12, 3, 12), origin * CFrame.new(0, 45, sign * (GATE / 2 + 5)), Color3.fromRGB(196, 152, 78), Enum.Material.Metal)
		end
		part(folder, "Lintel", Vector3.new(8, 7, GATE + 20), origin * CFrame.new(0, 42, 0), stone, Enum.Material.Sandstone)
		local list: { Instance } = {}
		local length = (1024 - GATE - 20) / 2
		for _, sign in { -1, 1 } do
			local veil = part(folder, "SandVeil", Vector3.new(2, HEIGHT, length),
				origin * CFrame.new(0, HEIGHT / 2 - 10, sign * (GATE / 2 + 10 + length / 2)), Color3.fromRGB(214, 184, 130), Enum.Material.ForceField)
			veil.Transparency = 0.35
			table.insert(list, veil)
		end
		local door = part(folder, "SealedDoor", Vector3.new(4, 39, GATE), origin * CFrame.new(0, 19, 0), Color3.fromRGB(116, 92, 66), Enum.Material.Slate)
		table.insert(list, door)
		table.insert(list, part(folder, "Sigil", Vector3.new(4.4, 9, 9), origin * CFrame.new(0, 22, 0), Color3.fromRGB(90, 210, 200), Enum.Material.Neon))
		for _, seal in { list[1], list[2], list[3] } do
			(seal :: BasePart).CanQuery = true
			CollectionService:AddTag(seal, "OZ_Wall") -- the no-clip check watches these
		end
		seals[side.region] = list
	end
	janitor:Add(function()
		table.clear(seals)
	end)
end

-- Seals sink out of the world when their region opens and return if it closes.
function RegionGates.update(isOpen: (regionId: string) -> boolean)
	local folder = workspace:FindFirstChild("OzRegionGates")
	if not folder then
		return
	end
	for region, list in seals do
		local parent: Instance? = if Release.region(region) and isOpen(region) then nil else folder
		for _, seal in list do
			if seal.Parent ~= parent then
				seal.Parent = parent
			end
		end
	end
end

return RegionGates
