--!strict
-- Writes the dune heightmap into workspace.Terrain with partial occupancy for smooth slopes.
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Config = require(Shared.Config.WorldConfig)
local DuneMath = require(Shared.World.DuneMath)
local RegionDatabase = require(Shared.Data.RegionDatabase)

local T = Config.Terrain
local CHUNK = 256 -- studs

type Pending = { x: number, z: number, region: RegionDatabase.Region }

local TerrainBuilder = {}

local function writeChunk(x0: number, z0: number, biome: RegionDatabase.Region)
	local surface = (Enum.Material :: any)[biome.surface]
	local bedrock = (Enum.Material :: any)[biome.bedrock]
	local v = T.voxel
	local n = CHUNK / v
	local ny = (T.ceiling - T.floor) / v
	local materials: { { { Enum.Material } } }, occupancy: { { { number } } } = {}, {}
	local heights: { { number } } = {}
	for i = 1, n do
		heights[i] = table.create(n, 0)
		for k = 1, n do
			heights[i][k] = DuneMath.ground(x0 + (i - 0.5) * v, z0 + (k - 0.5) * v)
		end
	end
	for i = 1, n do
		materials[i], occupancy[i] = {}, {}
		for j = 1, ny do
			local bottom = T.floor + (j - 1) * v
			local mat: { Enum.Material }, occ: { number } = {}, {}
			for k = 1, n do
				local fill = DuneMath.occupancy(heights[i][k], bottom)
				mat[k] = if fill <= 0 then Enum.Material.Air elseif bottom < -8 then bedrock else surface
				occ[k] = fill
			end
			materials[i][j], occupancy[i][j] = mat, occ
		end
	end
	local region = Region3.new(Vector3.new(x0, T.floor, z0), Vector3.new(x0 + CHUNK, T.ceiling, z0 + CHUNK))
	workspace.Terrain:WriteVoxels(region, v, materials, occupancy)
end

-- The four chunks around spawn are written before returning; the rest of the five regions follow.
function TerrainBuilder.Build()
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Sandstone, Color3.fromRGB(168, 132, 88))
	for _, region in RegionDatabase.List do
		local c = region.surfaceColor
		terrain:SetMaterialColor((Enum.Material :: any)[region.surface], Color3.fromRGB(c[1], c[2], c[3]))
	end

	local outer: { Pending } = {}
	for _, region in RegionDatabase.List do
		for x = region.minX, region.maxX - CHUNK, CHUNK do
			for z = region.minZ, region.maxZ - CHUNK, CHUNK do
				if x >= -CHUNK and x < CHUNK and z >= -CHUNK and z < CHUNK then
					writeChunk(x, z, region)
				else
					table.insert(outer, { x = x, z = z, region = region })
				end
			end
		end
	end
	-- nearest first, so the regions grow outward from the spawn
	table.sort(outer, function(a: Pending, b: Pending)
		return (a.x + CHUNK / 2) ^ 2 + (a.z + CHUNK / 2) ^ 2 < (b.x + CHUNK / 2) ^ 2 + (b.z + CHUNK / 2) ^ 2
	end)
	task.spawn(function()
		for _, chunk in outer do
			writeChunk(chunk.x, chunk.z, chunk.region)
			task.wait()
		end
	end)

	-- Invisible walls wherever a region side has no neighbour.
	for _, region in RegionDatabase.List do
		local width, depth = region.maxX - region.minX, region.maxZ - region.minZ
		local cx, cz = region.minX + width / 2, region.minZ + depth / 2
		for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			if not RegionDatabase.at(cx + side[1] * width, cz + side[2] * depth) then
				local wall = Instance.new("Part")
				wall.Name = "DesertEdge"
				wall.Anchored = true
				wall.Transparency = 1
				wall.CanQuery = false
				wall.Size = Vector3.new(if side[1] == 0 then width else 4, 200, if side[2] == 0 then depth else 4)
				wall.CFrame = CFrame.new(cx + side[1] * width / 2, 80, cz + side[2] * depth / 2)
				wall.Parent = workspace
			end
		end
	end
end

return TerrainBuilder
