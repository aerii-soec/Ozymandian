--!strict
-- Dune heightmap and sandstorm timing. Pure functions.
local Config = require(script.Parent.Parent.Config.WorldConfig)

local DuneMath = {}

local flats = Config.flats()

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 on level ground, 1 in open desert.
function DuneMath.mask(x: number, z: number): number
	local m = 1
	for _, f in flats do
		local d = math.sqrt((x - f[1]) ^ 2 + (z - f[2]) ^ 2)
		m = math.min(m, smooth((d - f[3]) / Config.Blend))
	end
	return m
end

function DuneMath.height(x: number, z: number): number
	local t = Config.Terrain
	-- Long ridges running roughly across the wind, warped so they meander.
	local warp = math.noise(x / 140, z / 140, t.seed) * 38
	local ridge = 1 - math.abs(math.noise((x + warp) / 95, (z + warp * 0.5) / 190, t.seed + 5)) * 1.8
	ridge = math.clamp(ridge, 0, 1) ^ 2
	local swell = math.noise(x / 260, z / 260, t.seed + 11) + 0.5
	local ripple = math.noise(x / 28, z / 28, t.seed + 23) * 1.2
	local h = ridge * t.height * math.clamp(0.45 + swell * 0.6, 0.2, 1) + ripple
	return math.max(0, h) * DuneMath.mask(x, z)
end

-- 0 = calm, 1 = full sandstorm. Driven by server time so every client agrees.
DuneMath.StormPeriod = 150
function DuneMath.storm(time: number): number
	local t = time % DuneMath.StormPeriod
	-- calm 90 s, rise 15 s, blow 30 s, fall 15 s
	if t < 90 then
		return 0
	elseif t < 105 then
		return smooth((t - 90) / 15)
	elseif t < 135 then
		return 1
	end
	return 1 - smooth((t - 135) / 15)
end

return DuneMath
