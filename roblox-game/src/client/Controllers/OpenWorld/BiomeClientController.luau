--!strict
-- Owns the sky, grade, fog, particles and ambience. Whenever the region (or its weather) changes,
-- everything eases from what is on screen to the new look along a Bézier curve, then rests, so
-- cinematics may borrow Lighting in between. Also shows the location title cards.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Biomes = require(Shared.Data.BiomeDatabase)
local Regions = require(Shared.Data.RegionDatabase)
local Weather = require(Shared.Data.WeatherDatabase)
local Assets = require(Shared.Config.AssetIds)
local SpatialMath = require(Shared.World.SpatialMath)
local Janitor = require(Shared.Util.Janitor)
local WeatherClient = require(script.Parent.WeatherClientController)

local WEATHER_BLEND = 5
local WIND = "rbxasset://sounds/action_falling.ogg"

type Look = { numbers: { [string]: number }, colors: { [string]: Color3 } }
type Layer = { emitter: ParticleEmitter, rate: number, loop: Sound, volume: number }

local NUMBERS = {
	"clockTime", "brightness", "exposure", "density", "offset", "glare", "haze", "contrast", "saturation",
	"gradeBrightness", "bloom", "bloomThreshold", "sunRays", "blur", "shimmer", "starCount", "sunSize",
	"particleScale", "speedScale", "wind",
}
local COLORS = { "ambient", "outdoorAmbient", "shiftTop", "shiftBottom", "atmosphere", "decay", "tint" }

local player = Players.LocalPlayer
local janitor = Janitor.new()
local atmosphere: Atmosphere
local sky: Sky
local grade: ColorCorrectionEffect
local bloom: BloomEffect
local rays: SunRaysEffect
local blur: BlurEffect
local depth: DepthOfFieldEffect
local source: Part
local windLoop: Sound
local incoming: Layer
local outgoing: Layer
local card: CanvasGroup
local cardTitle: TextLabel
local cardSubtitle: TextLabel

local from: Look
local to: Look
local shown: Look
local alpha = 1
local duration = Biomes.BlendSeconds
local regionId = ""
local weatherKey = ""
local swapped = true
local dirty = true
local nextPulse = 0
local cardToken = 0
local lastCard: { [string]: number } = {}
local dusk = false
local density = 1

local BiomeClientController = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- The biome with its weather layered on, `intensity` of the way.
function BiomeClientController.compose(id: string, weather: Weather.State, intensity: number): Look
	local biome = Biomes.get(id) :: any
	local look: Look = { numbers = {}, colors = {} }
	local n = look.numbers
	for _, key in NUMBERS do
		n[key] = biome[key] or 0
	end
	for _, key in COLORS do
		look.colors[key] = rgb(biome[key])
	end
	n.density = math.clamp(n.density + weather.density * intensity, 0, 0.75)
	n.haze += weather.haze * intensity
	n.saturation += weather.saturation * intensity
	n.brightness = math.max(0.2, n.brightness + weather.brightness * intensity)
	n.particleScale = 1 + (weather.particleScale - 1) * intensity
	n.speedScale = 1 + (weather.speedScale - 1) * intensity
	n.wind = math.max(0, weather.wind * intensity)
	local tint = weather.tint
	if tint then
		local base = look.colors.tint
		look.colors.tint = base:Lerp(Color3.new(base.R * tint[1] / 255, base.G * tint[2] / 255, base.B * tint[3] / 255), intensity)
	end
	return look
end

local function mix(a: Look, b: Look, t: number): Look
	local look: Look = { numbers = {}, colors = {} }
	for _, key in NUMBERS do
		look.numbers[key] = a.numbers[key] + (b.numbers[key] - a.numbers[key]) * t
	end
	-- the clock takes the short way round midnight
	local delta = (b.numbers.clockTime - a.numbers.clockTime + 12) % 24 - 12
	look.numbers.clockTime = (a.numbers.clockTime + delta * t) % 24
	for _, key in COLORS do
		look.colors[key] = a.colors[key]:Lerp(b.colors[key], t)
	end
	return look
end

local function apply(look: Look)
	local n, c = look.numbers, look.colors
	Lighting.ClockTime = if dusk and regionId == Regions.Default then 17.9 else n.clockTime
	Lighting.Brightness = n.brightness
	Lighting.ExposureCompensation = n.exposure
	Lighting.Ambient = c.ambient
	Lighting.OutdoorAmbient = c.outdoorAmbient
	Lighting.ColorShift_Top = c.shiftTop
	Lighting.ColorShift_Bottom = c.shiftBottom
	atmosphere.Density = n.density
	atmosphere.Offset = n.offset
	atmosphere.Glare = n.glare
	atmosphere.Haze = n.haze
	atmosphere.Color = c.atmosphere
	atmosphere.Decay = c.decay
	grade.Brightness = n.gradeBrightness
	grade.Contrast = n.contrast
	grade.Saturation = n.saturation
	grade.TintColor = if dusk and regionId == Regions.Default then Color3.fromRGB(255, 214, 196) else c.tint
	bloom.Intensity = n.bloom
	bloom.Threshold = n.bloomThreshold
	rays.Intensity = n.sunRays
	sky.StarCount = math.floor(n.starCount)
	sky.SunAngularSize = n.sunSize
end

local function dress(layer: Layer, id: string)
	local biome = Biomes.get(id)
	local p = biome.particles
	local e = layer.emitter
	e.Texture = if p.texture == "Smoke" then Assets.Textures.Smoke else Assets.Textures.Spark
	e.Color = ColorSequence.new(rgb(p.color))
	e.Size = NumberSequence.new(p.size)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 1 - p.opacity),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(p.lifetime * 0.8, p.lifetime * 1.2)
	e.LightEmission = p.glow
	e.Acceleration = Vector3.new(p.drift[1], p.drift[2], p.drift[3])
	layer.rate = p.rate
	layer.loop.SoundId = biome.ambience.id
	layer.loop.PlaybackSpeed = biome.ambience.speed
	layer.volume = biome.ambience.volume
	layer.loop:Play()
end

local function swapSky(id: string)
	local biome = Biomes.get(id)
	local face = biome.skybox
	local skyAny = sky :: any
	for _, property in { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" } do
		skyAny[property] = face or `rbxasset://textures/sky/sky512_{string.lower(string.sub(property, 7))}.tex`
	end
	sky.CelestialBodiesShown = biome.celestial
	local reverb = (Enum.ReverbType :: any)[biome.reverb]
	if reverb then
		SoundService.AmbientReverb = reverb
	end
end

local function titleCard(id: string)
	local region = Regions.get(id)
	if not region then
		return
	end
	local now = os.clock()
	if lastCard[id] and now - lastCard[id] < 12 then
		return -- pacing back and forth over a border
	end
	lastCard[id] = now
	cardToken += 1
	local token = cardToken
	cardTitle.Text = region.displayName
	cardSubtitle.Text = region.subtitle
	card.Visible = true
	TweenService:Create(card, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { GroupTransparency = 0 }):Play()
	janitor:Add(task.delay(4.6, function()
		if token ~= cardToken then
			return
		end
		TweenService:Create(card, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { GroupTransparency = 1 }):Play()
		task.wait(1.5)
		if token == cardToken then
			card.Visible = false
		end
	end), nil, "card")
end

local function retarget(look: Look, seconds: number)
	from = shown
	to = look
	alpha = 0
	duration = seconds
end

local function enter(id: string)
	regionId = id
	incoming, outgoing = outgoing, incoming
	dress(incoming, id)
	swapped = false
	titleCard(id)
end

local windMix=1
local borrowingLight = false
local lastPulse: Sound? = nil
local function update(dt: number)
	-- Do not carry the player's biome into the prologue's private sets.
	if player:GetAttribute("OZ_MemoryStage") then
		if not borrowingLight then
			borrowingLight = true
			if lastPulse then lastPulse:Stop() end
			incoming.emitter:Clear()
			outgoing.emitter:Clear()
			grade.Enabled, bloom.Enabled, rays.Enabled = false, false, false
		end
		incoming.emitter.Rate, outgoing.emitter.Rate = 0, 0
		incoming.loop.Volume, outgoing.loop.Volume = 0, 0
		windLoop.Volume = 0
		depth.Enabled, blur.Size = false, 0
		dirty = true
		return
	end
	if borrowingLight then
		borrowingLight = false
		grade.Enabled, bloom.Enabled, rays.Enabled = true, true, true
	end
	local camera = workspace.CurrentCamera
	local id = WeatherClient.regionId()
	local position = if camera then camera.CFrame.Position else nil
	local weather, intensity = WeatherClient.effective(id, position)
	local band = math.floor(intensity * 5 + 0.5) / 5
	local key = `{weather.id}:{band}`

	if id ~= regionId then
		enter(id)
		weatherKey = key
		retarget(BiomeClientController.compose(id, weather, band), Biomes.BlendSeconds)
	elseif key ~= weatherKey then
		weatherKey = key
		retarget(BiomeClientController.compose(id, weather, band), if alpha < 1 then duration else WEATHER_BLEND)
	end

	if alpha < 1 or dirty then
		alpha = math.min(1, alpha + dt / duration)
		shown = mix(from, to, SpatialMath.bezier(alpha))
		apply(shown)
		dirty = false
	end
	local t = SpatialMath.bezier(alpha)
	if not swapped and alpha >= 0.5 then
		swapped = true
		swapSky(regionId)
		-- the heavy fog of mid-blend hides the change of sky
	end

	local n = shown.numbers
	local speed = Biomes.get(regionId).particles.speed * n.speedScale
	incoming.emitter.Speed = NumberRange.new(speed * 0.7, speed * 1.3)
	-- a crossfade of particles and loops, driven by the same curve
	local share = if incoming.loop.SoundId == outgoing.loop.SoundId and incoming.loop.PlaybackSpeed == outgoing.loop.PlaybackSpeed then 1 else t
	local particleShare = if regionId == "" then 1 else t
	incoming.emitter.Rate = incoming.rate * n.particleScale * density * particleShare
	outgoing.emitter.Rate = outgoing.rate * density * (1 - particleShare)
	-- Existing bundled wind fades to a low draft in the archive, rises over the exposed dunes.
	local district=player:GetAttribute("OZ_District")
	local vaulted=position and position.X>=-135 and position.X<=-49 and position.Z>=275 and position.Z<=385 and position.Y<0
	local level=if vaulted then 0.16 elseif district=="Bone Dunes" then 1.3 elseif district=="Glass Ravines" then 0.75 else 1
	windMix+=(level-windMix)*math.min(1,dt*2.4)
	incoming.loop.Volume = incoming.volume * share * windMix
	outgoing.loop.Volume = outgoing.volume * (1 - t)
	windLoop.Volume = n.wind * math.min(1,windMix)
	local silent = player:GetAttribute("OZ_SilentOpening")
	if silent then
		incoming.loop.Volume, outgoing.loop.Volume, windLoop.Volume = 0, 0, 0
	end

	-- heat distortion: Roblox has no refraction, so breathe the blur and depth of field
	local wobble = (math.sin(os.clock() * 5.3) + math.sin(os.clock() * 8.9)) * 0.5
	local shimmer = math.max(0, n.shimmer) * density
	blur.Size = math.max(0, n.blur + shimmer * (0.6 + wobble * 0.5))
	depth.FarIntensity = math.clamp(shimmer * (0.12 + wobble * 0.05), 0, 1)
	depth.Enabled = shimmer > 0.02

	local pulse = Biomes.get(regionId).pulse
	local now = os.clock()
	if not silent and pulse and now >= nextPulse then
		nextPulse = now + pulse.interval + math.random() * pulse.jitter
		local sound = Instance.new("Sound")
		sound.SoundId = pulse.id
		sound.Volume = pulse.volume * t
		sound.PlaybackSpeed = pulse.speed * (if pulse.jitter > 0 then 0.85 + math.random() * 0.3 else 1)
		sound.Parent = SoundService
		if lastPulse then lastPulse:Destroy() end
		lastPulse = sound
		sound:Play()
		janitor:Add(task.delay(2, function()
			if lastPulse == sound then lastPulse = nil end
			sound:Destroy()
		end), nil, "pulse")
	end

	if camera then
		source.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 4, 0))
	end
end

-- All five stanzas: the sky over the Wastes turns to a long red dusk.
function BiomeClientController.climax()
	dusk = true
	local slow = TweenInfo.new(8, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, slow, { ClockTime = 17.9 }):Play()
	TweenService:Create(grade, slow, { TintColor = Color3.fromRGB(255, 214, 196) }):Play()
end

function BiomeClientController.current(): (string, number)
	return regionId, alpha
end

local function layer(name: string): Layer
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = source
	local loop = janitor:Add(Instance.new("Sound"))
	loop.Name = "OzAmbience" .. name
	loop.Looped = true
	loop.Volume = 0
	loop.Parent = SoundService
	return { emitter = emitter, rate = 0, loop = loop, volume = 0 }
end

function BiomeClientController.Init()
	density = if UserInputService.TouchEnabled then 0.5 else 1

	local function effect<T>(instance: T, parent: Instance): T
		local object = instance :: any
		object.Parent = parent
		janitor:Add(object)
		return instance
	end
	atmosphere = effect(Instance.new("Atmosphere"), Lighting)
	sky = effect(Instance.new("Sky"), Lighting)
	grade = effect(Instance.new("ColorCorrectionEffect"), Lighting)
	grade.Name = "OzGrade"
	bloom = effect(Instance.new("BloomEffect"), Lighting)
	bloom.Size = 28
	rays = effect(Instance.new("SunRaysEffect"), Lighting)
	blur = effect(Instance.new("BlurEffect"), Lighting)
	blur.Size = 0
	depth = effect(Instance.new("DepthOfFieldEffect"), Lighting)
	depth.NearIntensity = 0
	depth.FocusDistance = 40
	depth.InFocusRadius = 60

	source = janitor:Add(Instance.new("Part"))
	source.Name = "OzBiomeParticles"
	source.Anchored = true
	source.CanCollide = false
	source.CanQuery = false
	source.CanTouch = false
	source.Transparency = 1
	source.Size = Vector3.new(90, 24, 90)
	source.Parent = workspace
	incoming = layer("A")
	outgoing = layer("B")

	windLoop = janitor:Add(Instance.new("Sound"))
	windLoop.Name = "OzWeatherWind"
	windLoop.SoundId = WIND
	windLoop.PlaybackSpeed = 0.5
	windLoop.Looped = true
	windLoop.Volume = 0
	windLoop.Parent = SoundService

	local gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzTitleCard"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	card = Instance.new("CanvasGroup")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Name = "Arrival"
	card.Position = UDim2.fromScale(0.5, 0.24)
	card.Size = UDim2.new(0.9, 0, 0, 100)
	card.BackgroundTransparency = 1
	card.GroupTransparency = 1
	card.Visible = false
	card.Parent = gui
	local function line(y: number, height: number, font: Enum.Font, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.Position = UDim2.fromOffset(0, y)
		t.Size = UDim2.new(1, 0, 0, height)
		t.BackgroundTransparency = 1
		t.Font = font
		t.TextScaled = true
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.6
		t.Parent = card
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = height
		limit.Parent = t
		return t
	end
	cardTitle = line(8, 38, Enum.Font.Garamond, Color3.fromRGB(240, 222, 180))
	cardSubtitle = line(60, 22, Enum.Font.Garamond, Color3.fromRGB(206, 190, 158))
	local rule = Instance.new("Frame")
	rule.AnchorPoint = Vector2.new(0.5, 0)
	rule.Position = UDim2.new(0.5, 0, 0, 52)
	rule.Size = UDim2.new(0.34, 0, 0, 1)
	rule.BorderSizePixel = 0
	rule.BackgroundColor3 = Color3.fromRGB(168, 138, 84)
	rule.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	local function layout()
		local size = gui.AbsoluteSize
		scale.Scale = math.clamp(size.Y/850,.48,.9)
		card.Size = UDim2.fromOffset(math.min(560,size.X*.46/scale.Scale),100)
		card.Position = UDim2.new(.5,0,0,39+52*scale.Scale)
	end
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	gui.Parent = player:WaitForChild("PlayerGui")
	layout()

	local start = BiomeClientController.compose(Regions.Default, Weather.state(Regions.Default, nil), 1)
	from, to, shown = start, start, start
	dress(incoming, Regions.Default)
	swapSky(Regions.Default)
	apply(start)
end

function BiomeClientController.Start()
	janitor:Add(RunService.Heartbeat:Connect(update))
end

function BiomeClientController.Destroy()
	janitor:Cleanup()
	borrowingLight = false
	if lastPulse then lastPulse:Destroy() end
	lastPulse = nil
	regionId, weatherKey, alpha, dirty, dusk = "", "", 1, true, false
	table.clear(lastCard)
end

return BiomeClientController
