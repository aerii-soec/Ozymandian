--!strict
-- Writes the dune heightmap into workspace.Terrain with partial occupancy for smooth slopes.
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Config = require(Shared.Config.WorldConfig)
local DuneMath = require(Shared.World.DuneMath)
local RegionDatabase = require(Shared.Data.RegionDatabase)

local T = Config.Terrain
local CHUNK = 256 -- studs


local TerrainBuilder = {}

local function writeChunk(x0: number, z0: number, biome: RegionDatabase.Region)
	local surface: {{Enum.Material}} = {}
	local bedrock = (Enum.Material :: any)[biome.bedrock]
	local v = T.voxel
	local n = CHUNK / v
	local ny = (T.ceiling - T.floor) / v
	local materials: { { { Enum.Material } } }, occupancy: { { { number } } } = {}, {}
	local heights: { { number } } = {}
	for i = 1, n do
		heights[i] = table.create(n, 0)
		surface[i] = {}
		for k = 1, n do
			heights[i][k],surface[i][k] = DuneMath.surface(x0 + (i - 0.5) * v, z0 + (k - 0.5) * v)
		end
	end
	for i = 1, n do
		materials[i], occupancy[i] = {}, {}
		for j = 1, ny do
			local bottom = T.floor + (j - 1) * v
			local mat: { Enum.Material }, occ: { number } = {}, {}
			for k = 1, n do
				local fill = DuneMath.occupancy(heights[i][k], bottom)
				mat[k] = if fill <= 0 then Enum.Material.Air elseif bottom < -12 then bedrock else surface[i][k]
				occ[k] = fill
			end
			materials[i][j], occupancy[i][j] = mat, occ
		end
	end
	local region = Region3.new(Vector3.new(x0, T.floor, z0), Vector3.new(x0 + CHUNK, T.ceiling, z0 + CHUNK))
	workspace.Terrain:WriteVoxels(region, v, materials, occupancy)
end

-- All Region 1 floor rays must see the finished terrain before interaction registration.
function TerrainBuilder.Build()
	local terrain=workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Sandstone,Color3.fromRGB(159,100,71))
	terrain:SetMaterialColor(Enum.Material.Sand,Color3.fromRGB(213,161,104))
	terrain:SetMaterialColor(Enum.Material.Limestone,Color3.fromRGB(241,204,146))
	terrain:SetMaterialColor(Enum.Material.Slate,Color3.fromRGB(83,84,94))
	terrain:SetMaterialColor(Enum.Material.Salt,Color3.fromRGB(221,203,171))
	local region=assert(RegionDatabase.get(RegionDatabase.Default))
	for x=region.minX,region.maxX-CHUNK,CHUNK do
		for z=region.minZ,region.maxZ-CHUNK,CHUNK do
			writeChunk(x,z,region)
		end
	end
end

return TerrainBuilder
