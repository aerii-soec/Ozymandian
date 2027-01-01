--!strict
-- Combat presentation: positional impact sounds (parry clang, flesh, heavy blunt), blood and stone
-- debris thrown away from the attacker, weapon trails, dust kicks, boss telegraphs and shockwaves.
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Assets = require(Shared.Config.AssetIds)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local SoundController = require(script.Parent.SoundController)
local CameraController = require(script.Parent.CameraController)
local HudController = require(script.Parent.UI.HUDController)

local GOLD = Color3.fromRGB(255, 205, 80)
local RED = Color3.fromRGB(255, 55, 40)
local AMBER = Color3.fromRGB(255, 165, 50)
local PALE = Color3.fromRGB(255, 225, 160)
local STEEL = Color3.fromRGB(190, 200, 220)

local janitor = Janitor.new()
local telegraphs: Folder
local tint: ColorCorrectionEffect
local predicted: { [Model]: number } = {}
local waves: { { origin: Vector3, radius: number, limit: number, speed: number, parts: { BasePart } } } = {}

local VFXSoundController = {}

local function part(size: Vector3, cframe: CFrame, color: Color3, transparency: number, class: string?): BasePart
	local p = Instance.new((class or "Part") :: any) :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Transparency = transparency
	return p
end

function VFXSoundController.sparks(position: Vector3, color: Color3, count: number)
	local anchor = part(Vector3.one * 0.2, CFrame.new(position), color, 1)
	anchor.Parent = workspace
	Debris:AddItem(anchor, 0.7)
	local e = Instance.new("ParticleEmitter")
	e.Texture = Assets.Textures.Spark
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.5, 0)
	e.Lifetime = NumberRange.new(0.15, 0.45)
	e.Speed = NumberRange.new(14, 34)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Drag = 4
	e.Rate = 0
	e.Parent = anchor
	e:Emit(count)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 10
	light.Brightness = 3
	light.Parent = anchor
	TweenService:Create(light, TweenInfo.new(0.25), { Brightness = 0 }):Play()
end

local function burst(position: Vector3, color: Color3, size: number)
	local ball = part(Vector3.one, CFrame.new(position), color, 0.2) :: Part
	ball.Shape = Enum.PartType.Ball
	ball.Parent = workspace
	TweenService:Create(ball, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { Size = Vector3.one * size, Transparency = 1 }):Play()
	Debris:AddItem(ball, 0.3)
end

function VFXSoundController.flash(model: Model, color: Color3, duration: number)
	local h = Instance.new("Highlight")
	h.FillColor = color
	h.OutlineColor = color
	h.FillTransparency = 0.3
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = model
	TweenService:Create(h, TweenInfo.new(duration), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	Debris:AddItem(h, duration)
end

function VFXSoundController.dashWind(root: BasePart, direction: Vector3)
	local dir = if direction.Magnitude > 0.1 then direction.Unit else root.CFrame.LookVector
	for _ = 1, 10 do
		local offset = Vector3.new(math.random() * 3 - 1.5, math.random() * 4 - 2, math.random() * 3 - 1.5)
		local streak = part(Vector3.new(0.07, 0.07, 3), CFrame.lookAt(root.Position + offset, root.Position + offset + dir), Color3.fromRGB(240, 225, 190), 0.5)
		streak.Parent = workspace
		TweenService:Create(streak, TweenInfo.new(0.25), { Transparency = 1, CFrame = streak.CFrame * CFrame.new(0, 0, 3) }):Play()
		Debris:AddItem(streak, 0.3)
	end
end

-- Predicted contact feedback; the confirmed "Hit" from the server then skips duplicate sparks.
function VFXSoundController.predictHit(target: Model, position: Vector3)
	predicted[target] = os.clock()
	VFXSoundController.sparks(position, PALE, 14)
	SoundController.play("Impact", position)
	CameraController.shake(0.25)
end

local BLOOD = Color3.fromRGB(128, 12, 10)
local STONE = Color3.fromRGB(176, 148, 104)

-- A short directional spray: it leaves the wound travelling away from whoever struck.
function VFXSoundController.splatter(position: Vector3, direction: Vector3, color: Color3, count: number)
	local flat = if direction.Magnitude > 0.05 then direction.Unit else Vector3.new(0, 0, -1)
	local anchor = part(Vector3.one * 0.2, CFrame.lookAt(position, position + flat), color, 1)
	anchor.Parent = workspace
	Debris:AddItem(anchor, 1)
	local e = Instance.new("ParticleEmitter")
	e.Texture = Assets.Textures.Smoke
	e.Color = ColorSequence.new(color)
	e.Size = NumberSequence.new(0.35, 0.1)
	e.Lifetime = NumberRange.new(0.25, 0.6)
	e.Speed = NumberRange.new(8, 20)
	e.SpreadAngle = Vector2.new(28, 28)
	e.EmissionDirection = Enum.NormalId.Front
	e.Acceleration = Vector3.new(0, -55, 0)
	e.Rate = 0
	e.Parent = anchor
	e:Emit(count)
end

-- Sand thrown up by the feet at the start of a roll.
function VFXSoundController.dustKick(root: BasePart, direction: Vector3)
	local feet = root.Position - Vector3.new(0, 2.6, 0)
	VFXSoundController.splatter(feet, -direction + Vector3.new(0, 0.35, 0), Color3.fromRGB(206, 174, 122), 16)
end

-- Weapon trails are only live during the active frames.
function VFXSoundController.trail(weapon: Instance?, live: boolean)
	local blade = weapon and weapon:FindFirstChild("Blade")
	local trail = blade and blade:FindFirstChild("SwingTrail")
	if trail and trail:IsA("Trail") then
		trail.Enabled = live
	end
end

-- Colossus strikes, greatswords and heavies land as blunt trauma; everything else cuts.
local function impact(attacker: Model?, target: Model?, position: Vector3, heavy: boolean, loud: boolean)
	local class = attacker and attacker:GetAttribute("OZ_WeaponClass")
	local blunt = class == "Great" or (attacker ~= nil and CollectionService:HasTag(attacker, "OZ_Boss"))
	if loud then
		SoundController.play(if blunt then "Blunt" else "Flesh", position)
	end
	if heavy or blunt then
		SoundController.play("HeavyImpact", position)
	end
	if not target then
		return
	end
	local root = attacker and attacker:FindFirstChild("HumanoidRootPart")
	local away = if root and root:IsA("BasePart") then (position - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
	local stone = CollectionService:HasTag(target, "OZ_Boss") or CollectionService:HasTag(target, "OZ_StoryBoss")
	VFXSoundController.splatter(position, away, if stone then STONE else BLOOD, if heavy then 26 else 14)
end

-- Invaders shimmer: their outline slides between crimson and violet.
local function iridescence()
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local glow = character and character:FindFirstChild("OzPhantom")
		if glow and glow:IsA("Highlight") and other:GetAttribute("OZ_Role") == "Invader" then
			local hue = 0.96 + math.sin(os.clock() * 2.4) * 0.07
			glow.OutlineColor = Color3.fromHSV(hue % 1, 0.75, 1)
			glow.FillColor = Color3.fromHSV((hue + 0.04) % 1, 0.9, 0.75)
		end
	end
end

-- ---------- ground telegraphs ----------

-- A flat triangle from two wedges (the classic engine-primitive construction).
local function triangle(a: Vector3, b: Vector3, c: Vector3, color: Color3, transparency: number, parent: Instance)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local w1 = part(Vector3.new(0.05, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2, right, up, back), color, transparency, "WedgePart")
	local w2 = part(Vector3.new(0.05, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2, -right, up, -back), color, transparency, "WedgePart")
	w1.Parent = parent
	w2.Parent = parent
end

local function segment(a: Vector3, b: Vector3, thickness: number): (CFrame, Vector3)
	local length = (b - a).Magnitude
	return CFrame.lookAt((a + b) / 2, b), Vector3.new(thickness, 0.12, length + thickness * 0.5)
end

local function outlinePoints(cf: CFrame, shape: string, radius: number, angle: number, width: number): { Vector3 }
	local points: { Vector3 } = {}
	if shape == "Line" then
		local corners: { Vector3 } = { Vector3.new(-width / 2, 0, 0), Vector3.new(-width / 2, 0, -radius), Vector3.new(width / 2, 0, -radius), Vector3.new(width / 2, 0, 0), Vector3.new(-width / 2, 0, 0) }
		for _, p in corners do
			local world: Vector3 = cf:PointToWorldSpace(p)
			table.insert(points, world)
		end
		return points
	end
	local sweep = if shape == "Circle" then 360 else angle
	local count = math.max(6, math.ceil(sweep / 12))
	for i = 0, count do
		local theta = math.rad(-sweep / 2 + sweep * i / count)
		local world: Vector3 = cf:PointToWorldSpace(Vector3.new(math.sin(theta) * radius, 0, -math.cos(theta) * radius))
		table.insert(points, world)
	end
	return points
end

local TELEGRAPH_LIFT = 0.2 -- studs between the ground and the centre of an indicator

-- Height of whatever is drawn under `position`: the court floor, or terrain if it rises above it.
-- The server sends zones a quarter stud above the court, which is the fallback if nothing is hit.
local function groundHeight(position: Vector3): number
	local surfaces: { Instance } = { workspace.Terrain }
	local arena = workspace:FindFirstChild("OzArena")
	local floor = arena and arena:FindFirstChild("Floor")
	if floor then
		table.insert(surfaces, floor)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = surfaces
	local hit = workspace:Raycast(position + Vector3.new(0, 8, 0), Vector3.new(0, -24, 0), params)
	return if hit then hit.Position.Y else position.Y - 0.25
end

local function telegraph(p: Bridge.BossPayload)
	local cf, shape, radius = p.cframe, p.shape, p.radius
	if not cf or not shape or not radius then
		return
	end
	local duration = p.duration or 1
	local color = if p.unblockable then RED else AMBER
	local holder = Instance.new("Folder")
	holder.Name = "Telegraph"
	holder.Parent = telegraphs
	Debris:AddItem(holder, duration + 0.1)

	local lifted = cf + Vector3.new(0, groundHeight(cf.Position) + TELEGRAPH_LIFT - cf.Position.Y, 0)
	local angle, width = p.angle or 360, p.width or 0
	local outline = outlinePoints(lifted, shape, radius, angle, width)
	local origin = lifted.Position

	for i = 1, #outline - 1 do
		local a, b = outline[i], outline[i + 1]
		if shape ~= "Line" then
			triangle(origin, a, b, color, 0.86, holder)
		end
		local edge, size = segment(a, b, 0.3)
		local line = part(size, edge, color, 0.15)
		line.Parent = holder
	end
	if shape == "Arc" then
		for _, tip in { outline[1], outline[#outline] } do
			local edge, size = segment(origin, tip, 0.3)
			part(size, edge, color, 0.15).Parent = holder
		end
	end

	-- A bright front grows from the origin and reaches the border exactly when damage lands.
	local info = TweenInfo.new(duration, Enum.EasingStyle.Linear)
	if shape == "Line" then
		local fill = part(Vector3.new(width, 0.06, 0.1), lifted, color, 0.6)
		fill.Parent = holder
		TweenService:Create(fill, info, { Size = Vector3.new(width, 0.06, radius), CFrame = lifted * CFrame.new(0, 0, -radius / 2) }):Play()
	else
		for i = 1, #outline - 1 do
			local edge, size = segment(outline[i], outline[i + 1], 0.6)
			local front = part(Vector3.new(0.1, 0.14, 0.1), CFrame.new(origin) * edge.Rotation, color, 0.35)
			front.Parent = holder
			TweenService:Create(front, info, { Size = size, CFrame = edge }):Play()
		end
	end
	SoundController.play("Windup", origin)
end

local function strike(p: Bridge.BossPayload)
	if p.shape == "None" then
		telegraphs:ClearAllChildren()
		return
	end
	local cf, shape, radius = p.cframe, p.shape, p.radius
	if not cf or not shape or not radius then
		return
	end
	local center = if shape == "Circle" then cf.Position else (cf * CFrame.new(0, 0, -radius * 0.55)).Position
	local points = outlinePoints(cf, shape, radius, p.angle or 360, p.width or 0)
	for _, point in points do
		VFXSoundController.sparks(point + Vector3.new(0, 0.5, 0), Color3.fromRGB(214, 174, 112), 5)
	end
	burst(center + Vector3.new(0, 0.5, 0), Color3.fromRGB(255, 190, 110), 8)
	SoundController.play("Slam", center)
	local character = Players.LocalPlayer.Character
	if character then
		local distance = (character:GetPivot().Position - center).Magnitude
		CameraController.shake(math.clamp(1.1 - distance / 50, 0, 0.9))
	end
end

local function shockwave(p: Bridge.BossPayload)
	local cf = p.cframe
	if not cf then
		return
	end
	local parts: { BasePart } = {}
	for _ = 1, 48 do
		local chunk = part(Vector3.new(1, 2, 2), cf, Color3.fromRGB(222, 182, 118), 0.3)
		chunk.Material = Enum.Material.Sand
		chunk.Parent = workspace
		table.insert(parts, chunk)
	end
	table.insert(waves, { origin = cf.Position, radius = p.radius or 1, limit = p.width or 40, speed = p.speed or 35, parts = parts })
end

local function stepWaves(dt: number)
	for i = #waves, 1, -1 do
		local wave = waves[i]
		wave.radius += wave.speed * dt
		if wave.radius >= wave.limit then
			for _, p in wave.parts do
				p:Destroy()
			end
			table.remove(waves, i)
			continue
		end
		local count = #wave.parts
		local length = 2 * math.pi * wave.radius / count
		for index, p in wave.parts do
			local theta = 2 * math.pi * index / count
			local position = wave.origin + Vector3.new(math.sin(theta) * wave.radius, 0.8, math.cos(theta) * wave.radius)
			p.Size = Vector3.new(length, 1.6 + math.sin(index * 2.3) * 0.5, 1.4)
			p.CFrame = CFrame.lookAt(position, Vector3.new(wave.origin.X, position.Y, wave.origin.Z))
		end
	end
end

-- ---------- replicated combat events ----------
local function onHit(p: Bridge.HitPayload)
	local character = Players.LocalPlayer.Character
	local position, attacker, target = p.position, p.attacker, p.target
	local toMe = character ~= nil and target == character
	local byMe = character ~= nil and attacker == character
	local kind = p.kind

	if kind == "Swing" then
		SoundController.play(if p.heavy then "HeavySwing" else "Swing", position)
	elseif kind == "Roll" then
		if not byMe then
			SoundController.play("Dodge", position)
			local root = attacker and attacker:FindFirstChild("HumanoidRootPart")
			if attacker and root and root:IsA("BasePart") then
				local dir = attacker:GetAttribute("OZ_Dir")
				local heading = if typeof(dir) == "Vector3" then dir else Vector3.zero
				VFXSoundController.dashWind(root, heading)
				VFXSoundController.dustKick(root, heading)
			end
		end
	elseif kind == "Hit" then
		local wasPredicted = byMe and target ~= nil and os.clock() - (predicted[target] or -10) < 0.6
		if not wasPredicted then
			VFXSoundController.sparks(position, PALE, 14)
		end
		impact(attacker, target, position, p.heavy == true, not wasPredicted)
		if target then
			VFXSoundController.flash(target, if p.heavy then RED else Color3.fromRGB(255, 240, 220), if p.heavy then 0.3 else 0.14)
		end
		HudController.number(position, tostring(p.amount or 0), if toMe then RED else PALE, p.heavy)
		if toMe then
			CameraController.shake(if p.heavy then 0.8 else 0.5)
		elseif byMe and p.heavy then
			CameraController.shake(0.45)
		end
	elseif kind == "Block" then
		VFXSoundController.sparks(position, STEEL, 24)
		SoundController.play("Block", position)
		HudController.number(position, "BLOCK", STEEL)
		if toMe then
			CameraController.shake(0.35)
		end
	elseif kind == "Parry" then
		burst(position, Color3.fromRGB(255, 240, 180), 7)
		VFXSoundController.sparks(position, GOLD, 45)
		SoundController.play("Parry", position)
		HudController.number(position, "PARRY!", GOLD, true)
		if target then
			VFXSoundController.flash(target, GOLD, 0.45)
		end
		if toMe or byMe then
			CameraController.shake(0.55)
			CameraController.punch(-5)
		end
	elseif kind == "GuardBreak" then
		burst(position, AMBER, 5)
		SoundController.play("GuardBreak", position)
		HudController.number(position, "GUARD BREAK", AMBER, true)
		if target then
			VFXSoundController.flash(target, RED, 0.5)
		end
	elseif kind == "Stagger" then
		HudController.number(position, "STAGGER", AMBER, true)
		SoundController.play("HeavyImpact", position)
	elseif kind == "Evade" then
		HudController.number(position, "EVADE", STEEL)
	elseif kind == "Telegraph" and target then
		VFXSoundController.flash(target, RED, p.amount or 0.7)
		HudController.number(position, "!", RED, true)
		SoundController.play("Windup", position)
	end
end

local function onBoss(p: Bridge.BossPayload)
	if p.type == "Telegraph" then
		telegraph(p)
	elseif p.type == "Strike" then
		strike(p)
	elseif p.type == "Shockwave" then
		shockwave(p)
	elseif p.type == "Phase" then
		SoundController.play("Roar")
		CameraController.shake(1)
		TweenService:Create(tint, TweenInfo.new(p.duration or 3), { TintColor = Color3.fromRGB(255, 214, 178), Contrast = 0.12 }):Play()
	elseif p.type == "Defeated" or p.type == "Reset" then
		TweenService:Create(tint, TweenInfo.new(2), { TintColor = Color3.new(1, 1, 1), Contrast = 0 }):Play()
		if p.type == "Defeated" then
			SoundController.play("Victory")
		end
	end
end

function VFXSoundController.Init()
	telegraphs = Instance.new("Folder")
	telegraphs.Name = "OzTelegraphs"
	telegraphs.Parent = workspace
	tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "OzPhaseTint"
	tint.Parent = Lighting
	janitor:Add(telegraphs)
	janitor:Add(tint)
end

function VFXSoundController.Start()
	janitor:Add(Bridge.onHit(onHit))
	janitor:Add(Bridge.onBoss(onBoss))
	janitor:Add(RunService.RenderStepped:Connect(stepWaves))
	janitor:Add(RunService.RenderStepped:Connect(iridescence))
end

function VFXSoundController.Destroy()
	janitor:Cleanup()
end

return VFXSoundController
