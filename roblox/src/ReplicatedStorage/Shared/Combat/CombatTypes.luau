--!strict
--[[
	CombatTypes.luau
	Shared Luau types for Ozymandian M0 simulation, combat states, hit geometry, and enemies.
]]

export type CombatStateName =
	"Free"
	| "AtkStart"
	| "AtkActive"
	| "AtkRec"
	| "Block"
	| "BlockStun"
	| "Dodge"
	| "Drink"
	| "Interact"
	| "Stagger"
	| "Downed"
	| "Dead"

export type AttackKind = "Light1" | "Light2" | "Light3" | "Heavy" | "Rebuke"
export type WeaponId = "Sword" | "Maul"
export type BufferedAction = "" | "Light" | "Heavy" | "Dodge"

export type PlayerInputs = {
	Move: Vector2,
	AimDir: Vector3,
	LightDown: boolean,
	HeavyDown: boolean,
	BlockDown: boolean,
	DodgeDown: boolean,
	SprintDown: boolean,
	DrinkDown: boolean,
	InteractDown: boolean,
}

export type PlayerSimState = {
	State: CombatStateName,
	StateTimer: number,
	StateDur: number,
	AtkKind: string,
	Weapon: WeaponId,
	ComboStep: number,
	ComboReset: number,
	AtkSeq: number,
	HitCount: number,
	Stamina: number,
	MaxStamina: number,
	StamDelay: number,
	HP: number,
	MaxHP: number,
	BlockRaised: number,
	LastBlkHit: number,
	DodgeDir: Vector3,
	Facing: Vector3,
	AimDir: Vector3,
	MoveIntent: Vector2,
	SprintIntent: boolean,
	Sprinting: boolean,
	BufAction: BufferedAction,
	BufTimer: number,
	PrevLight: boolean,
	PrevHeavy: boolean,
	PrevDodge: boolean,
	PrevDrink: boolean,
	PrevInt: boolean,
	Waterskin: number,
	DrinkHealed: boolean,
	DownCount: number,
	LastCombat: number,
	TargetedBy: number,
	ReviveProg: number,
	ReviveTarget: number,
	SoftSand: boolean,
	AnimVer: number,
	ShieldEquipped: boolean,
	InputSeq: number,
}

export type TargetCapsule = {
	Radius: number,
	Height: number,
	CenterYOffset: number,
}

export type SweptHitQuery = {
	AttackerPosStart: Vector3,
	AttackerPosEnd: Vector3,
	FacingDir: Vector3,
	ReachStuds: number,
	ArcDeg: number,
	TargetPosStart: Vector3,
	TargetPosEnd: Vector3,
	TargetCapsule: TargetCapsule,
	Substeps: number,
}

export type SweptHitResult = {
	Hit: boolean,
	BestT: number,
	ClosestPointOnTarget: Vector3,
	DistanceStuds: number,
	AngleDeg: number,
}

return {}
