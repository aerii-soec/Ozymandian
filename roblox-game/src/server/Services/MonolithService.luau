--!strict
-- Monoliths: discovery, resting (personal restoration and refill), and the menus resting unlocks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Config = require(Shared.Config.CombatConfig)
local Progression = require(Shared.Config.ProgressionConfig)
local Bridge = require(Shared.Network.NetworkBridge)
local Types = require(Shared.Types.GameTypes)
local Janitor = require(Shared.Util.Janitor)
local Security = script.Parent.Parent.Security
local Guard = require(Security.AntiExploitGuard)
local DataService = require(script.Parent.DataService)
local CombatService = require(script.Parent.CombatService)
local InventoryService = require(script.Parent.InventoryService)
local InteractionService = require(script.Parent.InteractionService)
local EnemyBase = require(script.Parent.EnemyBase)

local janitor = Janitor.new()
local resting: { [Player]: number } = {} -- health when the rest began
local MonolithService = {}

local function near(c: CombatService.Combatant, monolith: Progression.Monolith): boolean
	local dx, dz = c.root.Position.X - monolith.x, c.root.Position.Z - monolith.z
	return math.sqrt(dx * dx + dz * dz) <= Progression.RestRange
end

local function flag(id: string): string
	return "Monolith:" .. id
end

local function destinations(data: Types.ProfileData): { { id: string, title: string } }
	local list = {}
	for _, monolith in Progression.Monoliths do
		if Release.monolith(monolith.id) and data.DiscoveredLocations[flag(monolith.id)] then
			table.insert(list, { id = monolith.id, title = monolith.title })
		end
	end
	return list
end

function MonolithService.leave(player: Player)
	if resting[player] then
		resting[player] = nil
		player:SetAttribute("OZ_Resting", nil)
		Bridge.world(player, { kind = "Close" })
	end
end

function MonolithService.isResting(player: Player): boolean
	return resting[player] ~= nil
end

function MonolithService.rest(player: Player, monolithId: string): boolean
	if not Release.monolith(monolithId) then
		return false
	end
	local c = CombatService.combatantOf(player)
	local monolith = Progression.monolith(monolithId)
	local data = DataService.peek(player)
	if not c or not c.machine or c.machine.state ~= "Idle" or not data or c.humanoid.Health <= 0
		or player:GetAttribute("OZ_Arena") or monolith.id ~= monolithId or not near(c, monolith) then
		return false
	end
	if c.session then
		Bridge.notify(player, { kind = "Denied", message = "Monoliths sleep while worlds are joined" })
		return false
	end
	if os.clock() - c.machine.lastCombat < Config.CombatTimeout then
		Bridge.notify(player, { kind = "Denied", message = "Cannot rest while in combat" })
		return false
	end
	local discovered = data.DiscoveredLocations[flag(monolithId)] == true
	DataService.update(player, function(draft)
		draft.CurrentMonolith = monolithId
		draft.DiscoveredLocations[flag(monolithId)] = true
		draft.FlaskCharges = draft.FlaskMax
		return true
	end)
	InventoryService.recalculate(player, true) -- full health, stamina, posture and vials
	-- Public spawns have independent timers.
	resting[player] = c.humanoid.Health
	player:SetAttribute("OZ_Resting", monolithId)
	Bridge.notify(player, { kind = "Rested", message = `{monolith.title} {if discovered then "warms you" else "kindled"}` })
	if not discovered then
		Bridge.story(player, {
			kind = "Cinematic",
			cue = { id = "Monolith", focus = Vector3.new(monolith.x, 5, monolith.z), title = "MONOLITH KINDLED", subtitle = monolith.title },
		})
	end
	local fresh = DataService.peek(player)
	if fresh then
		Bridge.world(player, { kind = "Monolith", id = monolithId, title = monolith.title, destinations = destinations(fresh) })
	end
	return true
end

-- Fast travel between kindled monoliths, only from a monolith.
function MonolithService.travel(player: Player, monolithId: string): Types.RequestResult
	if not Release.monolith(monolithId) then
		return { ok = false, error = "RegionSealed" }
	end
	local c = CombatService.combatantOf(player)
	local data = DataService.peek(player)
	if not resting[player] then
		return { ok = false, error = "NotResting" }
	end
	local monolith = Progression.monolith(monolithId)
	if not c or not data or c.humanoid.Health <= 0 or monolith.id ~= monolithId or not data.DiscoveredLocations[flag(monolithId)] then
		return { ok = false, error = "Undiscovered" }
	end
	local origin=player:GetAttribute("OZ_Resting")
	pcall(function() player:RequestStreamAroundAsync(Vector3.new(monolith.x,4,monolith.z+6),4) end)
	if player:GetAttribute("OZ_Resting")~=origin or not resting[player] or DataService.peek(player)~=data
		or CombatService.combatantOf(player)~=c or c.humanoid.Health<=0 or player:GetAttribute("OZ_Arena") then
		return {ok=false,error="NotResting"}
	end
	MonolithService.leave(player)
	Guard.allowTeleport(player)
	c.model:PivotTo(CFrame.new(monolith.x, 4, monolith.z + 6))
	table.clear(c.history)
	DataService.update(player, function(draft)
		draft.CurrentMonolith = monolithId
		return true
	end)
	return { ok = true }
end

-- Travel from the world map: no need to be resting, but never out of a fight or a joined world.
-- Arrival runs the ordinary rest, and restores this character only.
function MonolithService.mapTravel(player: Player, monolithId: string): Types.RequestResult
	if not Release.monolith(monolithId) then
		return { ok = false, error = "RegionSealed" }
	end
	local c = CombatService.combatantOf(player)
	local data = DataService.peek(player)
	local monolith = Progression.monolith(monolithId)
	if not c or not c.machine or not data or c.humanoid.Health <= 0 or monolith.id ~= monolithId
		or not data.DiscoveredLocations[flag(monolithId)] then
		return { ok = false, error = "Undiscovered" }
	end
	if c.session then
		return { ok = false, error = "Joined" }
	end
	if os.clock() - c.machine.lastCombat < Config.CombatTimeout or player:GetAttribute("OZ_Arena") then
		return { ok = false, error = "InCombat" }
	end
	MonolithService.leave(player)
	pcall(function()
		player:RequestStreamAroundAsync(Vector3.new(monolith.x, 4, monolith.z), 5)
	end)
	-- the request yields: make sure nothing changed in the meantime
	if DataService.peek(player) ~= data or CombatService.combatantOf(player) ~= c or c.session or player:GetAttribute("OZ_Arena")
		or c.humanoid.Health <= 0 or os.clock() - c.machine.lastCombat < Config.CombatTimeout then
		return { ok = false, error = "InCombat" }
	end
	Guard.allowTeleport(player)
	c.model:PivotTo(CFrame.new(monolith.x, 4, monolith.z + 6))
	table.clear(c.history)
	MonolithService.rest(player, monolithId)
	return { ok = true }
end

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
	local glow = Color3.fromRGB(108, 239, 225)
	local kit=require(script.Parent.Desolation.Masonry)
	kit.disc(model,base*CFrame.new(0,0.14,0),5,0.26,kit.dusk,true)
	kit.disc(model,base*CFrame.new(0,0.29,0),4.1,0.1,kit.gold,true)
	for _,y in {1.4,7.7} do
		kit.part(model,"Collar",base*CFrame.new(0,y,0),Vector3.new(2.6,0.44,2.6),kit.gold,true)
	end
	local beam=kit.disc(model,base*CFrame.new(0,15,0),0.19,12,kit.light,true)
	beam.Transparency=0.48
	kit.part(model,"Beacon",base*CFrame.new(0,21,0)*CFrame.Angles(0,0,math.pi/4),Vector3.new(1.3,1.3,1.3),kit.light,true)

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

	model.PrimaryPart = shaft
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	model.Parent = folder
	janitor:Add(InteractionService.register(shaft, {
		id = "Monolith:" .. monolith.id, kind = "Monolith", action = "Rest", title = monolith.title, range = 10, hold = 0.5,
		handler = function(player)
			MonolithService.rest(player, monolith.id)
		end,
	}))
end

-- Walking away or being hurt ends the rest.
local function step()
	for player, health in resting do
		local c = CombatService.combatantOf(player)
		local id = player:GetAttribute("OZ_Resting")
		if not c or type(id) ~= "string" or c.humanoid.Health < health or not near(c, Progression.monolith(id)) then
			MonolithService.leave(player)
		else
			resting[player] = c.humanoid.Health
		end
	end
end

function MonolithService.Start()
	DataService.setReturnGuard(function(player)
		local c = CombatService.combatantOf(player)
		local id = player:GetAttribute("OZ_Resting")
		return c ~= nil and c.machine ~= nil and c.machine.state == "Idle" and c.session == nil
			and os.clock() - c.machine.lastCombat >= Config.CombatTimeout
			and resting[player] ~= nil and c.humanoid.Health >= resting[player]
			and type(id) == "string" and Release.monolith(id) and near(c, Progression.monolith(id))
	end)
	local folder = Instance.new("Folder")
	folder.Name = "Monoliths"
	folder.Parent = workspace
	janitor:Add(folder)
	for _, monolith in Progression.Monoliths do
		if Release.monolith(monolith.id) then
			build(folder, monolith)
		end
	end
	janitor:Add(DataService.onReleasing(MonolithService.leave))
	janitor:Add(RunService.Heartbeat:Connect(step))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		resting[player] = nil
	end))
	Bridge.handle("Travel", function(player: Player, payload: any)
		return MonolithService.travel(player, payload.id)
	end)
	Bridge.handle("MapTravel", function(player: Player, payload: any)
		return MonolithService.mapTravel(player, payload.id)
	end)
	Bridge.handle("LeaveRest", function(player: Player)
		MonolithService.leave(player)
		return { ok = true }
	end)
end

function MonolithService.Destroy()
	janitor:Cleanup()
	table.clear(resting)
end

return MonolithService
