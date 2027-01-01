--!strict
-- Small building helpers shared by the arena modules.
local ArenaKit = {}

function ArenaKit.part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

-- Backdrops never add cover, block a gate or intercept a lock-on ray.
function ArenaKit.decor(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
	local p = ArenaKit.part(parent, name, size, frame, color, material)
	p.CanCollide = false
	p.CanQuery = false
	return p
end

return ArenaKit
