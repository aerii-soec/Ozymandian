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
	-- the triumphal arch over the far gate: one pier whole, one snapped, the lintel fallen between
	local back = CFrame.lookAt(middle - entrance * spot.radius, middle)
	for _, side in { -1, 1 } do
		local height = if side < 0 then 46 else 28
		Kit.part(folder, "Pier", Vector3.new(12, height, 12), back * CFrame.new(side * 16, height / 2, 0), STONE, Enum.Material.Sandstone)
		Kit.part(folder, "Plinth", Vector3.new(15, 4, 15), back * CFrame.new(side * 16, 2, 0), DARK, Enum.Material.Sandstone)
	end
	Kit.part(folder, "Capital", Vector3.new(15, 4, 15), back * CFrame.new(-16, 48, 0), GOLD, Enum.Material.Metal)
	Kit.part(folder, "BrokenSpan", Vector3.new(16, 7, 10), back * CFrame.new(-6, 48, 0) * CFrame.Angles(0, 0, -0.08), STONE,
		Enum.Material.Sandstone)
	Kit.part(folder, "FallenLintel", Vector3.new(24, 7, 9), back * CFrame.new(28, 3, 9) * CFrame.Angles(0.15, 0.5, 0.2), DARK,
		Enum.Material.Sandstone)

	local pillars: { Pillar } = {}
	for i = 1, 8 do
		local angle = (i - 0.5) / 8 * math.pi * 2
		local at = middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 33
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
