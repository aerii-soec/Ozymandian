--!strict
-- Every item that can exist in a profile. Weights drive the equip-load tiers.
local Types = require(script.Parent.Parent.Types.GameTypes)

local items: { [string]: Types.ItemDefinition } = {
	ruin_sword = {
		id = "ruin_sword", name = "Ruin Sword", category = "Weapon", slot = "MainHand", weight = 8, maxStack = 1,
		description = "A longsword pulled from the foot of a broken king.",
	},
	bronze_shield = {
		id = "bronze_shield", name = "Bronze Shield", category = "Shield", slot = "OffHand", weight = 9, maxStack = 1,
		description = "Blocks nearly everything. Without it, the blade guards poorly.",
	},
	wanderer_wraps = {
		id = "wanderer_wraps", name = "Wanderer's Wraps", category = "Armor", slot = "Armor", weight = 6, maxStack = 1,
		description = "Linen against the sun.",
	},
	legion_mail = {
		id = "legion_mail", name = "Legion Mail", category = "Armor", slot = "Armor", weight = 20, maxStack = 1,
		description = "The mail of an army that no longer marches.",
	},
	colossus_plate = {
		id = "colossus_plate", name = "Colossus Plate", category = "Armor", slot = "Armor", weight = 38, maxStack = 1,
		description = "Slabs of carved stone. Few can still walk in it.",
	},
}

local ItemCatalog = {}
ItemCatalog.Items = items

-- Granted once to a new profile, and equipped where `equip` is true.
ItemCatalog.Starter = {
	{ itemId = "ruin_sword", equip = true },
	{ itemId = "bronze_shield", equip = true },
	{ itemId = "wanderer_wraps", equip = true },
	{ itemId = "legion_mail", equip = false },
	{ itemId = "colossus_plate", equip = false },
}

-- Slots that may never be emptied.
ItemCatalog.Required = { MainHand = true }

ItemCatalog.SlotOrder = { "MainHand", "OffHand", "Armor", "Talisman" } :: { Types.EquipmentSlotName }

function ItemCatalog.get(id: string): Types.ItemDefinition?
	return items[id]
end

return ItemCatalog
