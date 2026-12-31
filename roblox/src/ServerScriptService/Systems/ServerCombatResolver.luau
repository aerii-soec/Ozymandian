--!strict
--[[
	ServerCombatResolver.luau
	Server-authoritative melee hit detection (T-03), wall obstruction raycasts,
	simultaneous attack ordering, one-hit-per-target per attackId, interruption handling,
	Sweeper hit evaluation against players, co-op revival & party wipe (T-06).
	Runs at the exact Hz60 fixed simulation step on the server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local CombatStateMachine = require(ReplicatedStorage.Shared.Combat.CombatStateMachine)
local HitDetectionMath = require(ReplicatedStorage.Shared.Combat.HitDetectionMath)
local StateAttributes = require(ReplicatedStorage.Shared.Simulation.StateAttributes)
local M0Diagnostics = require(script.Parent.Parent.Diagnostics.M0Diagnostics)
local SweeperAI = require(script.Parent.SweeperAI)

local ServerCombatResolver = {}

local prevPosByInstance: { [Instance]: Vector3 } = {}
local hitTargetsByAttackId: { [string]: { [string]: boolean } } = {}
local attackIdOrder: { string } = {} -- bounded ring buffer to prevent unbounded table growth
local lastActiveStateByUserId: { [number]: boolean } = {}
local respawnTimerByUserId: { [number]: number } = {}
local respawnCallback: ((player: Player) -> ())? = nil

function ServerCombatResolver.setRespawnCallback(cb: (player: Player) -> ())
	respawnCallback = cb
end

local function recordHitTarget(attackId: string, targetId: string): boolean
	local set = hitTargetsByAttackId[attackId]
	if not set then
		set = {}
		hitTargetsByAttackId[attackId] = set
		table.insert(attackIdOrder, attackId)
		if #attackIdOrder > 256 then
			local oldest = table.remove(attackIdOrder, 1)
			if oldest then
				hitTargetsByAttackId[oldest] = nil
			end
		end
	end
	if set[targetId] then
		return false -- already hit by this attackId
	end
	set[targetId] = true
	return true
end

local function isObstructedByWall(origin: Vector3, targetPoint: Vector3, ignoreA: Instance, ignoreB: Instance): boolean
	local delta = targetPoint - origin
	if delta.Magnitude <= 0.05 then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignoreA, ignoreB }
	params.IgnoreWater = true

	local ok, result = pcall(function()
		return workspace:Raycast(origin, delta, params)
	end)
	M0Diagnostics.recordRaycastProbe(ok, if ok then nil else tostring(result))
	if not ok then
		-- Spec: "A miss or unsupported shape cast must not be treated as clear line-of-sight."
		return true
	end
	return result ~= nil
end

local function getSortedActivePlayers(): { Player }
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		return a.UserId < b.UserId
	end)
	return list
end

local function evaluatePlayerAttacks(feedbackRemote: RemoteEvent)
	local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
	if not enemiesFolder then
		return
	end

	local enemyModels: { Model } = {}
	for _, child in enemiesFolder:GetChildren() do
		if child:IsA("Model") and child.PrimaryPart and child:GetAttribute("Dead") ~= true then
			table.insert(enemyModels, child)
		end
	end

	-- Deterministic UserId ordering for simultaneous attacks
	local orderedPlayers = getSortedActivePlayers()
	for _, player in orderedPlayers do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (char and root and root:IsA("BasePart")) then
			continue
		end

		local state = StateAttributes.read(root)
		local isAtkActive = (state.State == "AtkActive")
		local wasActive = lastActiveStateByUserId[player.UserId] == true

		-- Track interruption if player left AtkStart/AtkActive via Stagger/Downed/Dead
		if wasActive and not isAtkActive and (state.State == "Stagger" or state.State == "Downed" or state.State == "Dead") then
			M0Diagnostics.inc("InterruptedAttacks", 1)
		end
		lastActiveStateByUserId[player.UserId] = isAtkActive

		if not isAtkActive then
			continue
		end

		local attackId = tostring(player.UserId) .. ":" .. tostring(state.AtkSeq)
		local weapon = CombatConfig.Weapons[state.Weapon] or CombatConfig.Weapons.Sword
		local aPosEnd = root.Position
		local aPosStart = prevPosByInstance[root] or aPosEnd

		for _, enemy in enemyModels do
			local enemyId = (enemy:GetAttribute("EnemyId") :: string) or enemy.Name
			if hitTargetsByAttackId[attackId] and hitTargetsByAttackId[attackId][enemyId] then
				M0Diagnostics.inc("RejectedDuplicateHits", 1)
				continue
			end

			local eRoot = enemy.PrimaryPart :: BasePart
			local ePosEnd = eRoot.Position
			local ePosStart = prevPosByInstance[eRoot] or ePosEnd

			local hitOutcome: HitDetectionMath.SweptHitResult? = nil
			if enemy:GetAttribute("IsBossFixture") == true then
				-- Multi-capsule geometry prevents oversized radius from extending reach
				for _, subCap in CombatConfig.TargetGeometry.BossFixtureCapsules do
					local res = HitDetectionMath.evaluateSweptArc({
						AttackerPosStart = aPosStart,
						AttackerPosEnd = aPosEnd,
						FacingDir = state.Facing,
						ReachStuds = weapon.ReachStuds,
						ArcDeg = weapon.ArcDeg,
						TargetPosStart = ePosStart + subCap.Offset,
						TargetPosEnd = ePosEnd + subCap.Offset,
						TargetCapsule = { Radius = subCap.Radius, Height = subCap.Height, CenterYOffset = 0 },
						Substeps = CombatConfig.TargetGeometry.SweptSubsteps,
					})
					if res.Hit then
						hitOutcome = res
						break
					end
				end
			else
				local cap = if enemy.Name == "Sweeper_M0"
					then CombatConfig.TargetGeometry.Sweeper
					else CombatConfig.TargetGeometry.TestNpc
				local res = HitDetectionMath.evaluateSweptArc({
					AttackerPosStart = aPosStart,
					AttackerPosEnd = aPosEnd,
					FacingDir = state.Facing,
					ReachStuds = weapon.ReachStuds,
					ArcDeg = weapon.ArcDeg,
					TargetPosStart = ePosStart,
					TargetPosEnd = ePosEnd,
					TargetCapsule = cap,
					Substeps = CombatConfig.TargetGeometry.SweptSubsteps,
				})
				if res.Hit then
					hitOutcome = res
				end
			end

			if not hitOutcome then
				continue
			end

			-- Wall obstruction check
			local rayOrigin = aPosEnd + Vector3.new(0, 1.0, 0)
			if isObstructedByWall(rayOrigin, hitOutcome.ClosestPointOnTarget, char, enemy) then
				M0Diagnostics.inc("BlockedByWallHits", 1)
				feedbackRemote:FireClient(player, {
					Type = "HitRejected",
					AtkSeq = state.AtkSeq,
					EnemyId = enemyId,
					Reason = "WallObstructed",
				})
				continue
			end

			-- Enforce one-hit-per-target per attackId
			if not recordHitTarget(attackId, enemyId) then
				M0Diagnostics.inc("RejectedDuplicateHits", 1)
				continue
			end

			local baseDmg = HitDetectionMath.computeDamage(state.Weapon, state.AtkKind, 0, 0, 0, 0, 0, false)
			local fracGain = HitDetectionMath.computeFracture(state.Weapon, state.AtkKind)
			local applyRes = SweeperAI.applyPlayerDamage(
				enemy,
				player.UserId,
				state.AtkKind,
				baseDmg,
				fracGain,
				0,
				0,
				0,
				0,
				state.Weapon
			)

			state.HitCount += 1
			state.LastCombat = CombatConfig.Simulation.OutOfCombatDelaySec
			StateAttributes.write(root, state)
			M0Diagnostics.inc("ConfirmedPlayerHits", 1)

			feedbackRemote:FireAllClients({
				Type = "HitConfirmed",
				AttackerUserId = player.UserId,
				AtkSeq = state.AtkSeq,
				EnemyId = enemyId,
				Damage = applyRes.DamageDealt,
				FractureAdded = applyRes.FractureAdded,
				Critical = applyRes.CriticalHit,
				Break = applyRes.TriggeredBreak,
				Killed = applyRes.Killed,
				HitPos = hitOutcome.ClosestPointOnTarget,
			})
		end
	end
end

local function evaluateSweeperAttacks(feedbackRemote: RemoteEvent)
	local active, atkId, sPos, sFacing = SweeperAI.isActiveAttackPhase()
	if not active then
		return
	end
	local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
	local sweeperModel = enemiesFolder and enemiesFolder:FindFirstChild("Sweeper_M0")
	if not (sweeperModel and sweeperModel:IsA("Model") and sweeperModel.PrimaryPart) then
		return
	end

	local sPosStart = prevPosByInstance[sweeperModel.PrimaryPart] or sPos
	local isMultiplayer = (#Players:GetPlayers() >= 2)

	for _, player in getSortedActivePlayers() do
		if SweeperAI.hasHitPlayerInCurrentAttack(player.UserId) then
			continue
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (char and root and root:IsA("BasePart")) then
			continue
		end

		local state = StateAttributes.read(root)
		if state.State == "Dead" or state.State == "Downed" then
			continue
		end

		local pPosEnd = root.Position
		local pPosStart = prevPosByInstance[root] or pPosEnd

		local res = HitDetectionMath.evaluateSweptArc({
			AttackerPosStart = sPosStart,
			AttackerPosEnd = sPos,
			FacingDir = sFacing,
			ReachStuds = CombatConfig.Sweeper.ReachStuds,
			ArcDeg = CombatConfig.Sweeper.ArcDeg,
			TargetPosStart = pPosStart,
			TargetPosEnd = pPosEnd,
			TargetCapsule = CombatConfig.TargetGeometry.Player,
			Substeps = CombatConfig.TargetGeometry.SweptSubsteps,
		})
		if not res.Hit then
			continue
		end

		if isObstructedByWall(sPos + Vector3.new(0, 1.2, 0), res.ClosestPointOnTarget, sweeperModel, char) then
			continue
		end

		SweeperAI.markPlayerHitInCurrentAttack(player.UserId)
		local outcome = CombatStateMachine.applyAuthoritativeHit(
			state,
			CombatConfig.Sweeper.AttackDamage,
			CombatConfig.Sweeper.AttackGuardCost,
			sPos,
			pPosEnd,
			false,
			isMultiplayer
		)

		-- Taking damage interrupts revival (Death and Recovery.md)
		if outcome.DamageDealt > 0 and outcome.Outcome ~= "Blocked" and outcome.Outcome ~= "Dodged" then
			state.ReviveProg = 0
			state.ReviveTarget = 0
		end

		StateAttributes.write(root, state)
		M0Diagnostics.inc("SweeperHits", 1)

		feedbackRemote:FireAllClients({
			Type = "PlayerDamaged",
			TargetUserId = player.UserId,
			SweeperAtkId = atkId,
			Outcome = outcome.Outcome,
			Damage = outcome.DamageDealt,
			HitPos = pPosEnd,
		})
	end
end

local function evaluateRevivesAndWipe(dt: number, feedbackRemote: RemoteEvent)
	local players = Players:GetPlayers()
	if #players == 0 then
		return
	end

	local aliveCount = 0
	local downedOrDeadCount = 0

	for _, player in players do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (char and root and root:IsA("BasePart")) then
			continue
		end
		local state = StateAttributes.read(root)
		if state.State == "Dead" then
			downedOrDeadCount += 1
			respawnTimerByUserId[player.UserId] = (respawnTimerByUserId[player.UserId] or 0) + dt
			if respawnTimerByUserId[player.UserId] >= 3.0 and respawnCallback then
				respawnTimerByUserId[player.UserId] = 0
				respawnCallback(player)
			end
		elseif state.State == "Downed" then
			downedOrDeadCount += 1
		else
			aliveCount += 1
			respawnTimerByUserId[player.UserId] = 0
		end

		-- Revival channel while holding Interact near a Downed ally within 6 studs
		if state.State == "Interact" then
			local revivedSomeone = false
			for _, ally in players do
				if ally == player then
					continue
				end
				local aChar = ally.Character
				local aRoot = aChar and aChar:FindFirstChild("HumanoidRootPart")
				if aChar and aRoot and aRoot:IsA("BasePart") then
					local aState = StateAttributes.read(aRoot)
					if aState.State == "Downed" and (aRoot.Position - root.Position).Magnitude <= CombatConfig.Combat.ReviveRangeStuds then
						revivedSomeone = true
						if state.ReviveTarget ~= ally.UserId then
							state.ReviveTarget = ally.UserId
							state.ReviveProg = 0
						end
						state.ReviveProg += dt
						if state.ReviveProg >= CombatConfig.Combat.ReviveDurationSec then
							-- Revive completed!
							aState.State = "Free"
							aState.StateTimer = 0
							aState.StateDur = 0
							aState.HP = math.max(1, math.floor(aState.MaxHP * CombatConfig.Combat.ReviveHPFraction))
							aState.AnimVer += 1
							StateAttributes.write(aRoot, aState)

							state.State = "Free"
							state.StateTimer = 0
							state.ReviveProg = 0
							state.ReviveTarget = 0
							SweeperAI.onReviveCompleted(player.UserId)
							feedbackRemote:FireAllClients({
								Type = "PlayerRevived",
								ReviverUserId = player.UserId,
								TargetUserId = ally.UserId,
							})
						end
						StateAttributes.write(root, state)
						break
					end
				end
			end
			if not revivedSomeone and state.ReviveProg > 0 then
				state.ReviveProg = 0
				state.ReviveTarget = 0
				StateAttributes.write(root, state)
			end
		end
	end

	-- Party wipe: all active players down or dead -> everyone dies & encounter resets
	if aliveCount == 0 and downedOrDeadCount > 0 then
		for _, player in players do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local s = StateAttributes.read(root)
				if s.State ~= "Dead" then
					s.State = "Dead"
					s.StateTimer = 0
					s.StateDur = 3.0
					s.HP = 0
					s.AnimVer += 1
					StateAttributes.write(root, s)
				end
			end
		end
		SweeperAI.resetEncounter()
		feedbackRemote:FireAllClients({ Type = "PartyWipe" })
	end
end

local function snapshotPositions()
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			prevPosByInstance[root] = root.Position
		end
	end
	local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
	if enemiesFolder then
		for _, m in enemiesFolder:GetChildren() do
			if m:IsA("Model") and m.PrimaryPart then
				prevPosByInstance[m.PrimaryPart] = m.PrimaryPart.Position
			end
		end
	end
end

function ServerCombatResolver.stepSimulation(dt: number)
	local t0 = os.clock()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local feedbackRemote = remotes and remotes:FindFirstChild("CombatFeedbackRemote") :: RemoteEvent?

	SweeperAI.step(dt)

	if feedbackRemote then
		evaluatePlayerAttacks(feedbackRemote)
		evaluateSweeperAttacks(feedbackRemote)
		evaluateRevivesAndWipe(dt, feedbackRemote)
	end

	snapshotPositions()
	M0Diagnostics.recordStepDuration(os.clock() - t0)
end

return ServerCombatResolver
