--!strict
-- Turns the voxel monuments into anchored Parts and adds lock-on and examine anchors.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.WorldConfig)
local Mesher = require(Shared.World.VoxelMesher)
local Shapes = require(Shared.World.MonumentShapes)
local StanzaData = require(ReplicatedStorage.StanzaData)

type Palette = { material: Enum.Material, colors: { Color3 } }

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- colors: base, weathered, carved shadow
local PALETTES: { [string]: Palette } = {
	sandstone = { material = Enum.Material.Sandstone, colors = { rgb(190, 154, 104), rgb(174, 140, 96), rgb(108, 84, 58) } },
	pale = { material = Enum.Material.Limestone, colors = { rgb(212, 192, 152), rgb(196, 175, 138), rgb(140, 122, 96) } },
	dark = { material = Enum.Material.Basalt, colors = { rgb(108, 86, 70), rgb(94, 74, 60), rgb(48, 38, 32) } },
	sand = { material = Enum.Material.Sand, colors = { rgb(206, 170, 112), rgb(200, 164, 108), rgb(160, 128, 84) } },
}

local MonumentBuilder = {}

local function anchorPart(parent: Instance, name: string, cframe: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function buildPiece(model: Model, base: CFrame, piece: Shapes.Piece)
	local nx, ny, nz, v = piece.size[1], piece.size[2], piece.size[3], piece.voxel
	local palette = PALETTES[piece.palette]
	local frame = base * CFrame.new(piece.at[1], piece.at[2], piece.at[3])
		* CFrame.Angles(math.rad(piece.tilt[1]), math.rad(piece.tilt[2]), math.rad(piece.tilt[3]))
	local boxes = Mesher.mesh(nx, ny, nz, function(i, j, k)
		local x, y, z = (i + 0.5 - nx / 2) * v, (j + 0.5) * v, (k + 0.5 - nz / 2) * v
		if not piece.fill(x, y, z) then
			return nil
		end
		-- The brass patrol emerges from two worn channels beneath the toes.
		if model.Name=="Legs" and piece.name=="Leg" and y<7 then
			local p=frame:PointToWorldSpace(Vector3.new(x,y,z))
			if (p.X+152)^2+(p.Z+52)^2<19 or (p.X+161)^2+(p.Z+44)^2<19 then return nil end
		end
		local accent = piece.accent
		if accent and accent(x, y, z) then
			return 3
		end
		-- patchy weathering in 3-cell blocks keeps the part count low
		return if Shapes.hash(i // 3, j // 3, k // 3) > 0.72 then 2 else 1
	end)
	for _, b in boxes do
		local part = Instance.new("Part")
		part.Name = piece.name
		part.CanTouch = false
		part.Anchored = true
		part.Size = Vector3.new(b.w * v, b.h * v, b.d * v)
		part.CFrame = frame * CFrame.new((b.x + b.w / 2 - nx / 2) * v, (b.y + b.h / 2) * v, (b.z + b.d / 2 - nz / 2) * v)
		part.Material = palette.material
		part.Color = palette.colors[b.key]
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
	end
end

local function inscribe(model: Model, base: CFrame)
	local plaque = Instance.new("Part")
	plaque.Name = "Inscription"
	plaque.Anchored = true
	plaque.Size = Vector3.new(24, 7, 1)
	plaque.CFrame = base * CFrame.new(0, 8, 8.5)
	plaque.Material = Enum.Material.Slate
	plaque.Color = rgb(62, 50, 40)
	plaque.Parent = model

	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back -- local +Z, the monument's front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 30
	surface.Parent = plaque
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Antique
	label.TextScaled = true
	label.TextColor3 = rgb(222, 188, 126)
	label.Text = "MY NAME IS OZYMANDIAS, KING OF KINGS;\nLOOK ON MY WORKS, YE MIGHTY, AND DESPAIR!"
	label.Parent = surface
end

function MonumentBuilder.Build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Monuments"

	local sites: { [string]: Config.Site } = {}
	for _, site in Config.Sites do
		sites[site.id] = site
	end
	local titles: { [string]: string } = {}
	for _, stanza in StanzaData do
		titles[stanza.id] = stanza.title
	end

	for _, monument in Shapes.List do
		local site = sites[monument.id]
		local position = Vector3.new(site.x, 0, site.z)
		-- local +Z points back at the spawn
		local base = CFrame.new(position) * CFrame.Angles(0, math.atan2(-site.x, -site.z), 0)

		local model = Instance.new("Model")
		model.Name = monument.id
		for _, piece in monument.pieces do
			buildPiece(model, base, piece)
		end
		if monument.id == "Pedestal" then
			inscribe(model, base)
		end

		local f, p = monument.focus, monument.prompt
		local focus = anchorPart(model, "Focus", base * CFrame.new(f[1], f[2], f[3]))
		focus:SetAttribute("OzTitle", titles[monument.id])
		focus:SetAttribute("OzId", monument.id)
		CollectionService:AddTag(focus, "OzLandmark")
		model.PrimaryPart = focus

		local point = anchorPart(model, "PromptPoint", base * CFrame.new(p[1], p[2], p[3]))
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Examine"
		prompt.ActionText = "Examine"
		prompt.ObjectText = titles[monument.id]
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = Config.Prompt.hold
		prompt.MaxActivationDistance = Config.Prompt.distance
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("OzId", monument.id)
		prompt.Parent = point

		pcall(function()
			(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end)
		model.Parent = folder
	end

	folder.Parent = workspace
	return folder
end

return MonumentBuilder
