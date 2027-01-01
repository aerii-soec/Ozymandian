--!strict
-- Writes the dune heightmap into workspace.Terrain with partial occupancy for smooth slopes.
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Config = require(Shared.Config.WorldConfig)
local DuneMath = require(Shared.World.DuneMath)

local T = Config.Terrain
local CHUNK = 256 -- studs

local TerrainBuilder = {}

local function writeChunk(x0: number, z0: number)
	local v = T.voxel
	local n = CHUNK / v
	local ny = (T.ceiling - T.floor) / v
	local materials: { { { Enum.Material } } }, occupancy: { { { number } } } = {}, {}
	local heights: { { number } } = {}
	for i = 1, n do
		heights[i] = table.create(n, 0)
		for k = 1, n do
			heights[i][k] = DuneMath.height(x0 + (i - 0.5) * v, z0 + (k - 0.5) * v)
		end
	end
	for i = 1, n do
		materials[i], occupancy[i] = {}, {}
		for j = 1, ny do
			local bottom = T.floor + (j - 1) * v
			local mat: { Enum.Material }, occ: { number } = {}, {}
			for k = 1, n do
				local fill = math.clamp((heights[i][k] - bottom) / v, 0, 1)
				mat[k] = if fill <= 0 then Enum.Material.Air elseif bottom < -8 then Enum.Material.Sandstone else Enum.Material.Sand
				occ[k] = fill
			end
			materials[i][j], occupancy[i][j] = mat, occ
		end
	end
	local region = Region3.new(Vector3.new(x0, T.floor, z0), Vector3.new(x0 + CHUNK, T.ceiling, z0 + CHUNK))
	workspace.Terrain:WriteVoxels(region, v, materials, occupancy)
end

-- The four chunks around spawn are written before returning; the rest stream in afterwards.
function TerrainBuilder.Build()
	local terrain = workspace.Terrain
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(206, 170, 112))
	terrain:SetMaterialColor(Enum.Material.Sandstone, Color3.fromRGB(168, 132, 88))

	local outer: { { number } } = {}
	for x = -T.half, T.half - CHUNK, CHUNK do
		for z = -T.half, T.half - CHUNK, CHUNK do
			if x >= -CHUNK and x < CHUNK and z >= -CHUNK and z < CHUNK then
				writeChunk(x, z)
			else
				table.insert(outer, { x, z })
			end
		end
	end
	task.spawn(function()
		for _, chunk in outer do
			writeChunk(chunk[1], chunk[2])
			task.wait()
		end
	end)

	-- Invisible walls at the edge of the world.
	for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local wall = Instance.new("Part")
		wall.Name = "DesertEdge"
		wall.Anchored = true
		wall.Transparency = 1
		wall.CanQuery = false
		wall.Size = Vector3.new(if side[1] == 0 then T.half * 2 else 4, 200, if side[2] == 0 then T.half * 2 else 4)
		wall.CFrame = CFrame.new(side[1] * T.half, 80, side[2] * T.half)
		wall.Parent = workspace
	end
end

return TerrainBuilder
