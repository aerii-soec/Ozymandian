--!strict
-- Which region each player is in (published as the OZ_Region attribute), which regions they have
-- discovered (saved in the profile), the boundary volume Parts and a few landmarks per region.
-- The client only reads attributes, so nothing here depends on a Part having streamed in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Regions = require(Shared.Data.RegionDatabase)
local DuneMath = require(Shared.World.DuneMath)
local SpatialMath = require(Shared.World.SpatialMath)
local Janitor = require(Shared.Util.Janitor)
local Services = script.Parent.Parent
local CombatService = require(Services.CombatService)
local DataService = require(Services.DataService)

local BORDER = 10 -- studs inside a new region before it counts, so a border never flickers

local janitor = Janitor.new()
local volumes: { [string]: BasePart } = {}
local elapsed = 0

local BiomeService = {}

local function persistent(model: Model)
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
end

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function buildVolumes(folder: Folder)
	for _, region in Regions.List do
		if not Release.region(region.id) then continue end
		local width, depth = region.maxX - region.minX, region.maxZ - region.minZ
		local volume = part(folder, region.volumeName, Vector3.new(width, 400, depth),
			CFrame.new(region.minX + width / 2, 100, region.minZ + depth / 2), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
		volume.Transparency = 1
		volume.CanCollide = false
		volume.CanQuery = false
		volume.CanTouch = false
		volume:SetAttribute("OZ_RegionId", region.id)
		volumes[region.id] = volume
	end
end

-- The volume Parts are authoritative: move or resize one and the region follows.
local function contains(regionId: string, x: number, z: number, margin: number): boolean
	local volume = volumes[regionId]
	if not volume then
		return false
	end
	local p, s = volume.Position, volume.Size
	return math.abs(x - p.X) <= s.X / 2 - margin and math.abs(z - p.Z) <= s.Z / 2 - margin
end

function BiomeService.regionAt(x: number, z: number, previous: string?): string
	for _, region in Regions.List do
		if Release.region(region.id) and region.id ~= previous and contains(region.id, x, z, if previous then BORDER else 0) then
			return region.id
		end
	end
	return if previous and Release.region(previous) then previous else Regions.Default
end

-- A handful of silhouettes so each region reads from a distance.
local function landmarks(folder: Folder)
	for index, region in Regions.List do
		if not Release.region(region.id) or region.id == Regions.Default then
			continue
		end
		local random = SpatialMath.random(index * 911)
		local c = region.surfaceColor
		local stone = Color3.fromRGB(c[1], c[2], c[3])
		for i = 1, 14 do
			local x = region.minX + 90 + random() * (region.maxX - region.minX - 180)
			local z = region.minZ + 90 + random() * (region.maxZ - region.minZ - 180)
			local sideRegion = region.maxX <= -512 or region.minX >= 512
			if (sideRegion and math.abs(z) < 40) or (not sideRegion and math.abs(x) < 40) then
				continue -- keep the road from spawn to each monolith open
			end
			local y = DuneMath.height(x, z)
			local height = 18 + random() * 34
			local model = Instance.new("Model")
			model.Name = `Landmark_{region.id}_{i}`
			local turn = CFrame.Angles(0, random() * math.pi, 0)
			local base = CFrame.new(x, y, z) * turn
			if region.id == "Region2_Gardens" then
				part(model, "Column", Vector3.new(5, height, 5), base * CFrame.new(0, height / 2 - 4, 0) * CFrame.Angles(0, 0, random() * 0.2 - 0.1), stone, Enum.Material.Cobblestone)
				local bloom = part(model, "Bloom", Vector3.new(11, 11, 11), base * CFrame.new(0, height - 2, 0), Color3.fromRGB(70, 230, 180), Enum.Material.Neon)
				bloom.Shape = Enum.PartType.Ball
				bloom.Transparency = 0.45
				bloom.CanCollide = false
			elseif region.id == "Region3_Forges" then
				part(model, "Chimney", Vector3.new(11, height * 1.3, 11), base * CFrame.new(0, height * 0.65 - 4, 0), Color3.fromRGB(190, 182, 170), Enum.Material.Limestone)
				part(model, "Mouth", Vector3.new(8, 1, 8), base * CFrame.new(0, height * 1.3 - 3.4, 0), Color3.fromRGB(255, 104, 24), Enum.Material.Neon)
				part(model, "Furnace", Vector3.new(6, 5, 1), base * CFrame.new(0, 3, -5.6), Color3.fromRGB(255, 130, 30), Enum.Material.Neon)
			elseif region.id == "Region4_Orrery" then
				local brass = Color3.fromRGB(184, 146, 74)
				part(model, "Pillar", Vector3.new(3, height, 3), base * CFrame.new(0, height / 2 - 3, 0), brass, Enum.Material.Metal)
				local ring = part(model, "Ring", Vector3.new(1.2, 22, 22), base * CFrame.new(0, height + 6, 0) * CFrame.Angles(random(), 0, random()), brass, Enum.Material.Metal)
				ring.Shape = Enum.PartType.Cylinder
				ring.Transparency = 0.25
				local globe = part(model, "Globe", Vector3.new(6, 6, 6), base * CFrame.new(0, height + 6, 0), Color3.fromRGB(130, 140, 255), Enum.Material.Neon)
				globe.Shape = Enum.PartType.Ball
			else
				local black = Color3.fromRGB(22, 20, 18)
				part(model, "Obelisk", Vector3.new(7, height * 1.5, 7), base * CFrame.new(0, height * 0.75 - 4, 0), black, Enum.Material.Basalt)
				part(model, "Capstone", Vector3.new(5, 6, 5), base * CFrame.new(0, height * 1.5 - 1, 0) * CFrame.Angles(0, math.pi / 4, 0), Color3.fromRGB(232, 184, 60), Enum.Material.Metal)
			end
			model.Parent = folder
		end
	end
end

local function discover(player: Player, regionId: string)
	local data = DataService.peek(player)
	local key = "Region:" .. regionId
	if data and not data.DiscoveredLocations[key] then
		DataService.update(player, function(draft)
			draft.DiscoveredLocations[key] = true
			return true
		end)
	end
end

local function track()
	for _, c in CombatService.alivePlayers() do
		local player = c.player
		if not player then
			continue
		end
		local previous = player:GetAttribute("OZ_Region")
		local position = c.root.Position
		local current = BiomeService.regionAt(position.X, position.Z, if type(previous) == "string" then previous else nil)
		if current ~= previous then
			player:SetAttribute("OZ_Region", current)
		end
		discover(player, current)
	end
end

function BiomeService.Start()
	local boundary = janitor:Add(Instance.new("Model"))
	boundary.Name = "OzRegionVolumes"
	persistent(boundary)
	local folder = Instance.new("Folder")
	folder.Name = "Volumes"
	folder.Parent = boundary
	buildVolumes(folder)
	boundary.Parent = workspace

	local scenery = janitor:Add(Instance.new("Folder"))
	scenery.Name = "OzLandmarks"
	scenery.Parent = workspace
	landmarks(scenery)

	janitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= 0.2 then
			elapsed = 0
			track()
		end
	end))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		player:SetAttribute("OZ_Region", nil)
	end))
end

function BiomeService.Destroy()
	janitor:Cleanup()
	table.clear(volumes)
end

return BiomeService
