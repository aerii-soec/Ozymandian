--!strict
-- Raises the respawn monoliths and forwards their prompts to CharacterService.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Progression = require(Shared.Config.ProgressionConfig)
local Janitor = require(Shared.Util.Janitor)
local CharacterService = require(script.Parent.CharacterService)

local janitor = Janitor.new()
local MonolithService = {}

local function block(model: Model, name: string, size: Vector3, cframe: CFrame, material: Enum.Material, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Material = material
	part.Color = color
	part.Parent = model
	return part
end

local function build(folder: Folder, monolith: Progression.Monolith)
	local model = Instance.new("Model")
	model.Name = monolith.id
	local base = CFrame.new(monolith.x, 0, monolith.z)
	local stone = Color3.fromRGB(56, 48, 44)
	local glow = Color3.fromRGB(255, 190, 92)

	block(model, "Plinth", Vector3.new(5, 1, 5), base * CFrame.new(0, 0.5, 0), Enum.Material.Slate, stone)
	local shaft = block(model, "Shaft", Vector3.new(2.2, 7, 2.2), base * CFrame.new(0, 4.5, 0), Enum.Material.Basalt, stone)
	block(model, "Cap", Vector3.new(1.4, 1.2, 1.4), base * CFrame.new(0, 8.6, 0) * CFrame.Angles(0, math.rad(45), 0),
		Enum.Material.Basalt, stone)
	for i, offset in { Vector3.new(0, 0, 1.12), Vector3.new(0, 0, -1.12) } do
		local rune = block(model, "Rune" .. i, Vector3.new(0.35, 4, 0.1), base * CFrame.new(offset.X, 4.6, offset.Z),
			Enum.Material.Neon, glow)
		rune.CanCollide = false
	end

	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 18
	light.Brightness = 1.2
	light.Parent = shaft

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Rest"
	prompt.ActionText = "Rest"
	prompt.ObjectText = monolith.title
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = shaft
	janitor:Add(prompt.Triggered:Connect(function(player)
		CharacterService.rest(player, monolith.id)
	end))

	model.PrimaryPart = shaft
	model.Parent = folder
end

function MonolithService.Start()
	local folder = Instance.new("Folder")
	folder.Name = "Monoliths"
	for _, monolith in Progression.Monoliths do
		build(folder, monolith)
	end
	folder.Parent = workspace
	janitor:Add(folder)
end

function MonolithService.Destroy()
	janitor:Cleanup()
end

return MonolithService
