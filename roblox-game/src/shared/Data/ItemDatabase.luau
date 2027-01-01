--!strict
-- Every item that can exist in a profile: weights drive equip load, requirements gate effectiveness.
local Types = require(script.Parent.Parent.Types.GameTypes)

local items: { [string]: Types.ItemDefinition } = {}

local function add(definition: Types.ItemDefinition)
	items[definition.id] = definition
end

-- Weapons. base 20 with 0.020 / 0.015 scaling is the reference blade.
add({ id = "ruin_sword", name = "Ruin Sword", category = "Weapon", slot = "MainHand", weight = 8, maxStack = 1,
	requirements = { Strength = 10, Dexterity = 10 },
	weapon = { base = 20, strength = 0.020, dexterity = 0.015, speed = 1, art = "ArtCleave", artName = "Sand Cleave", class = "Blade" },
	description = "A longsword pulled from the foot of a broken king." })
add({ id = "sand_dagger", name = "Sand Fang", category = "Weapon", slot = "MainHand", weight = 3, maxStack = 1,
	requirements = { Strength = 8, Dexterity = 14 },
	weapon = { base = 15, strength = 0.008, dexterity = 0.030, speed = 1.22, art = "ArtGale", artName = "Piercing Gale", class = "Dagger" },
	description = "Quick as a lizard over hot stone." })
add({ id = "pilgrim_spear", name = "Pilgrim's Spear", category = "Weapon", slot = "MainHand", weight = 10, maxStack = 1,
	requirements = { Strength = 12, Dexterity = 14 },
	weapon = { base = 23, strength = 0.014, dexterity = 0.022, speed = 0.95, art = "ArtGale", artName = "Piercing Gale", class = "Spear" },
	description = "A walking staff with a long memory." })
add({ id = "colossus_greatsword", name = "Colossus Greatsword", category = "Weapon", slot = "MainHand", weight = 18, maxStack = 1,
	requirements = { Strength = 24, Dexterity = 16 },
	weapon = { base = 36, strength = 0.028, dexterity = 0.010, speed = 0.82, art = "ArtCleave", artName = "Sand Cleave", class = "Great" },
	description = "A finger of stone, ground to an edge. Weak hands drag it." })

add({ id = "bronze_shield", name = "Bronze Shield", category = "Shield", slot = "OffHand", weight = 9, maxStack = 1,
	description = "Blocks nearly everything. Without it, the blade guards poorly." })

-- Armour
add({ id = "bone_hood", name = "Bleached Hood", category = "Helm", slot = "Helm", weight = 3, maxStack = 1, defense = 3, poise = 3,
	description = "Cloth stiffened with salt." })
add({ id = "legion_helm", name = "Legion Helm", category = "Helm", slot = "Helm", weight = 6, maxStack = 1, defense = 6, poise = 8,
	description = "The crest is long gone." })
add({ id = "wanderer_wraps", name = "Wanderer's Wraps", category = "Chest", slot = "Chest", weight = 6, maxStack = 1, defense = 0, poise = 0,
	description = "Linen against the sun." })
add({ id = "legion_mail", name = "Legion Mail", category = "Chest", slot = "Chest", weight = 20, maxStack = 1, defense = 16, poise = 18,
	description = "The mail of an army that no longer marches." })
add({ id = "colossus_plate", name = "Colossus Plate", category = "Chest", slot = "Chest", weight = 38, maxStack = 1, defense = 34, poise = 45,
	requirements = { Strength = 18 },
	description = "Slabs of carved stone. Few can still walk in it." })
add({ id = "legion_gauntlets", name = "Legion Gauntlets", category = "Gauntlets", slot = "Gauntlets", weight = 5, maxStack = 1, defense = 5, poise = 6,
	description = "Bronze scales over leather." })
add({ id = "legion_greaves", name = "Legion Greaves", category = "Greaves", slot = "Greaves", weight = 8, maxStack = 1, defense = 7, poise = 9,
	description = "Made for a thousand leagues of marching." })

-- Relics
add({ id = "sun_relic", name = "Sun Disc Relic", category = "Talisman", slot = "Talisman1", weight = 1, maxStack = 1,
	effects = { maxHealth = 40 }, description = "Warm to the touch. +40 health." })
add({ id = "scarab_relic", name = "Green Scarab", category = "Talisman", slot = "Talisman1", weight = 1, maxStack = 1,
	effects = { maxStamina = 20 }, description = "It never tires of rolling. +20 stamina." })
add({ id = "anchor_relic", name = "Stone Anchor", category = "Talisman", slot = "Talisman1", weight = 2, maxStack = 1,
	effects = { capacity = 14 }, description = "Makes heavy things light. +14 equip load." })
add({ id = "king_seal", name = "Seal of the King of Kings", category = "Talisman", slot = "Talisman1", weight = 1, maxStack = 1,
	effects = { essence = 0.2 }, description = "Look on my works. +20% essence." })

local ItemDatabase = {}
ItemDatabase.Items = items

-- Granted once to a new profile, and equipped where `equip` is true.
ItemDatabase.Starter = {
	{ itemId = "ruin_sword", equip = true },
	{ itemId = "bronze_shield", equip = true },
	{ itemId = "wanderer_wraps", equip = true },
	{ itemId = "legion_mail", equip = false },
	{ itemId = "colossus_plate", equip = false },
}

-- Slots that may never be emptied.
ItemDatabase.Required = { MainHand = true }

ItemDatabase.SlotOrder = {
	"MainHand", "OffHand", "Helm", "Chest", "Gauntlets", "Greaves", "Talisman1", "Talisman2",
} :: { Types.EquipmentSlotName }

function ItemDatabase.get(id: string): Types.ItemDefinition?
	return items[id]
end

return ItemDatabase
