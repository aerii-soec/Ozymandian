--!strict
-- Server-authoritative progression. Flags live inside the player's profile (ProfileData.Progression),
-- so they persist through the same session-locked DataStore as everything else and are repaired by
-- ProfileSchema on load. Each client is told only about itself. The world's region locks follow the
-- union of what the players in this server have unlocked.
--
-- Every mutator takes an optional player; without one it applies to everyone loaded.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Flags = require(Shared.Data.ProgressionFlags)
local BossDatabase = require(Shared.Data.BossDatabase)
local RegionDatabase = require(Shared.Data.RegionDatabase)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local Types = require(Shared.Types.GameTypes)
local Services = script.Parent.Parent
local DataService = require(Services.DataService)
local CombatService = require(Services.CombatService)
local SpatialGridService = require(Services.OpenWorld.SpatialGridService)
local RegionGates = require(script.Parent.RegionGates)

type BossListener = (player: Player, bossId: string) -> ()

local janitor = Janitor.new()
local sent: { [Player]: string } = {}
local opened: { [string]: boolean } = {} -- regions this service opened
local bossListeners: { BossListener } = {}
local elapsed = 0

local ProgressionService = {}

local function loaded(player: Player?): { Player }
	if player then
		return if DataService.peek(player) then { player } else {}
	end
	local list: { Player } = {}
	for _, other in Players:GetPlayers() do
		if DataService.peek(other) then
			table.insert(list, other)
		end
	end
	return list
end

function ProgressionService.get(player: Player): Flags.Progression?
	local data = DataService.peek(player)
	return if data then data.Progression else nil
end

-- True when `player` (or anyone loaded, without one) holds the flag at `path`.
function ProgressionService.HasFlag(_self: any, path: string, player: Player?): boolean
	for _, each in loaded(player) do
		local progression = ProgressionService.get(each)
		if progression and Flags.has(progression, path) then
			return true
		end
	end
	return false
end

local function mutate(player: Player?, change: (Types.ProfileData) -> boolean): { Player }
	local changed: { Player } = {}
	for _, each in loaded(player) do
		if DataService.update(each, change) then
			table.insert(changed, each)
		end
	end
	return changed
end

---------------------------------------------------------------- region gating

local function occupied(region: RegionDatabase.Region): boolean
	for _, c in CombatService.alivePlayers() do
		local p = c.root.Position
		if p.X >= region.minX and p.X < region.maxX and p.Z >= region.minZ and p.Z < region.maxZ then
			return true
		end
	end
	return false
end

-- Opens every region somebody here has earned; closes it again once they have left and it is empty.
function ProgressionService.refreshRegions()
	local previewUnbuilt = workspace:GetAttribute("OZ_OpenUnbuiltRegions") == true
	local players = loaded(nil)
	for _, key in Flags.RegionKeys do
		if key == "Region1" then
			continue
		end
		local id = Flags.RegionIds[key]
		local wanted = false
		for _, player in players do
			local progression = ProgressionService.get(player)
			if progression and (progression.regionsUnlocked :: any)[key] then
				wanted = true
				break
			end
		end
		-- A region whose gatekeeper is not in the world yet can be left open (Workspace attribute).
		local keeper = BossDatabase.gatekeeper(key)
		if previewUnbuilt and keeper and not keeper.implemented then
			wanted = true
		end
		if wanted and not opened[id] then
			opened[id] = true
			SpatialGridService:SetRegionUnlocked(id, true)
		elseif not wanted and opened[id] then
			local region = RegionDatabase.get(id)
			if region and not occupied(region) then
				opened[id] = nil
				if workspace:GetAttribute("OZ_UnlockAllRegions") ~= true then
					SpatialGridService:SetRegionUnlocked(id, false)
				end
			end
		end
	end
	RegionGates.update(function(regionId: string): boolean
		return SpatialGridService:IsRegionUnlocked(regionId)
	end)
end

---------------------------------------------------------------- mutators

-- Records the kill and everything it opens. True if it was new for at least one player.
function ProgressionService.DefeatBoss(_self: any, bossId: string, player: Player?): boolean
	local entry = BossDatabase.get(bossId)
	if not entry or not Flags.isBossId(bossId) then
		warn(`[ProgressionService] unknown boss "{bossId}"`)
		return false
	end
	local changed = mutate(player, function(draft)
		local progression = draft.Progression
		local defeated = progression.bossesDefeated :: any
		if defeated[bossId] then
			return false
		end
		defeated[bossId] = true
		for _, region in entry.unlocks.regions do
			(progression.regionsUnlocked :: any)[region] = true
		end
		return true
	end)
	for _, each in changed do
		for _, region in entry.unlocks.regions do
			local info = RegionDatabase.get(Flags.RegionIds[region])
			if info then
				Bridge.notify(each, { kind = "Essence", message = `The way to {info.displayName} stands open` })
			end
		end
		for _, id in entry.unlocks.movement do
			ProgressionService:GrantMovementUnlock(id, each)
		end
		for _, listener in table.clone(bossListeners) do
			task.spawn(listener, each, bossId)
		end
	end
	ProgressionService.refreshRegions()
	return #changed > 0
end

function ProgressionService.UnlockRegion(_self: any, regionId: string, player: Player?): boolean
	local key = Flags.regionKey(regionId)
	if not key then
		warn(`[ProgressionService] unknown region "{regionId}"`)
		return false
	end
	local changed = mutate(player, function(draft)
		local regions = draft.Progression.regionsUnlocked :: any
		if regions[key] then
			return false
		end
		regions[key] = true
		return true
	end)
	ProgressionService.refreshRegions()
	return #changed > 0
end

function ProgressionService.GrantMovementUnlock(_self: any, id: string, player: Player?): boolean
	local field = Flags.MovementKeys[id]
	if not field then
		warn(`[ProgressionService] unknown movement unlock "{id}"`)
		return false
	end
	local changed = mutate(player, function(draft)
		local movement = draft.Progression.movementUnlocks :: any
		if movement[field] then
			return false
		end
		movement[field] = true
		if id == "dash" then
			movement.airDashUnlocked = true
		end
		return true
	end)
	if id == "dash" then
		for _, each in changed do
			Bridge.notify(each, { kind = "Essence", message = "SAND-STRIDER — your dodge now carries farther, even mid-air" })
		end
	end
	return #changed > 0
end

function ProgressionService.AttuneMonolith(_self: any, monolithId: string, player: Player?)
	mutate(player, function(draft)
		if draft.Progression.monolithsAttuned[monolithId] then
			return false
		end
		draft.Progression.monolithsAttuned[monolithId] = true
		return true
	end)
end

function ProgressionService.CollectLoreFragment(_self: any, fragmentId: string, player: Player?)
	mutate(player, function(draft)
		if draft.Progression.loreFragmentsCollected[fragmentId] then
			return false
		end
		draft.Progression.loreFragmentsCollected[fragmentId] = true
		return true
	end)
end

function ProgressionService.ChooseEnding(_self: any, endingId: string, player: Player?)
	mutate(player, function(draft)
		if draft.Progression.endingChosen == endingId then
			return false
		end
		draft.Progression.endingChosen = endingId
		return true
	end)
end

function ProgressionService.onBossDefeated(listener: BossListener): () -> ()
	table.insert(bossListeners, listener)
	return function()
		local index = table.find(bossListeners, listener)
		if index then
			table.remove(bossListeners, index)
		end
	end
end

---------------------------------------------------------------- mirroring and replication

-- Shrines that stand inside gated regions.
local SHRINE_REGION: { [string]: Flags.RegionKey } = {
	Aethelgard = "Region2", Forges = "Region3", Orrery = "Region4", Necropolis = "Region5",
}

-- Flags that other systems already record (monoliths, lore, endings, the Colossus) are copied in.
local function mirror(player: Player)
	local data = DataService.peek(player)
	if not data then
		return
	end
	local function missing(progression: Flags.Progression, source: Types.ProfileData, apply: boolean): boolean
		local found = false
		for key in source.DiscoveredLocations do
			local monolith = string.match(key, "^Monolith:(.+)$")
			local lore = string.match(key, "^Lore:(.+)$")
			-- whoever has already kindled a shrine beyond a seal (older saves) is never shut out or in
			local beyond = if monolith then SHRINE_REGION[monolith] else nil
			if beyond and not (progression.regionsUnlocked :: any)[beyond] then
				found = true
				if apply then
					(progression.regionsUnlocked :: any)[beyond] = true
				end
			end
			if monolith and not progression.monolithsAttuned[monolith] then
				found = true
				if apply then
					progression.monolithsAttuned[monolith] = true
				end
			elseif lore and not progression.loreFragmentsCollected[lore] then
				found = true
				if apply then
					progression.loreFragmentsCollected[lore] = true
				end
			end
		end
		if source.Quest.kills.colossus and not progression.bossesDefeated.ozymandias then
			found = true
			if apply then
				progression.bossesDefeated.ozymandias = true
			end
		end
		if progression.endingChosen == "" then
			for ending in source.Quest.endings do
				found = true
				if apply then
					progression.endingChosen = ending
				end
				break
			end
		end
		return found
	end
	if missing(data.Progression, data, false) then
		DataService.update(player, function(draft)
			return missing(draft.Progression, draft, true)
		end)
	end
end

local function replicate(player: Player)
	local progression = ProgressionService.get(player)
	if not progression then
		return
	end
	local signature = ""
	for _, id in Flags.BossIds do
		signature ..= if (progression.bossesDefeated :: any)[id] then "1" else "0"
	end
	for _, key in Flags.RegionKeys do
		signature ..= if (progression.regionsUnlocked :: any)[key] then "1" else "0"
	end
	local movement = progression.movementUnlocks
	signature ..= `{movement.dashUnlocked}{movement.airDashUnlocked}{progression.endingChosen}`
	if sent[player] == signature then
		return
	end
	sent[player] = signature
	player:SetAttribute("OZ_Unlock_dash", movement.dashUnlocked)
	player:SetAttribute("OZ_Unlock_airDash", movement.airDashUnlocked)
	Bridge.syncProgression(player, {
		bossesDefeated = table.clone(progression.bossesDefeated),
		regionsUnlocked = table.clone(progression.regionsUnlocked),
		movementUnlocks = table.clone(movement),
		endingChosen = progression.endingChosen,
	})
end

local function changed(player: Player)
	mirror(player)
	replicate(player)
end

-- The Colossus court is its own service; its kill is recorded here for everyone who fought.
local function onDefeated(enemy: CombatService.Combatant, _reward: number)
	if enemy.model:GetAttribute("OZ_BossId") ~= "colossus" then
		return
	end
	local earners: { [Player]: boolean } = {}
	for player in enemy.contributors do
		for _, ally in CombatService.allies(player) do
			earners[ally] = true
		end
	end
	for player in earners do
		ProgressionService:DefeatBoss("ozymandias", player)
	end
end

function ProgressionService.Start()
	RegionGates.build(janitor)
	CombatService.onDefeated(onDefeated)
	janitor:Add(DataService.onLoaded(function(player)
		changed(player)
		ProgressionService.refreshRegions()
	end))
	janitor:Add(DataService.onChanged(changed))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		sent[player] = nil
	end))
	janitor:Add(RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 1 then
			elapsed = 0
			ProgressionService.refreshRegions()
		end
	end))
end

function ProgressionService.Destroy()
	janitor:Cleanup()
	table.clear(sent)
	table.clear(opened)
	table.clear(bossListeners)
	elapsed = 0
end

return ProgressionService
