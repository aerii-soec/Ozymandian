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

-- Phase 15 starter equipment. Art keys reuse existing committed attack timelines.
local function starterWeapon(id: string, name: string, family: string, weight: number, base: number, speed: number,
	need: Types.Requirements, description: string)
	add({ id = id, name = name, category = "Weapon", slot = "MainHand", weight = weight, maxStack = 1,
		requirements = need, description = description,
		weapon = { class = family, base = base, speed = speed, strength = if family == "Mace" then 0.023 else 0.008,
			dexterity = if family == "Bow" then 0.026 else 0.01,
			art = if family == "Mace" then "ArtCleave" else "ArtGale",
			artName = if family == "Bow" then "Draw" elseif family == "Mace" then "Censer Sweep" elseif family == "Staff" then "Glass Bolt" else "Ember Bolt" } })
end
starterWeapon("threshold_bow", "Threshold Bow", "Bow", 5, 17, 1, { Dexterity = 14 }, "Loose arrows with normal attacks. Hold heavy to draw a stronger shot.")
starterWeapon("pilgrim_censer_mace", "Pilgrim's Censer Mace", "Mace", 9, 21, 0.93, { Strength = 12, Intelligence = 12 }, "Swing the smoking censer. Its consecrated sweep uses mana.")
starterWeapon("glass_apprentice_staff", "Glass Apprentice Staff", "Staff", 6, 17, 1, { Intelligence = 14 }, "Cast glass shards with normal and heavy attacks. Glass Bolt uses mana for extra range.")
starterWeapon("rite_of_embers", "Rite of Embers", "Catalyst", 3, 16, 1.1, { Intelligence = 12 }, "Fling embers with normal attacks. Charge a larger ember or use your art for a long shot.")

local function outfit(id: string, name: string, weight: number, defense: number, poise: number, resist: number)
	add({ id = id, name = name, category = "Body", slot = "Body", weight = weight, maxStack = 1,
		defense = defense, poise = poise, resistance = resist, description = "A travelling outfit of the Wastes." })
end
outfit("body_legion", "Legion Harness", 14, 14, 14, 3)
outfit("body_scout", "Dune Scout Leathers", 7, 8, 5, 4)
outfit("body_sanctum", "Sanctum Vestments", 9, 10, 8, 9)
outfit("body_scholar", "Glass-Scholar Robes", 5, 5, 3, 13)

-- Armour
add({ id = "bone_hood", name = "Bleached Hood", category = "Body", slot = "Body", weight = 3, maxStack = 1, defense = 3, poise = 3,
	description = "Cloth stiffened with salt." })
add({ id = "legion_helm", name = "Legion Helm", category = "Body", slot = "Body", weight = 6, maxStack = 1, defense = 6, poise = 8,
	description = "The crest is long gone." })
add({ id = "wanderer_wraps", name = "Wanderer's Wraps", category = "Body", slot = "Body", weight = 6, maxStack = 1, defense = 0, poise = 0,
	description = "Linen against the sun." })
add({ id = "legion_mail", name = "Legion Mail", category = "Body", slot = "Body", weight = 20, maxStack = 1, defense = 16, poise = 18,
	description = "The mail of an army that no longer marches." })
add({ id = "colossus_plate", name = "Colossus Plate", category = "Body", slot = "Body", weight = 38, maxStack = 1, defense = 34, poise = 45,
	requirements = { Strength = 18 },
	description = "Slabs of carved stone. Few can still walk in it." })
add({ id = "legion_gauntlets", name = "Legion Gauntlets", category = "Body", slot = "Body", weight = 5, maxStack = 1, defense = 5, poise = 6,
	description = "Bronze scales over leather." })
add({ id = "legion_greaves", name = "Legion Greaves", category = "Body", slot = "Body", weight = 8, maxStack = 1, defense = 7, poise = 9,
	description = "Made for a thousand leagues of marching." })

-- Relics
add({ id = "sun_relic", name = "Sun Disc Relic", category = "Accessory", slot = "Accessory1", weight = 1, maxStack = 1,
	effects = { maxHealth = 40 }, description = "Warm to the touch. +40 health." })
add({ id = "scarab_relic", name = "Green Scarab", category = "Accessory", slot = "Accessory1", weight = 1, maxStack = 1,
	effects = { maxStamina = 20 }, description = "It never tires of rolling. +20 stamina." })
add({ id = "anchor_relic", name = "Stone Anchor", category = "Accessory", slot = "Accessory1", weight = 2, maxStack = 1,
	effects = { capacity = 14 }, description = "Makes heavy things light. +14 equip load." })
add({ id = "king_seal", name = "Seal of the King of Kings", category = "Talisman", slot = "Talisman", weight = 1, maxStack = 1,
	effects = { essence = 0.2 }, description = "Look on my works. +20% essence." })

---------------------------------------------------------------- environmental gear (weather counters)
add({ id = "desert_headwrap", name = "Desert Headwrap", category = "Body", slot = "Body", weight = 2, maxStack = 1, defense = 2, poise = 2,
	description = "Keeps glass out of the lungs. Wards off the Glass Storm." })
add({ id = "gardeners_rebreather", name = "Gardener's Rebreather", category = "Body", slot = "Body", weight = 4, maxStack = 1, defense = 4, poise = 3,
	description = "Brass and moss. Wards off the rot of the Black Rain." })
add({ id = "ashen_cloak", name = "Ashen Cloak", category = "Body", slot = "Body", weight = 7, maxStack = 1, defense = 7, poise = 6,
	description = "Woven from what would not burn. Wards off cinders." })
add({ id = "chrono_talisman", name = "Chrono-Talisman", category = "Talisman", slot = "Talisman", weight = 1, maxStack = 1,
	description = "It ticks against your chest. Holds your hours steady in a Paradox Storm." })

---------------------------------------------------------------- phase 6-8 items
add({ id = "sovereign_khopesh", name = "Sovereign's Gilded Khopesh", category = "Weapon", slot = "MainHand", weight = 11, maxStack = 1,
	requirements = { Strength = 16, Dexterity = 18 },
	weapon = { base = 28, strength = 0.018, dexterity = 0.022, speed = 1.04, art = "ArtCleave", artName = "Sand Cleave", class = "Blade" },
	description = "The king's own hooked blade. Gold over something harder." })
add({ id = "sunweaver_needle", name = "Sun-Weaver's Needle", category = "Weapon", slot = "MainHand", weight = 4, maxStack = 1,
	requirements = { Strength = 10, Dexterity = 20 },
	weapon = { base = 19, strength = 0.006, dexterity = 0.034, speed = 1.18, art = "ArtGale", artName = "Piercing Gale", class = "Dagger" },
	description = "It once stitched daylight into cloth." })
add({ id = "gate_halberd", name = "Brethren's Halberd", category = "Weapon", slot = "MainHand", weight = 14, maxStack = 1,
	requirements = { Strength = 18, Dexterity = 14 },
	weapon = { base = 30, strength = 0.022, dexterity = 0.014, speed = 0.9, art = "ArtGale", artName = "Piercing Gale", class = "Spear" },
	description = "Nine sentinels carried one each. This is the last held upright." })
add({ id = "glass_cleaver", name = "Shattermoon Cleaver", category = "Weapon", slot = "MainHand", weight = 16, maxStack = 1,
	requirements = { Strength = 20, Dexterity = 16 },
	weapon = { base = 33, strength = 0.024, dexterity = 0.014, speed = 0.86, art = "ArtCleave", artName = "Sand Cleave", class = "Great" },
	description = "Fused glass from the day the sky broke." })

-- Armour sets: four pieces each.
type Piece = { string | number }
local function set(prefix: string, names: { Piece }, requirement: Types.Requirements?)
	local slots = { "Helm", "Chest", "Gauntlets", "Greaves" }
	for index, piece in names do
		local slot = slots[index] :: any
		add({ id = `{prefix}_{string.lower(slot)}`, name = piece[1] :: string, category = "Body", slot = "Body", weight = piece[2] :: number,
			maxStack = 1, defense = piece[3] :: number, poise = piece[4] :: number, requirements = requirement,
			description = piece[5] :: string })
	end
end
set("ash", {
	{ "Ash-Bound Cowl", 2, 2, 2, "Smells of old fires." },
	{ "Ash-Bound Rags", 5, 6, 5, "Wound tight so nothing more falls off." },
	{ "Ash-Bound Wraps", 2, 2, 2, "Grey to the elbow." },
	{ "Ash-Bound Footcloths", 3, 3, 3, "They leave no print." },
})
set("sentinel", {
	{ "Sentinel Helm of the Dunes", 7, 8, 10, "A visor worn smooth by wind." },
	{ "Sentinel Plate of the Dunes", 22, 20, 24, "Bronze over stone over a man." },
	{ "Sentinel Gauntlets of the Dunes", 6, 7, 8, "Fingers set to the grip of a halberd." },
	{ "Sentinel Greaves of the Dunes", 9, 9, 11, "Made to stand, not to walk." },
}, { Strength = 16 })
set("scholar", {
	{ "Glass-Scholar Hood", 3, 4, 2, "Lenses sewn into the brim." },
	{ "Glass-Scholar Robes", 7, 9, 6, "Every hem is a line of arithmetic." },
	{ "Glass-Scholar Gloves", 2, 3, 2, "Burned at the fingertips." },
	{ "Glass-Scholar Slippers", 3, 4, 3, "For floors of polished crystal." },
})
set("burial", {
	{ "God-King's Death Mask", 6, 9, 9, "Beaten gold with a patient face." },
	{ "God-King's Burial Raiment", 15, 18, 16, "Linen, lapis, and gold leaf." },
	{ "God-King's Burial Bands", 4, 7, 6, "Crossed at the wrists, as the dead keep them." },
	{ "God-King's Burial Sandals", 5, 8, 7, "Never meant to touch sand." },
}, { Strength = 14 })

-- Talismans
add({ id = "glass_eyed_remnant", name = "Glass-Eyed Remnant", category = "Accessory", slot = "Accessory1", weight = 1, maxStack = 1,
	effects = { essence = 0.15 }, description = "It watches what you take. +15% essence." })
add({ id = "shard_desolation", name = "Shard of Desolation", category = "Accessory", slot = "Accessory1", weight = 1, maxStack = 1,
	effects = { maxStamina = 30 }, description = "Nothing left to tire. +30 stamina." })
add({ id = "vael_sunwheel", name = "Vael's Sunwheel", category = "Accessory", slot = "Accessory1", weight = 1, maxStack = 1,
	effects = { maxHealth = 70, maxStamina = 10 }, description = "The one thing he would not sell. +70 health, +10 stamina." })

-- Consumables
add({ id = "tears_sunken_altar", name = "Tears of the Sunken Altar", category = "Consumable", weight = 0, maxStack = 1,
	use = { flask = true }, description = "Use: refills every Vial of Pure Sand." })
add({ id = "ember_zenith", name = "Ember of the Zenith", category = "Consumable", weight = 0, maxStack = 1,
	use = { essence = 900 }, description = "Use: gain 900 essence." })
add({ id = "husk_knot", name = "Husk's Prayer Knot", category = "Consumable", weight = 0, maxStack = 1,
	use = { essence = 300 }, description = "Use: gain 300 essence." })

-- Quest items
add({ id = "star_metal", name = "Star-Metal Remnant", category = "KeyItem", weight = 0, maxStack = 1,
	description = "Cold iron that did not come from this ground. Someone who cannot see wants it." })
add({ id = "glass_shard", name = "Glass Shard", category = "KeyItem", weight = 0, maxStack = 1,
	description = "A sliver of the broken sky." })

-- Boss remembrances
add({ id = "rem_colossus", name = "Remembrance of the Colossus", category = "Remembrance", weight = 0, maxStack = 1,
	description = "What Ozymandias remembers of himself." })
add({ id = "rem_magister", name = "Remembrance of the Glass Magister", category = "Remembrance", weight = 0, maxStack = 1,
	description = "A calculation that was never checked." })
add({ id = "rem_hierophant", name = "Remembrance of the Sunwright", category = "Remembrance", weight = 0, maxStack = 1,
	description = "The warmth of a forged sun." })
add({ id = "rem_warden", name = "Remembrance of the Silent Warden", category = "Remembrance", weight = 0, maxStack = 1,
	description = "Nine hundred years of no one speaking." })

starterWeapon("dune_reaver_axe","Dune Reaver Axe","Axe",11,24,0.93,{Strength=12},"A hooked edge for close work.")
starterWeapon("twin_sun_axe","Twin-Sun Axe","Axe",14,28,0.86,{Strength=16},"Paired crescent edges.")
starterWeapon("quarry_maul","Quarry Maul","Warhammer",16,29,0.8,{Strength=14},"Crush a guard with quarry stone.")
starterWeapon("bell_of_ash","Bell of Ash","Warhammer",18,32,0.74,{Strength=17},"A resonant bronze striker.")
starterWeapon("bonewind_bow","Bonewind Bow","Bow",7,21,0.96,{Dexterity=16},"Long limbs carved from bone.")
starterWeapon("dawnkeeper_mace","Dawnkeeper Mace","Mace",11,25,0.88,{Strength=14,Intelligence=12},"Sunlit iron flanges.")
starterWeapon("orrery_shard_staff","Orrery Shard Staff","Staff",8,21,0.94,{Intelligence=17},"A lens of revolving glass.")
starterWeapon("mirror_scripture","Mirror Scripture","Catalyst",4,19,1,{Intelligence=15},"Reflective script on polished bronze.")
for _,id in {"dune_reaver_axe","twin_sun_axe","quarry_maul","bell_of_ash"} do
	local w = items[id].weapon :: Types.WeaponStats
	w.strength,w.art,w.artName = 0.028,"ArtCleave","Crushing Sweep"
end
outfit("body_wanderer","Wanderer's Linens",6,5,3,4)
outfit("body_ashbound","Ash-Bound Ragged Set",8,8,6,8)
outfit("body_sentinel","Sentinel Plate of the Dunes",24,22,28,4)
outfit("body_burial","God-King's Burial Raiment",15,14,13,16)
outfit("body_colossus","Colossus Plate",34,32,42,2)
outfit("body_boneweaver","Boneweaver Leathers",13,13,11,7)
local function gear(id:string,name:string,kind:Types.ItemCategory,slot:Types.EquipmentSlotName,weight:number,desc:string,res:number?,poise:number?)
	add({id=id,name=name,category=kind,slot=slot,weight=weight,maxStack=1,description=desc,resistance=res,poise=poise})
end
gear("tally_bulwark","Tally Bulwark","Shield","OffHand",15,"Strong guard and extra posture.",0,18)
gear("dustwalker_buckler","Dustwalker Buckler","Shield","OffHand",4,"Light guard, longer parry window.")
gear("sanctum_ward","Sanctum Ward","Shield","OffHand",10,"Magic guard.",12,5)
gear("dune_runner_sash","Dune Runner's Sash","Accessory","Accessory1",1,"10% less sprint drain.")
gear("sentry_oath","Sentry's Oath","Talisman","Talisman",1,"10% less guard drain.")
gear("glass_ward","Glass Ward","Talisman","Talisman",1,"Raises magic resistance.",14)
gear("sandheart_knot","Sandheart Knot","Talisman","Talisman",1,"10% stronger flask healing.")
gear("windstep_sigil","Windstep Sigil","Talisman","Talisman",1,"10% cheaper dodge.")
gear("mirage_thread","Mirage Thread","Talisman","Talisman",1,"10% cheaper magic.")
local ItemDatabase = {}
ItemDatabase.Stock = {} :: {[string]:number}
ItemDatabase.LegacyBody = {} :: {[string]:string}
local aliases = {ash="ashbound",sentinel="sentinel",scholar="scholar",burial="burial",legion="legion",wanderer="wanderer",colossus="colossus",ashen="ashbound",bone="boneweaver"}
for id,item in items do
	if id=="desert_headwrap" then
		item.category,item.slot="Accessory","Accessory1"
	elseif (item.slot=="Body" and not id:match("^body_")) then
		item.category,item.slot="Body","Body"
		ItemDatabase.LegacyBody[id]="body_"..((aliases :: any)[id:match("^%a+")] or "wanderer")
	end
	if item.slot and not ItemDatabase.LegacyBody[id] and id~="chrono_talisman" then
		ItemDatabase.Stock[id]=if item.weapon then 60+item.weapon.base*5 else 60+item.weight*6
	end
end
function ItemDatabase.canShield(class:string):boolean
	return class=="Blade" or class=="Dagger" or class=="Mace" or class=="Axe"
end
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
	"MainHand", "OffHand", "Body", "Accessory1", "Accessory2", "Talisman",
} :: { Types.EquipmentSlotName }

function ItemDatabase.get(id: string): Types.ItemDefinition?
	return items[id]
end

return ItemDatabase
