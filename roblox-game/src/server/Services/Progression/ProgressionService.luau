--!strict
-- Server-authoritative progression. Flags live inside the player's profile (ProfileData.Progression),
-- so they persist through the same session-locked DataStore as everything else and are repaired by
-- ProfileSchema on load.
-- Release availability is independent of all saved region flags.
-- Every mutator takes an optional player; without one it applies to everyone loaded.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Flags = require(Shared.Data.ProgressionFlags)
local BossDatabase = require(Shared.Data.BossDatabase)
local RegionDatabase = require(Shared.Data.RegionDatabase)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local Types = require(Shared.Types.GameTypes)
local Services = script.Parent.Parent
local Schema=require(Services.Parent.Data.ProfileSchema)
local DataService = require(Services.DataService)
local SpatialGridService = require(Services.OpenWorld.SpatialGridService)
local RegionGates = require(script.Parent.RegionGates)

type BossListener = (player: Player, bossId: string) -> ()

local janitor = Janitor.new()
local sent: { [Player]: string } = {}
local bossListeners: { BossListener } = {}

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

-- The server has one physical release boundary, even with mixed generations of saves.
function ProgressionService.refreshRegions()
	for _, region in RegionDatabase.List do
		SpatialGridService:SetRegionUnlocked(region.id, Release.region(region.id))
	end
	RegionGates.update(Release.region)
end

---------------------------------------------------------------- mutators

-- Records the kill and everything it opens. True if it was new for at least one player.
function ProgressionService.DefeatBoss(_self: any, bossId: string, player: Player?): boolean
	local entry = BossDatabase.get(bossId)
	if not entry or not entry.implemented or not Release.boss(bossId) or not Flags.isBossId(bossId) then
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
		Schema.addEssence(draft,entry.rewards.essence)
		draft.Quest.bossesSlain+=1
		for _,item in entry.rewards.items do
			if not Schema.addItem(draft,item) then return false end
		end
		for _,id in entry.unlocks.movement do
			local field=Flags.MovementKeys[id]
			local movement=progression.movementUnlocks :: any
			if field then movement[field]=true end
			if id=="dash" then movement.airDashUnlocked=true end
		end
		for _, region in entry.unlocks.regions do
			(progression.regionsUnlocked :: any)[region] = true
		end
		return true
	end)
	for _, each in changed do
		for _, region in entry.unlocks.regions do
			local info = RegionDatabase.get(Flags.RegionIds[region])
			if info then
				Bridge.notify(each, { kind = "Essence", message = `Eligibility for {info.displayName} recorded. The canal remains sealed.` })
			end
		end
		for _, id in entry.unlocks.movement do
			if id=="dash" then Bridge.notify(each,{kind="Essence",message="Sand-Strider unlocked. Dodge in midair."}) end
		end
		for _, listener in table.clone(bossListeners) do
			task.spawn(listener, each, bossId)
		end
	end
	ProgressionService.refreshRegions()
	return #changed > 0
end

function ProgressionService.UnlockRegion(_self: any, regionId: string, player: Player?): boolean
	if not Release.region(regionId) then
		return false
	end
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
	if not Release.monolith(monolithId) then
		return
	end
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
	if not Release.endings then
		return
	end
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

-- Flags that other systems already record (monoliths, lore, endings) are copied in.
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
			-- Keep historical eligibility without opening the region.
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

function ProgressionService.Start()
	RegionGates.build(janitor)
	ProgressionService.refreshRegions()
	janitor:Add(DataService.onLoaded(changed))
	janitor:Add(DataService.onChanged(changed))
	janitor:Add(DataService.onReleasing(function(player) sent[player] = nil end))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		sent[player] = nil
	end))
end

function ProgressionService.Destroy()
	janitor:Cleanup()
	table.clear(sent)
	table.clear(bossListeners)
end

return ProgressionService
