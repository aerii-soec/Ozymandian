--!strict
-- Greedy voxel meshing: merges equal neighbouring voxels into as few boxes as possible.

export type Box = { x: number, y: number, z: number, w: number, h: number, d: number, key: number }

local VoxelMesher = {}

-- `sample` receives 0-based cell indices and returns a colour key, or nil for empty.
function VoxelMesher.mesh(nx: number, ny: number, nz: number, sample: (number, number, number) -> number?): { Box }
	local grid: { [number]: number } = {}
	local function index(x: number, y: number, z: number): number
		return x + nx * (y + ny * z)
	end
	for z = 0, nz - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				local key = sample(x, y, z)
				if key then
					grid[index(x, y, z)] = key
				end
			end
		end
	end

	local boxes: { Box } = {}
	local function row(x: number, y: number, z: number, w: number, key: number): boolean
		for i = x, x + w - 1 do
			if grid[index(i, y, z)] ~= key then
				return false
			end
		end
		return true
	end
	for z = 0, nz - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				local key = grid[index(x, y, z)]
				if not key then
					continue
				end
				local w, h, d = 1, 1, 1
				while x + w < nx and grid[index(x + w, y, z)] == key do
					w += 1
				end
				while y + h < ny and row(x, y + h, z, w, key) do
					h += 1
				end
				while z + d < nz do
					local full = true
					for j = y, y + h - 1 do
						if not row(x, j, z + d, w, key) then
							full = false
							break
						end
					end
					if not full then
						break
					end
					d += 1
				end
				for k = z, z + d - 1 do
					for j = y, y + h - 1 do
						for i = x, x + w - 1 do
							grid[index(i, j, k)] = nil
						end
					end
				end
				table.insert(boxes, { x = x, y = y, z = z, w = w, h = h, d = d, key = key })
			end
		end
	end
	return boxes
end

return VoxelMesher
