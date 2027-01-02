--!strict
-- The saved profile: its template, repair rules and every mutation. No engine calls, so it runs headless.
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Types = require(Shared.Types.GameTypes)
local ItemDatabase = require(Shared.Data.ItemDatabase)
local Formulas = require(Shared.Stats.Formulas)
local ProgressionFlags = require(Shared.Data.ProgressionFlags)

local Classes = require(Shared.Data.ClassDatabase)
local Mastery = require(Shared.Stats.Mastery)

local VERSION = 4
local FLASK_MAX = 3
local MAX_STORAGE = 200
local MAX_ESSENCE = 999999999
local MAX_STAT = 99
local DEFAULT_MONOLITH = "Threshold"
local STATS = Classes.Stats

local ProfileSchema = {}
ProfileSchema.Version = VERSION
ProfileSchema.DefaultMonolith = DEFAULT_MONOLITH

function ProfileSchema.template(): Types.ProfileData
	return {
		Version = VERSION,
		ClassId = "Legacy", Appearance = "Ochre", Baseline = Classes.baseline("Legacy"),
		Created = true, IntroCompleted = true, ChapterCompleted = false,
		Unspent = 0, Mastery = {}, MasteryHistory = {}, Avatar = {},
		StarterGranted = false,
		Progression = ProgressionFlags.template(),
		NextUid = 1,
		Stats = { Vigor = 0, Endurance = 0, Strength = 0, Dexterity = 0, Resonance = 0, Critical = 0, Intelligence = 0 },
		Level = 1,
		Essence = 0,
		CurrentMonolith = DEFAULT_MONOLITH,
		DiscoveredLocations = {},
		Inventory = {},
		Equipment = {},
		DeathMarker = { Position = { 0, 0, 0 }, LostEssenceAmount = 0, Exists = false },
		Storage = {},
		FlaskCharges = FLASK_MAX,
		FlaskMax = FLASK_MAX,
		Quest = {
			flags = {},
			counters = {},
			kills = {},
			deaths = 0,
			essenceEarned = 0,
			bossesSlain = 0,
			cycle = 0,
			endings = {},
		},
	}
end

function ProfileSchema.clone<T>(value: T): T
	if type(value) ~= "table" then
		return (value :: any) :: T
	end
	local copy = {}
	for key, item in value :: any do
		(copy :: any)[key] = ProfileSchema.clone(item)
	end
	return (copy :: any) :: T
end

local function whole(value: any, fallback: number, min: number, max: number): number
	if type(value) ~= "number" or value ~= value then
		return fallback
	end
	return math.floor(math.clamp(value, min, max))
end

-- A save written by a newer build must never be overwritten by this one.
function ProfileSchema.isFromFuture(data: any): boolean
	return type(data) == "table" and type(data.Version) == "number" and data.Version > VERSION
end

local function find(data: Types.ProfileData, uid: string): (Types.InventorySlot?, number?)
	for index, slot in data.Inventory do
		if slot.uid == uid then
			return slot, index
		end
	end
	return nil, nil
end

-- Accessories share two sockets.
local function fits(item: Types.ItemDefinition, slotName: string): boolean
	if item.category == "Accessory" then
		return slotName == "Accessory1" or slotName == "Accessory2"
	end
	return item.slot == slotName
end

-- Repairs anything missing, mistyped or inconsistent. Safe to run any number of times.
function ProfileSchema.sanitize(data: Types.ProfileData)
	local raw = data :: any
	local base = ProfileSchema.template()
	for key, value in base :: any do
		if type(raw[key]) ~= type(value) then
			raw[key] = value
		end
	end
	data.Version = VERSION

	local preset = Classes.get(data.ClassId)
	-- Valid creation-time baselines stay immutable even if a future preset is rebalanced.
	local defaults = Classes.baseline(data.ClassId)
	local baseline = data.Baseline :: any
	for _, key in STATS do
		local value = baseline[key]
		if type(value) ~= "number" or value % 1 ~= 0 or value < 10 or value > 20 then
			baseline[key] = defaults[key]
		end
	end
	Mastery.repair(data, if preset then preset.primary else nil)
	data.Unspent = whole(data.Unspent, 0, 0, MAX_STAT * #STATS)
	local stats = data.Stats :: any
	for _, name in STATS do
		stats[name] = whole(stats[name], 0, 0, MAX_STAT)
	end
	data.Level = Formulas.level(data.Stats) + data.Unspent
	data.Essence = whole(data.Essence, 0, 0, MAX_ESSENCE)

	data.FlaskMax = whole(data.FlaskMax, FLASK_MAX, 1, 10)
	data.FlaskCharges = whole(data.FlaskCharges, data.FlaskMax, 0, data.FlaskMax)

	local used: { [string]: boolean } = {}
	local highest = 0
	local function clean(list: any, limit: number): { Types.InventorySlot }
		local result: { Types.InventorySlot } = {}
		local keys = {}
		for key in list do
			if type(key) == "number" then
				table.insert(keys, key)
			end
		end
		table.sort(keys)
		for _, key in keys do
			local slot = list[key]
			if type(slot) == "table" and type(slot.uid) == "string" and type(slot.itemId) == "string" and not used[slot.uid]
				and #result < limit then
				local item = ItemDatabase.get(slot.itemId)
				if item then
					used[slot.uid] = true
					highest = math.max(highest, tonumber(string.match(slot.uid, "%d+$")) or 0)
					table.insert(result, {
						uid = slot.uid,
						itemId = slot.itemId,
						quantity = whole(slot.quantity, 1, 1, item.maxStack),
						upgradeLevel = whole(slot.upgradeLevel, 0, 0, 25),
					})
				end
			end
		end
		return result
	end
	data.Inventory = clean(raw.Inventory, MAX_STORAGE)
	data.Storage = clean(raw.Storage, MAX_STORAGE)
	data.NextUid = math.max(whole(data.NextUid, 1, 1, MAX_ESSENCE), highest + 1)

	-- Version 1 saves had a single body slot.
	local legacy = (data.Equipment :: any).Armor
	if legacy then
		(data.Equipment :: any).Chest = (data.Equipment :: any).Chest or legacy;
		(data.Equipment :: any).Armor = nil
	end

	local equipment = data.Equipment :: any
	for _,key in {"Chest","Helm","Gauntlets","Greaves","Talisman1","Talisman2"} do
		local old = equipment[key] and find(data,equipment[key])
		local item = old and ItemDatabase.get(old.itemId)
		if item and item.slot then
			local dest = if item.category=="Accessory" and equipment.Accessory1 then "Accessory2" else item.slot
			equipment[dest] = equipment[dest] or equipment[key]
		end
		equipment[key]=nil
	end
	local worn: { [string]: boolean } = {}
	local seen = {} :: {[string]:boolean}
	for _, slotName in ItemDatabase.SlotOrder do
		local uid = equipment[slotName]
		local slot = if type(uid) == "string" then find(data, uid) else nil
		local item = slot and ItemDatabase.get(slot.itemId)
		if not item or not fits(item, slotName) or worn[uid] or seen[item.id] then
			equipment[slotName] = nil
		else
			worn[uid] = true
			seen[item.id]=true
		end
	end
	for key in table.clone(equipment) do
		if not table.find(ItemDatabase.SlotOrder, key) then
			equipment[key] = nil
		end
	end
	for slotName in ItemDatabase.Required :: { [string]: boolean } do
		if not equipment[slotName] then
			for _, slot in data.Inventory do
				local item = ItemDatabase.get(slot.itemId)
				if item and item.slot == slotName then
					equipment[slotName] = slot.uid
					break
				end
			end
		end
	end

	for _,item in data.Inventory do
		if item.upgradeLevel>0 and ItemDatabase.get(item.itemId).weapon then
			data.DiscoveredLocations["Signature:"..item.itemId]=true
		end
	end
	local quest = data.Quest :: any
	for key, value in base.Quest :: any do
		if type(quest[key]) ~= type(value) then
			quest[key] = value
		end
	end
	for _, key in { "deaths", "essenceEarned", "bossesSlain", "cycle" } do
		quest[key] = whole(quest[key], 0, 0, MAX_ESSENCE)
	end
	for _, name in { "flags", "kills", "endings" } do
		for key, value in table.clone(quest[name]) do
			if type(key) ~= "string" or value ~= true then
				quest[name][key] = nil
			end
		end
	end
	for key, value in table.clone(quest.counters) do
		quest.counters[key] = if type(key) == "string" then whole(value, 0, 0, MAX_ESSENCE) else nil
	end

	data.Progression = ProgressionFlags.sanitize(raw.Progression)

	local marker = data.DeathMarker :: any
	local position = marker.Position
	local valid = type(position) == "table"
	if valid then
		for i = 1, 3 do
			local n = position[i]
			valid = valid and type(n) == "number" and n == n and math.abs(n) < 1e6
		end
	end
	marker.LostEssenceAmount = whole(marker.LostEssenceAmount, 0, 0, MAX_ESSENCE)
	marker.Exists = marker.Exists == true and valid and marker.LostEssenceAmount > 0
	if not valid then
		marker.Position = { 0, 0, 0 }
	end
end

function ProfileSchema.countItem(data: Types.ProfileData, itemId: string): number
	local count = 0
	for _, slot in data.Inventory do
		if slot.itemId == itemId then
			count += 1
		end
	end
	return count
end

-- Removes `amount` unworn copies, or nothing at all.
function ProfileSchema.takeItem(data: Types.ProfileData, itemId: string, amount: number): boolean
	local found: { number } = {}
	for index, slot in data.Inventory do
		if slot.itemId == itemId and #found < amount and not ProfileSchema.isEquipped(data, slot.uid) then
			table.insert(found, index)
		end
	end
	if #found < amount then
		return false
	end
	for i = #found, 1, -1 do
		table.remove(data.Inventory, found[i])
	end
	return true
end

function ProfileSchema.addItem(data: Types.ProfileData, itemId: string): Types.InventorySlot?
	if not ItemDatabase.get(itemId) then
		return nil
	end
	local slot: Types.InventorySlot = { uid = `i{data.NextUid}`, itemId = itemId, quantity = 1, upgradeLevel = 0 }
	data.NextUid += 1
	table.insert(data.Inventory, slot)
	return slot
end

-- One time only, so that dropping or unequipping starter gear is never undone.
function ProfileSchema.grantStarter(data: Types.ProfileData)
	if data.StarterGranted then
		return
	end
	data.StarterGranted = true
	for _, entry in ItemDatabase.Starter do
		local slot = ProfileSchema.addItem(data, entry.itemId)
		local item = ItemDatabase.get(entry.itemId)
		if slot and item and item.slot and entry.equip then
			(data.Equipment :: any)[item.slot] = slot.uid
		end
	end
end

function ProfileSchema.equip(data: Types.ProfileData, uid: string): (boolean, string?)
	local slot = find(data, uid)
	local item = slot and ItemDatabase.get(slot.itemId)
	if not item then
		return false, "NotOwned"
	end
	local target = item.slot
	if not target then
		return false, "NotEquippable"
	end
	local equipment = data.Equipment :: any
	if item.category == "Accessory" then
		if equipment.Accessory1 == uid or equipment.Accessory2 == uid then
			return false, "AlreadyEquipped"
		end
		target = if not equipment.Accessory1 then "Accessory1" elseif not equipment.Accessory2 then "Accessory2" else "Accessory1"
	end
	if item.category=="Accessory" then
		for _,key in {"Accessory1","Accessory2"} do
			local other = equipment[key] and find(data,equipment[key])
			if other and other.itemId==item.id then return false,"AlreadyEquipped" end
		end
	end
	if item.weapon then
		local prior=Mastery.equipped(data)
		if prior~=item.weapon.class then data.Avatar.MainHand=nil end
	end
	equipment[target] = uid
	return true, nil
end

function ProfileSchema.unequip(data: Types.ProfileData, slotName: Types.EquipmentSlotName): (boolean, string?)
	if (ItemDatabase.Required :: any)[slotName] then
		return false, "Required"
	end
	local equipment = data.Equipment :: any
	if not equipment[slotName] then
		return false, "Empty"
	end
	equipment[slotName] = nil
	data.Avatar[slotName]=nil
	return true, nil
end

function ProfileSchema.isEquipped(data: Types.ProfileData, uid: string): boolean
	for _, worn in data.Equipment :: any do
		if worn == uid then
			return true
		end
	end
	return false
end

function ProfileSchema.deposit(data: Types.ProfileData, uid: string): (boolean, string?)
	local slot, index = find(data, uid)
	if not slot or not index then
		return false, "NotOwned"
	end
	if ProfileSchema.isEquipped(data, uid) then
		return false, "Equipped"
	end
	if #data.Storage >= MAX_STORAGE then
		return false, "Full"
	end
	table.remove(data.Inventory, index)
	table.insert(data.Storage, slot)
	return true, nil
end

function ProfileSchema.withdraw(data: Types.ProfileData, uid: string): (boolean, string?)
	for index, slot in data.Storage do
		if slot.uid == uid then
			table.remove(data.Storage, index)
			table.insert(data.Inventory, slot)
			return true, nil
		end
	end
	return false, "NotStored"
end

-- Reassign earned points without refunding Essence or changing the next purchase price.
function ProfileSchema.respec(data: Types.ProfileData): (boolean, string?)
	local invested = Formulas.level(data.Stats) - 1
	if invested == 0 then return false, "NoPoints" end
	for _, key in STATS do
		(data.Stats :: any)[key] = 0
	end
	data.Unspent += invested
	return true, nil
end

-- One attribute point, paid for with BaseCost * Level ^ Exponent essence.
function ProfileSchema.levelUp(data: Types.ProfileData, stat: string): (boolean, string?)
	if not table.find(STATS, stat) then
		return false, "UnknownStat"
	end
	local stats = data.Stats :: any
	if stats[stat] >= MAX_STAT then
		return false, "Maxed"
	end
	if data.Unspent <= 0 and data.Level >= Classes.Limit then return false, "LevelCap" end
	local cost = if data.Unspent > 0 then 0 else Formulas.levelCost(data.Level)
	if data.Essence < cost then
		return false, "NotEnoughEssence"
	end
	data.Essence -= cost
	data.Unspent = math.max(0, data.Unspent - 1)
	stats[stat] += 1
	data.Level = Formulas.level(data.Stats) + data.Unspent
	return true, nil
end

-- Death: carried essence moves to a new bloodstain. Whatever the old one held is destroyed for good,
-- even when there is nothing new to drop. Returns (dropped, destroyed).
function ProfileSchema.die(data: Types.ProfileData, x: number, y: number, z: number): (number, number)
	local destroyed = if data.DeathMarker.Exists then data.DeathMarker.LostEssenceAmount else 0
	local lost = data.Essence
	data.Essence = 0
	data.DeathMarker = { Position = { x, y, z }, LostEssenceAmount = lost, Exists = lost > 0 }
	return lost, destroyed
end

function ProfileSchema.recover(data: Types.ProfileData): number
	local marker = data.DeathMarker
	if not marker.Exists then
		return 0
	end
	local amount = marker.LostEssenceAmount
	data.Essence = math.min(MAX_ESSENCE, data.Essence + amount)
	data.DeathMarker = { Position = marker.Position, LostEssenceAmount = 0, Exists = false }
	return amount
end

function ProfileSchema.addEssence(data: Types.ProfileData, amount: number)
	data.Quest.essenceEarned = whole(data.Quest.essenceEarned + math.max(0, amount), 0, 0, MAX_ESSENCE)
	data.Essence = whole(data.Essence + amount, data.Essence, 0, MAX_ESSENCE)
end

return ProfileSchema
