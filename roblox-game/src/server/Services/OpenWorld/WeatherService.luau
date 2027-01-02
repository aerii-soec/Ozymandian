--!strict
-- One independent weather cycle per region. The current state and any roaming storm are published
-- as attributes on ReplicatedStorage.Ozymandian.WorldState; hazards and gear are judged here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Districts=require(Shared.Config.Districts)
local Regions = require(Shared.Data.RegionDatabase)
local Weather = require(Shared.Data.WeatherDatabase)
local Progression = require(Shared.Config.ProgressionConfig)
local Janitor = require(Shared.Util.Janitor)
local Services = script.Parent.Parent
local CombatService = require(Services.CombatService)
local DataService = require(Services.DataService)
local Guard = require(Services.Parent.Security.AntiExploitGuard)

type Front = { index: number, endsAt: number, startedAt: number, volume: BasePart? }
type Exposure = { rot: number, burn: number, burnClock: number, nextStutter: number }

local TICK = 0.5
local ROT_PER_SECOND = 7
local SHELTER = 30 -- studs around a monolith where no hazard reaches

local janitor = Janitor.new()
local fronts: { [string]: Front } = {}
local exposures: { [Player]: Exposure } = {}
local state: Folder
local stormFolder: Folder
local elapsed = 0

local WeatherService = {}

function WeatherService.current(regionId: string): Weather.State
	local front = fronts[regionId]
	local cycle = Weather.cycle(regionId)
	return cycle.states[if front then front.index else 1]
end

-- Where a storm has drifted to: a slow Lissajous wander inside its own region.
function WeatherService.stormCentre(regionId: string, time: number): Vector3
	local region = Regions.get(regionId) or Regions.List[1]
	local cx, cz = (region.minX + region.maxX) / 2, (region.minZ + region.maxZ) / 2
	local rx, rz = (region.maxX - region.minX) * 0.3, (region.maxZ - region.minZ) * 0.3
	return Vector3.new(cx + math.sin(time / 37) * rx, 20, cz + math.sin(time / 53 + 1.3) * rz)
end

local function apply(regionId: string, index: number, now: number)
	local cycle = Weather.cycle(regionId)
	local front = fronts[regionId]
	if front and front.volume then
		front.volume:Destroy()
	end
	local weather = cycle.states[index]
	local fresh: Front = { index = index, startedAt = now, endsAt = now + weather.duration, volume = nil }
	local radius = weather.stormRadius
	if radius then
		local volume = Instance.new("Part")
		volume.Name = "Storm_" .. regionId
		volume.Shape = Enum.PartType.Ball
		volume.Anchored = true
		volume.CanCollide = false
		volume.CanQuery = false
		volume.CanTouch = false
		volume.Transparency = 1
		volume.Size = Vector3.one * radius * 2
		volume.Position = WeatherService.stormCentre(regionId, now)
		volume.Parent = stormFolder
		fresh.volume = volume
		state:SetAttribute("Storm_" .. regionId, volume.Position)
	else
		state:SetAttribute("Storm_" .. regionId, nil)
	end
	state:SetAttribute("StormRadius_" .. regionId, radius or 0)
	if regionId=="Region1_Desolation" then
		workspace:SetAttribute("OZ_SandTide",weather.id=="SandTide")
		workspace:SetAttribute("OZ_WeatherEnds",workspace:GetServerTimeNow()+weather.duration)
		workspace:SetAttribute("OZ_Weather",weather.id)
	end
	state:SetAttribute("Weather_" .. regionId, weather.id)
	fronts[regionId] = fresh
end

-- For tests, events and debugging.
function WeatherService.force(regionId: string, stateId: string): boolean
	for index, candidate in Weather.cycle(regionId).states do
		if candidate.id == stateId then
			apply(regionId, index, os.clock())
			return true
		end
	end
	return false
end

-- True when the region's weather reaches this point (storm-class weather only inside its volume).
function WeatherService.exposed(regionId: string, position: Vector3): boolean
	local weather = WeatherService.current(regionId)
	local front = fronts[regionId]
	local radius = weather.stormRadius
	if radius then
		local volume = front and front.volume
		if not volume then
			return false
		end
		local dx, dz = position.X - volume.Position.X, position.Z - volume.Position.Z
		return dx * dx + dz * dz <= radius * radius
	end
	return true
end

local function sheltered(player: Player, position: Vector3): boolean
	if player:GetAttribute("OZ_Resting") or position.Y<0 then return true end
	for _,point in Districts.Camps do
		if (position.X-point.X)^2+(position.Z-point.Z)^2<15^2 then return true end
	end
	if player:GetAttribute("OZ_Resting") then
		return true
	end
	for _, monolith in Progression.Monoliths do
		if (position.X - monolith.x) ^ 2 + (position.Z - monolith.z) ^ 2 <= SHELTER * SHELTER then
			return true
		end
	end
	return false
end

local function wearing(player: Player, itemId: string): boolean
	local data = DataService.peek(player)
	if not data then
		return false
	end
	for _, uid in data.Equipment :: any do
		for _, slot in data.Inventory do
			if slot.uid == uid and slot.itemId == itemId then
				return true
			end
		end
	end
	return false
end

local function afflict(c: CombatService.Combatant, dt: number, now: number)
	local player = c.player
	local machine = c.machine
	if not player or not machine or player:GetAttribute("OZ_Arena") or player:GetAttribute("OZ_Cue") then
		return
	end
	local exposure = exposures[player]
	if not exposure then
		exposure = { rot = 0, burn = 0, burnClock = 0, nextStutter = 0 }
		exposures[player] = exposure
	end
	local regionId = player:GetAttribute("OZ_Region")
	local id = if type(regionId) == "string" then regionId else Regions.Default
	local weather = WeatherService.current(id)
	local gear = Weather.cycle(id).gear
	local inside = WeatherService.exposed(id, c.root.Position)
	local hazard = weather.hazard
	if hazard and (not inside or sheltered(player, c.root.Position) or (gear ~= nil and wearing(player, gear))) then
		hazard = nil
	end

	machine.regenScale = if hazard == "StaminaDrain" then 0.35 else 1

	exposure.rot = math.clamp(exposure.rot + (if hazard == "Rot" then ROT_PER_SECOND * weather.strength else -5) * dt, 0, 100)
	if exposure.rot >= 100 then
		c.humanoid:TakeDamage(c.humanoid.MaxHealth * 0.35)
		exposure.rot = 40
		c.dirty = true
	end

	exposure.burnClock += dt
	local cadence = if hazard == "Burn" then 2 / weather.strength else 1
	if exposure.burnClock >= cadence then
		exposure.burnClock = 0
		exposure.burn = math.clamp(exposure.burn + (if hazard == "Burn" then 1 else -1), 0, 8)
	end
	if exposure.burn > 0 then
		c.humanoid:TakeDamage(exposure.burn * 0.9 * dt)
		c.dirty = true
	end

	if hazard == "GravityStutter" then
		if exposure.nextStutter == 0 then
			exposure.nextStutter = now + 2
		elseif now >= exposure.nextStutter then
			exposure.nextStutter = now + 4 + math.random() * 4
			Guard.burst(player, 1.5) -- the float that follows is ours, not a fly hack
			local count = player:GetAttribute("OZ_Stutter")
			player:SetAttribute("OZ_Stutter", (if type(count) == "number" then count else 0) + 1)
		end
	else
		exposure.nextStutter = 0
	end

	player:SetAttribute("OZ_Rot", math.floor(exposure.rot))
	player:SetAttribute("OZ_Burn", exposure.burn)
	player:SetAttribute("OZ_Debuff", hazard)
end

local function step(dt: number)
	local now = os.clock()
	for _, region in Regions.List do
		local front = fronts[region.id]
		if now >= front.endsAt then
			apply(region.id, front.index % #Weather.cycle(region.id).states + 1, now)
		elseif front.volume then
			front.volume.Position = WeatherService.stormCentre(region.id, now)
			state:SetAttribute("Storm_" .. region.id, front.volume.Position)
		end
	end
	for _, c in CombatService.alivePlayers() do
		afflict(c, dt, now)
	end
	-- the dead shed their afflictions
	for player in exposures do
		local c = CombatService.combatantOf(player)
		if not c or c.humanoid.Health <= 0 then
			exposures[player] = nil
		end
	end
end

function WeatherService.Start()
	local root = ReplicatedStorage:WaitForChild("Ozymandian")
	state = janitor:Add(Instance.new("Folder"))
	state.Name = "WorldState"
	stormFolder = janitor:Add(Instance.new("Folder"))
	stormFolder.Name = "OzStormVolumes"
	stormFolder.Parent = workspace
	local now = os.clock()
	for _, region in Regions.List do
		apply(region.id, 1, now)
	end
	state.Parent = root

	-- Eclipse Surge and Dust of Ages empower every enemy that strikes someone inside the region.
	CombatService.setThreatScale(function(_attacker, victim)
		local player = victim.player
		if player and player:GetAttribute("OZ_Arena") then return 1 end
		local regionId = player and player:GetAttribute("OZ_Region")
		return if type(regionId) == "string" then WeatherService.current(regionId).enemyPower else 1
	end)
	janitor:Add(function()
		CombatService.setThreatScale(nil)
	end)

	janitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= TICK then
			step(elapsed)
			elapsed = 0
		end
	end))
end

function WeatherService.Destroy()
	janitor:Cleanup()
	table.clear(fronts)
	table.clear(exposures)
end

return WeatherService
