--!strict
-- Shared type vocabulary for server, client and network code. Types only: no runtime values.

export type StatName = "Vigor" | "Endurance" | "Strength" | "Dexterity" | "Resonance"

-- Points invested in each attribute. A new character has zero in all of them.
export type PlayerStats = {
	Vigor: number,
	Endurance: number,
	Strength: number,
	Dexterity: number,
	Resonance: number,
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
	| "Dead"

export type Gait = "Still" | "Walk" | "Sprint"

export type EquipLoadTier = "Light" | "Medium" | "Heavy" | "Overloaded"

export type DodgeDirection = "Forward" | "Back" | "Left" | "Right"

export type EquipmentSlotName = "MainHand" | "OffHand" | "Armor" | "Talisman"

export type ItemCategory = "Weapon" | "Shield" | "Armor" | "Talisman" | "Consumable"

export type ItemDefinition = {
	id: string,
	name: string,
	category: ItemCategory,
	slot: EquipmentSlotName?, -- nil: cannot be equipped
	weight: number,
	maxStack: number,
	description: string,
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
	Armor: string?,
	Talisman: string?,
}

export type DeathMarker = {
	Position: { number }, -- { x, y, z }; DataStores cannot hold a Vector3
	LostEssenceAmount: number,
	Exists: boolean,
}

export type ProfileData = {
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
}

export type DerivedStats = {
	maxHealth: number,
	maxStamina: number,
	equipCapacity: number,
	equipWeight: number,
	tier: EquipLoadTier,
	damageMultiplier: number,
	essenceMultiplier: number,
}

-- What a client is told about its own profile.
export type ProfileSnapshot = {
	data: ProfileData,
	derived: DerivedStats,
}

-- Envelope carried by every client -> server message.
export type NetworkPacket<T = unknown> = {
	name: string, -- must match the remote it arrives on
	seq: number, -- strictly informational ordering / ack number
	sentAt: number, -- client clock; never trusted for gameplay
	payload: T,
}

export type RequestResult = {
	ok: boolean,
	error: string?,
}

return nil
