--!strict
-- The vocabulary shared by BossBase, BossPhase and every boss module. Types only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BossDatabase = require(ReplicatedStorage.Ozymandian.Shared.Data.BossDatabase)
local Janitor = require(ReplicatedStorage.Ozymandian.Shared.Util.Janitor)
local Services = script.Parent.Parent.Services
local CombatService = require(Services.CombatService)
local EnemyBase = require(Services.EnemyBase)
local VoxelRig = require(script.Parent.VoxelRig)

export type Zone = {
	kind: "Circle" | "Arc" | "Line" | "Outside",
	origin: Vector3,
	radius: number, -- Circle and Arc reach; Line half-width; Outside safe radius
	forward: Vector3?, -- Arc
	angle: number?, -- Arc, total degrees
	finish: Vector3?, -- Line
}

export type Blow = { magic: boolean?, damage: number, poise: number, unblockable: boolean? }

export type Move = {
	name: string,
	cooldown: number,
	weight: number,
	minRange: number,
	maxRange: number,
	duration: number, -- wind-up through recovery
	start: (boss: Boss, target: CombatService.Combatant) -> (),
	tick: ((boss: Boss, elapsed: number, dt: number) -> ())?,
}

export type Phase = {
	threshold: number, -- health fraction at or below which this phase begins (first is 1)
	onEnter: ((boss: Boss) -> ())?,
	moveset: { Move },
	gap: number, -- breathing room between moves
}

export type PhaseMachine = { phases: { Phase }, index: number }

-- What a boss may ask of the arena it lives in.
export type Arena = {
	entrance: Vector3?,
	id: string,
	center: Vector3, -- on the floor
	radius: number,
	participants: () -> { CombatService.Combatant },
	smash: (point: Vector3, radius: number) -> (), -- breaks destructible scenery
	blocked: (from: Vector3, to: Vector3) -> boolean, -- true when cover stands between
}

export type Script = {
	id: BossDatabase.BossId,
	phases: { Phase },
	build: (home: CFrame, health: number) -> VoxelRig.Rig,
	idle: (boss: Boss, now: number, dt: number) -> (), -- repositioning between moves
	pose: (boss: Boss, now: number) -> { [string]: CFrame },
	ambient: ((boss: Boss, now: number, dt: number) -> ())?, -- arena hazards while fighting
	onIntro: ((boss: Boss) -> ())?,
	onReset: ((boss: Boss) -> ())?, -- drop summons and hazards (also called on death)
}

export type State = "Dormant" | "Intro" | "Fighting" | "Transition" | "Staggered" | "Dying" | "Dead"

export type Cast = { move: Move, since: number }

export type Timer = { at: number, run: () -> () }

export type Boss = {
	definition: BossDatabase.Boss,
	script: Script,
	arena: Arena,
	enemy: EnemyBase.Enemy?,
	combatant: CombatService.Combatant?,
	rig: VoxelRig.Rig?,
	state: State,
	since: number,
	machine: PhaseMachine,
	posture: number,
	lastPostureHit: number,
	position: Vector3, -- rig origin, on the floor
	altitude: number, -- rig height above the floor
	facing: Vector3, -- flat unit vector
	cast: Cast?,
	last: Move?,
	cooldowns: { [string]: number },
	nextCast: number,
	timers: { Timer },
	memory: { [string]: any }, -- the boss module's own scratch space
	lastStep: number,
	lastStatus: number,
	janitor: Janitor.Janitor,
	defeatedListeners: { (boss: Boss, fighters: { Player }) -> () },
}

return nil
