--!strict
-- Pure derived-stat maths, shared so the inventory screen shows exactly what the server applies.
-- Derived values are computed from saved points and never saved themselves.
local Shared = script.Parent.Parent
local Types = require(Shared.Types.GameTypes)
local ItemDatabase = require(Shared.Data.ItemDatabase)
local EquipLoad = require(Shared.Config.EquipLoadConfig)

local Formulas = {}

-- Diminishing returns: 1-20 count fully, 21-40 at half, above 40 at a quarter.
function Formulas.effective(points: number): number
	local p = math.max(0, points)
	return math.min(p, 20) + 0.5 * math.clamp(p - 20, 0, 20) + 0.25 * math.max(p - 40, 0)
end

function Formulas.level(stats: Types.PlayerStats): number
	return 1 + stats.Vigor + stats.Endurance + stats.Strength + stats.Dexterity + stats.Resonance
end

function Formulas.tier(weight: number, capacity: number): Types.EquipLoadTier
	local ratio = weight / math.max(1, capacity)
	local t = EquipLoad.Thresholds
	if ratio <= t.light then
		return "Light"
	elseif ratio <= t.medium then
		return "Medium"
	elseif ratio <= t.heavy then
		return "Heavy"
	end
	return "Overloaded"
end

local function itemIn(inventory: { Types.InventorySlot }, uid: string?): Types.ItemDefinition?
	if uid then
		for _, slot in inventory do
			if slot.uid == uid then
				return ItemDatabase.get(slot.itemId)
			end
		end
	end
	return nil
end

function Formulas.weight(inventory: { Types.InventorySlot }, equipment: Types.EquipmentData): number
	local total = 0
	local worn = equipment :: { [string]: string? }
	for _, slotName in ItemDatabase.SlotOrder do
		local item = itemIn(inventory, worn[slotName])
		total += if item then item.weight else 0
	end
	return total
end

-- Attributes start at BaseAttribute; the profile stores only the points invested on top.
Formulas.BaseAttribute = 10
Formulas.UnmetEffectiveness = 0.2 -- failing a requirement removes 80% of an item's effect
Formulas.UnmetSpeed = 0.6

function Formulas.attribute(points: number): number
	return Formulas.BaseAttribute + points
end

function Formulas.meets(stats: Types.PlayerStats, item: Types.ItemDefinition): boolean
	local need = item.requirements
	if not need then
		return true
	end
	return Formulas.attribute(stats.Strength) >= (need.Strength or 0)
		and Formulas.attribute(stats.Dexterity) >= (need.Dexterity or 0)
end

-- Essence needed to go from `level` to the next one: BaseCost * level ^ Exponent.
Formulas.BaseCost = 50
Formulas.Exponent = 1.5

function Formulas.levelCost(level: number): number
	return math.floor(Formulas.BaseCost * math.max(1, level) ^ Formulas.Exponent)
end

function Formulas.derive(data: Types.ProfileData): Types.DerivedStats
	local stats = data.Stats
	local worn = data.Equipment :: { [string]: string? }
	local health = 100 + 8 * Formulas.effective(stats.Vigor)
	local stamina = 100 + 3 * Formulas.effective(stats.Endurance)
	local capacity = 50 + 2 * Formulas.effective(stats.Endurance)
	local essence = 1 + 0.02 * Formulas.effective(stats.Resonance)
	local defense, poise = 0, 100
	local damage, speed, class, art = 1, 1, "Blade", "ArtCleave"
	local weaponMet, shieldMet = true, true
	local unmet: { Types.EquipmentSlotName } = {}

	for _, slotName in ItemDatabase.SlotOrder do
		local item = itemIn(data.Inventory, worn[slotName])
		if not item then
			continue
		end
		local met = Formulas.meets(stats, item)
		local power = if met then 1 else Formulas.UnmetEffectiveness
		if not met then
			table.insert(unmet, slotName)
		end
		defense += (item.defense or 0) * power
		poise += (item.poise or 0) * power
		local effects = item.effects
		if effects then
			health += (effects.maxHealth or 0) * power
			stamina += (effects.maxStamina or 0) * power
			capacity += (effects.capacity or 0) * power
			essence += (effects.essence or 0) * power
		end
		local weapon = item.weapon
		if weapon and slotName == "MainHand" then
			damage = weapon.base / 20
				* (1 + weapon.strength * Formulas.effective(stats.Strength) + weapon.dexterity * Formulas.effective(stats.Dexterity))
				* power
			speed = weapon.speed * (if met then 1 else Formulas.UnmetSpeed)
			class, art, weaponMet = weapon.class, weapon.art, met
		end
		if item.category == "Shield" then
			shieldMet = met
		end
	end

	local weight = Formulas.weight(data.Inventory, data.Equipment)
	return {
		maxHealth = math.floor(health),
		maxStamina = math.floor(stamina),
		equipCapacity = capacity,
		equipWeight = weight,
		tier = Formulas.tier(weight, capacity),
		damageMultiplier = damage,
		essenceMultiplier = essence,
		defense = defense,
		maxPoise = math.floor(poise),
		attackSpeed = speed,
		weaponClass = class,
		weaponArt = art,
		weaponMet = weaponMet,
		shieldMet = shieldMet,
		unmet = unmet,
	}
end

-- Physical damage after armour.
function Formulas.mitigate(damage: number, defense: number): number
	if damage <= 0 then
		return 0
	end
	return math.max(1, math.floor(damage * 100 / (100 + math.max(0, defense)) + 1e-6))
end

return Formulas
