--!strict
-- The five ruins as voxel volumes. Pure data and maths; MonumentBuilder turns them into Parts.
-- Local space: Y up, +Z is the front (toward the spawn), y = 0 is ground level.

export type Piece = {
	name: string,
	voxel: number,
	size: { number }, -- cells
	at: { number }, -- centre of the volume, studs
	tilt: { number }, -- degrees, XYZ
	palette: string,
	fill: (number, number, number) -> boolean, -- cell centre, studs, relative to volume centre (x, z) and base (y)
	accent: ((number, number, number) -> boolean)?, -- cells carved in shadowed stone
}

export type Monument = {
	id: string,
	focus: { number }, -- lock-on point
	prompt: { number }, -- where the Examine prompt sits
	pieces: { Piece },
}

local Shapes = {}

local function hash(x: number, y: number, z: number): number
	local n = math.sin(x * 12.9898 + y * 78.233 + z * 37.719) * 43758.5453
	return n - math.floor(n)
end
Shapes.hash = hash

local function box(x: number, y: number, z: number, cx: number, cy: number, cz: number, hx: number, hy: number, hz: number): boolean
	return math.abs(x - cx) <= hx and math.abs(y - cy) <= hy and math.abs(z - cz) <= hz
end

local function ellipsoid(x: number, y: number, z: number, cx: number, cy: number, cz: number, rx: number, ry: number, rz: number): boolean
	return ((x - cx) / rx) ^ 2 + ((y - cy) / ry) ^ 2 + ((z - cz) / rz) ^ 2 <= 1
end

-- One colossal leg snapped off below the hip.
local function leg(side: number, top: number): Piece
	return {
		name = "Leg", voxel = 2, size = { 10, 28, 14 }, at = { side * 11, 0, 0 }, tilt = { 0, 0, side * -2 }, palette = "sandstone",
		fill = function(x, y, z)
			if y < 4 then -- foot, with toes
				return box(x, y, z, 0, 2, 3, 6, 2, 10) and not (z > 10 and math.abs(x % 4 - 2) < 1)
			end
			local knee = math.exp(-((y - 24) / 4) ^ 2) * 1.6
			local calf = math.exp(-((y - 15) / 6) ^ 2) * 1.5
			local radius = 3.6 + y * 0.045 + knee + calf
			local jag = top + (hash(math.floor(x / 2), side, math.floor(z / 2)) - 0.5) * 10 + x * side * 0.5
			return y < jag and x ^ 2 + (z + 2 - knee * 0.4) ^ 2 <= radius ^ 2
		end,
	}
end

local legs: Monument = {
	id = "Legs", focus = { 0, 24, 0 }, prompt = { 0, 3, 16 },
	pieces = {
		leg(-1, 52),
		leg(1, 44),
		{
			name = "Plinth", voxel = 3, size = { 14, 1, 10 }, at = { 0, -2.85, 1 }, tilt = { 0, 0, 0 }, palette = "dark",
			fill = function(x, _, z)
				return hash(math.floor(x), 1, math.floor(z)) > 0.08 or math.abs(x) < 15
			end,
		},
	},
}

local visage: Monument = {
	id = "Visage", focus = { 0, 10, 0 }, prompt = { 0, 3, 17 },
	pieces = {
		{
			-- Tipped onto one cheek and buried to the jaw.
			name = "Face", voxel = 1.5, size = { 20, 22, 18 }, at = { 0, -6, 0 }, tilt = { -12, 14, 24 }, palette = "sandstone",
			fill = function(x, y, z)
				local head = ellipsoid(x, y, z, 0, 16, -2, 12, 16, 10)
				local brow = box(x, y, z, 0, 21.5, 7.5, 9.5, 1.6, 3.5)
				local nose = box(x, y, z, 0, 16, 9.5, 1 + (20 - y) * 0.22, 4.5, 2 + (20 - y) * 0.35)
				local lips = box(x, y - math.max(0, x - 1) * 0.45, z, 0, 9, 7.5, 5, 2.2, 2.2)
				local chin = ellipsoid(x, y, z, 0, 4, 5, 5, 3, 5)
				local headdress = box(x, y, z, 0, 27, -2, 11, 3, 9) and (y % 3 < 1.9 or math.abs(x) < 3)
				local lappet = box(x, y, z, -11, 15, -1, 2.5, 13, 5)
				if not (head or brow or nose or lips or chin or headdress or lappet) then
					return false
				end
				-- eye sockets, and stone pupils inside them
				for _, side in { -1, 1 } do
					if box(x, y, z, side * 5, 18, 9, 3, 1.6, 4.5) and not box(x, y, z, side * 5, 18, 5, 0.8, 0.8, 1.6) then
						return false
					end
				end
				-- the sneer: a mouth cut that curls upward on one side
				if math.abs(x) < 5.5 and math.abs(y - 9 - math.max(0, x - 1) * 0.45) < 0.8 and z > 5 then
					return false
				end
				-- shattered: one temple sheared away with a ragged edge
				return x * 0.9 + y - z * 0.3 < 31 + hash(math.floor(x / 3), math.floor(y / 3), math.floor(z / 3)) * 4
			end,
			accent = function(x, y, z)
				local eyes = box(math.abs(x), y, z, 5, 18, 5, 3.4, 2, 3.5)
				local brows = box(x, y, z, 0, 22.5, 9, 10, 0.8, 3)
				local mouth = math.abs(x) < 6 and math.abs(y - 9 - math.max(0, x - 1) * 0.45) < 1.7 and z > 2
				local nostrils = box(math.abs(x), y, z, 1.8, 11.5, 11, 1.2, 0.9, 4)
				return eyes or brows or mouth or nostrils
			end,
		},
		{
			name = "Shard", voxel = 2, size = { 6, 4, 5 }, at = { 17, -2, 4 }, tilt = { 20, 35, -30 }, palette = "sandstone",
			fill = function(x, y, z)
				return x + y * 1.4 + z * 0.5 < 7
			end,
		},
		{
			name = "Shard", voxel = 2, size = { 5, 3, 4 }, at = { -18, -1.5, 8 }, tilt = { -15, -20, 40 }, palette = "sandstone",
			fill = function(x, y, z)
				return y - x * 0.6 + z * 0.4 < 5
			end,
		},
	},
}

local pedestal: Monument = {
	id = "Pedestal", focus = { 0, 10, 0 }, prompt = { 0, 3, 14 },
	pieces = {
		{
			name = "Base", voxel = 2, size = { 18, 8, 12 }, at = { 0, 0, 0 }, tilt = { 0, 0, 0 }, palette = "dark",
			fill = function(x, y, z)
				local inset = if y < 2 then 0 elseif y < 4 then 2 else 4
				if math.abs(x) > 18 - inset or math.abs(z) > 12 - inset then
					return false
				end
				return y < 12 or hash(math.floor(x / 4), 3, math.floor(z / 4)) > 0.4 -- broken coping
			end,
		},
		{
			name = "Stump", voxel = 1.5, size = { 16, 6, 8 }, at = { 0, 14, -1 }, tilt = { 0, 0, 0 }, palette = "sandstone",
			fill = function(x, y, z)
				local foot = math.abs(math.abs(x) - 6)
				return foot < 3 and math.abs(z) < 5 and y < 7 - foot - z * 0.3 + hash(math.floor(x), 2, math.floor(z)) * 2
			end,
		},
	},
}

local function column(x: number, z: number, height: number): Piece
	return {
		name = "Column", voxel = 1.5, size = { 6, math.ceil((height + 4) / 1.5), 6 }, at = { x, 0, z }, tilt = { 0, 0, 0 }, palette = "pale",
		fill = function(px, y, pz)
			if y < 2 then
				return math.abs(px) < 4.5 and math.abs(pz) < 4.5
			end
			local flute = if math.floor(math.atan2(pz, px) * 8 / math.pi) % 2 == 0 then 3.4 else 3
			local top = height + (hash(math.floor(px), math.floor(x), math.floor(pz)) - 0.5) * 4
			return y < top and px * px + pz * pz <= flute * flute
		end,
	}
end

local function drum(x: number, z: number, yaw: number): Piece
	return {
		name = "Drum", voxel = 1.5, size = { 7, 5, 5 }, at = { x, -1, z }, tilt = { 0, yaw, 0 }, palette = "pale",
		fill = function(px, y, pz)
			return math.abs(px) < 5 and (y - 3.6) ^ 2 + pz * pz <= 14
		end,
	}
end

local colonnade: Monument = {
	id = "Colonnade", focus = { 0, 12, -6 }, prompt = { 0, 3, 8 },
	pieces = {
		column(-27, -10, 26), column(-13.5, -10, 26), column(0, -10, 17), column(13.5, -10, 9), column(27, -10, 21),
		column(-27, 10, 13), column(27, 10, 6),
		{
			name = "Lintel", voxel = 2, size = { 11, 2, 4 }, at = { -20, 26, -10 }, tilt = { 0, 0, 0 }, palette = "pale",
			fill = function(x, y, _)
				return y < 2 or x < 7
			end,
		},
		drum(8, 2, 25), drum(17, 8, -60), drum(-14, 7, 80),
	},
}

local function taper(y: number): number
	return 5.5 - y * 0.05
end

local obelisk: Monument = {
	id = "Obelisk", focus = { 0, 20, 0 }, prompt = { 0, 3, 13 },
	pieces = {
		{
			name = "Shaft", voxel = 1.5, size = { 8, 36, 8 }, at = { 0, -8, 0 }, tilt = { 4, 0, 11 }, palette = "dark",
			fill = function(x, y, z)
				local half = if y < 46 then taper(y) else taper(46) * (1 - (y - 46) / 7)
				if math.abs(x) > half or math.abs(z) > half then
					return false
				end
				-- carved glyph notches on the faces
				local face = math.max(math.abs(x), math.abs(z)) > half - 1.5
				local across = if math.abs(x) > math.abs(z) then z else x
				return not (face and y > 10 and y < 42 and math.abs(across) < 2 and hash(math.floor(across), math.floor(y / 1.5), 7) > 0.6)
			end,
		},
		{
			name = "Drift", voxel = 2, size = { 12, 2, 12 }, at = { 2, -1, 0 }, tilt = { 0, 20, 0 }, palette = "sand",
			fill = function(x, y, z)
				return x * x + z * z < (11 - y * 2.4) ^ 2
			end,
		},
	},
}

local list: { Monument } = { legs, visage, colonnade, pedestal, obelisk }
Shapes.List = list

return Shapes
