--!strict
-- The Bone Dunes: open sand inside a ring of colossal ribs, the nest in a leviathan statue's chest.
-- The great bones on the field are partial cover: they stop feathers, not dives.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Ozymandian.Shared.Config.WorldConfig)
local Kit = require(script.Parent.ArenaKit)
local AnkhVor = require(script.Parent.Parent.Parent.Parent.AI.Bosses.AnkhVor)
local ArenaTypes = require(script.Parent.Parent.ArenaTypes)

local BONE = Color3.fromRGB(214, 200, 166)
local OLD = Color3.fromRGB(166, 150, 120)
local STATUE = Color3.fromRGB(104, 88, 76)

local spot = WorldConfig.BossArenas.BoneDunesArena
local center = Vector3.new(spot.x, 0, spot.z)
local entrance = -center.Unit

local function rim(folder: Instance, at: CFrame, index: number)
	-- low knuckles of bone everywhere, a towering rib every third segment
	Kit.part(folder, "Knuckle", Vector3.new(12, 6 + index % 3, 4), at * CFrame.new(0, 3, 0), OLD, Enum.Material.Limestone)
	if index % 3 == 0 then
		Kit.part(folder, "RibLow", Vector3.new(3, 18, 3), at * CFrame.new(0, 11, 1) * CFrame.Angles(-0.08, 0, 0), BONE, Enum.Material.Limestone)
		Kit.part(folder, "RibHigh", Vector3.new(2.2, 14, 2.2), at * CFrame.new(0, 25, -2) * CFrame.Angles(-0.55, 0, 0), BONE,
			Enum.Material.Limestone)
	end
end

local function dress(folder: Instance, middle: Vector3): ArenaTypes.Dressing
	-- Fossil spine above the back exit. The open jaws face right from the entrance.
	local back = CFrame.lookAt(middle - entrance * (spot.radius + 10), middle)
	local v, bone = Vector3.new, Enum.Material.Limestone
	local function fossil(name: string, size: Vector3, frame: CFrame, color: Color3): Part
		return Kit.decor(folder, name, size, back * frame, color, bone)
	end
	for i = -3, 3 do
		local x, height = i * 11, 48 - math.abs(i)*2.7
		fossil("Vertebra", v(11, 8, 11), CFrame.new(x,height,0) * CFrame.Angles(0,0,-i*0.06), OLD)
		for _, side in { -1, 1 } do
			-- Half ellipses arch from the vertebrae and hook inward near the sand.
			for j = 0, 6 do
				local a = j * math.pi/8
				local b = a + math.pi/8
				local function point(angle: number): Vector3
					return v(x+math.sin(angle)*i, height*(0.48+0.52*math.cos(angle)), side*(3+18*math.sin(angle)))
				end
				local start, finish = point(a), point(b)
				local frame = CFrame.lookAt((start+finish)/2, finish)
				fossil("StatueRib",v(4.8-j*0.43,4.5-j*0.38,(start-finish).Magnitude+0.8),frame,if j%3==0 then OLD else BONE)
				if side < 0 and j%2==1 then
					fossil("Carving",v(4.9-j*0.43,4.66-j*0.38,0.64),frame,STATUE)
				end
			end
		end
	end
	local skull = CFrame.new(-41,41,-3) * CFrame.Angles(0,-0.25,0.08)
	fossil("Skull",v(26,23,23),skull,OLD).Shape = Enum.PartType.Ball
	fossil("Brow",v(19,6,21),skull*CFrame.new(-5,6,0)*CFrame.Angles(0,0,0.19),BONE)
	fossil("EyeSocket",v(10,10,4),skull*CFrame.new(-3,1,-10.1),STATUE).Shape = Enum.PartType.Ball
	fossil("Snout",v(24,8,14),skull*CFrame.new(-20,1,0)*CFrame.Angles(0,0,0.13),OLD)
	fossil("Nostril",v(5,3,2),skull*CFrame.new(-27,1,-6.8),STATUE).Shape = Enum.PartType.Ball
	local jaw = skull*CFrame.new(-4,-9,0)*CFrame.Angles(0,0,0.36)
	fossil("Jaw",v(29,4,10),jaw*CFrame.new(-12,0,0),OLD)
	for i = 0, 8 do
		local x = -11-i*2.45
		local tooth = if i%3==1 then 6 else 3.7
		fossil("Fang",v(1.8,2.5,tooth),skull*CFrame.new(x,-3.8+(x+16)*0.13,-5)*CFrame.Angles(-1.42,0,0),BONE).Shape = Enum.PartType.Wedge
		fossil("Fang",v(1.6,2.1,3.8),jaw*CFrame.new(x+6,3,-3)*CFrame.Angles(1.48,0,0),BONE).Shape = Enum.PartType.Wedge
	end

	local cover: { { at: Vector3, radius: number } } = {}
	-- Six covers at alternating radii with a clear aisle from the fog.
	for i, offset in { 0.96, 1.69, 2.62, -2.62, -1.69, -0.96 } do
		local angle = math.atan2(entrance.Z, entrance.X) + offset
		local distance = if i % 2 == 0 then 34 else 22
		local at = middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		local turn = CFrame.new(at) * CFrame.Angles(0, -angle, 0)
		Kit.part(folder, "CoverBone", Vector3.new(2.8, 9, 7), turn * CFrame.new(0, 4, 0) * CFrame.Angles(0, 0, 0.18), BONE,
			Enum.Material.Limestone)
		Kit.part(folder, "CoverJoint", Vector3.new(4, 3.5, 8.5), turn * CFrame.new(-0.8, 8.6, 0), OLD, Enum.Material.Limestone)
		table.insert(cover, { at = at, radius = 4 })
	end

	return {
		restore = function() end,
		smash = function(_, _) end,
		blocked = function(from: Vector3, to: Vector3): boolean
			local along = (to - from) * Vector3.new(1, 0, 1)
			local length = along:Dot(along)
			for _, bone in cover do
				local offset = (bone.at - from) * Vector3.new(1, 0, 1)
				local t = if length > 0 then math.clamp(offset:Dot(along) / length, 0, 1) else 0
				if (offset - along * t).Magnitude <= bone.radius then
					return true
				end
			end
			return false
		end,
	}
end

local definition: ArenaTypes.Definition = {
	id = "BoneDunesArena",
	script = AnkhVor,
	center = center,
	radius = spot.radius,
	entrance = entrance,
	rim = rim,
	dress = dress,
	rumour = "West, where the leviathan's ribs break the dunes, the Scourge keeps the canal shut",
}

return definition
