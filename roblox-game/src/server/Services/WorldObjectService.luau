--!strict
-- Fog gate, one-way shortcut door, corpses carrying items, and the Traveller.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local World = require(Shared.Config.WorldConfig)
local Objects = require(Shared.Config.WorldObjectConfig)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local Guard = require(script.Parent.Parent.Security.AntiExploitGuard)
local DataService = require(script.Parent.DataService)
local WardenService = require(script.Parent.WardenService)
local CombatService = require(script.Parent.CombatService)
local InventoryService = require(script.Parent.InventoryService)
local InteractionService = require(script.Parent.InteractionService)
local BossAIService = require(script.Parent.BossAIService)

local FOG_RADIUS = World.Arena.radius + 6
local SEGMENTS = 24

local janitor = Janitor.new()
local fog: { BasePart } = {}
local fogUp = true
local door: BasePart? = nil
local doorOpen = false
local spoken: { [Player]: number } = {}

local WorldObjectService = {}

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local function groundY(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -200, 0))
	return if hit then hit.Position.Y else 0
end

---------------------------------------------------------------- fog gate

function WorldObjectService.traverseFog(player: Player)
	if not Release.legacyCourt then
		return
	end
	local c = CombatService.combatantOf(player)
	if not c or not fogUp then
		return
	end
	local dz = c.root.Position.Z - World.Arena.z
	if dz < FOG_RADIUS - 1 then
		Bridge.notify(player, { kind = "Denied", message = "The fog will not let you leave" })
		return
	end
	Guard.allowTeleport(player)
	c.model:PivotTo(CFrame.lookAt(
		Vector3.new(World.Arena.x, c.root.Position.Y, World.Arena.z + FOG_RADIUS - 8),
		Vector3.new(World.Arena.x, c.root.Position.Y, World.Arena.z)))
	table.clear(c.history)
	player:SetAttribute("OZ_PassedFog", true)
	Bridge.notify(player, { kind = "Fog", message = "You pass into the court" })
	-- The first time through, the Colossus' arrival is the transition.
	if not WardenService.hasMet(player, "colossus") then
		return
	end
	Bridge.story(player, {
		kind = "Cinematic",
		cue = {
			id = "Fog", focus = Vector3.new(World.Arena.x, 8, World.Arena.z),
			title = "THE FALLEN COURT", subtitle = "The fog closes behind you",
		},
	})
end

local function buildFog(folder: Folder)
	local width = 2 * math.pi * FOG_RADIUS / SEGMENTS + 0.5
	for i = 0, SEGMENTS - 1 do
		local angle = i * 2 * math.pi / SEGMENTS
		local position = Vector3.new(World.Arena.x + math.sin(angle) * FOG_RADIUS, 11, World.Arena.z + math.cos(angle) * FOG_RADIUS)
		local wall = part(folder, if i == 0 then "FogGate" else "Fog", Vector3.new(width, 24, 1),
			CFrame.new(position) * CFrame.Angles(0, angle, 0), Color3.fromRGB(226, 210, 170), Enum.Material.Neon)
		wall.Transparency = if i == 0 then 0.55 else 0.86
		wall.CastShadow = false
		CollectionService:AddTag(wall, "OZ_Wall")
		table.insert(fog, wall)
	end
	janitor:Add(InteractionService.register(fog[1], {
		id = "Fog:Court", kind = "Fog", action = "Traverse", title = "Fog of the Fallen Court", range = 9, hold = 0.4,
		handler = WorldObjectService.traverseFog,
	}))
end

local function setFog(up: boolean)
	if up == fogUp then
		return
	end
	fogUp = up
	for i, wall in fog do
		wall.CanCollide = up
		wall.CanQuery = up
		wall.Transparency = if not up then 1 elseif i == 1 then 0.55 else 0.86
	end
	if up then
		janitor:Add(InteractionService.register(fog[1], {
			id = "Fog:Court", kind = "Fog", action = "Traverse", title = "Fog of the Fallen Court", range = 9, hold = 0.4,
			handler = WorldObjectService.traverseFog,
		}), nil, "fogGate")
	else
		InteractionService.unregister("Fog:Court")
	end
end

local function occupied(): boolean
	for _, c in CombatService.alivePlayers() do
		local dx, dz = c.root.Position.X - World.Arena.x, c.root.Position.Z - World.Arena.z
		if math.sqrt(dx * dx + dz * dz) <= FOG_RADIUS then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- shortcut

local function openDoor()
	local gate = door
	if not gate or doorOpen then
		return
	end
	doorOpen = true
	gate.CanCollide = false
	gate.CanQuery = false
	gate.CFrame = gate.CFrame * CFrame.new(0, -11.5, 0)
	InteractionService.unregister("Door:" .. Objects.Shortcut.id)
end

function WorldObjectService.isDoorOpen(): boolean
	return doorOpen
end

local function useDoor(player: Player)
	local c = CombatService.combatantOf(player)
	local shortcut = Objects.Shortcut
	if not c then
		return
	end
	if c.role == "Invader" or c.role == "CoOpPhantom" then
		Bridge.notify(player, { kind = "Denied", message = "Only the owner of this world can open it" })
		return
	end
	if (c.root.Position.X - shortcut.x) * shortcut.openFrom <= 0 then
		Bridge.notify(player, { kind = "Denied", message = "It does not open from this side" })
		return
	end
	openDoor()
	DataService.update(player, function(data)
		data.DiscoveredLocations["Door:" .. shortcut.id] = true
		return true
	end)
	Bridge.notify(player, { kind = "Door", message = "Shortcut opened" })
end

local function buildShortcut(folder: Folder)
	local s = Objects.Shortcut
	local y = groundY(s.x, s.z)
	local stone = Color3.fromRGB(150, 120, 82)
	local side = (s.width - 8) / 2
	for _, direction in { -1, 1 } do
		local wall = part(folder, "Wall", Vector3.new(3, 14, side), CFrame.new(s.x, y + 5, s.z + direction * (4 + side / 2)),
			stone, Enum.Material.Sandstone)
		CollectionService:AddTag(wall, "OZ_Wall")
	end
	local gate = part(folder, "Gate", Vector3.new(1.5, 12, 8), CFrame.new(s.x, y + 5.5, s.z), Color3.fromRGB(120, 78, 46),
		Enum.Material.CorrodedMetal)
	CollectionService:AddTag(gate, "OZ_Wall")
	door = gate
	janitor:Add(InteractionService.register(gate, {
		id = "Door:" .. s.id, kind = "Door", action = "Open", title = "Sunken Gate", range = 8, hold = 0.5, handler = useDoor,
	}))
end

---------------------------------------------------------------- corpses and dialogue

local function buildLoot(folder: Folder, loot: Objects.Loot)
	local y = groundY(loot.x, loot.z)
	local model = Instance.new("Model")
	model.Name = "Corpse_" .. loot.id
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	model:SetAttribute("OZ_Loot", loot.id)
	local cloth = Color3.fromRGB(92, 72, 54)
	local torso = part(model, "Torso", Vector3.new(1.8, 0.8, 2.4), CFrame.new(loot.x, y + 0.4, loot.z) * CFrame.Angles(0, loot.x % 3, 0),
		cloth, Enum.Material.Fabric)
	local head = part(model, "Skull", Vector3.new(0.9, 0.9, 0.9), torso.CFrame * CFrame.new(0, 0, -1.7),
		Color3.fromRGB(214, 200, 170), Enum.Material.Limestone)
	local glint = part(model, "Glint", Vector3.new(0.5, 0.5, 0.5), torso.CFrame * CFrame.new(0, 1.2, 0),
		Color3.fromRGB(200, 230, 255), Enum.Material.Neon)
	for _, p in { torso, head, glint } do
		p.CanCollide = false
		p.CanQuery = false
	end
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	model.Parent = folder
	janitor:Add(InteractionService.register(torso, {
		id = "Loot:" .. loot.id, kind = "Loot", action = "Take", title = "Remains", range = 8,
		handler = function(player)
			InventoryService.grantOnce(player, loot.itemId, "Loot:" .. loot.id)
		end,
	}))
end

local function speak(player: Player)
	local lines = Objects.Traveller.lines
	local index = (spoken[player] or 0) % #lines + 1
	spoken[player] = index
	Bridge.world(player, { kind = "Dialogue", title = "The Traveller", text = lines[index] })
end

local function buildTraveller(folder: Folder)
	local t = Objects.Traveller
	local y = groundY(t.x, t.z)
	local model = Instance.new("Model")
	model.Name = "Traveller"
	local robe = part(model, "Robe", Vector3.new(1.8, 3.6, 1.2), CFrame.new(t.x, y + 1.8, t.z), Color3.fromRGB(70, 58, 90), Enum.Material.Fabric)
	local head = part(model, "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(t.x, y + 4.2, t.z), Color3.fromRGB(190, 150, 120), Enum.Material.SmoothPlastic)
	head.Shape = Enum.PartType.Ball
	model.PrimaryPart = robe
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	model.Parent = folder
	janitor:Add(InteractionService.register(robe, {
		id = "Talk:Traveller", kind = "Dialogue", action = "Talk", title = "The Traveller", range = 9, handler = speak,
	}))
end

function WorldObjectService.Start()
	local folder = Instance.new("Folder")
	folder.Name = "OzWorldObjects"
	folder.Parent = workspace
	janitor:Add(folder)
	table.clear(fog)
	fogUp, doorOpen = true, false
	if Release.legacyCourt then
		buildFog(folder)
		janitor:Add(RunService.Heartbeat:Connect(function()
			local up = BossAIService.isAlive()
			-- A returning fog never seals in someone who is still standing around after the victory.
			if up and not fogUp and occupied() then
				return
			end
			setFog(up)
		end))
	end
	buildShortcut(folder)
	for _, loot in Objects.Loot do
		if Release.contains(loot.x, loot.z) then
			buildLoot(folder, loot)
		end
	end
	buildTraveller(folder)
	janitor:Add(DataService.onLoaded(function(player)
		local data = DataService.peek(player)
		if data and data.DiscoveredLocations["Door:" .. Objects.Shortcut.id] then
			openDoor()
		end
	end))
	janitor:Add(DataService.onReleasing(function(player) spoken[player] = nil end))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		spoken[player] = nil
	end))
end

function WorldObjectService.Destroy()
	for _, loot in Objects.Loot do
		InteractionService.unregister("Loot:" .. loot.id)
	end
	janitor:Cleanup()
	table.clear(spoken)
	table.clear(fog)
end

return WorldObjectService
