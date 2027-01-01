--!strict
-- Story boss arenas: rim walls, fog gate entry and lock, containment, reset when the challengers
-- fall, and the gates that open for good on victory.
--
-- A boss stands only while somebody in this server has not yet defeated it. Once everyone here has,
-- the gates stay open and it never returns for them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Bridge = require(Shared.Network.NetworkBridge)
local BossDatabase = require(Shared.Data.BossDatabase)
local Janitor = require(Shared.Util.Janitor)
local Server = script.Parent.Parent.Parent
local Services = Server.Services
local CombatService = require(Services.CombatService)
local CharacterService = require(Services.CharacterService)
local DataService = require(Services.DataService)
local InteractionService = require(Services.InteractionService)
local ProgressionService = require(Services.Progression.ProgressionService)
local ProfileSchema = require(Server.Data.ProfileSchema)
local Guard = require(Server.Security.AntiExploitGuard)
local BossBase = require(Server.AI.BossBase)
local Types = require(Server.AI.BossTypes)

local ArenaTypes = require(script.Parent.ArenaTypes)

export type Dressing = ArenaTypes.Dressing
export type Definition = ArenaTypes.Definition

type Record = {
	definition: Definition,
	arena: Types.Arena,
	folder: Folder,
	gate: Part,
	exit: Part,
	dressing: Dressing,
	participants: { [Player]: boolean },
	boss: Types.Boss?,
	quietUntil: number,
}

local UPDATE_EVERY = 0.1
local GATE_WIDTH = 16

local janitor = Janitor.new()
local records: { [string]: Record } = {}
local elapsed = 0

local ArenaService = {}

function ArenaService.get(id: string): Record?
	return records[id]
end

function ArenaService.boss(id: string): Types.Boss?
	local record = records[id]
	return if record then record.boss else nil
end

local function rootOf(player: Player): BasePart?
	local c = CombatService.combatantOf(player)
	return if c and c.humanoid.Health > 0 then c.root else nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function teleport(player: Player, position: Vector3, lookAt: Vector3)
	local character = player.Character
	if character then
		Guard.allowTeleport(player)
		character:PivotTo(CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z)))
	end
end

local function count(record: Record): number
	local n = 0
	for _ in record.participants do
		n += 1
	end
	return n
end

local function leave(record: Record, player: Player)
	if record.participants[player] then
		record.participants[player] = nil
		if player.Parent then
			player:SetAttribute("OZ_Arena", nil)
			Bridge.encounter({ kind = "Hide", boss = record.definition.script.id }, player)
		end
	end
end

-- No living challengers: the boss recovers and the fog gate admits again.
local function reopen(record: Record)
	local boss = record.boss
	if boss and count(record) == 0 and boss.state ~= "Dormant" and boss.state ~= "Dying" and boss.state ~= "Dead" then
		BossBase.rest(boss)
		record.dressing.restore()
	end
end

local function allied(record: Record, player: Player): boolean
	for _, ally in CombatService.allies(player) do
		if record.participants[ally] then
			return true
		end
	end
	return false
end

local function join(record: Record, player: Player)
	local boss = record.boss
	if not boss then
		return
	end
	record.participants[player] = true
	player:SetAttribute("OZ_Arena", record.definition.id)
	BossBase.engage(boss)
end

-- Fog gate traversal. Returns true when the player was let in.
function ArenaService.enter(player: Player, id: string): boolean
	local record = records[id]
	local boss = record and record.boss
	if not record or not boss or not rootOf(player) or record.participants[player] then
		return false
	end
	if boss.state == "Dying" or boss.state == "Dead" then
		return false
	end
	if count(record) > 0 and not allied(record, player) then
		Bridge.notify(player, { kind = "Denied", message = "The fog will not part while another fights within" })
		return false
	end
	local definition = record.definition
	teleport(player, definition.center + definition.entrance * (definition.radius - 8) + Vector3.new(0, 3, 0), definition.center)
	join(record, player)
	return true
end

---------------------------------------------------------------- gates and victory

local function setGates(record: Record, closed: boolean)
	local parent: Instance? = if closed then record.folder else nil
	if record.gate.Parent == parent then
		return
	end
	record.gate.Parent = parent
	record.exit.Parent = parent
	local id = "FogGate:" .. record.definition.id
	if closed then
		local definition = BossDatabase.get(record.definition.script.id) :: BossDatabase.Boss
		InteractionService.register(record.gate, {
			id = id, kind = "Fog", action = "Traverse the fog", title = definition.name, range = 10, hold = 0.6,
			handler = function(player)
				ArenaService.enter(player, record.definition.id)
			end,
		})
	else
		InteractionService.unregister(id)
	end
end

local function grantItems(player: Player, items: { string })
	if #items == 0 then
		return
	end
	DataService.update(player, function(draft)
		for _, item in items do
			ProfileSchema.addItem(draft, item)
		end
		return true
	end)
end

-- Death cinematic has finished: record the kill, grant what it opens, and remove it for good.
local function victory(record: Record, boss: Types.Boss, fighters: { Player })
	local definition = boss.definition
	for _, player in fighters do
		if player.Parent and ProgressionService:DefeatBoss(definition.id, player) then
			grantItems(player, definition.rewards.items)
			DataService.update(player, function(draft)
				draft.Quest.bossesSlain += 1
				return true
			end)
		end
		if player.Parent then
			Bridge.encounter({ kind = "Felled", boss = definition.id, name = definition.name, epithet = definition.epithet }, player)
		end
	end
	for player in table.clone(record.participants) do
		record.participants[player] = nil
		player:SetAttribute("OZ_Arena", nil)
	end
	record.boss = nil
	record.quietUntil = os.clock() + 20
	BossBase.discard(boss)
	setGates(record, false)
end

---------------------------------------------------------------- upkeep

local function wanted(record: Record): boolean
	for _, player in Players:GetPlayers() do
		if DataService.peek(player)
			and not ProgressionService:HasFlag(`bossesDefeated.{record.definition.script.id}`, player) then
			return true
		end
	end
	return false
end

local function step(record: Record, now: number)
	local definition = record.definition
	local boss = record.boss
	local need = wanted(record)
	if not boss and need and now >= record.quietUntil then
		record.dressing.restore()
		local created = BossBase.new(definition.script, record.arena)
		BossBase.onDefeated(created, function(fallen, fighters)
			victory(record, fallen, fighters)
		end)
		record.boss = created
		boss = created
	elseif boss and not need and boss.state == "Dormant" then
		record.boss = nil
		BossBase.discard(boss)
		boss = nil
	end
	setGates(record, boss ~= nil)
	if not boss or boss.state == "Dead" then
		return
	end

	local inner = definition.radius - 3
	for player in table.clone(record.participants) do
		local root = rootOf(player)
		if not root or flat(root.Position - definition.center).Magnitude > definition.radius + 60 then
			leave(record, player)
			continue
		end
		local offset = flat(root.Position - definition.center)
		if offset.Magnitude > inner then
			local back = definition.center + offset.Unit * (inner - 2)
			teleport(player, Vector3.new(back.X, root.Position.Y + 0.5, back.Z), definition.center)
		end
	end
	for _, c in CombatService.alivePlayers() do
		local player = c.player
		if player and not record.participants[player] and c.role ~= "Invader"
			and flat(c.root.Position - definition.center).Magnitude < definition.radius - 2 then
			if allied(record, player) then
				join(record, player)
			else
				-- nobody slips past the fog
				local out = definition.center + definition.entrance * (definition.radius + 8) + Vector3.new(0, 4, 0)
				teleport(player, out, definition.center)
			end
		end
	end
	reopen(record)
end

function ArenaService.update()
	local now = os.clock()
	for _, record in records do
		step(record, now)
	end
end

---------------------------------------------------------------- construction

local function gatePart(name: string, at: CFrame, color: Color3, material: Enum.Material, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanQuery = false
	part.Size = Vector3.new(GATE_WIDTH, 22, 2)
	part.CFrame = at
	part.Color = color
	part.Material = material
	part.Transparency = transparency
	return part
end

function ArenaService.register(definition: Definition)
	local entry = BossDatabase.get(definition.script.id)
	if not entry or not entry.implemented or entry.arenaId ~= definition.id
		or records[definition.id] or not Release.boss(definition.script.id, definition.id) then
		return
	end
	local folder = janitor:Add(Instance.new("Folder"))
	folder.Name = definition.id
	folder.Parent = workspace
	local center, radius, entrance = definition.center, definition.radius, definition.entrance

	local function rimAt(direction: Vector3, height: number): CFrame
		local position = center + direction * radius + Vector3.new(0, height, 0)
		return CFrame.lookAt(position, Vector3.new(center.X, position.Y, center.Z))
	end
	local segments = math.floor(2 * math.pi * radius / 11)
	local gap = (GATE_WIDTH / 2 + 5) / radius
	local gateAngle = math.atan2(entrance.Z, entrance.X)
	for i = 0, segments - 1 do
		local angle = i / segments * math.pi * 2
		local open = false
		for _, door in { gateAngle, gateAngle + math.pi } do
			local delta = math.abs((angle - door + math.pi) % (2 * math.pi) - math.pi)
			open = open or delta < gap
		end
		if not open then
			definition.rim(folder, rimAt(Vector3.new(math.cos(angle), 0, math.sin(angle)), 0), i)
		end
	end

	local gate = gatePart("FogGate", rimAt(entrance, 11), Color3.fromRGB(236, 226, 200), Enum.Material.ForceField, 0.25)
	local exit = gatePart("ExitSeal", rimAt(-entrance, 11), Color3.fromRGB(120, 98, 70), Enum.Material.Slate, 0)
	local dressing = definition.dress(folder, center)

	local participants: { [Player]: boolean } = {}
	local arena: Types.Arena = {
		id = definition.id, center = center, radius = radius, entrance = entrance,
		participants = function()
			local list: { CombatService.Combatant } = {}
			for player in participants do
				local c = CombatService.combatantOf(player)
				if c and c.humanoid.Health > 0 then
					table.insert(list, c)
				end
			end
			return list
		end,
		smash = dressing.smash,
		blocked = dressing.blocked,
	}
	records[definition.id] = {
		definition = definition, arena = arena, folder = folder, gate = gate, exit = exit, dressing = dressing,
		participants = participants, boss = nil, quietUntil = 0,
	}
	janitor:Add(function()
		local record = records[definition.id]
		if record then
			if record.boss then
				BossBase.discard(record.boss)
			end
			InteractionService.unregister("FogGate:" .. definition.id)
			record.gate:Destroy()
			record.exit:Destroy()
			records[definition.id] = nil
		end
	end)
end

function ArenaService.Start()
	local Arenas = script.Parent.Arenas
	ArenaService.register(require(Arenas.GatesOfDustArena))
	ArenaService.register(require(Arenas.BoneDunesArena))

	janitor:Add(CharacterService.onDeath(function(player)
		for _, record in records do
			leave(record, player)
			reopen(record)
		end
	end))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		for _, record in records do
			record.participants[player] = nil
			reopen(record)
		end
	end))
	janitor:Add(DataService.onLoaded(function(player)
		local epoch = player:GetAttribute("OZ_SlotEpoch")
		janitor:Add(task.delay(8, function()
			if epoch ~= player:GetAttribute("OZ_SlotEpoch") then return end
			for _, arenaId in { "GatesOfDustArena", "BoneDunesArena" } do
				local record = records[arenaId]
				if not record then
					continue
				end
				local id = record.definition.script.id
				if player.Parent and not ProgressionService:HasFlag(`bossesDefeated.{id}`, player) then
					Bridge.notify(player, { kind = "Fog", message = record.definition.rumour })
					break
				end
			end
		end))
	end))
	janitor:Add(RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= UPDATE_EVERY then
			elapsed = 0
			ArenaService.update()
		end
	end))
end

function ArenaService.Destroy()
	janitor:Cleanup()
	table.clear(records)
	elapsed = 0
end

return ArenaService
