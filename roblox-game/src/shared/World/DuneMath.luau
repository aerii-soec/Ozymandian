--!strict
-- Dune heightmap and sandstorm timing. Pure functions.
local Config = require(script.Parent.Parent.Config.WorldConfig)

local DuneMath = {}

local flats = Config.flats()
local Routes = require(script.Parent.WastesRoutes)

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function mask(x:number,z:number,d:number):number
	local reach=math.min(d,math.max(math.abs(x+14)-26,math.abs(z-100)-60),math.max(math.abs(x-218)-45,math.abs(z-62)-56),
		math.max(math.abs(x+92)-55,math.abs(z-330)-100),
		math.max(math.abs(x-142)-10,math.abs(z+227)-86),
		math.max(math.abs(x-132)-56,math.abs(z-257)-6),
		math.max(math.abs(x-184)-38,math.abs(z-324)-14),
		math.max(math.abs(x)-48,math.abs(z+135)-64),
		math.max(math.abs(x-142)-7,math.abs(z+70)-24))
	if reach<=0 then return 0 end
	for _,f in flats do
		local a,b=math.abs(x-f[1]),math.abs(z-f[2])
		if math.max(a,b)<f[3]+reach then
			reach=math.min(reach,math.sqrt(a*a+b*b)-f[3])
			if reach<=0 then return 0 end
		end
	end
	return smooth(reach/Config.Blend)
end
function DuneMath.mask(x:number,z:number):number
	return mask(x,z,Routes.distance(x,z))
end

-- Ochre mesas on the perimeter, stratified ravine walls and wind-scoured bowls.
function DuneMath.height(x:number,z:number,distance:number?):number
	local m=mask(x,z,distance or Routes.distance(x,z))
	if m==0 then return 0 end
	local warp=math.noise(x/123,z/142,13.7)*36
	local ridge=1-math.min(1,math.abs(math.noise((x+warp)/76,z/122,18.7))*2)
	local rock=math.noise(x/42,z/46,8)*4
	local edge=smooth((math.max(math.abs(x),math.abs(z))-433)/58)
	local base=4+ridge^2*13+rock
	if (x>76 and z>170) or (x< -200 and z< -70) or z< -248 then
		base=5+smooth((ridge-0.34)*3)*14+rock
	end
	return math.max(0,math.min(22,base)+edge*13)*m
end

function DuneMath.ground(x:number,z:number,distance:number?):number
	local dx,dz=math.abs(x+92),math.abs(z-330)
	if dx<43 and dz<91 then
		return -11*math.min(1,(43-dx)/7,(91-dz)/36)
	end
	if x< -410 and math.abs(z)<15 then
		return -6*smooth((-410-x)/27)*smooth((15-math.abs(z))/6)
	end
	return DuneMath.height(x,z,distance)
end

function DuneMath.surface(x:number,z:number):(number,Enum.Material)
	local d=Routes.distance(x,z)
	local h=DuneMath.ground(x,z,d)
	if h< -2 then return h,Enum.Material.Slate end
	if d+math.noise(x/13,z/13)*3<0 then return h,Enum.Material.Limestone end
	if h>11 then return h,if x>75 and z>178 then Enum.Material.Slate else Enum.Material.Sandstone end
	if z>240 and x<78 and x> -155 then return h,Enum.Material.Salt end
	return h,Enum.Material.Sand
end

-- Voxel occupancy for the cell whose underside is at `bottom`, so that the rendered surface lands
-- on `height` rather than `surfaceLift` studs above it.
function DuneMath.occupancy(height: number, bottom: number): number
	local t = Config.Terrain
	return math.clamp((height - t.surfaceLift - bottom) / t.voxel, 0, 1)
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
