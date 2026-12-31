--!strict
--[[
	CombatConfig.luau
	Single centralized configuration module for Ozymandian M0.
	All gameplay numbers live here so no tunable constants are duplicated across scripts.
	Status tags match the Obsidian vault:
	  [Confirmed]   = Project-owner decision (Decision Log C1-C7)
	  [Proposed]    = Adjustable design rule/value from vault specifications
	  [Provisional] = M0 numeric placeholder requiring Studio measurement & owner approval
]]

local CombatConfig = {}

-- Simulation & Session
CombatConfig.Simulation = {
	FixedStepHz = 60, -- [Provisional] Explicitly use Hz60 (RunService default is Hz30)
	MaxPlayers = 4, -- [Confirmed C1]
	NoJumpInSlice = true, -- [Proposed P13]
	OutOfCombatDelaySec = 5.0, -- [Proposed P15]
}

-- Player Movement & Physics Servo [Provisional M0 measurements]
CombatConfig.Movement = {
	BaseMoveSpeed = 16.0, -- studs/s in Free state
	SprintSpeed = 24.0, -- studs/s while sprinting
	SoftSandMultiplier = 0.75, -- [Proposed] -25% move speed in Soft sand
	CrawlSpeed = 5.0, -- studs/s while Downed
	BlockMoveMultiplier = 0.55, -- fraction of BaseMoveSpeed while blocking
	AttackMoveMultiplier = 0.25, -- fraction of BaseMoveSpeed during attack
	DrinkMoveMultiplier = 0.45, -- fraction of BaseMoveSpeed while drinking
	AccelGain = 18.0, -- VectorForce proportional servo gain (mass-normalized)
	BodyTurnRateDegPerSec = 720.0, -- [Provisional] max character body turn rate
	AimTurnRateDegPerSec = 1080.0, -- [Provisional] server aim validation angular envelope
	AimSampleMaxAgeSec = 0.50, -- [Provisional] remote fallback freshness window
	AimRateLimitPerSec = 65, -- [Provisional] max aim remote samples/sec
	CharacterHipHeight = 2.0,
	RootSize = Vector3.new(2.0, 2.0, 1.0),
	PlayerMassApprox = 14.0,
}

-- Player Health & Stamina [Proposed / Provisional]
CombatConfig.Stats = {
	BaseMaxHP = 100, -- [Proposed] Attributes and Builds.md
	BaseMaxStamina = 100, -- [Proposed] Stamina and Defence.md
	StaminaRegenPerSec = 40.0, -- [Proposed]
	StaminaRegenWhileBlockingPerSec = 20.0, -- [Proposed]
	StaminaRegenDelaySec = 0.80, -- [Proposed] after spending or blocking a hit
	SprintCombatStaminaPerSec = 8.0, -- [Proposed]
	SprintOutOfCombatStaminaPerSec = 0.0, -- [Proposed]
}

-- Combat State Timing & Rules [Proposed]
CombatConfig.Combat = {
	StartupDodgeCancelWindowSec = 0.10, -- Attack Startup -> Dodge only in first 0.10s
	RecoveryCancelFraction = 0.40, -- Last 40% of Recovery allows next light or Dodge
	InputBufferLifetimeSec = 0.25, -- 1 slot, newest press replaces older
	ComboResetAfterFreeSec = 0.40, -- Combo resets 0.4s after returning to Free
	StaggerDamageThreshold = 25, -- Unblocked hit >= 25 staggers
	StaggerDurationSec = 0.60,
	GuardBreakStaggerDurationSec = 1.20,
	BlockArcDeg = 120.0, -- Front 120 deg
	BlockRaiseTimeSec = 0.12,
	BlockStunDurationSec = 0.25,
	RebukeWindowSec = 0.35, -- Press Heavy within 0.35s of blocked hit
	ShieldDamageReduction = 0.90, -- 90% removed
	WeaponBlockDamageReduction = 0.50, -- 50% removed
	WeaponBlockStaminaMultiplier = 1.50, -- 1.5x guard cost
	DodgeDurationSec = 0.60,
	DodgeDistanceStuds = 12.0, -- ~12 studs over 0.6s
	DodgeIFrameStartSec = 0.10,
	DodgeIFrameEndSec = 0.40,
	DrinkDurationSec = 1.00,
	DrinkApplySec = 0.70,
	DrinkCharges = 3,
	DrinkHealFraction = 0.40,
	DownedBleedOutSec = { 20.0, 15.0, 10.0 }, -- 1st, 2nd, 3rd+ down
	ReviveDurationSec = 3.00,
	ReviveRangeStuds = 6.00,
	ReviveHPFraction = 0.35,
}

-- Stamina Costs [Proposed]
CombatConfig.StaminaCost = {
	Light = 15,
	Heavy = 28,
	Rebuke = 22,
	Dodge = 20,
}

-- Weapons & Attack Phases [Proposed / Provisional]
CombatConfig.Weapons = {
	Sword = {
		BaseDamage = 20,
		ReachStuds = 6.0, -- T-03 required spec
		ArcDeg = 100.0, -- T-03 required spec
		StrCoeff = 0.010,
		DexCoeff = 0.010,
		HasShield = true,
		Attacks = {
			Light1 = { Startup = 0.25, Active = 0.15, Recovery = 0.35, Motion = 1.00, Fracture = 10, NextCombo = "Light2" },
			Light2 = { Startup = 0.22, Active = 0.15, Recovery = 0.35, Motion = 1.00, Fracture = 10, NextCombo = "Light3" },
			Light3 = { Startup = 0.30, Active = 0.18, Recovery = 0.55, Motion = 1.25, Fracture = 10, NextCombo = nil },
			Heavy  = { Startup = 0.55, Active = 0.18, Recovery = 0.65, Motion = 1.90, Fracture = 25, NextCombo = nil },
			Rebuke = { Startup = 0.22, Active = 0.18, Recovery = 0.50, Motion = 2.20, Fracture = 40, NextCombo = nil },
		},
	},
	Maul = {
		BaseDamage = 32,
		ReachStuds = 8.0, -- T-03 required spec
		ArcDeg = 120.0, -- T-03 required spec
		StrCoeff = 0.020,
		DexCoeff = 0.000,
		HasShield = false, -- Two-handed weapon-only block
		Attacks = {
			Light1 = { Startup = 0.45, Active = 0.18, Recovery = 0.50, Motion = 1.00, Fracture = 16, NextCombo = "Light2" },
			Light2 = { Startup = 0.45, Active = 0.18, Recovery = 0.60, Motion = 1.00, Fracture = 16, NextCombo = nil },
			Heavy  = { Startup = 0.80, Active = 0.20, Recovery = 0.80, Motion = 1.90, Fracture = 40, NextCombo = nil },
			Rebuke = { Startup = 0.35, Active = 0.18, Recovery = 0.60, Motion = 2.20, Fracture = 55, NextCombo = nil },
		},
	},
}

-- Target Geometry Capsules [Provisional M0 replacement for 5-stud height threshold]
CombatConfig.TargetGeometry = {
	Player = {
		Radius = 1.50,
		Height = 5.50,
		CenterYOffset = 0.00,
	},
	Sweeper = {
		Radius = 2.20,
		Height = 6.50,
		CenterYOffset = 0.50,
	},
	TestNpc = {
		Radius = 1.60,
		Height = 5.50,
		CenterYOffset = 0.00,
	},
	-- Multi-capsule bounds for the Large Boss Target Fixture (T-04 / T-06)
	-- Prevents one giant radius from artificially expanding player weapon reach.
	BossFixtureCapsules = {
		{ Name = "LeftFoot", Offset = Vector3.new(-3.2, -3.5, 0), Radius = 1.8, Height = 5.0 },
		{ Name = "RightFoot", Offset = Vector3.new(3.2, -3.5, 0), Radius = 1.8, Height = 5.0 },
		{ Name = "TorsoCore", Offset = Vector3.new(0, 2.5, 0), Radius = 3.2, Height = 8.0 },
	},
	SweptSubsteps = 4, -- Sub-samples across each fixed simulation interval for fast-moving targets
}

-- Lock-on & Camera [Confirmed C2 / Proposed]
CombatConfig.LockOn = {
	AcquireRangeStuds = 60.0,
	AcquireHalfAngleDeg = 35.0,
	BreakRangeStuds = 75.0,
	BreakLOSGraceSec = 2.0,
	SwitchCooldownSec = 0.25,
	DeathRetargetDelaySec = 0.20,
	DeathRetargetRangeStuds = 30.0,
	DeathRetargetHalfAngleDeg = 60.0,
	AngleWeight = 0.60,
	DistanceWeight = 0.40,
	BossScoreBonus = 0.20,
	CameraMaxTurnTimeSec = 0.20,
	CameraShoulderOffset = Vector3.new(2.2, 3.2, 11.5),
	CameraMinPitchDeg = -35.0,
	CameraMaxPitchDeg = 60.0,
	CameraProxySmoothTime = 0.06,
}

-- Sweeper Enemy & Encounter [Proposed / Provisional]
CombatConfig.Sweeper = {
	BaseHP = 160, -- [Proposed P14]
	BaseFracture = 60,
	AttackDamage = 18,
	AttackGuardCost = 15,
	WindupSec = 0.70,
	ActiveSec = 0.18,
	RecoverySec = 0.65,
	StaggerDurationSec = 0.70,
	ReachStuds = 8.5,
	ArcDeg = 120.0,
	MoveSpeed = 12.5,
	PreferredSpacingStuds = 6.2,
	AlertRangeStuds = 30.0,
	ReturnHomeRangeStuds = 80.0,
	ResetHealDelaySec = 6.0,
	SleepRangeStuds = 120.0,
}

-- Fracture & Scaling [Proposed / Provisional]
CombatConfig.Fracture = {
	DrainDelaySec = 3.0,
	DrainPerSec = 15.0,
	KneelDurationSec = 2.5,
	PostKneelImmunitySec = 2.0,
	CriticalMotionMultiplier = 3.0,
}

CombatConfig.Scaling = {
	NormalEnemyHP = { [1] = 1.00, [2] = 1.35, [3] = 1.70, [4] = 2.05 },
	FractureMax   = { [1] = 1.00, [2] = 1.50, [3] = 2.00, [4] = 2.50 },
	EncounterRadiusStuds = 150.0,
	DisconnectRescaleSec = 15.0,
}

-- Threat & Aggro [Proposed]
CombatConfig.Threat = {
	EvalIntervalSec = 0.25, -- ~4 times per second
	DamageWeight = 1.0,
	FractureWeight = 1.5,
	ReviveFlatThreat = 20.0,
	ProximityPerSec = 5.0,
	ProximityRadiusStuds = 10.0,
	DecayPerSec = 0.10, -- 10% per second
	SwitchAdvantageMultiplier = 1.20, -- Exceed current target by 20%
	MinSwitchIntervalSec = 3.0,
	MaxAttackersPerPlayer = 2,
}

-- Security & Rate Limits [Proposed M0 Validation]
CombatConfig.Security = {
	MaxPayloadKeys = 12,
	MaxStringLen = 64,
	TestRemoteRateLimitPerSec = 30, -- Strict limit for non-fuzz requests; fuzz counter tracks up to 1000+/s cleanly
	DiagRateLimitPerSec = 10,
}

-- Placeholder Animation Asset IDs (Replace with Studio-uploaded IDs when testing Animation assets;
-- procedural Motor6D fallback runs alongside Animator track lookups so T-05 is immediately testable).
CombatConfig.PlaceholderAnimationIds = {
	Idle = "",
	Move = "",
	AttackLight1 = "",
	AttackLight2 = "",
	AttackLight3 = "",
	AttackHeavy = "",
	AttackRebuke = "",
	Block = "",
	BlockStun = "",
	Dodge = "",
	Stagger = "",
	Drink = "",
	Downed = "",
	Dead = "",
}

return CombatConfig
