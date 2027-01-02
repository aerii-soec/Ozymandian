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
local Hostiles=require(Shared.Data.Hostiles)
local Skills=require(Shared.Data.Skills)
local Assets = require(Shared.Config.AssetIds)
local Config = require(Shared.Config.CombatConfig)
local Presentation = require(Shared.Config.CombatPresentation)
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
type Contact = { at: number, position: Vector3 }
local contacts: { [Model]: Contact } = setmetatable({}, { __mode = "k" }) :: any
local impactTimes: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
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

-- A single pull node moves the two bowstring segments and the nocked shaft together.
function VFXSoundController.draw(weapon:Instance, class:string?, amount:number, nocked:boolean)
	local handle=weapon:FindFirstChild("Grip")
	if not handle then return end
	if class=="Bow" or not class then
		local node=handle:FindFirstChild("Bowstring")
		local tip=handle:FindFirstChild("Arrowhead")
		local shaft=handle:FindFirstChild("DrawnArrow")
		if node and node:IsA("Attachment") and tip and tip:IsA("Attachment") and shaft and shaft:IsA("Beam") then
			local pull=amount*amount*(3-2*amount)
			node.Position=Vector3.new(-.15*pull,0,1.14+1.15*pull)
			tip.Position=Vector3.new(0,0,-1.6+1.15*pull)
			shaft.Enabled=nocked
			return
		end
	end
	local core=weapon:FindFirstChild("Core")
	if core and core:IsA("BasePart") then
		local glow=core:FindFirstChild("Channel")
		if not glow and amount>0 then
			local light=Instance.new("PointLight")
			light.Name="Channel"
			light.Color=if class=="Staff" then Color3.fromRGB(117,216,255) else AMBER
			light.Shadows=false
			light.Range=4
			light.Brightness=0
			light.Parent=core
			glow=light
		end
		if glow and glow:IsA("PointLight") then
			glow.Enabled=amount>.03
			glow.Brightness=1.5*amount*amount
		end
	end
end

-- OzShot is a stationary, invisible server lifetime token. Every visible piece is local,
-- travels along the published tangent, and is removed with the token on impact or cancel.
local function flight(token:Instance)
	if token.Name~="OzShot" or not token:IsA("BasePart") then return end
	local camera=workspace.CurrentCamera
	if not camera or (camera.CFrame.Position-token.Position).Magnitude>190 then return end
	if token:GetAttribute("OZ_Encounter")~=Players.LocalPlayer:GetAttribute("OZ_Encounter") then return end
	local stamp=token:GetAttribute("Launch")
	local speed=token:GetAttribute("FlightSpeed")
	local limit=token:GetAttribute("Distance")
	if type(stamp)~="number" or type(speed)~="number" or type(limit)~="number" or speed<=0 then return end
	local family=token:GetAttribute("Family")
	local arrow=family=="Bow"
	local glass=family=="Staff"
	local power=if token:GetAttribute("Power") then 1.34 else 1
	local tintColor=token.Color
	local elapsed=math.max(0,workspace:GetServerTimeNow()-stamp)
	local duration=limit/speed-elapsed
	if duration<=0 then return end
	local origin=token.CFrame
	local lean=if arrow then 0 else .72
	local function piece(size:Vector3, offset:CFrame, color:Color3, transparency:number, wedge:boolean?):BasePart
		local start=origin*CFrame.new(0,0,-elapsed*speed)*offset
		local p=part(size,start,color,transparency,if wedge then "WedgePart" else nil)
		p.Name="Flight"
		p.Parent=token
		local finish=origin*CFrame.new(0,0,-limit)*offset
		TweenService:Create(p,TweenInfo.new(duration,Enum.EasingStyle.Linear),{CFrame=finish}):Play()
		Debris:AddItem(p,duration+.05)
		return p
	end
	local width=if arrow then .085 elseif glass then .21 else .30
	local core=piece(Vector3.new(width*power,width*power,if arrow then 2.6 elseif glass then 1.85 else 1.1),
		CFrame.Angles(0,0,lean),if arrow then PALE else Color3.fromRGB(255,248,211),.02)
	local a,b=Instance.new("Attachment"),Instance.new("Attachment")
	a.Position,b.Position=Vector3.new(-width*power,0,0),Vector3.new(width*power,0,0)
	a.Parent,b.Parent=core,core
	local ribbon=Instance.new("Trail")
	ribbon.Attachment0,ribbon.Attachment1=a,b
	ribbon.Color=ColorSequence.new(tintColor,if glass then STEEL else RED)
	ribbon.FaceCamera=true
	ribbon.Lifetime=if arrow then .055 else .108
	ribbon.LightEmission=.75
	ribbon.Transparency=NumberSequence.new(if arrow then .52 else .2,1)
	ribbon.WidthScale=NumberSequence.new(1,0)
	ribbon.Parent=core
	if (camera.CFrame.Position-token.Position).Magnitude>105 then return end
	if arrow then
		for _,s in {-1,1} do
			piece(Vector3.new(.055,.18,.57),CFrame.new(0,.09*s,1.02)*CFrame.Angles(0,0,if s<0 then math.pi else 0),AMBER,.14,true)
		end
	elseif glass then
		for i=1,3 do
			piece(Vector3.new(.14,.3,1.63)*power,CFrame.Angles(0,0,i*math.pi*2/3)*CFrame.new(0,.18*power,.18),tintColor,.27,true)
		end
	else
		for _,s in {-1,1} do
			piece(Vector3.new(.16,.24,1.26)*power,CFrame.new(.18*s,0,.46)*CFrame.Angles(.09,s*.23,.6),tintColor,.16,true)
		end
	end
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

-- Trace points refine the position of a confirmed hit. They never predict its outcome.
function VFXSoundController.traceContact(target: Model, position: Vector3)
	contacts[target] = { at = os.clock(), position = position }
end

function VFXSoundController.charge(character: Model)
	local weapon = character:FindFirstChild("OzWeapon")
	local blade = weapon and weapon:FindFirstChild("Blade")
	local tip = blade and blade:FindFirstChild("TrailTip")
	if tip and tip:IsA("Attachment") then
		VFXSoundController.sparks(tip.WorldPosition, GOLD, 8)
		burst(tip.WorldPosition, PALE, 1.7)
	end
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

function VFXSoundController.dodge(root: BasePart, heading: Vector3, airDash: boolean, action: string?)
	local dir = if heading.Magnitude > 0.05 then heading.Unit else -root.CFrame.LookVector
	if airDash then
		SoundController.play("AirDash", root.Position)
		VFXSoundController.dashWind(root, dir)
	else
		local cue = if action == "Backstep" then "Backstep" elseif action == "Slide" then "Slide" else "Dodge"
		SoundController.play(cue, root.Position)
		VFXSoundController.dustKick(root, dir)
	end
end

local GALE = Color3.fromRGB(95, 233, 220)
local EMBER = Color3.fromRGB(255, 115, 39)
local RUSSET = Color3.fromRGB(148, 64, 36)
local STRAW = Color3.fromRGB(216, 162, 83)

-- Only rebuild a trail's color sequence on the leading edge of a cut.
function VFXSoundController.trail(weapon: Instance?, class: string?, action: string?, live: boolean)
	local blade = weapon and weapon:FindFirstChild("Blade")
	local trail = blade and blade:FindFirstChild("SwingTrail")
	if not trail or not trail:IsA("Trail") or trail.Enabled == live then return end
	if live then
		local attack = action and Config.Attacks[action]
		local heavy = attack ~= nil and attack.heavy
		local color = if action == "ArtGale" then GALE elseif action == "Rebuke" then GOLD
			elseif heavy then EMBER elseif action == "Light3" then AMBER elseif class == "Dagger" then STEEL else PALE
		trail.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		trail.Lifetime = Presentation.style(class).trail + (if heavy then 0.045 else 0)
	end
	trail.Enabled = live
end

-- Two short, tapered lines at the point of contact. Face them towards the camera
-- so that a perfect parry is visible even when viewed along the swing.
local function glint(position: Vector3, color: Color3, extent: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local cf = CFrame.new(position) * camera.CFrame.Rotation
	for i = 1, 2 do
		local axis = if i == 1 then 0.55 else -1.02
		local streak = part(Vector3.new(0.6, 0.19, 0.11), cf * CFrame.Angles(0, 0, axis), color, 0.06)
		streak.Parent = workspace
		TweenService:Create(streak, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
			Size = Vector3.new(if i == 1 then extent else extent * 0.57, 0.025, 0.025), Transparency = 1,
		}):Play()
		Debris:AddItem(streak, 0.2)
	end
end

local function impact(attacker: Model?, target: Model?, position: Vector3, heavy: boolean, action: string?)
	local boss = target and target:GetAttribute("OZ_StoryBoss")
	local feather = boss == "ankh_vor"
	local stone = boss == "khem_ra" or (target ~= nil and CollectionService:HasTag(target, "OZ_Boss"))
	local wood = target ~= nil and (target.Name == "Straw Sentinel" or target.Name == "Ashen Duelist")
	local family = attacker and attacker:GetAttribute("OZ_WeaponClass")
	local blunt = attacker ~= nil and (family=="Great" or family=="Warhammer" or family=="Mace"
		or CollectionService:HasTag(attacker, "OZ_Boss"))
	local emphatic = heavy or action == "Light3" or action == "Rebuke"
	local cue = if feather then "FeatherHit" elseif stone then "StoneHit" elseif wood then "WoodHit"
		elseif blunt then "Blunt" else "Flesh"
	local tintColor = if feather then RUSSET elseif stone then STONE elseif wood then STRAW else BLOOD
	local edge = if family=="Staff" then GALE elseif family=="Catalyst" then AMBER elseif family=="Bow" then PALE
		elseif action == "ArtGale" then GALE elseif action == "Rebuke" then GOLD
		elseif stone then AMBER elseif wood then STRAW else PALE

	-- One impact mix per attacker per sweep, even when every target gets its own hit particles.
	local now = os.clock()
	if not attacker or now - (impactTimes[attacker] or -1) >= 0.065 then
		if attacker then impactTimes[attacker] = now end
		SoundController.play(cue, position, if heavy then 0.82 else 1)
		if emphatic then SoundController.play("BodyThud", position, if heavy then 0.95 else 1.2) end
	end
	VFXSoundController.sparks(position, edge, if emphatic then 20 elseif stone then 14 else 8)
	if emphatic then glint(position, edge, if heavy then 6 else 4) end
	if target then
		local root = attacker and attacker:FindFirstChild("HumanoidRootPart")
		local away = if root and root:IsA("BasePart") then (position - root.Position) * Vector3.new(1, 0, 1) else Vector3.zero
		VFXSoundController.splatter(position, away, tintColor, if emphatic then 20 else 11)
		VFXSoundController.flash(target, if emphatic then edge else Color3.fromRGB(255, 240, 220), if emphatic then 0.19 else 0.1)
	end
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
	local color = if p.type=="Skill" then Color3.fromRGB(119,211,234) elseif p.unblockable then RED else AMBER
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

	local camera = workspace.CurrentCamera
	if not toMe and not byMe and camera and (position - camera.CFrame.Position).Magnitude > 165 then return end

	if byMe and target and kind ~= "Swing" then
		local contact = contacts[target]
		contacts[target] = nil
		if kind == "Hit" and contact and os.clock() - contact.at < 0.15
			and (contact.position - position).Magnitude < 4 then
			position = contact.position
		end
	end
	if byMe or toMe then
		local _, strength, punch = Presentation.response(kind, p.heavy == true, p.action)
		if strength > 0 then
			local source = if toMe then attacker else target
			local root = source and source:FindFirstChild("HumanoidRootPart")
			local origin = if root and root:IsA("BasePart") then root.Position else position
			local hurt = (toMe and kind == "Hit") or (byMe and kind == "Parry")
			CameraController.impact(origin, if hurt then strength * 1.2 else strength, if hurt then math.abs(punch) else punch)
		end
	end

	if kind=="HostileShot" and p.direction and attacker then
		local dir=p.direction
		local length=p.amount or 55
		local params=RaycastParams.new()
		params.FilterDescendantsInstances={attacker}
		params.RespectCanCollide=true
		local wall=workspace:Raycast(position,dir*length,params)
		if wall then length=wall.Distance end
		local bolt=part(Vector3.new(0.16,0.16,2),CFrame.lookAt(position,position+dir),if p.action=="Glass dart" then PALE else AMBER,0.08)
		bolt.Parent=workspace
		TweenService:Create(bolt,TweenInfo.new(length/54,Enum.EasingStyle.Linear),{CFrame=bolt.CFrame+dir*length}):Play()
		Debris:AddItem(bolt,length/54)
	elseif kind=="Telegraph" and attacker and attacker:GetAttribute("OZ_Hostile") then
		local def=Hostiles[attacker:GetAttribute("OZ_Hostile")]
		local camera=workspace.CurrentCamera
		if not def or not camera or (camera.CFrame.Position-position).Magnitude>155 then return end
		local direction=p.direction or attacker:GetPivot().LookVector
		local sound="Windup"
		for _,a in def.attacks do
			if a.id~=p.action then continue end
			sound=a.sound
			telegraph({type="Hostile",shape=a.cue,cframe=CFrame.lookAt(position,position+direction),
				radius=a.range+a.travel,width=3.6,angle=a.arc,duration=p.amount or a.wind})
			break
		end
		if p.action=="Reveal" then
			telegraph({type="Hostile",shape="Circle",radius=5,cframe=CFrame.new(position),duration=1.25})
			VFXSoundController.sparks(position,AMBER,15)
		end
		VFXSoundController.flash(attacker,RED,p.amount or 0.7)
		HudController.number(position+Vector3.yAxis*3,p.action or "!",AMBER,true)
		SoundController.play(sound,position)
	elseif kind=="Telegraph" and attacker and p.action and Skills.ById[p.action] then
		local s=Skills.ById[p.action]
		local dir=attacker:GetPivot().LookVector
		local center=position-Vector3.new(0,2.8,0)
		telegraph({type="Skill",shape=if s.arc==360 then "Circle" elseif s.range>=70 then "Line" else "Arc",
			cframe=CFrame.lookAt(center,center+dir),radius=math.min(s.range,22),angle=s.arc,width=1.4,
			duration=s.wind+(s.hits-1)*s.gap})
		SoundController.play("Windup",position)
	elseif kind == "Swing" then
		if not byMe or Skills.ById[p.action or ""] then SoundController.swing(attacker, position, p.action, p.heavy == true) end
	elseif kind == "Roll" then
		local root = attacker and attacker:FindFirstChild("HumanoidRootPart")
		if not byMe and attacker and root and root:IsA("BasePart") then
			VFXSoundController.dodge(root, p.direction or Vector3.zero, p.airDash == true, p.action)
		end
	elseif kind == "Hit" then
		impact(attacker, target, position, p.heavy == true, p.action)
		HudController.number(position, tostring(p.amount or 0), if toMe then RED else PALE, p.heavy)
	elseif kind == "Block" then
		VFXSoundController.sparks(position, STEEL, 18)
		SoundController.play("Block", position)
		HudController.number(position, "BLOCK", STEEL)
	elseif kind == "Parry" then
		glint(position, GOLD, 9)
		burst(position, Color3.fromRGB(255, 240, 180), 5)
		VFXSoundController.sparks(position, GOLD, 36)
		SoundController.play("Parry", position)
		HudController.number(position, "PARRY!", GOLD, true)
		if target then VFXSoundController.flash(target, GOLD, 0.29) end
	elseif kind == "GuardBreak" then
		burst(position, AMBER, 5)
		VFXSoundController.sparks(position, EMBER, 24)
		SoundController.play("GuardBreak", position)
		HudController.number(position, "GUARD BREAK", AMBER, true)
		if target then VFXSoundController.flash(target, RED, 0.36) end
	elseif kind == "Stagger" then
		HudController.number(position, "STAGGER", AMBER, true)
		SoundController.play("HeavyImpact", position)
	elseif kind == "Evade" then
		HudController.number(position, "EVADE", STEEL)
		if toMe then SoundController.play("Evade", position) end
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
	janitor:Add(workspace.ChildAdded:Connect(flight))
	janitor:Add(Bridge.onHit(onHit))
	janitor:Add(Bridge.onBoss(onBoss))
	janitor:Add(RunService.RenderStepped:Connect(stepWaves))
	janitor:Add(RunService.RenderStepped:Connect(iridescence))
end

function VFXSoundController.Destroy()
	janitor:Cleanup()
	table.clear(contacts)
	table.clear(impactTimes)
	for _, wave in waves do
		for _, chunk in wave.parts do chunk:Destroy() end
	end
	table.clear(waves)
end

return VFXSoundController
