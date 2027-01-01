--!strict
-- The Gates of Dust: a collapsed triumphal arch. Khem-Ra's blows bring its pillars down.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Ozymandian.Shared.Config.WorldConfig)
local Kit = require(script.Parent.ArenaKit)
local KhemRa = require(script.Parent.Parent.Parent.Parent.AI.Bosses.KhemRa)
local ArenaTypes = require(script.Parent.Parent.ArenaTypes)

local STONE = Color3.fromRGB(178, 146, 100)
local DARK = Color3.fromRGB(128, 102, 72)
local GOLD = Color3.fromRGB(190, 146, 74)

local spot = WorldConfig.BossArenas.GatesOfDustArena
local center = Vector3.new(spot.x, 0, spot.z)
local entrance = -center.Unit -- the fog gate faces the Threshold

type Pillar = { at: Vector3, parts: { Part }, rest: { { size: Vector3, cframe: CFrame } }, down: boolean }

local function rim(folder: Instance, at: CFrame, index: number)
	local height = 8 + (index * 7) % 9
	Kit.part(folder, "Wall", Vector3.new(12, height, 4), at * CFrame.new(0, height / 2, 0), if index % 3 == 0 then DARK else STONE,
		Enum.Material.Sandstone)
end

local function dress(folder: Instance, middle: Vector3): ArenaTypes.Dressing
	-- Broken outer cornice, surviving inner arch and two frayed sun standards.
	local back = CFrame.lookAt(middle - entrance * spot.radius, middle)
	local v, block = Vector3.new, Kit.decor
	local cloth = Color3.fromRGB(73, 43, 31)
	for _, side in { -1, 1 } do
		local pier = back * CFrame.new(side * 21, 0, 0)
		Kit.part(folder, "Pier", v(12, 38, 12), pier * CFrame.new(0, 19, 0), STONE, Enum.Material.Sandstone)
		Kit.part(folder, "Plinth", v(15, 4, 15), pier * CFrame.new(0, 2, 0), DARK, Enum.Material.Sandstone)
		block(folder, "Capital", v(15, 4, 15), pier * CFrame.new(0, 38, 0), DARK, Enum.Material.Sandstone)
		local banner = pier * CFrame.new(0, 30, -7.9)
		block(folder, "SunStandard", v(10, 20, 0.35), banner, cloth, Enum.Material.Fabric)
		block(folder, "Rod", v(12.4, 0.52, 0.7), banner*CFrame.new(0,10,0), GOLD, Enum.Material.Metal)
		for j = -3, 3 do
			local length = 1 + ((j*5 + side) % 7)
			block(folder, "Fringe", v(1.39,length,0.3), banner*CFrame.new(j*1.42,-9.9-length/2,0), cloth, Enum.Material.Fabric)
		end
		for j = 0, 11 do
			local ray = banner * CFrame.Angles(0,0,j*math.pi/6)
			block(folder, "SunSeal", v(1.17,0.26,0.18), ray*CFrame.new(0,2.06,-0.25), GOLD, Enum.Material.Metal)
			block(folder, "SunRay", v(0.24,if j%2==0 then 2.5 else 1.5,0.18), ray*CFrame.new(0,3.42,-0.25), GOLD, Enum.Material.Metal)
		end
	end
	for i = -7, 7 do
		local arc = back*CFrame.new(0,37,0)*CFrame.Angles(0,0,i*math.pi/15)
		block(folder, "Voussoir", v(4.38, if i==0 then 11 else 8, 12), arc*CFrame.new(0,19,0),
			if i%3 == 0 then DARK else STONE, Enum.Material.Sandstone)
		if i ~= 4 and i ~= 5 and i ~= -6 then
			block(folder, "Cornice", v(5.3,1.8,14), arc*CFrame.new(0,23.5,0), STONE, Enum.Material.Sandstone)
		end
	end
	Kit.part(folder, "FallenLintel", v(24, 7, 9), back * CFrame.new(28, 3, 9) * CFrame.Angles(0.15, 0.5, 0.2), DARK,
		Enum.Material.Sandstone)

	local pillars: { Pillar } = {}
	-- Keep the opening vista clear of the eight destructible pillars.
	local across = entrance:Cross(Vector3.yAxis)
	for _, angle in { -2.72, -2.03, -1.45, -0.88, 0.88, 1.45, 2.03, 2.72 } do
		local at = middle + (entrance * math.cos(angle) + across * math.sin(angle)) * 33
		local parts = {
			Kit.part(folder, "PillarBase", Vector3.new(6, 2, 6), CFrame.new(at + Vector3.new(0, 1, 0)), DARK, Enum.Material.Sandstone),
			Kit.part(folder, "PillarShaft", Vector3.new(4, 14, 4), CFrame.new(at + Vector3.new(0, 9, 0)), STONE, Enum.Material.Sandstone),
			Kit.part(folder, "PillarCap", Vector3.new(6, 2, 6), CFrame.new(at + Vector3.new(0, 17, 0)), GOLD, Enum.Material.Sandstone),
		}
		local rest = {}
		for _, part in parts do
			table.insert(rest, { size = part.Size, cframe = part.CFrame })
		end
		table.insert(pillars, { at = at, parts = parts, rest = rest, down = false })
	end

	local function topple(pillar: Pillar)
		pillar.down = true
		local base = CFrame.new(pillar.at)
		local shaft, cap = pillar.parts[2], pillar.parts[3]
		shaft.Size = Vector3.new(4, 2.5, 5)
		shaft.CFrame = base * CFrame.new(2.5, 1, 2) * CFrame.Angles(0.2, 0.7, 0.15)
		shaft.CanCollide = false
		cap.Size = Vector3.new(3, 1.5, 3)
		cap.CFrame = base * CFrame.new(-3, 0.6, -2) * CFrame.Angles(-0.2, 1.9, 0.3)
		cap.CanCollide = false
	end

	return {
		restore = function()
			for _, pillar in pillars do
				if pillar.down then
					pillar.down = false
					for i, part in pillar.parts do
						part.Size, part.CFrame, part.CanCollide = pillar.rest[i].size, pillar.rest[i].cframe, true
					end
				end
			end
		end,
		smash = function(point: Vector3, radius: number)
			for _, pillar in pillars do
				if not pillar.down and ((pillar.at - point) * Vector3.new(1, 0, 1)).Magnitude <= radius + 2 then
					topple(pillar)
				end
			end
		end,
		blocked = function(_, _)
			return false
		end,
	}
end

local definition: ArenaTypes.Definition = {
	id = "GatesOfDustArena",
	script = KhemRa,
	center = center,
	radius = spot.radius,
	entrance = entrance,
	rim = rim,
	dress = dress,
	rumour = "East of the Threshold, beneath a broken arch, something drags itself through the sand",
}

return definition
