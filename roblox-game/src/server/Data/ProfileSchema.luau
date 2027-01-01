--!strict
-- The saved profile: its template, repair rules and every mutation. No engine calls, so it runs headless.
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Types = require(Shared.Types.GameTypes)
local ItemCatalog = require(Shared.Config.ItemCatalog)
local Formulas = require(Shared.Stats.Formulas)

local VERSION = 1
local MAX_ESSENCE = 999999999
local MAX_STAT = 99
local DEFAULT_MONOLITH = "Threshold"
local STATS = { "Vigor", "Endurance", "Strength", "Dexterity", "Resonance" }

local ProfileSchema = {}
ProfileSchema.Version = VERSION
ProfileSchema.DefaultMonolith = DEFAULT_MONOLITH

function ProfileSchema.template(): Types.ProfileData
	return {
		Version = VERSION,
		StarterGranted = false,
		NextUid = 1,
		Stats = { Vigor = 0, Endurance = 0, Strength = 0, Dexterity = 0, Resonance = 0 },
		Level = 1,
		Essence = 0,
		CurrentMonolith = DEFAULT_MONOLITH,
		DiscoveredLocations = {},
		Inventory = {},
		Equipment = {},
		DeathMarker = { Position = { 0, 0, 0 }, LostEssenceAmount = 0, Exists = false },
	}
end

function ProfileSchema.clone<T>(value: T): T
	if type(value) ~= "table" then
		return value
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

local function find(data: Types.ProfileData, uid: string): Types.InventorySlot?
	for _, slot in data.Inventory do
		if slot.uid == uid then
			return slot
		end
	end
	return nil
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

	local stats = data.Stats :: any
	for _, name in STATS do
		stats[name] = whole(stats[name], 0, 0, MAX_STAT)
	end
	data.Level = Formulas.level(data.Stats)
	data.Essence = whole(data.Essence, 0, 0, MAX_ESSENCE)

	local inventory: { Types.InventorySlot } = {}
	local used: { [string]: boolean } = {}
	local highest = 0
	local keys = {}
	for key in raw.Inventory do
		if type(key) == "number" then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	for _, key in keys do
		local slot = raw.Inventory[key]
		if type(slot) == "table" and type(slot.uid) == "string" and type(slot.itemId) == "string" and not used[slot.uid] then
			local item = ItemCatalog.get(slot.itemId)
			if item then
				used[slot.uid] = true
				highest = math.max(highest, tonumber(string.match(slot.uid, "%d+$")) or 0)
				table.insert(inventory, {
					uid = slot.uid,
					itemId = slot.itemId,
					quantity = whole(slot.quantity, 1, 1, item.maxStack),
					upgradeLevel = whole(slot.upgradeLevel, 0, 0, 25),
				})
			end
		end
	end
	data.Inventory = inventory
	data.NextUid = math.max(whole(data.NextUid, 1, 1, MAX_ESSENCE), highest + 1)

	local equipment = data.Equipment :: any
	for slotName, uid in equipment do
		local slot = if type(uid) == "string" then find(data, uid) else nil
		local item = slot and ItemCatalog.get(slot.itemId)
		if not item or item.slot ~= slotName then
			equipment[slotName] = nil
		end
	end
	for slotName in ItemCatalog.Required do
		if not equipment[slotName] then
			for _, slot in data.Inventory do
				local item = ItemCatalog.get(slot.itemId)
				if item and item.slot == slotName then
					equipment[slotName] = slot.uid
					break
				end
			end
		end
	end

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

function ProfileSchema.addItem(data: Types.ProfileData, itemId: string): Types.InventorySlot?
	if not ItemCatalog.get(itemId) then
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
	for _, entry in ItemCatalog.Starter do
		local slot = ProfileSchema.addItem(data, entry.itemId)
		local item = ItemCatalog.get(entry.itemId)
		if slot and item and item.slot and entry.equip then
			(data.Equipment :: any)[item.slot] = slot.uid
		end
	end
end

function ProfileSchema.equip(data: Types.ProfileData, uid: string): (boolean, string?)
	local slot = find(data, uid)
	local item = slot and ItemCatalog.get(slot.itemId)
	if not item then
		return false, "NotOwned"
	end
	if not item.slot then
		return false, "NotEquippable"
	end
	(data.Equipment :: any)[item.slot] = uid
	return true, nil
end

function ProfileSchema.unequip(data: Types.ProfileData, slotName: Types.EquipmentSlotName): (boolean, string?)
	if (ItemCatalog.Required :: any)[slotName] then
		return false, "Required"
	end
	local equipment = data.Equipment :: any
	if not equipment[slotName] then
		return false, "Empty"
	end
	equipment[slotName] = nil
	return true, nil
end

-- Carried essence moves to the marker, replacing any older one. Dying empty-handed keeps the old one.
function ProfileSchema.die(data: Types.ProfileData, x: number, y: number, z: number): number
	local lost = data.Essence
	if lost <= 0 then
		return 0
	end
	data.Essence = 0
	data.DeathMarker = { Position = { x, y, z }, LostEssenceAmount = lost, Exists = true }
	return lost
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
	data.Essence = whole(data.Essence + amount, data.Essence, 0, MAX_ESSENCE)
end

return ProfileSchema
