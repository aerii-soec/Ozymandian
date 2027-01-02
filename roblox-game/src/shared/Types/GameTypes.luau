--!strict
-- Shared type vocabulary for server, client and network code. Types only: no runtime values.

local DialogueTypes = require(script.Parent.DialogueTypes)

local ProgressionFlags = require(script.Parent.Parent.Data.ProgressionFlags)

export type StatName = "Vigor" | "Endurance" | "Strength" | "Dexterity" | "Resonance" | "Critical" | "Intelligence"

-- Points invested in each attribute. A new character has zero in all of them.
export type PlayerStats = {
	Vigor: number,
	Endurance: number,
	Strength: number,
	Dexterity: number,
	Resonance: number,
	Critical: number,
	Intelligence: number,
}

-- Walking and sprinting are gaits (see Gait), not combat states: both happen while "Idle".
export type CombatState =
	"Idle"
	| "LightAttacking"
	| "HeavyAttacking"
	| "Dodging"
	| "Parrying"
	| "Blocking"
	| "Staggered"
	| "Riposting"
	| "Casting"
	| "Drinking"
	| "Dead"

export type Gait = "Still" | "Walk" | "Sprint"

export type EquipLoadTier = "Light" | "Medium" | "Heavy" | "Overloaded"

export type DodgeDirection = "Forward" | "Back" | "Left" | "Right"

export type EquipmentSlotName =
	"MainHand" | "OffHand" | "Body" | "Accessory1" | "Accessory2" | "Talisman"

export type ItemCategory =
	"Body" | "Accessory" | "Weapon" | "Shield" | "Helm" | "Chest" | "Gauntlets" | "Greaves" | "Talisman" | "Consumable" | "KeyItem" | "Remembrance"

export type Requirements = { Strength: number?, Dexterity: number?, Intelligence: number? }

export type WeaponStats = {
	base: number,
	strength: number, -- damage gained per effective point
	dexterity: number,
	speed: number, -- animation speed multiplier
	art: string, -- key into CombatConfig.Attacks
	artName: string,
	class: string, -- Blade | Dagger | Spear | Great
}

export type ItemEffects = { maxHealth: number?, maxStamina: number?, capacity: number?, essence: number? }

export type Role = "Solo" | "Host" | "CoOpPhantom" | "Invader"

export type UseEffect = { flask: boolean?, essence: number? }

export type ItemDefinition = {
	id: string,
	name: string,
	category: ItemCategory,
	slot: EquipmentSlotName?, -- nil: cannot be equipped
	weight: number,
	maxStack: number,
	description: string,
	requirements: Requirements?,
	weapon: WeaponStats?,
	defense: number?,
	resistance: number?,
	poise: number?,
	effects: ItemEffects?,
	use: UseEffect?, -- consumables
}

export type InventorySlot = {
	uid: string, -- unique within one profile
	itemId: string, -- key into ItemCatalog
	quantity: number,
	upgradeLevel: number,
}

-- Each field holds the uid of an InventorySlot, or nil when the slot is empty.
export type EquipmentData = {
	MainHand: string?,
	OffHand: string?,
	Body: string?, Accessory1: string?, Accessory2: string?, Talisman: string?,
}

export type DeathMarker = {
	Position: { number }, -- { x, y, z }; DataStores cannot hold a Vector3
	LostEssenceAmount: number,
	Exists: boolean,
}

export type Mastery = { rank: number, xp: number, selected: number }
export type ProfileData = {
	ClassId: string,
	Appearance: string,
	Baseline: PlayerStats,
	Unspent: number,
	Mastery: { [string]: Mastery },
	MasteryHistory: { [string]: number },
	Avatar: { [string]: string },
	Created: boolean,
	IntroCompleted: boolean,
	ChapterCompleted: boolean,
	Progression: ProgressionFlags.Progression,
	Version: number,
	StarterGranted: boolean,
	NextUid: number,
	Stats: PlayerStats,
	Level: number,
	Essence: number,
	CurrentMonolith: string,
	DiscoveredLocations: { [string]: boolean },
	Inventory: { InventorySlot },
	Equipment: EquipmentData,
	DeathMarker: DeathMarker,
	Storage: { InventorySlot },
	FlaskCharges: number,
	FlaskMax: number,
	Quest: DialogueTypes.QuestState,
}

export type DerivedStats = {
	manaRate:number, guardRate:number, dodgeRate:number, sprintRate:number, healRate:number, parryBonus:number,
	maxMana: number,
	artMana: number,
	magicMultiplier: number,
	resistance: number,
	critChance: number,
	critMultiplier: number,
	maxHealth: number,
	maxStamina: number,
	equipCapacity: number,
	equipWeight: number,
	tier: EquipLoadTier,
	damageMultiplier: number,
	essenceMultiplier: number,
	defense: number,
	maxPoise: number,
	attackSpeed: number,
	weaponClass: string,
	weaponArt: string,
	weaponMet: boolean, -- false: requirements failed (slow swings, 80% weaker)
	shieldMet: boolean,
	unmet: { EquipmentSlotName },
}

-- What a client is told about its own profile.
export type ProfileSnapshot = {
	ownedSkins:{[string]:boolean}?,
	revision: number,
	epoch: number,
	slot: number,
	data: ProfileData,
	derived: DerivedStats,
}

-- Envelope carried by every client -> server message.
export type NetworkPacket<T = unknown> = {
	name: string, -- must match the remote it arrives on
	epoch: number?,
	seq: number, -- strictly informational ordering / ack number
	sentAt: number, -- client clock; never trusted for gameplay
	payload: T,
}

export type RequestResult = {
	ok: boolean,
	error: string?,
}

return nil
