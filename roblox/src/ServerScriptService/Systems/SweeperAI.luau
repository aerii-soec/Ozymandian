--!strict
--[[
	SweeperAI.luau
	Server-authoritative Sweeper enemy AI, threat table (4 Hz), attack tokens (max 2),
	replicated telegraphs, 1-4 player scaling + 15s disconnect rescaling, and cooperative Fracture (T-06).
	Also drives the T-03 moving NPC targets and MovingWall obstacle fixture.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local HitDetectionMath = require(ReplicatedStorage.Shared.Combat.HitDetectionMath)
local M0Diagnostics = require(script.Parent.Parent.Diagnostics.M0Diagnostics)

local SweeperAI = {}

type ThreatEntry = {
	Threat: number,
}

local threatTable: { [number]: ThreatEntry } = {}
local currentTargetUserId: number = 0
local lastSwitchTime: number = -10
local threatEvalAccum: number = 0

local encounterActive: boolean = false
local encounterId: number = 0
local encounterPlayerCount: number = 1
local disconnectRescaleTimer: number = -1

local sweeperHome: Vector3 = Vector3.new(0, 2.75, -16)
local sweeperState: string = "Idle"
local sweeperTimer: number = 0
local sweeperDur: number = 0
local sweeperAtkId: number = 0
local sweeperFacing: Vector3 = Vector3.new(0, 0, 1)
local sweeperHitSet: { [number]: boolean } = {}

local lastFractureHitTime: number = -10
local fractureImmunityTimer: number = 0
local criticalTaken: boolean = false
local returnResetTimer: number = 0
local simClock: number = 0

local function getSweeperModel(): Model?
	local folder = workspace:FindFirstChild("M0_Enemies")
	if not folder then
		return nil
	end
	local m = folder:FindFirstChild("Sweeper_M0")
	return if m and m:IsA("Model") then m else nil
end

local function isPlayerEligibleTarget(player: Player): (boolean, BasePart?)
	local char = player.Character
	if not char then
		return false, nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return false, nil
	end
	local st = root:GetAttribute("OzState")
	if st == "Downed" or st == "Dead" then
		return false, nil
	end
	return true, root
end

-- Eligible and not beyond the leash: the Sweeper can actually fight this player
local function canEngage(player: Player): (boolean, BasePart?)
	local ok, root = isPlayerEligibleTarget(player)
	if not ok or not root then
		return false, nil
	end
	local delta = root.Position - sweeperHome
	if Vector3.new(delta.X, 0, delta.Z).Magnitude > CombatConfig.Sweeper.ReturnHomeRangeStuds then
		return false, nil
	end
	return true, root
end

local function clearTargetedBy()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			root:SetAttribute("OzTargetedBy", 0)
		end
	end
end

local function countEligiblePlayersInRadius(origin: Vector3, radius: number): number
	local count = 0
	for _, p in Players:GetPlayers() do
		local ok, root = isPlayerEligibleTarget(p)
		if ok and root and (root.Position - origin).Magnitude <= radius then
			count += 1
		end
	end
	return math.clamp(count, 1, 4)
end

local function applyEncounterScaling(model: Model, newCount: number, preserveFractions: boolean)
	local count = math.clamp(newCount, 1, 4)
	encounterPlayerCount = count
	local hpMult = CombatConfig.Scaling.NormalEnemyHP[count] or 1.0
	local fracMult = CombatConfig.Scaling.FractureMax[count] or 1.0
	local newMaxHP = math.floor(CombatConfig.Sweeper.BaseHP * hpMult)
	local newMaxFrac = math.floor(CombatConfig.Sweeper.BaseFracture * fracMult)

	if preserveFractions then
		local oldMaxHP = math.max(1, (model:GetAttribute("MaxHP") :: number) or CombatConfig.Sweeper.BaseHP)
		local oldHP = (model:GetAttribute("HP") :: number) or oldMaxHP
		local oldMaxFrac = math.max(1, (model:GetAttribute("MaxFracture") :: number) or CombatConfig.Sweeper.BaseFracture)
		local oldFrac = (model:GetAttribute("Fracture") :: number) or 0
		model:SetAttribute("MaxHP", newMaxHP)
		model:SetAttribute("HP", math.max(1, math.floor((oldHP / oldMaxHP) * newMaxHP)))
		model:SetAttribute("MaxFracture", newMaxFrac)
		model:SetAttribute("Fracture", math.floor((oldFrac / oldMaxFrac) * newMaxFrac))
	else
		model:SetAttribute("MaxHP", newMaxHP)
		model:SetAttribute("HP", newMaxHP)
		model:SetAttribute("MaxFracture", newMaxFrac)
		model:SetAttribute("Fracture", 0)
	end
	model:SetAttribute("EncounterPlayers", count)
end

function SweeperAI.resetEncounter()
	local model = getSweeperModel()
	threatTable = {}
	currentTargetUserId = 0
	lastSwitchTime = -10
	encounterActive = false
	disconnectRescaleTimer = -1
	sweeperState = "Idle"
	sweeperTimer = 0
	sweeperDur = 0
	sweeperAtkId = 0
	sweeperFacing = Vector3.new(0, 0, 1)
	sweeperHitSet = {}
	lastFractureHitTime = -10
	fractureImmunityTimer = 0
	criticalTaken = false
	returnResetTimer = 0

	if model and model.PrimaryPart then
		model.PrimaryPart.CFrame = CFrame.new(sweeperHome)
		model:SetAttribute("Dead", false)
		model:SetAttribute("Kneeling", false)
		model:SetAttribute("SweeperState", "Idle")
		model:SetAttribute("SweeperPhase", "Idle")
		model:SetAttribute("SweeperAtkId", 0)
		model:SetAttribute("SweeperTargetId", 0)
		model:SetAttribute("SweeperPhaseStart", 0)
		model:SetAttribute("SweeperPhaseDur", 0)
		applyEncounterScaling(model, 1, false)
	end

	-- Also restore any test NPCs to full HP for repeatable M0 checks
	local folder = workspace:FindFirstChild("M0_Enemies")
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") and child ~= model then
				local maxHp = (child:GetAttribute("MaxHP") :: number) or 500
				child:SetAttribute("HP", maxHp)
				child:SetAttribute("Fracture", 0)
				child:SetAttribute("Dead", false)
			end
		end
	end

	clearTargetedBy()
end

function SweeperAI.onPlayerDisconnected()
	if encounterActive then
		disconnectRescaleTimer = CombatConfig.Scaling.DisconnectRescaleSec
	end
end

function SweeperAI.addThreat(userId: number, amount: number)
	if amount <= 0 then
		return
	end
	local entry = threatTable[userId]
	if not entry then
		entry = { Threat = 0 }
		threatTable[userId] = entry
	end
	entry.Threat += amount
end

function SweeperAI.onReviveCompleted(reviverUserId: number)
	if encounterActive then
		SweeperAI.addThreat(reviverUserId, CombatConfig.Threat.ReviveFlatThreat)
	end
end

function SweeperAI.isActiveAttackPhase(): (boolean, number, Vector3, Vector3)
	local model = getSweeperModel()
	if not model or not model.PrimaryPart then
		return false, 0, Vector3.zero, Vector3.new(0, 0, 1)
	end
	return sweeperState == "Active", sweeperAtkId, model.PrimaryPart.Position, sweeperFacing
end

function SweeperAI.hasHitPlayerInCurrentAttack(userId: number): boolean
	return sweeperHitSet[userId] == true
end

function SweeperAI.markPlayerHitInCurrentAttack(userId: number)
	sweeperHitSet[userId] = true
end

-- Applies server-confirmed player attack damage & Fracture onto any enemy model (Sweeper, TestNpc, BossFixture)
-- Returns { DamageDealt, FractureAdded, CriticalHit, TriggeredBreak, Killed }
function SweeperAI.applyPlayerDamage(
	enemyModel: Model,
	attackerUserId: number,
	attackKind: string,
	baseDamage: number,
	fractureGain: number,
	effCrt: number,
	upgradeLevel: number,
	effStr: number,
	effDex: number,
	weaponId: string
): { DamageDealt: number, FractureAdded: number, CriticalHit: boolean, TriggeredBreak: boolean, Killed: boolean }
	if enemyModel:GetAttribute("Dead") == true then
		return { DamageDealt = 0, FractureAdded = 0, CriticalHit = false, TriggeredBreak = false, Killed = false }
	end

	local isSweeper = (enemyModel.Name == "Sweeper_M0")
	local isCritical = false

	if isSweeper and sweeperState == "Kneel" and attackKind == "Heavy" and not criticalTaken then
		-- Fracture.md: One critical blow per kneel, to the first valid Heavy processed by the server
		criticalTaken = true
		isCritical = true
	end

	local finalDamage = if isCritical
		then HitDetectionMath.computeDamage(weaponId :: any, attackKind, upgradeLevel, effStr, effDex, effCrt, 0, true)
		else baseDamage

	local curHP = (enemyModel:GetAttribute("HP") :: number) or 100
	local newHP = math.max(0, curHP - finalDamage)
	enemyModel:SetAttribute("HP", newHP)

	local killed = (newHP <= 0)
	local triggeredBreak = false
	local appliedFrac = 0

	if isSweeper then
		if not encounterActive and enemyModel.PrimaryPart then
			encounterActive = true
			encounterId += 1
			local count = countEligiblePlayersInRadius(enemyModel.PrimaryPart.Position, CombatConfig.Scaling.EncounterRadiusStuds)
			applyEncounterScaling(enemyModel, count, false)
			-- Recompute newHP against scaled MaxHP if first hit started encounter
			local scaledMax = (enemyModel:GetAttribute("MaxHP") :: number) or CombatConfig.Sweeper.BaseHP
			newHP = math.max(0, scaledMax - finalDamage)
			enemyModel:SetAttribute("HP", newHP)
			killed = (newHP <= 0)
		end

		SweeperAI.addThreat(
			attackerUserId,
			finalDamage * CombatConfig.Threat.DamageWeight + fractureGain * CombatConfig.Threat.FractureWeight
		)

		-- Fracture.md: Death wins over Fracture break on the same hit; nothing adds Fracture during Kneel or 2s immunity
		if killed then
			sweeperState = "Dead"
			sweeperTimer = 0
			sweeperDur = 0
			enemyModel:SetAttribute("Dead", true)
			enemyModel:SetAttribute("Kneeling", false)
			enemyModel:SetAttribute("SweeperState", "Dead")
			enemyModel:SetAttribute("SweeperPhase", "Dead")
			enemyModel:SetAttribute("SweeperTargetId", 0)
			currentTargetUserId = 0
			clearTargetedBy() -- step() stops running once dead, so release combat status now
		else
			if sweeperState ~= "Kneel" and fractureImmunityTimer <= 0 then
				local curFrac = (enemyModel:GetAttribute("Fracture") :: number) or 0
				local maxFrac = math.max(1, (enemyModel:GetAttribute("MaxFracture") :: number) or CombatConfig.Sweeper.BaseFracture)
				local newFrac = math.min(maxFrac, curFrac + fractureGain)
				appliedFrac = newFrac - curFrac
				enemyModel:SetAttribute("Fracture", newFrac)
				lastFractureHitTime = simClock

				if newFrac >= maxFrac then
					-- Cooperative Fracture break resolved once on the server!
					triggeredBreak = true
					criticalTaken = false
					sweeperState = "Kneel"
					sweeperTimer = 0
					sweeperDur = CombatConfig.Fracture.KneelDurationSec
					enemyModel:SetAttribute("Kneeling", true)
					enemyModel:SetAttribute("SweeperState", "Kneel")
					enemyModel:SetAttribute("SweeperPhase", "Kneel")
					enemyModel:SetAttribute("SweeperPhaseStart", simClock)
					enemyModel:SetAttribute("SweeperPhaseDur", sweeperDur)
					M0Diagnostics.inc("SweeperBreaks", 1)
				elseif attackKind == "Heavy" and sweeperState ~= "Active" then
					-- Enemies.md: Heavy hits stagger Sweepers (unless kneeling)
					sweeperState = "Stagger"
					sweeperTimer = 0
					sweeperDur = CombatConfig.Sweeper.StaggerDurationSec
					enemyModel:SetAttribute("SweeperState", "Stagger")
					enemyModel:SetAttribute("SweeperPhase", "Stagger")
					enemyModel:SetAttribute("SweeperPhaseStart", simClock)
					enemyModel:SetAttribute("SweeperPhaseDur", sweeperDur)
				end
			end
		end
	else
		-- TestNpc or BossFixture: keep HP >= 1 on BossFixture so T-04/T-06 tests remain repeatable, or reset TestNpc on 0
		if enemyModel:GetAttribute("IsBossFixture") == true then
			if newHP <= 0 then
				enemyModel:SetAttribute("HP", enemyModel:GetAttribute("MaxHP") or 2000)
			end
		elseif killed then
			enemyModel:SetAttribute("Dead", true)
		end
	end

	return {
		DamageDealt = finalDamage,
		FractureAdded = appliedFrac,
		CriticalHit = isCritical,
		TriggeredBreak = triggeredBreak,
		Killed = killed,
	}
end

local function evaluateThreat(sweeperPos: Vector3)
	-- Decay 10% per eval interval scaled (approx 10%/s)
	local decayMult = math.max(0, 1.0 - CombatConfig.Threat.DecayPerSec * CombatConfig.Threat.EvalIntervalSec)
	local bestUserId = 0
	local bestThreat = -1
	local bestDist = math.huge

	for _, player in Players:GetPlayers() do
		local ok, root = isPlayerEligibleTarget(player)
		local uid = player.UserId
		local entry = threatTable[uid]
		if not ok or not root then
			if entry then
				entry.Threat = 0
			end
			continue
		end

		if not entry then
			entry = { Threat = 0 }
			threatTable[uid] = entry
		end
		entry.Threat *= decayMult

		local dist = (root.Position - sweeperPos).Magnitude
		if dist <= CombatConfig.Threat.ProximityRadiusStuds then
			entry.Threat += CombatConfig.Threat.ProximityPerSec * CombatConfig.Threat.EvalIntervalSec
		end

		-- Check if player already has 2 attackers (token rule); M0 has 1 Sweeper so token always <= 1, still enforced!
		local attackers = (root:GetAttribute("OzTargetedBy") :: number) or 0
		local alreadyTargeting = (currentTargetUserId == uid)
		if canEngage(player) and (attackers < CombatConfig.Threat.MaxAttackersPerPlayer or alreadyTargeting) then
			if entry.Threat > bestThreat + 1e-4 or (math.abs(entry.Threat - bestThreat) <= 1e-4 and dist < bestDist) then
				bestThreat = entry.Threat
				bestUserId = uid
				bestDist = dist
			end
		end
	end

	-- Never switch during Windup or Active
	if sweeperState == "Windup" or sweeperState == "Active" then
		return
	end

	if currentTargetUserId == 0 then
		if bestUserId ~= 0 then
			currentTargetUserId = bestUserId
			lastSwitchTime = simClock
		end
		return
	end

	-- Verify current target still eligible
	local curPlayer = Players:GetPlayerByUserId(currentTargetUserId)
	local curOk = false
	if curPlayer then
		curOk = canEngage(curPlayer)
	end
	if not curOk then
		currentTargetUserId = bestUserId
		lastSwitchTime = simClock
		return
	end

	-- Switch only if challenger exceeds current target by 20% and >= 3s since last switch
	if bestUserId ~= 0 and bestUserId ~= currentTargetUserId then
		local curThreat = (threatTable[currentTargetUserId] and threatTable[currentTargetUserId].Threat) or 0
		if (simClock - lastSwitchTime) >= CombatConfig.Threat.MinSwitchIntervalSec
			and bestThreat >= curThreat * CombatConfig.Threat.SwitchAdvantageMultiplier
		then
			currentTargetUserId = bestUserId
			lastSwitchTime = simClock
		end
	end
end

local function updateTestFixtures(dt: number)
	-- Move NPC targets deterministically along their patrol axes (T-03 moving targets)
	local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
	if enemiesFolder then
		for _, child in enemiesFolder:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("IsTestNpc") == true and child.PrimaryPart then
				local amp = (child:GetAttribute("PatrolAmp") :: number) or 0
				if amp > 0 then
					local origin = (child:GetAttribute("PatrolOrigin") :: Vector3) or child.PrimaryPart.Position
					local axis = (child:GetAttribute("PatrolAxis") :: Vector3) or Vector3.new(1, 0, 0)
					local offset = axis.Unit * (math.sin(simClock * 1.45) * amp)
					local nextPos = origin + offset
					local tangent = axis.Unit * math.cos(simClock * 1.45)
					if tangent.Magnitude < 1e-3 then
						tangent = Vector3.new(0, 0, -1)
					end
					child.PrimaryPart.CFrame = CFrame.lookAt(nextPos, nextPos + Vector3.new(tangent.X, 0, tangent.Z))
				end
			end
		end
	end

	-- Move MovingWall fixture (T-03 moving wall obstruction)
	local arena = workspace:FindFirstChild("M0_Arena")
	local walls = arena and arena:FindFirstChild("WallFixtures")
	local movingWall = walls and walls:FindFirstChild("MovingWall")
	if movingWall and movingWall:IsA("BasePart") then
		local origin = (movingWall:GetAttribute("MoveOrigin") :: Vector3) or movingWall.Position
		movingWall.CFrame = CFrame.new(origin + Vector3.new(0, 0, math.sin(simClock * 1.1) * 7.0))
	end
end

function SweeperAI.step(dt: number)
	simClock += dt
	updateTestFixtures(dt)

	local model = getSweeperModel()
	if not model or not model.PrimaryPart then
		return
	end
	local root = model.PrimaryPart

	-- Disconnect rescaling after 15s
	if disconnectRescaleTimer > 0 then
		disconnectRescaleTimer -= dt
		if disconnectRescaleTimer <= 0 then
			disconnectRescaleTimer = -1
			if encounterActive and sweeperState ~= "Dead" then
				-- Downed and dead players still count: only the disconnect rescales
				local newCount = 0
				for _, p in Players:GetPlayers() do
					local char = p.Character
					local pRoot = char and char:FindFirstChild("HumanoidRootPart")
					if pRoot and pRoot:IsA("BasePart") and (pRoot.Position - root.Position).Magnitude <= CombatConfig.Scaling.EncounterRadiusStuds then
						newCount += 1
					end
				end
				applyEncounterScaling(model, newCount, true)
			end
		end
	end

	if sweeperState == "Dead" then
		return
	end

	if fractureImmunityTimer > 0 then
		fractureImmunityTimer = math.max(0, fractureImmunityTimer - dt)
	end

	-- Fracture drain: 15/s starting 3s after last hit (not during Kneel)
	if sweeperState ~= "Kneel" and (simClock - lastFractureHitTime) >= CombatConfig.Fracture.DrainDelaySec then
		local curFrac = (model:GetAttribute("Fracture") :: number) or 0
		if curFrac > 0 then
			model:SetAttribute("Fracture", math.max(0, curFrac - CombatConfig.Fracture.DrainPerSec * dt))
		end
	end

	sweeperTimer += dt

	-- Sleep check when no player within 120 studs
	local nearestPlayerDist = math.huge
	local nearestPlayer: Player? = nil
	for _, p in Players:GetPlayers() do
		local ok, pRoot = isPlayerEligibleTarget(p)
		if ok and pRoot then
			local d = (pRoot.Position - root.Position).Magnitude
			if d < nearestPlayerDist then
				nearestPlayerDist = d
				nearestPlayer = p
			end
		end
	end

	if nearestPlayerDist > CombatConfig.Sweeper.SleepRangeStuds and sweeperState == "Idle" then
		return
	end

	-- Threat evaluation (~4 Hz)
	threatEvalAccum += dt
	if threatEvalAccum >= CombatConfig.Threat.EvalIntervalSec then
		threatEvalAccum -= CombatConfig.Threat.EvalIntervalSec
		evaluateThreat(root.Position)
	end

	-- Sync OzTargetedBy on players (1 Sweeper = 1 token max)
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local pRoot = char and char:FindFirstChild("HumanoidRootPart")
		if pRoot and pRoot:IsA("BasePart") then
			local val = if encounterActive and p.UserId == currentTargetUserId then 1 else 0
			pRoot:SetAttribute("OzTargetedBy", val)
		end
	end

	-- Kneel / Stagger completion
	if sweeperState == "Kneel" then
		if sweeperTimer >= sweeperDur then
			model:SetAttribute("Kneeling", false)
			model:SetAttribute("Fracture", 0)
			fractureImmunityTimer = CombatConfig.Fracture.PostKneelImmunitySec
			criticalTaken = false
			sweeperState = "Approach"
			sweeperTimer = 0
			sweeperDur = 0
		end
		model:SetAttribute("SweeperState", sweeperState)
		model:SetAttribute("SweeperPhase", sweeperState)
		model:SetAttribute("SweeperTargetId", currentTargetUserId)
		return
	end

	if sweeperState == "Stagger" then
		if sweeperTimer >= sweeperDur then
			sweeperState = "Approach"
			sweeperTimer = 0
			sweeperDur = 0
		end
		model:SetAttribute("SweeperState", sweeperState)
		model:SetAttribute("SweeperPhase", sweeperState)
		model:SetAttribute("SweeperTargetId", currentTargetUserId)
		return
	end

	-- Idle -> Alert -> Approach
	if sweeperState == "Idle" then
		if nearestPlayer and nearestPlayerDist <= CombatConfig.Sweeper.AlertRangeStuds then
			currentTargetUserId = nearestPlayer.UserId
			lastSwitchTime = simClock
			SweeperAI.addThreat(nearestPlayer.UserId, 10)
			-- Don't rescale (and fully heal) an encounter that a first hit already started
			if not encounterActive then
				encounterActive = true
				encounterId += 1
				applyEncounterScaling(model, countEligiblePlayersInRadius(root.Position, CombatConfig.Scaling.EncounterRadiusStuds), false)
			end
			sweeperState = "Approach"
			sweeperTimer = 0
		end
	elseif sweeperState == "Return" then
		-- Re-engage a player who comes close, rather than ignoring them and healing mid-fight
		local nearOk = if nearestPlayer then canEngage(nearestPlayer) else false
		if nearestPlayer
			and nearOk
			and nearestPlayerDist <= CombatConfig.Sweeper.AlertRangeStuds
			and (root.Position - sweeperHome).Magnitude <= CombatConfig.Sweeper.ReturnHomeRangeStuds
		then
			currentTargetUserId = nearestPlayer.UserId
			lastSwitchTime = simClock
			sweeperState = "Approach"
			sweeperTimer = 0
			returnResetTimer = 0
		end
		local toHome = sweeperHome - root.Position
		local flatHome = Vector3.new(toHome.X, 0, toHome.Z)
		if sweeperState ~= "Return" then
			-- re-engaged this step
		elseif flatHome.Magnitude > 1.5 then
			local dir = flatHome.Unit
			sweeperFacing = dir
			local nextPos = root.Position + dir * (CombatConfig.Sweeper.MoveSpeed * dt)
			root.CFrame = CFrame.lookAt(nextPos, nextPos + dir)
		else
			returnResetTimer += dt
			if returnResetTimer >= CombatConfig.Sweeper.ResetHealDelaySec then
				SweeperAI.resetEncounter()
			end
		end
	else
		-- Check return-home leash beyond 80 studs or no eligible targets
		local distFromHome = (root.Position - sweeperHome).Magnitude
		local targetPlayer = if currentTargetUserId ~= 0 then Players:GetPlayerByUserId(currentTargetUserId) else nil
		local targetOk = false
		local targetRoot: BasePart? = nil
		if targetPlayer then
			targetOk, targetRoot = canEngage(targetPlayer)
		end

		-- Target lost: pick another fighter immediately instead of abandoning the encounter
		if not targetOk and sweeperState ~= "Windup" and sweeperState ~= "Active" then
			evaluateThreat(root.Position)
			local nextPlayer = if currentTargetUserId ~= 0 then Players:GetPlayerByUserId(currentTargetUserId) else nil
			if nextPlayer then
				targetOk, targetRoot = canEngage(nextPlayer)
			end
		end

		if distFromHome > CombatConfig.Sweeper.ReturnHomeRangeStuds or not targetOk or not targetRoot then
			if sweeperState == "Windup" or sweeperState == "Active" then
				-- Finish active swing if target died mid-windup per Enemies.md line 38
			else
				sweeperState = "Return"
				currentTargetUserId = 0
				sweeperTimer = 0
				returnResetTimer = 0
			end
		end

		if sweeperState == "Approach" and targetRoot then
			local delta = targetRoot.Position - root.Position
			local flat = Vector3.new(delta.X, 0, delta.Z)
			local dist = flat.Magnitude
			if dist > 0.1 then
				sweeperFacing = flat / dist
			end
			if dist <= CombatConfig.Sweeper.PreferredSpacingStuds then
				-- Start Windup (replicated telegraph)
				sweeperState = "Windup"
				sweeperTimer = 0
				sweeperDur = CombatConfig.Sweeper.WindupSec
				sweeperAtkId += 1
				sweeperHitSet = {}
			else
				local stepPos = root.Position + sweeperFacing * (CombatConfig.Sweeper.MoveSpeed * dt)
				root.CFrame = CFrame.lookAt(stepPos, stepPos + sweeperFacing)
			end
		elseif sweeperState == "Windup" then
			-- Track slightly early in windup, then lock orientation for fairness
			if targetRoot and sweeperTimer < sweeperDur * 0.45 then
				local flat = HitDetectionMath.safeHorizontalUnit(targetRoot.Position - root.Position, sweeperFacing)
				sweeperFacing = flat
			end
			root.CFrame = CFrame.lookAt(root.Position, root.Position + sweeperFacing)
			if sweeperTimer >= sweeperDur then
				sweeperState = "Active"
				sweeperTimer = 0
				sweeperDur = CombatConfig.Sweeper.ActiveSec
			end
		elseif sweeperState == "Active" then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + sweeperFacing)
			if sweeperTimer >= sweeperDur then
				sweeperState = "Recovery"
				sweeperTimer = 0
				sweeperDur = CombatConfig.Sweeper.RecoverySec
			end
		elseif sweeperState == "Recovery" then
			if sweeperTimer >= sweeperDur then
				sweeperState = "Approach"
				sweeperTimer = 0
				sweeperDur = 0
			end
		end
	end

	model:SetAttribute("SweeperState", sweeperState)
	model:SetAttribute("SweeperPhase", sweeperState)
	model:SetAttribute("SweeperAtkId", sweeperAtkId)
	model:SetAttribute("SweeperTargetId", currentTargetUserId)
	model:SetAttribute("SweeperPhaseStart", simClock - sweeperTimer)
	model:SetAttribute("SweeperPhaseDur", sweeperDur)
end

return SweeperAI
