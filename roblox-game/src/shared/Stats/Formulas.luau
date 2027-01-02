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
	return 1 + stats.Vigor + stats.Endurance + stats.Strength + stats.Dexterity + stats.Resonance + (stats.Critical or 0) + (stats.Intelligence or 0)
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
	local main=itemIn(inventory,equipment.MainHand)
	local worn = equipment :: { [string]: string? }
	for _, slotName in ItemDatabase.SlotOrder do
		local item = itemIn(inventory, worn[slotName])
		if slotName=="OffHand" and main and main.weapon and not ItemDatabase.canShield(main.weapon.class) then continue end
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

-- Offsets above ten let the existing scaling curves work for both generations of saves.
function Formulas.offsets(data: Types.ProfileData): Types.PlayerStats
	local stats = table.clone(data.Stats) :: any
	for key, points in stats do
		local base = if data.Baseline then (data.Baseline :: any)[key] else nil
		stats[key] = points + (base or 10) - 10
	end
	return stats
end

function Formulas.meets(stats: Types.PlayerStats, item: Types.ItemDefinition): boolean
	local need = item.requirements
	if not need then
		return true
	end
	return Formulas.attribute(stats.Strength) >= (need.Strength or 0)
		and Formulas.attribute(stats.Dexterity) >= (need.Dexterity or 0)
		and Formulas.attribute(stats.Intelligence or 0) >= (need.Intelligence or 0)
end

-- Essence needed to go from `level` to the next one: BaseCost * level ^ Exponent.
Formulas.BaseCost = 50
Formulas.Exponent = 1.5

function Formulas.levelCost(level: number): number
	return math.floor(Formulas.BaseCost * math.max(1, level) ^ Formulas.Exponent)
end

function Formulas.derive(data: Types.ProfileData): Types.DerivedStats
	local stats = Formulas.offsets(data)
	local intellect = Formulas.effective(stats.Intelligence or 0)
	local critical = stats.Critical or 0
	local resistance = intellect * 0.5
	local worn = data.Equipment :: { [string]: string? }
	local health = 100 + 8 * Formulas.effective(stats.Vigor)
	local stamina = 100 + 3 * Formulas.effective(stats.Endurance)
	local capacity = 50 + 2 * Formulas.effective(stats.Endurance)
	local essence = 1 + 0.02 * Formulas.effective(stats.Resonance)
	local defense, poise = 0, 100
	local damage, speed, class, art = 1, 1, "Blade", "ArtCleave"
	local upgrade,focus,guard,parry,mana,dodge,sprint,heal=1,1,1,0,1,1,1,1
	for _,slot in data.Inventory do
		if slot.uid==worn.MainHand then upgrade+=0.06*math.min(5,slot.upgradeLevel) end
	end
	local weaponMet, shieldMet = true, false
	local unmet: { Types.EquipmentSlotName } = {}

	for _, slotName in ItemDatabase.SlotOrder do
		local item = itemIn(data.Inventory, worn[slotName])
		if not item then
			continue
		end
		if slotName=="OffHand" and not ItemDatabase.canShield(class) then continue end
		if item.id=="mirage_thread" then mana=0.9
		elseif item.id=="sentry_oath" then guard*=0.9
		elseif item.id=="windstep_sigil" then dodge=0.9
		elseif item.id=="dune_runner_sash" then sprint=0.9
		elseif item.id=="sandheart_knot" then heal=1.1
		elseif item.id=="tally_bulwark" then guard*=0.75
		elseif item.id=="dustwalker_buckler" then guard*=1.18 parry=0.045
		elseif item.id=="sanctum_ward" then guard*=0.95 end
		local met = Formulas.meets(stats, item)
		local power = if met then 1 else Formulas.UnmetEffectiveness
		if not met then
			table.insert(unmet, slotName)
		end
		resistance += (item.resistance or 0) * power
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
			focus=weapon.base/17
			damage = upgrade * weapon.base / 20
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
		manaRate=mana,guardRate=guard,dodgeRate=dodge,sprintRate=sprint,healRate=heal,parryBonus=parry,
		artMana = math.round(mana*(if class == "Mace" then 12 elseif class == "Staff" or class == "Catalyst" then 15 else 0)),
		maxMana = math.floor(50 + intellect * 5),
		magicMultiplier = upgrade * focus * (1 + 0.035 * intellect) * (if weaponMet then 1 else Formulas.UnmetEffectiveness),
		resistance = resistance,
		critChance = math.min(0.35, 0.05 + critical * 0.004),
		critMultiplier = math.min(2.25, 1.5 + critical * 0.01),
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
