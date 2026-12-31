--!strict
--[[
	M0Diagnostics.luau
	Server diagnostic telemetry, Workspace Server-Authority property audit,
	simulation-safe API probe, and vault-aligned unit test runner (T-01, T-07).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CombatStateMachine = require(ReplicatedStorage.Shared.Combat.CombatStateMachine)
local CombatTypes = require(ReplicatedStorage.Shared.Combat.CombatTypes)
local HitDetectionMath = require(ReplicatedStorage.Shared.Combat.HitDetectionMath)

local M0Diagnostics = {}

export type UnitTestResult = {
	Name: string,
	Passed: boolean,
	Detail: string,
}

local stats = {
	ServerStepCount = 0,
	AvgStepMs = 0,
	PeakStepMs = 0,
	OverBudgetSteps = 0,
	ConfirmedPlayerHits = 0,
	RejectedDuplicateHits = 0,
	BlockedByWallHits = 0,
	InterruptedAttacks = 0,
	SweeperHits = 0,
	SweeperBreaks = 0,
	SecurityRejects = 0,
	FuzzRequestsHandled = 0,
	RaycastInSimTested = false,
	RaycastInSimOk = false,
	RaycastInSimError = "",
}

function M0Diagnostics.recordStepDuration(elapsedSec: number)
	local ms = elapsedSec * 1000
	stats.ServerStepCount += 1
	stats.AvgStepMs = stats.AvgStepMs * 0.95 + ms * 0.05
	if ms > stats.PeakStepMs then
		stats.PeakStepMs = ms
	end
	if ms > (1000 / CombatConfig.Simulation.FixedStepHz) then
		stats.OverBudgetSteps += 1
	end
end

function M0Diagnostics.recordRaycastProbe(ok: boolean, errMsg: string?)
	if not stats.RaycastInSimTested then
		stats.RaycastInSimTested = true
		stats.RaycastInSimOk = ok
		stats.RaycastInSimError = errMsg or ""
	end
end

function M0Diagnostics.inc(field: string, amount: number?)
	local cur = (stats :: any)[field]
	if type(cur) == "number" then
		(stats :: any)[field] = cur + (amount or 1)
	end
end

function M0Diagnostics.auditWorkspaceProperties(): { [string]: any }
	local report: { [string]: any } = {}
	local function safeRead(fn: () -> any): any
		local ok, val = pcall(fn)
		return if ok then tostring(val) else ("<unreadable: " .. tostring(val) .. ">")
	end

	report.AuthorityMode = safeRead(function() return (workspace :: any).AuthorityMode end)
	report.NextGenerationReplication = safeRead(function() return (workspace :: any).NextGenerationReplication end)
	report.PlayerScriptsUseInputActionSystem = safeRead(function() return (workspace :: any).PlayerScriptsUseInputActionSystem end)
	report.SignalBehavior = safeRead(function() return (workspace :: any).SignalBehavior end)
	report.UseFixedSimulation = safeRead(function() return (workspace :: any).UseFixedSimulation end)
	report.StreamingEnabled = safeRead(function() return workspace.StreamingEnabled end)
	report.RunServiceIsServer = RunService:IsServer()
	return report
end

local function makeFreshState(): CombatTypes.PlayerSimState
	return {
		State = "Free",
		StateTimer = 0,
		StateDur = 0,
		AtkKind = "",
		Weapon = "Sword",
		ComboStep = 0,
		ComboReset = 0,
		AtkSeq = 0,
		HitCount = 0,
		Stamina = 100,
		MaxStamina = 100,
		StamDelay = 0,
		HP = 100,
		MaxHP = 100,
		BlockRaised = 0,
		LastBlkHit = 10,
		DodgeDir = Vector3.new(0, 0, -1),
		Facing = Vector3.new(0, 0, -1),
		AimDir = Vector3.new(0, 0, -1),
		MoveIntent = Vector2.zero,
		SprintIntent = false,
		Sprinting = false,
		BufAction = "",
		BufTimer = 0,
		PrevLight = false,
		PrevHeavy = false,
		PrevDodge = false,
		PrevDrink = false,
		PrevInt = false,
		Waterskin = 3,
		DrinkHealed = false,
		DownCount = 0,
		LastCombat = 0,
		TargetedBy = 0,
		ReviveProg = 0,
		ReviveTarget = 0,
		SoftSand = false,
		AnimVer = 1,
		ShieldEquipped = true,
		InputSeq = 0,
	}
end

local function neutralInput(): CombatTypes.PlayerInputs
	return {
		Move = Vector2.zero,
		AimDir = Vector3.new(0, 0, -1),
		LightDown = false,
		HeavyDown = false,
		BlockDown = false,
		DodgeDown = false,
		SprintDown = false,
		DrinkDown = false,
		InteractDown = false,
	}
end

function M0Diagnostics.runUnitTests(): { PassedCount: number, TotalCount: number, Results: { UnitTestResult } }
	local results: { UnitTestResult } = {}
	local function check(name: string, cond: boolean, detail: string)
		table.insert(results, { Name = name, Passed = cond, Detail = detail })
	end

	-- 1. Damage formula tests (Damage and Weapons.md)
	local dLight = HitDetectionMath.computeDamage("Sword", "Light1", 0, 0, 0, 0, 0, false)
	local dHeavy = HitDetectionMath.computeDamage("Sword", "Heavy", 0, 0, 0, 0, 0, false)
	local dRebuke = HitDetectionMath.computeDamage("Sword", "Rebuke", 0, 0, 0, 0, 0, false)
	local dMaulHeavy = HitDetectionMath.computeDamage("Maul", "Heavy", 0, 0, 0, 0, 0, false)
	check("Damage.SwordValues", dLight == 20 and dHeavy == 38 and dRebuke == 44,
		string.format("light=%d heavy=%d rebuke=%d", dLight, dHeavy, dRebuke))
	check("Damage.MaulHeavy", dMaulHeavy == 60, string.format("maulHeavy=%d", dMaulHeavy))

	-- 2. Diminishing returns tests (Attributes and Builds.md)
	local e20 = HitDetectionMath.computeEffectiveAttribute(20)
	local e40 = HitDetectionMath.computeEffectiveAttribute(40)
	local e60 = HitDetectionMath.computeEffectiveAttribute(60)
	check("Attributes.DiminishingReturns", e20 == 20 and e40 == 30 and e60 == 35,
		string.format("eff(20)=%.1f eff(40)=%.1f eff(60)=%.1f", e20, e40, e60))

	-- 3. Stamina: 5 dodges from 100 stamina, no 6th (Stamina and Defence.md)
	local s = makeFreshState()
	local dodges = 0
	for _ = 1, 6 do
		local inp = neutralInput()
		inp.DodgeDown = true
		CombatStateMachine.stepPlayer(s, inp, 1 / 60, Vector3.new(0, 0, -1))
		if s.State == "Dodge" then
			dodges += 1
			-- Advance past 0.6s dodge without letting 0.8s regen trigger
			for _ = 1, 36 do
				CombatStateMachine.stepPlayer(s, neutralInput(), 1 / 60, Vector3.zero)
			end
		end
	end
	check("Stamina.FiveDodgesCap", dodges == 5 and s.Stamina == 0,
		string.format("dodges=%d remStam=%.1f", dodges, s.Stamina))

	-- 4. Dodge i-frame boundary tests (0.09, 0.11, 0.39, 0.41)
	local dState = makeFreshState()
	dState.State = "Dodge"
	dState.StateDur = 0.60
	dState.StateTimer = 0.09
	local i09 = CombatStateMachine.isDodgeInvulnerable(dState)
	dState.StateTimer = 0.11
	local i11 = CombatStateMachine.isDodgeInvulnerable(dState)
	dState.StateTimer = 0.39
	local i39 = CombatStateMachine.isDodgeInvulnerable(dState)
	dState.StateTimer = 0.41
	local i41 = CombatStateMachine.isDodgeInvulnerable(dState)
	check("Dodge.IFrameBoundaries", (not i09) and i11 and i39 and (not i41),
		string.format("0.09=%s 0.11=%s 0.39=%s 0.41=%s", tostring(i09), tostring(i11), tostring(i39), tostring(i41)))

	-- 5. Hit Math: Reach, Arc & Swept moving target
	local arcHit = HitDetectionMath.evaluateSweptArc({
		AttackerPosStart = Vector3.zero,
		AttackerPosEnd = Vector3.zero,
		FacingDir = Vector3.new(0, 0, -1),
		ReachStuds = 6.0,
		ArcDeg = 100.0,
		TargetPosStart = Vector3.new(0, 0, -7.2), -- <= 6.0 + 1.5 radius
		TargetPosEnd = Vector3.new(0, 0, -7.2),
		TargetCapsule = CombatConfig.TargetGeometry.Player,
		Substeps = 4,
	})
	local arcMissAngle = HitDetectionMath.evaluateSweptArc({
		AttackerPosStart = Vector3.zero,
		AttackerPosEnd = Vector3.zero,
		FacingDir = Vector3.new(0, 0, -1),
		ReachStuds = 6.0,
		ArcDeg = 100.0,
		TargetPosStart = Vector3.new(4.5, 0, -2.0), -- > 50 deg half-arc
		TargetPosEnd = Vector3.new(4.5, 0, -2.0),
		TargetCapsule = CombatConfig.TargetGeometry.Player,
		Substeps = 4,
	})
	local sweptCatch = HitDetectionMath.evaluateSweptArc({
		AttackerPosStart = Vector3.zero,
		AttackerPosEnd = Vector3.zero,
		FacingDir = Vector3.new(0, 0, -1),
		ReachStuds = 6.0,
		ArcDeg = 100.0,
		TargetPosStart = Vector3.new(-12, 0, -4),
		TargetPosEnd = Vector3.new(12, 0, -4), -- crosses right through front arc mid-step
		TargetCapsule = CombatConfig.TargetGeometry.Player,
		Substeps = 4,
	})
	check("HitMath.ArcAndSwept", arcHit.Hit and (not arcMissAngle.Hit) and sweptCatch.Hit,
		string.format("reachHit=%s outArcMiss=%s swept=%s", tostring(arcHit.Hit), tostring(not arcMissAngle.Hit), tostring(sweptCatch.Hit)))

	-- 6. Fracture solo Sweeper check (6 sword lights = 60 Fracture, 120 dmg < 160 HP -> kneels!)
	local fPerLight = HitDetectionMath.computeFracture("Sword", "Light1")
	local totalFrac = fPerLight * 6
	local totalDmg = dLight * 6
	check("Fracture.SoloSweeperKneelBeforeDeath",
		totalFrac >= CombatConfig.Sweeper.BaseFracture and totalDmg < CombatConfig.Sweeper.BaseHP,
		string.format("6xLight frac=%d/%d dmg=%d/%d", totalFrac, CombatConfig.Sweeper.BaseFracture, totalDmg, CombatConfig.Sweeper.BaseHP))

	local passed = 0
	for _, r in results do
		if r.Passed then
			passed += 1
		end
	end
	return { PassedCount = passed, TotalCount = #results, Results = results }
end

function M0Diagnostics.getSnapshot()
	return {
		Stats = table.clone(stats),
		Workspace = M0Diagnostics.auditWorkspaceProperties(),
	}
end

return M0Diagnostics
