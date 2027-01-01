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
	-- the leviathan: spine and skull looming behind the far side of the field
	local back = CFrame.lookAt(middle - entrance * (spot.radius + 16), middle)
	for i = -3, 3 do
		local x, height = i * 11, 38 - math.abs(i) * 5
		Kit.part(folder, "Vertebra", Vector3.new(10, 6, 8), back * CFrame.new(x, height, 10), STATUE, Enum.Material.Slate)
		for _, side in { 0, 1 } do
			Kit.part(folder, "StatueRib", Vector3.new(2.5, height, 3), back * CFrame.new(x, height / 2, 12 - side * 16)
				* CFrame.Angles(if side == 0 then 0.15 else -0.2, 0, 0), STATUE, Enum.Material.Slate)
		end
	end
	Kit.part(folder, "Skull", Vector3.new(16, 14, 22), back * CFrame.new(44, 12, -2) * CFrame.Angles(0.1, 0.5, 0.15), STATUE,
		Enum.Material.Slate)

	local cover: { { at: Vector3, radius: number } } = {}
	for i = 1, 6 do
		local angle = i / 6 * math.pi * 2 + 0.4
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
