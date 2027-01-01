--!strict
-- What the Wastes bosses look like when they attack: ground telegraphs, sand geysers, dive shadows,
-- feather volleys, the screech distortion, the sandstorm ring, vortex dust and death dust.
-- Purely cosmetic: the server decides every hit.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local BossDatabase = require(Shared.Data.BossDatabase)
local CameraController = require(script.Parent.Parent.CameraController)
local SoundController = require(script.Parent.Parent.SoundController)

local DANGER = Color3.fromRGB(255, 120, 40)
local CRACK = Color3.fromRGB(255, 200, 90)
local SAND = Color3.fromRGB(214, 178, 120)
local SHADOW = Color3.fromRGB(12, 8, 6)
local PALE = Color3.fromRGB(120, 235, 205)
local STORM_SEGMENTS = 36

type Effect = {
	born: number,
	life: number,
	parts: { BasePart },
	update: ((age: number, dt: number) -> ())?,
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local effects: { Effect } = {}
local storm: { BasePart } = {}
local stormRadius, stormGoal = 0, 0
local stormCentre = Vector3.zero
local screechUntil = 0
local distortion: ColorCorrectionEffect? = nil
local blur: BlurEffect? = nil
local folder: Folder

local DesolationBossFX = {}

local function part(size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Parent = folder
	return p
end

local function disc(position: Vector3, radius: number, color: Color3, material: Enum.Material, transparency: number, lift: number): Part
	local p = part(Vector3.new(0.2, radius * 2, radius * 2), CFrame.new(position + Vector3.new(0, lift, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color, material, transparency)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function effect(life: number, parts: { BasePart }, update: ((number, number) -> ())?)
	table.insert(effects, { born = os.clock(), life = life, parts = parts, update = update })
end

local function burst(position: Vector3, count: number, speed: number, size: number, color: Color3)
	local anchor = part(Vector3.one, CFrame.new(position), color, Enum.Material.Sand, 1)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Transparency = NumberSequence.new(0.2, 1)
	emitter.Lifetime = NumberRange.new(0.6, 1.6)
	emitter.Speed = NumberRange.new(speed * 0.4, speed)
	emitter.SpreadAngle = Vector2.new(55, 55)
	emitter.Acceleration = Vector3.new(0, -25, 0)
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(count)
	effect(1.8, { anchor })
end

-- Shake falls off with distance, so a slam across the arena is felt but not blinding.
local function quake(position: Vector3, strength: number)
	local camera = workspace.CurrentCamera
	if camera then
		local distance = (camera.CFrame.Position - position).Magnitude
		CameraController.shake(strength * math.clamp(1 - (distance - 20) / 90, 0, 1))
	end
end

---------------------------------------------------------------- telegraphs

local function circle(position: Vector3, radius: number, duration: number)
	local rim = disc(position, radius, DANGER, Enum.Material.Neon, 0.75, 0.15)
	local core = disc(position, 0.5, DANGER, Enum.Material.Neon, 0.45, 0.25)
	effect(duration + 0.1, { rim, core }, function(age)
		local t = math.clamp(age / duration, 0.05, 1)
		core.Size = Vector3.new(0.2, radius * 2 * t, radius * 2 * t) -- full means now
	end)
end

local function arc(at: CFrame, radius: number, angle: number, duration: number)
	local slices = 14
	local parts: { BasePart } = {}
	local width = 2 * radius * math.tan(math.rad(angle / slices / 2))
	for i = 1, slices do
		local turn = math.rad(-angle / 2 + (i - 0.5) * angle / slices)
		table.insert(parts, part(Vector3.new(width * 0.8, 0.2, radius - 4),
			at * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0.2, -(radius + 4) / 2), DANGER, Enum.Material.Neon, 0.7))
	end
	effect(duration + 0.1, parts, function(age)
		for _, p in parts do
			p.Transparency = 0.85 - 0.45 * math.clamp(age / duration, 0, 1)
		end
	end)
end

local function line(from: Vector3, to: Vector3, width: number, duration: number)
	local length = (to - from).Magnitude
	if length < 1 then
		return
	end
	local strip = part(Vector3.new(width, 0.2, length), CFrame.lookAt(from, to) * CFrame.new(0, 0.2, -length / 2), DANGER, Enum.Material.Neon, 0.8)
	effect(duration + 0.1, { strip }, function(age)
		strip.Transparency = 0.85 - 0.45 * math.clamp(age / duration, 0, 1)
	end)
end

-- Glowing cracks for the whole warning, then the column of sand.
local function geyser(position: Vector3, radius: number, warning: number)
	local cracks: { BasePart } = {}
	for i = 1, 5 do
		local turn = CFrame.new(position + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, i * 1.26 + position.X, 0)
		local inner = turn * CFrame.new(0, 0, -radius * 0.25)
		table.insert(cracks, part(Vector3.new(0.35, 0.15, radius * 0.6), inner, CRACK, Enum.Material.Neon, 0.8))
		table.insert(cracks, part(Vector3.new(0.2, 0.15, radius * 0.55),
			inner * CFrame.new(0, 0, -radius * 0.45) * CFrame.Angles(0, 0.6, 0), CRACK, Enum.Material.Neon, 0.8))
	end
	table.insert(cracks, disc(position, radius, CRACK, Enum.Material.Neon, 0.9, 0.1))
	local erupted = false
	effect(warning + 0.05, cracks, function(age)
		local t = math.clamp(age / warning, 0, 1)
		for _, c in cracks do
			c.Transparency = 0.85 - 0.8 * t
		end
		if not erupted and age >= warning then
			erupted = true
			local column = disc(position, radius * 0.75, SAND, Enum.Material.Sand, 0.15, 0)
			effect(0.7, { column }, function(rise)
				local height = 20 * math.sin(math.clamp(rise / 0.7, 0, 1) * math.pi)
				column.Size = Vector3.new(math.max(0.2, height), radius * 1.5, radius * 1.5)
				column.CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
				column.Transparency = 0.15 + rise
			end)
			burst(position + Vector3.new(0, 1, 0), 30, 38, 2.4, SAND)
			quake(position, 0.25)
		end
	end)
end

local function slamDust(position: Vector3, radius: number)
	local ring = disc(position, 2, SAND, Enum.Material.Sand, 0.35, 0.4)
	effect(0.6, { ring }, function(age)
		local size = 2 * (2 + (radius + 6) * age / 0.6)
		ring.Size = Vector3.new(0.6, size, size)
		ring.Transparency = 0.35 + age
	end)
	burst(position + Vector3.new(0, 1, 0), 45, 30, 3, SAND)
	quake(position, 0.6)
end

-- Follows the prey while the dive is still undecided.
local function shadow(target: Model, radius: number, duration: number)
	local root = target.PrimaryPart or target:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local function ground(): Vector3
		return Vector3.new(root.Position.X, math.max(0, root.Position.Y - 3), root.Position.Z)
	end
	local blot = disc(ground(), radius * 0.4, SHADOW, Enum.Material.SmoothPlastic, 0.5, 0.2)
	effect(duration, { blot }, function(age)
		local size = 2 * radius * (0.4 + 0.6 * math.clamp(age / duration, 0, 1))
		blot.Size = Vector3.new(0.2, size, size)
		blot.Transparency = 0.55 - 0.35 * math.clamp(age / duration, 0, 1)
		blot.CFrame = CFrame.new(ground() + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	end)
end

local function feathers(origin: Vector3, directions: { Vector3 }, speed: number, duration: number)
	local parts: { BasePart } = {}
	for _, direction in directions do
		table.insert(parts, part(Vector3.new(0.8, 0.25, 3.4), CFrame.lookAt(origin, origin + direction),
			Color3.fromRGB(190, 84, 60), Enum.Material.Neon, 0))
	end
	effect(duration, parts, function(age)
		for i, p in parts do
			local direction = directions[i]
			local at = origin + direction * speed * age - Vector3.new(0, math.min(1.5, age * 3), 0)
			p.CFrame = CFrame.lookAt(at, at + direction) * CFrame.Angles(0, 0, age * 9)
		end
	end)
end

---------------------------------------------------------------- screech and storm

local function endScreech()
	screechUntil = 0
	if distortion then
		distortion:Destroy()
		distortion = nil
	end
	if blur then
		blur:Destroy()
		blur = nil
	end
	CameraController.setFov(70)
end

local function screech(position: Vector3, range: number, duration: number)
	local ring = disc(position, 2, PALE, Enum.Material.ForceField, 0.3, 3)
	effect(0.7, { ring }, function(age)
		local size = 2 * range * age / 0.7
		ring.Size = Vector3.new(1.5, size, size)
	end)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or (root.Position - position).Magnitude > range then
		return
	end
	endScreech()
	screechUntil = os.clock() + duration
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "OzScreech"
	tint.Parent = Lighting
	distortion = tint
	local haze = Instance.new("BlurEffect")
	haze.Name = "OzScreechBlur"
	haze.Size = 10
	haze.Parent = Lighting
	blur = haze
	CameraController.shake(1)
end

local function clearStorm()
	for _, wall in storm do
		wall:Destroy()
	end
	table.clear(storm)
	stormRadius, stormGoal = 0, 0
end

-- A standing ring of sand that closes in to `radius`; beyond it the arena is lost to view.
local function sandstorm(centre: Vector3, radius: number, outer: number)
	stormCentre, stormGoal = centre, radius
	if #storm > 0 then
		return
	end
	stormRadius = outer
	for i = 1, STORM_SEGMENTS do
		local wall = part(Vector3.new(1, 34, 1), CFrame.new(centre), SAND, Enum.Material.Sand, 0.45)
		wall.Name = "Storm"
		if i % 2 == 0 then
			local emitter = Instance.new("ParticleEmitter")
			emitter.Color = ColorSequence.new(SAND)
			emitter.Size = NumberSequence.new(7, 11)
			emitter.Transparency = NumberSequence.new(0.5, 1)
			emitter.Lifetime = NumberRange.new(1, 2)
			emitter.Speed = NumberRange.new(4, 10)
			emitter.Rate = 7
			emitter.Parent = wall
		end
		table.insert(storm, wall)
	end
end

local function updateStorm(now: number, dt: number)
	if #storm == 0 then
		return
	end
	stormRadius += math.clamp(stormGoal - stormRadius, -6 * dt, 6 * dt)
	local width = 2 * math.pi * stormRadius / STORM_SEGMENTS * 1.05
	for i, wall in storm do
		local angle = i / STORM_SEGMENTS * math.pi * 2 + now * 0.12
		local at = stormCentre + Vector3.new(math.cos(angle) * stormRadius, 12 + math.sin(now * 3 + i) * 2, math.sin(angle) * stormRadius)
		wall.Size = Vector3.new(width, 30, 2)
		wall.CFrame = CFrame.lookAt(at, Vector3.new(stormCentre.X, at.Y, stormCentre.Z))
	end
end

---------------------------------------------------------------- death and vortexes

local function dissolve(position: Vector3, duration: number)
	local emitted = 0
	local anchor = part(Vector3.one, CFrame.new(position), SAND, Enum.Material.Sand, 1)
	effect(duration + 1, { anchor }, function(age)
		if age < duration and age >= emitted * 0.3 then
			emitted += 1
			local offset = Vector3.new(math.sin(emitted * 2.4) * 8, 3 + (emitted % 5) * 4, math.cos(emitted * 1.7) * 6)
			burst(position + offset, 30, 14, 2.6, SAND)
		end
	end)
	quake(position, 0.8)
end

local function dressVortex(model: Instance)
	for _, band in model:GetChildren() do
		if band:IsA("BasePart") and not band:FindFirstChild("OzDust") then
			local emitter = Instance.new("ParticleEmitter")
			emitter.Name = "OzDust"
			emitter.Color = ColorSequence.new(SAND)
			emitter.Size = NumberSequence.new(1.6, 0)
			emitter.Transparency = NumberSequence.new(0.3, 1)
			emitter.Lifetime = NumberRange.new(0.4, 0.9)
			emitter.Speed = NumberRange.new(3, 9)
			emitter.SpreadAngle = Vector2.new(180, 180)
			emitter.Rate = 14
			emitter.Parent = band
		end
	end
end

---------------------------------------------------------------- dispatch

local function drop(index: number)
	for _, p in effects[index].parts do
		p:Destroy()
	end
	table.remove(effects, index)
end

local function clear()
	for i = #effects, 1, -1 do
		drop(i)
	end
end

local function onEncounter(p: Bridge.EncounterPayload)
	local kind, position = p.kind, p.position
	local winged = p.boss == "ankh_vor"
	local radius, duration = p.radius or 6, p.duration or 1
	if kind == "Clear" or kind == "Hide" then
		-- the other arena's housekeeping must not wipe the fight you are in
		local mine = player:GetAttribute("OZ_Arena")
		local entry = if p.boss then BossDatabase.get(p.boss) else nil
		if mine and entry and entry.arenaId ~= mine then
			return
		end
	end
	if kind == "Clear" then
		clear()
		endScreech()
	elseif kind == "Hide" or kind == "Felled" then
		clear()
		clearStorm()
		endScreech()
	elseif kind == "Circle" and position then
		SoundController.play(if winged then "Wingbeat" else "SandRumble", position)
		circle(position, radius, duration)
	elseif kind == "Arc" and p.cframe then
		SoundController.play(if winged then "Wingbeat" else "StoneDraw", p.cframe.Position)
		arc(p.cframe, radius, p.angle or 90, duration)
	elseif kind == "Line" and p.points then
		SoundController.play(if winged then "DiveWarning" else "StoneDraw", p.points[1], 0.86)
		line(p.points[1], p.points[2], p.width or 6, duration)
	elseif kind == "Geyser" and p.points then
		if p.points[1] then SoundController.play("SandRumble", p.points[1], 1.15) end
		for _, point in p.points do
			geyser(point, radius, duration)
		end
	elseif kind == "Slam" and position then
		SoundController.play(if winged then "DiveStrike" else "SentrySlam", position)
		slamDust(position, radius)
	elseif kind == "Shadow" and p.target then
		SoundController.play("DiveWarning", p.target:GetPivot().Position + Vector3.new(0, 9, 0))
		shadow(p.target, radius, duration)
	elseif kind == "Feathers" and position and p.points then
		SoundController.play("FeatherVolley", position)
		feathers(position, p.points, p.speed or 55, duration)
	elseif kind == "Screech" and position then
		SoundController.play("Screech", position)
		screech(position, radius, duration)
	elseif kind == "Storm" and position then
		sandstorm(position, radius, p.length or radius + 18)
	elseif kind == "Phase" and position then
		SoundController.play(if winged then "Screech" else "SandRumble", position, 0.82)
		slamDust(position, 24)
	elseif kind == "Death" and position then
		clearStorm()
		endScreech()
		SoundController.play(if winged then "Wingbeat" else "Crumble", position, 0.7)
		dissolve(position, duration)
	end
end

local function update(dt: number)
	local now = os.clock()
	local index = 1
	while index <= #effects do
		local current = effects[index]
		local age = now - current.born
		if current.update then
			current.update(age, dt)
		end
		-- updates may spawn further effects; those are appended, never inserted before us
		if age >= current.life then
			drop(index)
		else
			index += 1
		end
	end
	updateStorm(now, dt)
	if screechUntil > 0 then
		local left = screechUntil - now
		if left <= 0 then
			endScreech()
		elseif distortion and blur then
			local wobble = math.sin(now * 18) * math.min(1, left)
			distortion.Saturation = -0.5 * math.min(1, left)
			distortion.Contrast = 0.15 * wobble
			blur.Size = 8 * math.min(1, left) + math.abs(wobble) * 4
			CameraController.setFov(70 + wobble * 5)
		end
	end
end

function DesolationBossFX.Init()
	folder = janitor:Add(Instance.new("Folder"))
	folder.Name = "OzBossFX"
	folder.Parent = workspace
end

function DesolationBossFX.Start()
	janitor:Add(Bridge.onEncounter(onEncounter))
	janitor:Add(RunService.Heartbeat:Connect(update))
	janitor:Add(CollectionService:GetInstanceAddedSignal("OZ_Vortex"):Connect(dressVortex))
	for _, model in CollectionService:GetTagged("OZ_Vortex") do
		dressVortex(model)
	end
	janitor:Add(player.CharacterRemoving:Connect(function()
		clearStorm()
		endScreech()
	end))
end

function DesolationBossFX.Destroy()
	clear()
	clearStorm()
	endScreech()
	janitor:Cleanup()
end

return DesolationBossFX
