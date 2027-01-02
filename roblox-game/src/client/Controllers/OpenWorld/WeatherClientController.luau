--!strict
-- The local side of regional weather: which state is in force where you stand, storm wind and sand
-- accumulation, gravity stutters, and the affliction read-out.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Regions = require(Shared.Data.RegionDatabase)
local Weather = require(Shared.Data.WeatherDatabase)
local Assets = require(Shared.Config.AssetIds)
local Janitor = require(Shared.Util.Janitor)

local OUTSIDE_STORM = 0.2 -- how much of a roaming storm you see from beyond its edge
local PARCHMENT = Color3.fromRGB(228, 212, 178)

local player = Players.LocalPlayer
local janitor = Janitor.new()
local accumulation: { [Model]: ParticleEmitter } = {}
local source: Part
local streaks: ParticleEmitter
local label: TextLabel
local meters: TextLabel
local worldState: Instance? = nil
local normalGravity = 196.2
local stutterEnds = 0
local elapsed = 0
local density = 1

local WeatherClientController = {}
local G = require(script.Parent.Parent.UI.Gilt)

function WeatherClientController.regionId(): string
	local id = player:GetAttribute("OZ_Region")
	return if type(id) == "string" then id else Regions.Default
end

local function stormAt(regionId: string): (Vector3?, number)
	local state = worldState
	if not state then
		return nil, 0
	end
	local centre = state:GetAttribute("Storm_" .. regionId)
	local radius = state:GetAttribute("StormRadius_" .. regionId)
	if typeof(centre) ~= "Vector3" or type(radius) ~= "number" or radius <= 0 then
		return nil, 0
	end
	return centre, radius
end

-- The weather of a region and how strongly it should show from `position` (0..1).
function WeatherClientController.effective(regionId: string, position: Vector3?): (Weather.State, number)
	if game:GetService("Players").LocalPlayer:GetAttribute("OZ_Arena") then return Weather.state(regionId,nil),0 end
	local state = worldState
	local id = if state then state:GetAttribute("Weather_" .. regionId) else nil
	local weather = Weather.state(regionId, if type(id) == "string" then id else nil)
	local centre, radius = stormAt(regionId)
	if not weather.stormRadius or not centre or not position then
		return weather, 1
	end
	local dx, dz = position.X - centre.X, position.Z - centre.Z
	local depth = math.clamp((radius + 40 - math.sqrt(dx * dx + dz * dz)) / 80, 0, 1)
	return weather, OUTSIDE_STORM + (1 - OUTSIDE_STORM) * depth
end

local function inStorm(position: Vector3): (boolean, Weather.State?)
	for _, region in Regions.List do
		local centre, radius = stormAt(region.id)
		if centre then
			local dx, dz = position.X - centre.X, position.Z - centre.Z
			if dx * dx + dz * dz <= radius * radius and Regions.at(position.X, position.Z) == region then
				local weather = WeatherClientController.effective(region.id, position)
				return true, weather
			end
		end
	end
	return false, nil
end

-- Sand (or ash) clinging to and streaming off every character caught in a storm.
local function accumulate()
	for character, emitter in accumulation do
		local root = character:FindFirstChild("HumanoidRootPart")
		if not character.Parent or not root or not root:IsA("BasePart") or not inStorm(root.Position) then
			emitter:Destroy()
			accumulation[character] = nil
		end
	end
	for _, other in Players:GetPlayers() do
		local character = other.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not character or not root or not root:IsA("BasePart") or accumulation[character] then
			continue
		end
		local inside, weather = inStorm(root.Position)
		if not inside or not weather then
			continue
		end
		local color = weather.particleColor or { 214, 180, 126 }
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "OzAccumulation"
		emitter.Texture = Assets.Textures.Smoke
		emitter.Color = ColorSequence.new(Color3.fromRGB(color[1], color[2], color[3]))
		emitter.Size = NumberSequence.new(0.7, 0.2)
		emitter.Transparency = NumberSequence.new(0.35, 1)
		emitter.Lifetime = NumberRange.new(1.2, 2)
		emitter.Rate = 14 * density
		emitter.Speed = NumberRange.new(0.2, 0.8)
		emitter.Acceleration = Vector3.new(0, -3, 0)
		emitter.LockedToPart = true
		emitter.Parent = root
		accumulation[character] = emitter
	end
end

local function stutter()
	stutterEnds = os.clock() + 0.45
	workspace.Gravity = normalGravity * 0.15
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity += Vector3.new(0, 14, 0)
	end
end

local function readout()
	local regionId = WeatherClientController.regionId()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local position = if root and root:IsA("BasePart") then root.Position else nil
	local weather, intensity = WeatherClientController.effective(regionId, position)
	label.Text = weather.name .. (if weather.stormRadius and intensity < 0.6 then " (on the horizon)" else "")

	local lines = {}
	local debuff = player:GetAttribute("OZ_Debuff")
	local rot = player:GetAttribute("OZ_Rot")
	local burn = player:GetAttribute("OZ_Burn")
	if debuff == "StaminaDrain" then
		table.insert(lines, "Glass in your lungs: stamina returns slowly")
	elseif debuff == "GravityStutter" then
		table.insert(lines, "Your hours are slipping")
	elseif weather.enemyPower > 1 then
		table.insert(lines, "The dead grow stronger")
	end
	if type(rot) == "number" and rot > 0 then
		table.insert(lines, `Rot {rot}%`)
	end
	if type(burn) == "number" and burn > 0 then
		table.insert(lines, `Burning x{burn}`)
	end
	meters.Text = table.concat(lines, "   ")
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	if stutterEnds > 0 and os.clock() >= stutterEnds then
		stutterEnds = 0
		workspace.Gravity = normalGravity
	end
	if camera then
		local position = camera.CFrame.Position
		local inside, weather = inStorm(position)
		source.CFrame = CFrame.new(position + Vector3.new(-36, 4, 0))
		streaks.Rate = if inside then 160 * density else 0
		if inside and weather then
			local color = weather.particleColor or { 222, 188, 132 }
			streaks.Color = ColorSequence.new(Color3.fromRGB(color[1], color[2], color[3]))
		end
	end
	elapsed += dt
	if elapsed >= 0.25 then
		elapsed = 0
		accumulate()
		readout()
	end
end

function WeatherClientController.Init()
	density = if UserInputService.TouchEnabled then 0.5 else 1

	source = janitor:Add(Instance.new("Part"))
	source.Name = "OzStormWind"
	source.Anchored = true
	source.CanCollide = false
	source.CanQuery = false
	source.CanTouch = false
	source.Transparency = 1
	source.Size = Vector3.new(4, 30, 80)
	source.Parent = workspace

	streaks = Instance.new("ParticleEmitter")
	streaks.Texture = Assets.Textures.Spark
	streaks.Size = NumberSequence.new(0.25)
	streaks.Transparency = NumberSequence.new(0.2, 1)
	streaks.Lifetime = NumberRange.new(0.8, 1.4)
	streaks.Speed = NumberRange.new(55, 75)
	streaks.EmissionDirection = Enum.NormalId.Right
	streaks.SpreadAngle = Vector2.new(6, 6)
	streaks.Rate = 0
	streaks.Parent = source

	local gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzWeather"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	local function text(y: number, size: number, color: Color3): TextLabel
		local t = Instance.new("TextLabel")
		t.AnchorPoint = Vector2.new(0.5, 0)
		t.Position = UDim2.new(0.5, 0, 0, y)
		t.Size = UDim2.fromOffset(460, size + 4)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.Garamond
		t.TextSize = size
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.5
		t.Text = ""
		t.Parent = gui
		return t
	end
	local top = 96
	label = text(top, 15, PARCHMENT)
	meters = text(top + 18, 15, Color3.fromRGB(240, 150, 110))
	local function layout()
		local small = G.small(gui)
		local y = if small then 102 else 108
		local width = math.min(gui.AbsoluteSize.X*.30,286)
		for i,t in {label,meters} do
			t.AnchorPoint=Vector2.zero
			t.TextXAlignment=Enum.TextXAlignment.Left
			t.Position=UDim2.fromOffset(if small then 8 else 16,y+(i-1)*17)
			t.Size=UDim2.fromOffset(width,if i==1 then 17 else 32)
			t.TextWrapped=true
		end
		label.Visible = not player:GetAttribute("OZ_Encounter")
	end
	G.fit(label,15)
	G.fit(meters,14)
	janitor:Add(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout))
	janitor:Add(UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout))
	janitor:Add(player:GetAttributeChangedSignal("OZ_Encounter"):Connect(layout))
	layout()
	gui.Parent = player:WaitForChild("PlayerGui")
end

function WeatherClientController.Start()
	normalGravity = workspace.Gravity or 196.2
	janitor:Add(task.spawn(function()
		local root = ReplicatedStorage:WaitForChild("Ozymandian")
		worldState = root:WaitForChild("WorldState", 30)
	end))
	janitor:Add(player:GetAttributeChangedSignal("OZ_Stutter"):Connect(stutter))
	janitor:Add(RunService.Heartbeat:Connect(update))
end

function WeatherClientController.Destroy()
	janitor:Cleanup()
	for _, emitter in accumulation do
		emitter:Destroy()
	end
	table.clear(accumulation)
	if stutterEnds > 0 then
		workspace.Gravity = normalGravity
		stutterEnds = 0
	end
	worldState = nil
end

return WeatherClientController
