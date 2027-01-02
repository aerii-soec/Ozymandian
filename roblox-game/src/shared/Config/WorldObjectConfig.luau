--!strict
-- Placement of interactive world objects and world enemies. Pure data.
local WorldObjectConfig = {}

export type Loot = { id: string, itemId: string, x: number, z: number }
local loot: { Loot } = {
	{ id = "hood", itemId = "bone_hood", x = 27, z = -6 },
	{ id = "dagger", itemId = "sand_dagger", x = -96, z = 148 },
	{ id = "greatsword", itemId = "colossus_greatsword", x = -147, z = -61 },
	{ id = "spear", itemId = "pilgrim_spear", x = 118, z = 58 },
	{ id = "helm", itemId = "legion_helm", x = -34, z = -56 },
	{ id = "gauntlets", itemId = "legion_gauntlets", x = 192, z = -82 },
	{ id = "greaves", itemId = "legion_greaves", x = 194, z = -114 },
	{ id = "sun", itemId = "sun_relic", x = -113, z = 145 },
	{ id = "scarab", itemId = "scarab_relic", x = 87, z = 88 },
	{ id = "anchor", itemId = "anchor_relic", x = -179, z = -18 },
	{ id = "seal", itemId = "king_seal", x = 54, z = 254 },
	{ id = "iron_west", itemId = "star_metal", x = -160, z = 52 },
	{ id = "iron_east", itemId = "star_metal", x = 156, z = -6 },
	{ id = "tears", itemId = "tears_sunken_altar", x = 8, z = -206 },
	-- environmental gear: each waits where its weather first matters
	{ id = "headwrap", itemId = "desert_headwrap", x = -30, z = 30 },
	{ id = "rebreather", itemId = "gardeners_rebreather", x = -626, z = 14 },
	{ id = "cloak", itemId = "ashen_cloak", x = 626, z = 14 },
	{ id = "talisman", itemId = "chrono_talisman", x = 14, z = 626 },
}
WorldObjectConfig.Loot = loot

export type Husk = { name: string, x: number, z: number }
local husks: { Husk } = {
	{ name = "Sand Husk", x = -150, z = 40 },
	{ name = "Buried Legionary", x = 150, z = -15 },
	{ name = "Dune Stalker", x = 90, z = 170 },
	{ name = "Salt Pilgrim", x = -60, z = 215 },
}
WorldObjectConfig.Husks = husks

WorldObjectConfig.Shortcut = { id = "SunkenGate", x = 142, z = -70, width = 44, openFrom = 1 } -- opens from +X
WorldObjectConfig.Traveller = {
	x = -14, z = 9,
	lines = {
		"I met a traveller from an antique land... no. I am that traveller.",
		"Rest at the monoliths. The sand gives back what it took, and so do its dead.",
		"If you fall, your essence waits where you fell. Fall again first and it is gone for good.",
		"The greatsword by the broken legs will drag any arm too weak to carry it.",
		"Khem-Ra keeps the Gates of Dust. Ankh-Vor circles the Bone Dunes. Even if both fall, the canal stays sealed.",
	},
}

return WorldObjectConfig
