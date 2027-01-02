--!strict
-- The overworld as a grid of 256-stud chunks. Players are tracked on Heartbeat; each chunk is
-- Dormant (> 300 studs), Ambient (100-300) or Active (< 100 or engaged). Chunks of unlocked
-- regions are populated the first time they wake; locked regions spawn nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Regions = require(Shared.Data.RegionDatabase)
local Bosses = require(Shared.Data.FieldBossDatabase)
local SpatialMath = require(Shared.World.SpatialMath)
local groundY=require(script.Parent.Parent.Desolation.Walkable)
local DuneMath = require(Shared.World.DuneMath)
local WorldConfig = require(Shared.Config.WorldConfig)
local Progression = require(Shared.Config.ProgressionConfig)
local Janitor = require(Shared.Util.Janitor)
local Bridge = require(Shared.Network.NetworkBridge)
local Services = script.Parent.Parent
local CombatService = require(Services.CombatService)
local EnemyBase = require(Services.EnemyBase)
local DataService = require(Services.DataService)
local InteractionService = require(Services.InteractionService)
local ProfileSchema = require(Services.Parent.Data.ProfileSchema)
local Encounters=require(Services.Parent.AI.EncounterDatabase)
local Hostile=require(Services.Parent.AI.HostileController)
local FieldBossBase = require(Services.Parent.AI.FieldBossBase)

type Node = {
	id: string,
	entry: Regions.HarvestEntry,
	model: Model,
	available: boolean,
	respawnAt: number,
	unregister: (() -> ())?,
}

type Chunk = {
	cx: number,
	cz: number,
	regionId: string,
	tier: SpatialMath.Tier,
	spawned: boolean,
	enemies: { EnemyBase.Enemy },
	nodes: { Node },
}

local UPDATE_EVERY = 0.25
local SPAWNS_PER_UPDATE = 2 -- chunks, so waking a region never hitches the server

local janitor = Janitor.new()
local chunks: { [string]: Chunk } = {}
local unlocked: { [string]: boolean } = {}
local bosses: { [string]: { enemy: EnemyBase.Enemy, slainAt: number? } } = {}
local harvestFolder: Folder? = nil
local elapsed = 0

local SpatialGridService = {}

local function register()
	table.clear(chunks)
	local size = SpatialMath.ChunkSize
	for _, region in Regions.List do
		if not Release.region(region.id) then continue end
		for x = region.minX, region.maxX - size, size do
			for z = region.minZ, region.maxZ - size, size do
				local cx, cz = SpatialMath.chunkOf(x, z)
				chunks[SpatialMath.key(cx, cz)] = {
					cx = cx, cz = cz, regionId = region.id, tier = "Dormant", spawned = false, enemies = {}, nodes = {},
				}
			end
		end
	end
end

---------------------------------------------------------------- spawn planning

-- Open dune only: never on a court, a monolith, the spawn or a field boss's lair.
local function clear(x: number, z: number): boolean
	if x * x + z * z < 130 * 130 or DuneMath.mask(x, z) < 0.6 then
		return false
	end
	for _, monolith in Progression.Monoliths do
		if (x - monolith.x) ^ 2 + (z - monolith.z) ^ 2 < 75 * 75 then
			return false
		end
	end
	for _, arena in WorldConfig.BossArenas do
		if (x - arena.x) ^ 2 + (z - arena.z) ^ 2 < (arena.radius + 30) ^ 2 then
			return false
		end
	end
	for _, boss in Bosses.List do
		if not Release.fieldBosses then break end
		if (x - boss.anchor[1]) ^ 2 + (z - boss.anchor[2]) ^ 2 < 70 * 70 then
			return false
		end
	end
	return true
end

-- Deterministic for a given chunk; exposed for tests.
function SpatialGridService.plan(cx: number, cz: number, count: number, salt: number): { Vector3 }
	local random = SpatialMath.random(SpatialMath.chunkSeed(cx, cz) + salt)
	local size, inset = SpatialMath.ChunkSize, 24
	local points: { Vector3 } = {}
	for _ = 1, count * 8 do
		if #points >= count then
			break
		end
		local x = cx * size + inset + random() * (size - inset * 2)
		local z = cz * size + inset + random() * (size - inset * 2)
		if clear(x, z) then
			table.insert(points, Vector3.new(x, DuneMath.height(x, z), z))
		end
	end
	return points
end

---------------------------------------------------------------- harvestables

local function harvest(player: Player, node: Node)
	if not node.available or not DataService.peek(player) then
		return
	end
	local entry = node.entry
	local counter = "Harvest_" .. entry.id
	if not DataService.update(player, function(draft)
		ProfileSchema.addEssence(draft, entry.essence)
		draft.Quest.counters[counter] = (draft.Quest.counters[counter] or 0) + 1
		return true
	end) then
		return
	end
	node.available = false
	node.respawnAt = os.clock() + entry.respawn
	node.model.Parent = nil
	Bridge.notify(player, { kind = "Essence", message = `{entry.name} gathered  +{entry.essence} essence`, amount = entry.essence })
end

local function buildNode(id: string, entry: Regions.HarvestEntry, at: Vector3): Node
	local model = Instance.new("Model")
	model.Name = id
	model:SetAttribute("OZ_Harvest", entry.id)
	pcall(function()
		(model :: any).ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
	local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Size = size
		p.CFrame = cframe
		p.Color = color
		p.Material = material
		p.Parent = model
		return p
	end
	local color = Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3])
	local base = part("Base", Vector3.new(3, 1, 3), CFrame.new(at + Vector3.new(0, 0.4, 0)), Color3.fromRGB(60, 52, 46), Enum.Material.Slate)
	local gem = part("Gem", Vector3.new(0.9, 2.6, 0.9), CFrame.new(at + Vector3.new(0, 2, 0)) * CFrame.Angles(0.2, 0.7, 0.25), color, Enum.Material.Neon)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 12
	light.Parent = gem
	model.PrimaryPart = base
	local node: Node = { id = id, entry = entry, model = model, available = true, respawnAt = 0, unregister = nil }
	node.unregister = InteractionService.register(base, {
		id = id, kind = "Harvest", action = "Gather", title = entry.name, range = 9, hold = 0.4,
		handler = function(player)
			harvest(player, node)
		end,
	})
	return node
end

---------------------------------------------------------------- populate / despawn

local function populate(chunk: Chunk)
	local region = Regions.get(chunk.regionId)
	if not region then
		return
	end
	chunk.spawned = true
	if region.id=="Region1_Desolation" then
		for _,site in Encounters[SpatialMath.key(chunk.cx,chunk.cz)] or {} do
			table.insert(chunk.enemies,Hostile.spawn(site,groundY(site.x,site.z,site.layer)))
		end
	else
		for index, entry in region.enemies do
			-- regions with two kinds alternate them between neighbouring chunks
			if #region.enemies > 1 and (chunk.cx + chunk.cz + index) % #region.enemies ~= 0 then
				continue
			end
			for i, at in SpatialGridService.plan(chunk.cx, chunk.cz, entry.perChunk, index * 31) do
				local enemy = EnemyBase.new({
					name = entry.name, position = at, color = Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3]),
					mobile = true, aggressive = true, autoRespawn = false, reward = entry.reward, damage = entry.damage,
					poise = entry.poise, maxHealth = entry.health, patrol = 14 + i,
				}, at.Y)
				table.insert(chunk.enemies, enemy)
			end
		end
	end
	for index, entry in region.harvestables do
		for i, at in SpatialGridService.plan(chunk.cx, chunk.cz, entry.perChunk, 500 + index) do
			local node = buildNode(`Harvest:{chunk.cx}:{chunk.cz}:{index}:{i}`, entry, at)
			node.model.Parent = harvestFolder
			table.insert(chunk.nodes, node)
		end
	end
end

local function despawn(chunk: Chunk)
	for _, enemy in chunk.enemies do
		EnemyBase.remove(enemy)
	end
	for _, node in chunk.nodes do
		if node.unregister then
			node.unregister()
		end
		node.model:Destroy()
	end
	table.clear(chunk.enemies)
	table.clear(chunk.nodes)
	chunk.spawned = false
end

local function despawnBoss(id: string)
	local record = bosses[id]
	if record then
		bosses[id] = nil
		FieldBossBase.discard(record.enemy)
	end
end

---------------------------------------------------------------- public API

function SpatialGridService:SetRegionUnlocked(regionId: string, value: boolean)
	if not Regions.get(regionId) then
		warn(`[SpatialGridService] unknown region "{regionId}"`)
		return
	end
	value = value and Release.region(regionId)
	if unlocked[regionId] == value then
		return
	end
	unlocked[regionId] = value
	if not value then
		for _, chunk in chunks do
			if chunk.regionId == regionId then
				despawn(chunk)
			end
		end
		for _, def in Bosses.List do
			if def.regionId == regionId then
				despawnBoss(def.id)
			end
		end
	end
end

function SpatialGridService:IsRegionUnlocked(regionId: string): boolean
	return unlocked[regionId] == true
end

function SpatialGridService.chunk(cx: number, cz: number): Chunk?
	return chunks[SpatialMath.key(cx, cz)]
end

function SpatialGridService.fieldBoss(id: string): EnemyBase.Enemy?
	local record = bosses[id]
	return if record then record.enemy else nil
end

---------------------------------------------------------------- tick

local function tierAt(position: Vector3): SpatialMath.Tier?
	local chunk = chunks[SpatialMath.key(SpatialMath.chunkOf(position.X, position.Z))]
	if not chunk then
		return nil
	end
	return if unlocked[chunk.regionId] then chunk.tier else "Dormant"
end

function SpatialGridService.update()
	local now = os.clock()
	local players: { Vector3 } = {}
	for _, c in CombatService.alivePlayers() do
		table.insert(players, c.root.Position)
	end

	local budget = SPAWNS_PER_UPDATE
	for _, chunk in chunks do
		local distance = math.huge
		for _, p in players do
			distance = math.min(distance, SpatialMath.distanceToChunk(chunk.cx, chunk.cz, p.X, p.Z))
		end
		chunk.tier = SpatialMath.tierFor(distance, chunk.tier)
		if chunk.tier ~= "Dormant" and unlocked[chunk.regionId] and not chunk.spawned and budget > 0 then
			budget -= 1
			populate(chunk)
		end
		for _, node in chunk.nodes do
			if not node.available and now >= node.respawnAt then
				node.available = true
			end
			local parent = if chunk.tier ~= "Dormant" and node.available then harvestFolder else nil
			if node.model.Parent ~= parent then
				node.model.Parent = parent
			end
		end
	end

	for _, def in Bosses.List do
		local record = bosses[def.id]
		if record then
			if record.enemy.slain then
				record.slainAt = record.slainAt or now
				if now - (record.slainAt :: number) >= Bosses.RespawnSeconds then
					despawnBoss(def.id)
				end
			end
		elseif Release.fieldBosses and unlocked[def.regionId] then
			local tier = tierAt(Vector3.new(def.anchor[1], 0, def.anchor[2]))
			if tier and tier ~= "Dormant" then
				bosses[def.id] = { enemy = FieldBossBase.new(def), slainAt = nil }
			end
		end
	end

	-- Every EnemyBase (hand-placed ones included) takes the tier of the chunk it stands in.
	for _, enemy in EnemyBase.all() do
		local combatant = enemy.combatant
		local position = if combatant then combatant.root.Position else enemy.home.Position
		local tier = tierAt(position)
		if tier then
			EnemyBase.setTier(enemy, if enemy.target and tier ~= "Dormant" then "Active" else tier)
		end
	end
end

function SpatialGridService.Start()
	register()
	local folder = janitor:Add(Instance.new("Folder"))
	folder.Name = "OzHarvest"
	folder.Parent = workspace
	harvestFolder = folder
	for _, region in Regions.List do
		unlocked[region.id] = Release.region(region.id)
	end
	janitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= UPDATE_EVERY then
			elapsed = 0
			SpatialGridService.update()
		end
	end))
	janitor:Add(function()
		for _, chunk in chunks do
			despawn(chunk)
		end
		for _, def in Bosses.List do
			despawnBoss(def.id)
		end
		table.clear(chunks)
		table.clear(unlocked)
		harvestFolder = nil
	end)
end

function SpatialGridService.Destroy()
	janitor:Cleanup()
end

return SpatialGridService
