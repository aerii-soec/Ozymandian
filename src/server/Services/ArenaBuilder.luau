--!strict
-- The ruined court of Ozymandias, built from primitives and engine materials.

export type Arena = {
	center: Vector3,
	folder: Folder,
	dust: { ParticleEmitter },
}

local Assets = require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Config.AssetIds)

local SANDSTONE = Color3.fromRGB(181, 148, 100)
local DARK = Color3.fromRGB(70, 60, 52)
local BRONZE = Color3.fromRGB(150, 98, 60)

local ArenaBuilder = {}

local function block(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function ArenaBuilder.Build(center: Vector3, radius: number): Arena
	local folder = Instance.new("Folder")
	folder.Name = "OzArena"

	local floor = block(folder, "Floor", Vector3.new(1, radius * 2 + 8, radius * 2 + 8),
		CFrame.new(center + Vector3.new(0, -0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(196, 164, 112), Enum.Material.Sand)
	floor.Shape = Enum.PartType.Cylinder

	-- Colonnade, open toward the spawn (+Z).
	for i = 0, 15 do
		local angle = math.rad(i * 22.5)
		local x, z = math.sin(angle), math.cos(angle)
		if z > 0.85 then
			continue
		end
		local height = 14 + (i * 7) % 13 -- broken at different heights
		local base = center + Vector3.new(x * (radius + 2), 0, z * (radius + 2))
		block(folder, "Column", Vector3.new(5, height, 5), CFrame.new(base + Vector3.new(0, height / 2, 0)), SANDSTONE, Enum.Material.Sandstone)
		block(folder, "Plinth", Vector3.new(7, 1.5, 7), CFrame.new(base + Vector3.new(0, 0.75, 0)), DARK, Enum.Material.Slate)
	end

	-- "Two vast and trunkless legs of stone"
	local back = center + Vector3.new(0, 0, -radius - 14)
	for _, side in { -1, 1 } do
		block(folder, "TrunklessLeg", Vector3.new(7, 38, 8), CFrame.new(back + Vector3.new(side * 9, 19, 0)) * CFrame.Angles(0, 0, math.rad(side * 3)), SANDSTONE, Enum.Material.Sandstone)
		block(folder, "Foot", Vector3.new(8, 4, 14), CFrame.new(back + Vector3.new(side * 9, 2, 3)), SANDSTONE, Enum.Material.Sandstone)
	end
	local pedestal = block(folder, "Pedestal", Vector3.new(30, 5, 3), CFrame.new(back + Vector3.new(0, 2.5, 12)), DARK, Enum.Material.Basalt)
	local visage = block(folder, "ShatteredVisage", Vector3.new(9, 11, 9), CFrame.new(back + Vector3.new(28, 2, 14)) * CFrame.Angles(math.rad(20), math.rad(35), math.rad(68)), SANDSTONE, Enum.Material.Sandstone)
	visage.Shape = Enum.PartType.Block

	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 24
	surface.Parent = pedestal
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Antique
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(214, 180, 120)
	label.Text = "LOOK ON MY WORKS, YE MIGHTY, AND DESPAIR"
	label.Parent = surface

	for _, offset in { Vector3.new(-14, 0, radius - 6), Vector3.new(14, 0, radius - 6), Vector3.new(-22, 0, -radius + 8), Vector3.new(22, 0, -radius + 8) } do
		local bowl = block(folder, "Brazier", Vector3.new(2.4, 3, 2.4), CFrame.new(center + offset + Vector3.new(0, 1.5, 0)), BRONZE, Enum.Material.CorrodedMetal)
		local fire = Instance.new("ParticleEmitter")
		fire.Texture = Assets.Textures.Smoke
		fire.Color = ColorSequence.new(Color3.fromRGB(255, 160, 60), Color3.fromRGB(120, 40, 20))
		fire.LightEmission = 0.8
		fire.Size = NumberSequence.new(1.4, 0.2)
		fire.Transparency = NumberSequence.new(0.3, 1)
		fire.Lifetime = NumberRange.new(0.5, 1)
		fire.Speed = NumberRange.new(3, 5)
		fire.Rate = 14
		fire.EmissionDirection = Enum.NormalId.Top
		fire.Parent = bowl
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 150, 70)
		light.Range = 22
		light.Brightness = 1.6
		light.Parent = bowl
	end

	-- Phase two sandstorm. Toggled on the server so it replicates to everyone.
	local dust: { ParticleEmitter } = {}
	for _, offset in { Vector3.zero, Vector3.new(30, 0, 30), Vector3.new(-30, 0, 30), Vector3.new(30, 0, -30), Vector3.new(-30, 0, -30) } do
		local source = block(folder, "DustSource", Vector3.new(34, 1, 34), CFrame.new(center + offset + Vector3.new(0, 1, 0)), SANDSTONE, Enum.Material.Sand)
		source.Transparency = 1
		source.CanCollide = false
		source.CanQuery = false
		source.CanTouch = false
		local e = Instance.new("ParticleEmitter")
		e.Texture = Assets.Textures.Smoke
		e.Color = ColorSequence.new(Color3.fromRGB(205, 170, 115))
		e.Size = NumberSequence.new(4, 9)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.78),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(3, 5)
		e.Speed = NumberRange.new(1, 4)
		e.Acceleration = Vector3.new(7, 0.5, 2)
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Rate = 14
		e.Enabled = false
		e.Parent = source
		table.insert(dust, e)
	end

	folder.Parent = workspace
	return { center = center, folder = folder, dust = dust }
end

return ArenaBuilder
