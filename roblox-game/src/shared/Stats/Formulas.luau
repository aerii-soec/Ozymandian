--!strict
-- Pure derived-stat maths, shared so the inventory screen shows exactly what the server applies.
-- Derived values are computed from saved points and never saved themselves.
local Shared = script.Parent.Parent
local Types = require(Shared.Types.GameTypes)
local ItemCatalog = require(Shared.Config.ItemCatalog)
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

function Formulas.weight(inventory: { Types.InventorySlot }, equipment: Types.EquipmentData): number
	local total = 0
	local worn = equipment :: { [string]: string? }
	for _, slotName in ItemCatalog.SlotOrder do
		local uid = worn[slotName]
		if uid then
			for _, slot in inventory do
				if slot.uid == uid then
					local item = ItemCatalog.get(slot.itemId)
					total += if item then item.weight else 0
					break
				end
			end
		end
	end
	return total
end

function Formulas.derive(data: Types.ProfileData): Types.DerivedStats
	local stats = data.Stats
	local capacity = 50 + 2 * Formulas.effective(stats.Endurance)
	local weight = Formulas.weight(data.Inventory, data.Equipment)
	return {
		maxHealth = math.floor(100 + 8 * Formulas.effective(stats.Vigor)),
		maxStamina = math.floor(100 + 3 * Formulas.effective(stats.Endurance)),
		equipCapacity = capacity,
		equipWeight = weight,
		tier = Formulas.tier(weight, capacity),
		damageMultiplier = 1 + 0.02 * Formulas.effective(stats.Strength) + 0.015 * Formulas.effective(stats.Dexterity),
		essenceMultiplier = 1 + 0.02 * Formulas.effective(stats.Resonance),
	}
end

return Formulas
