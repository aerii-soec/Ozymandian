--!strict
-- The Sunken Throne. Judges inventory, kills and quest flags, plays one of four endings, and turns the
-- world over into New Game+.
--
-- The whole rollover is committed to the profile the moment an ending is chosen, so leaving during the
-- cutscene loses nothing. Only the respawn waits for the credits to be dismissed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Types = require(Shared.Types.GameTypes)
local DialogueTypes = require(Shared.Types.DialogueTypes)
local Endings = require(Shared.Data.EndingCutscenes)
local Lore = require(Shared.Data.ItemLoreDatabase)
local ItemDatabase = require(Shared.Data.ItemDatabase)
local ProgressionFlags = require(Shared.Data.ProgressionFlags)
local Formulas = require(Shared.Stats.Formulas)
local StoryConfig = require(Shared.Config.StoryConfig)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local ProfileSchema = require(script.Parent.Parent.Data.ProfileSchema)
local DataService = require(script.Parent.DataService)
local CombatService = require(script.Parent.CombatService)
local InteractionService = require(script.Parent.InteractionService)
local DeathDropService = require(script.Parent.DeathDropService)
local QuestService = require(script.Parent.QuestService)
local WardenService = require(script.Parent.WardenService)
local EnemyBase = require(script.Parent.EnemyBase)

local AUTO_CONTINUE = 240 -- seconds
-- Story flags that survive into the next journey.
local KEPT_FLAGS = { knows_extinguish = true }

local janitor = Janitor.new()
local pending: { [Player]: string } = {} -- ending awaiting "Continue"

local EndingService = {}

-- A shared server opening a border doesn't count as a personal victory.
local roads = {
	{ "Threshold", "CourtGate", "Pilgrim" },
	{ "Aethelgard" }, { "Forges" }, { "Orrery" }, { "Necropolis" },
}

local function flames(data: Types.ProfileData): number
	local count = 0
	for _, shrines in roads do
		for _, id in shrines do
			if data.DiscoveredLocations["Monolith:" .. id] then
				count += 1
				break
			end
		end
	end
	return count
end

-- Storage is reversible. Depositing a memory must not invalidate a throne choice.
local function hasMemory(data: Types.ProfileData, id: string): boolean
	if ProfileSchema.countItem(data, id) > 0 then
		return true
	end
	for _, slot in data.Storage do
		if slot.itemId == id then
			return true
		end
	end
	return false
end

-- Can this ending be chosen, and if not, what is missing?
function EndingService.evaluate(data: Types.ProfileData, id: string): (boolean, string?)
	if not Release.endings then
		return false, "Unavailable"
	end
	if not data.Quest.kills[StoryConfig.Colossus.id] then
		return false, "The Colossus still holds the noon"
	end
	if id == "GoldenMirage" then
		return true, nil
	elseif id == "DustAndDespair" then
		if data.Quest.flags.knows_extinguish then
			return true, nil
		end
		return false, "You do not know how a lamp ends (ask the astrologer, or the maiden)"
	elseif id == "FiveDawns" then
		local wins = data.Progression.bossesDefeated
		if not wins.khem_ra or not wins.ankh_vor then
			return false, if not wins.khem_ra then "Defeat Khem-Ra" else "Defeat Ankh-Vor"
		end
		local lit = flames(data)
		if lit < #roads then
			return false, `Kindle a monolith in each region ({lit}/5)`
		end
		return true, nil
	elseif id == "NewSovereign" then
		local held = 0
		for _, remembrance in Lore.Remembrances do
			if hasMemory(data, remembrance) then
				held += 1
			end
		end
		if held == #Lore.Remembrances then
			return true, nil
		end
		return false, `Requires all four Remembrances ({held}/4)`
	end
	return false, "Unknown"
end

local function wornName(data: Types.ProfileData, slot: string): string
	local uid = (data.Equipment :: any)[slot]
	for _, entry in data.Inventory do
		if entry.uid == uid then
			local item = ItemDatabase.get(entry.itemId)
			return if item then item.name else "-"
		end
	end
	return "-"
end

local function statistics(data: Types.ProfileData): DialogueTypes.EndingStats
	local remembrances = 0
	for _, remembrance in Lore.Remembrances do
		if hasMemory(data, remembrance) then
			remembrances += 1
		end
	end
	local a = Formulas.attribute
	return {
		deaths = data.Quest.deaths,
		bossesThisCycle = QuestService.bossCount(data),
		bossesTotal = data.Quest.bossesSlain,
		essenceCollected = data.Quest.essenceEarned,
		remembrances = remembrances,
		level = data.Level,
		vigor = a(data.Stats.Vigor),
		endurance = a(data.Stats.Endurance),
		strength = a(data.Stats.Strength),
		dexterity = a(data.Stats.Dexterity),
		resonance = a(data.Stats.Resonance),
		weapon = wornName(data, "MainHand"),
		armor = wornName(data, "Chest"),
		nextCycle = math.min(StoryConfig.MaxCycle, data.Quest.cycle + 1),
	}
end

-- The New Game+ transformation: level, attributes and gear stay; the story starts over.
local function rollOver(data: Types.ProfileData, id: string)
	local quest = data.Quest
	quest.endings[id] = true
	quest.cycle = math.min(StoryConfig.MaxCycle, quest.cycle + 1)
	quest.kills = {}
	ProgressionFlags.newJourney(data.Progression)
	data.Progression.endingChosen = id
	quest.counters = {}
	local flags = {}
	for flag in quest.flags do
		if KEPT_FLAGS[flag] then
			flags[flag] = true
		end
	end
	quest.flags = flags

	local function purge(list: { Types.InventorySlot })
		for i = #list, 1, -1 do
			local item = ItemDatabase.get(list[i].itemId)
			if item and (item.category == "Remembrance" or item.category == "KeyItem") then
				table.remove(list, i)
			end
		end
	end
	purge(data.Inventory)
	purge(data.Storage)

	for key in table.clone(data.DiscoveredLocations) do
		-- monoliths, remains and the shortcut reset; lore and the poem journal are the player's own
		if string.match(key, "^Monolith:") or string.match(key, "^Loot:") or string.match(key, "^Door:") then
			data.DiscoveredLocations[key] = nil
		end
	end
	data.CurrentMonolith = ProfileSchema.DefaultMonolith
	data.DeathMarker = { Position = { 0, 0, 0 }, LostEssenceAmount = 0, Exists = false }
	data.FlaskCharges = data.FlaskMax
end

-- Server side of the final choice. Returns true when the ending began.
function EndingService.choose(player: Player, id: string): boolean
	if not Release.endings then
		return false
	end
	local data = DataService.peek(player)
	local c = CombatService.combatantOf(player)
	local ending = Endings.get(id)
	if not data or not c or not ending or pending[player] or c.humanoid.Health <= 0 or c.session
		or not EndingService.evaluate(data, id) then
		return false
	end
	local stats = statistics(data)
	local flags = table.clone(data.Quest.flags)
	local applied = DataService.update(player, function(draft)
		if not EndingService.evaluate(draft, id) then
			return false
		end
		rollOver(draft, id)
		return true
	end)
	if not applied then
		return false
	end
	pending[player] = id
	c.model:SetAttribute("OZ_SafeUntil", os.clock() + AUTO_CONTINUE)
	c.root.Anchored = true
	DeathDropService.remove(player)
	Bridge.story(player, {
		kind = "Ending", id = id, focus = Vector3.new(StoryConfig.Throne.x, 0, StoryConfig.Throne.z),
		stats = stats, flags = flags,
	})
	janitor:Add(task.delay(AUTO_CONTINUE, function()
		EndingService.continue(player)
	end), nil, "continue" .. player.UserId)
	return true
end

-- The credits were dismissed: wake at the Threshold in the next journey.
function EndingService.continue(player: Player): boolean
	if not Release.endings then
		return false
	end
	if not pending[player] then
		return false
	end
	pending[player] = nil
	janitor:Remove("continue" .. player.UserId)
	WardenService.forget(player)
	Bridge.story(player, { kind = "Resume" })
	if #Players:GetPlayers() <= 1 then
		EnemyBase.resetAll()
	end
	local data = DataService.peek(player)
	if data then
		player:SetAttribute("OZ_PassedFog", nil)
		Bridge.notify(player, { kind = "Fog", message = `Journey {data.Quest.cycle + 1} begins. The sand remembers you.` })
	end
	pcall(function()
		player:LoadCharacterAsync()
	end)
	return true
end

function EndingService.approach(player: Player)
	if not Release.endings then
		return
	end
	local data = DataService.peek(player)
	local c = CombatService.combatantOf(player)
	local throne = InteractionService.part("Throne")
	if not data or not c or not throne then
		return
	end
	if c.session then
		Bridge.notify(player, { kind = "Denied", message = "The throne will not be shared" })
		return
	end
	local choices: { DialogueTypes.ChoiceView } = {}
	for _, ending in Endings.List do
		local open, why = EndingService.evaluate(data, ending.id)
		table.insert(choices, { id = ending.id, text = ending.choice, locked = not open, hint = why })
	end
	table.insert(choices, { id = "leave", text = "Step back", locked = false })
	QuestService.prompt(player, {
		speaker = "The Sunken Throne", title = "where the noon is kept",
		text = "Beneath the warm stone, the Sun Core turns. Choosing an ending begins a new journey and resets bosses, shrines and Remembrances.",
		voice = "VO_Throne", pitch = 0.5, focus = throne.Position, choices = choices,
	}, function(choiceId)
		if choiceId ~= "leave" then
			EndingService.choose(player, choiceId)
		end
	end)
end

local function build(folder: Folder)
	local t = StoryConfig.Throne
	local hit = workspace:Raycast(Vector3.new(t.x, 60, t.z), Vector3.new(0, -200, 0))
	local base = CFrame.new(t.x, if hit then hit.Position.Y else 0, t.z)
	local stone = Color3.fromRGB(122, 98, 66)
	local gold = Color3.fromRGB(212, 168, 74)
	local function part(name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = base * offset
		p.Color = color
		p.Material = material
		p.Parent = folder
		return p
	end
	part("Dais", Vector3.new(18, 0.6, 14), CFrame.new(0, 0.3, 0), stone, Enum.Material.Sandstone)
	part("Step", Vector3.new(12, 0.6, 9), CFrame.new(0, 0.9, -1), stone, Enum.Material.Sandstone)
	local seat = part("Seat", Vector3.new(5, 2, 4), CFrame.new(0, 2.2, -2), gold, Enum.Material.Metal)
	part("Back", Vector3.new(5, 9, 1), CFrame.new(0, 6.5, -4.4), gold, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		part("Arm", Vector3.new(0.9, 1.6, 4), CFrame.new(side * 2.9, 3.6, -2), gold, Enum.Material.Metal)
		part("Pillar", Vector3.new(2, 14, 2), CFrame.new(side * 7.5, 7, -4), stone, Enum.Material.Sandstone)
	end
	local core = part("SunCore", Vector3.new(2.6, 2.6, 2.6), CFrame.new(0, 12.6, -4.4), Color3.fromRGB(255, 196, 88), Enum.Material.Neon)
	core.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Color = core.Color
	light.Range = 45
	light.Brightness = 2
	light.Parent = core
	janitor:Add(InteractionService.register(seat, {
		id = "Throne", kind = "Dialogue", action = "Approach", title = "The Sunken Throne", range = 10, hold = 0.6,
		handler = EndingService.approach,
	}))
end

function EndingService.Init() end

function EndingService.Start()
	if not Release.endings then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "OzThrone"
	folder.Parent = workspace
	janitor:Add(folder)
	build(folder)
	QuestService.onContinue(EndingService.continue)
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		janitor:Remove("continue" .. player.UserId)
	end))
end

function EndingService.Destroy()
	janitor:Cleanup()
	InteractionService.unregister("Throne")
	table.clear(pending)
end

return EndingService
