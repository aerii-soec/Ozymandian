--!strict
-- Builds the obelisks, plaques and tablets, and remembers which ones each traveller has read.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Inscriptions = require(Shared.Data.InscriptionData)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local DataService = require(script.Parent.DataService)
local InteractionService = require(script.Parent.InteractionService)

local STONE = Color3.fromRGB(132, 108, 78)
local DARK = Color3.fromRGB(62, 52, 44)
local GLYPH = Color3.fromRGB(255, 204, 120)

local janitor = Janitor.new()
local LoreService = {}

local function part(model: Model, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = model
	return p
end

local function glyphs(model: Model, face: CFrame, width: number, rows: number)
	for row = 1, rows do
		local line = part(model, "Glyph", Vector3.new(width - (row % 2) * 0.5, 0.14, 0.08),
			face * CFrame.new(0, (rows / 2 - row) * 0.42 + 0.2, 0), GLYPH, Enum.Material.Neon)
		line.CanCollide = false
		line.CanQuery = false
		line.Transparency = 0.35
	end
end

-- Returns the part that carries the prompt.
local groundY = require(script.Parent.Desolation.Walkable)
local function build(folder: Folder, inscription: Inscriptions.Inscription): BasePart
	local y = groundY(inscription.x,inscription.z)
	local model = Instance.new("Model")
	model.Name = "Inscription_" .. inscription.id
	local base = CFrame.new(inscription.x, y, inscription.z)
	local main: Part
	if inscription.kind == "Obelisk" then
		part(model, "Plinth", Vector3.new(4, 1, 4), base * CFrame.new(0, 0.5, 0), DARK, Enum.Material.Slate)
		main = part(model, "Shaft", Vector3.new(2, 9, 2), base * CFrame.new(0, 5.5, 0), STONE, Enum.Material.Sandstone)
		part(model, "Tip", Vector3.new(1.4, 1.4, 1.4), base * CFrame.new(0, 10.6, 0) * CFrame.Angles(0, math.rad(45), 0),
			GLYPH, Enum.Material.Metal)
		glyphs(model, base * CFrame.new(0, 4.5, 1.05), 1.4, 7)
	elseif inscription.kind == "Plaque" then
		-- A plaque on what is left of a statue: two ankles and the slab between them.
		part(model, "LeftShin", Vector3.new(1.6, 6, 1.8), base * CFrame.new(-2.6, 3, -0.6), STONE, Enum.Material.Sandstone)
		part(model, "RightShin", Vector3.new(1.6, 3.5, 1.8), base * CFrame.new(2.6, 1.75, -0.6), STONE, Enum.Material.Sandstone)
		main = part(model, "Slab", Vector3.new(3.4, 3, 0.8), base * CFrame.new(0, 1.5, 0), DARK, Enum.Material.Granite)
		glyphs(model, base * CFrame.new(0, 1.5, 0.44), 2.8, 5)
	else
		main = part(model, "Tablet", Vector3.new(3, 3.4, 0.7), base * CFrame.new(0, 1.4, 0) * CFrame.Angles(math.rad(-8), 0, 0),
			STONE, Enum.Material.Limestone)
		glyphs(model, main.CFrame * CFrame.new(0, 0, 0.4), 2.3, 6)
	end
	-- I06 shares a spawn. Keep its exact prompt coordinate and lay the tablet flush in the path.
	if inscription.id=="pedestal" then
		local baseFrame=main.CFrame
		local floor=CFrame.new(inscription.x,y+0.17,inscription.z)*CFrame.Angles(-math.pi/2,0,0)
		for _,p in model:GetChildren() do
			if p:IsA("BasePart") then
				p.CFrame=floor*baseFrame:ToObjectSpace(p.CFrame)
				p.CanCollide=false
				p.CanQuery=false
				p.CanTouch=false
			end
		end
	end
	model.PrimaryPart = main
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	model.Parent = folder
	return main
end

function LoreService.read(player: Player, id: string): boolean
	local inscription = Inscriptions.get(id)
	local part = InteractionService.part("Lore:" .. id)
	if not inscription or not part then
		return false
	end
	DataService.update(player, function(data)
		if data.DiscoveredLocations["Lore:" .. id] then
			return false
		end
		data.DiscoveredLocations["Lore:" .. id] = true
		return true
	end)
	Bridge.story(player, { kind = "Lore", id = id, focus = part.Position })
	return true
end

function LoreService.Init() end

function LoreService.Start()
	local folder = Instance.new("Folder")
	folder.Name = "OzInscriptions"
	folder.Parent = workspace
	janitor:Add(folder)
	for _, inscription in Inscriptions.List do
		local main = build(folder, inscription)
		janitor:Add(InteractionService.register(main, {
			id = "Lore:" .. inscription.id, kind = "Inscription", action = "Read", title = inscription.title, range = 9,
			handler = function(player)
				LoreService.read(player, inscription.id)
			end,
		}))
	end
end

function LoreService.Destroy()
	janitor:Cleanup()
end

return LoreService
