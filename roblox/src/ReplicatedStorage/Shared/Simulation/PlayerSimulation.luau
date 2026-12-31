--!strict
--[[
	PlayerSimulation.luau
	Shared deterministic fixed-step simulation for Ozymandian M0 (T-01, T-02, T-04).
	Bound at Enum.StepFrequency.Hz60 via RunService:BindToSimulation() on both client and server.
	All simulation state lives strictly in predicted attributes & simulation-access properties.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CombatConfig = require(script.Parent.Parent.Config.CombatConfig)
local CombatTypes = require(script.Parent.Parent.Combat.CombatTypes)
local CombatStateMachine = require(script.Parent.Parent.Combat.CombatStateMachine)
local HitDetectionMath = require(script.Parent.Parent.Combat.HitDetectionMath)
local InputFactory = require(script.Parent.Parent.Input.InputFactory)
local StateAttributes = require(script.Parent.StateAttributes)

type PlayerSimState = CombatTypes.PlayerSimState
type PlayerInputs = CombatTypes.PlayerInputs

local PlayerSimulation = {}

local initialized = false
local serverPostStepHook: ((dt: number) -> ())? = nil
local clientMispredictionHook: ((simTime: number, instances: { Instance }) -> ())? = nil

function PlayerSimulation.setServerPostStepHook(hook: (dt: number) -> ())
	serverPostStepHook = hook
end

function PlayerSimulation.setClientMispredictionHook(hook: (simTime: number, instances: { Instance }) -> ())
	clientMispredictionHook = hook
end

local function readBoolAction(ctx: InputContext?, name: string): boolean
	if not ctx then
		return false
	end
	local action = ctx:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		local val = action:GetState()
		return val == true
	end
	return false
end

local function readDirection2D(ctx: InputContext?, name: string): Vector2
	if not ctx then
		return Vector2.zero
	end
	local action = ctx:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		local val = action:GetState()
		if typeof(val) == "Vector2"
			and HitDetectionMath.isFiniteNumber(val.X)
			and HitDetectionMath.isFiniteNumber(val.Y)
		then
			local mag = val.Magnitude
			if mag > 1.0 then
				return val / mag
			end
			return val
		end
	end
	return Vector2.zero
end

local function readDirection3D(ctx: InputContext?, name: string): Vector3?
	if not ctx then
		return nil
	end
	local action = ctx:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		local val = action:GetState()
		if HitDetectionMath.isFiniteVector3(val) and val.Magnitude > 1e-4 then
			return val.Unit
		end
	end
	return nil
end

-- Rate-limited angular turn envelope for accepted aim direction (Networking and Security.md)
local function clampAimTurn(prevAim: Vector3, candidateAim: Vector3, dt: number): Vector3
	local prevFlat = HitDetectionMath.safeHorizontalUnit(prevAim, Vector3.new(0, 0, -1))
	local candFlat = HitDetectionMath.safeHorizontalUnit(candidateAim, prevFlat)
	local dot = math.clamp(prevFlat:Dot(candFlat), -1, 1)
	local angleDeg = math.deg(math.acos(dot))
	local maxAngleDeg = CombatConfig.Movement.AimTurnRateDegPerSec * dt
	if angleDeg <= maxAngleDeg or angleDeg < 1e-3 then
		return candFlat
	end
	local alpha = maxAngleDeg / angleDeg
	return HitDetectionMath.safeHorizontalUnit(prevFlat:Lerp(candFlat, alpha), prevFlat)
end

local function moveInputToWorld(move2D: Vector2, aimDir: Vector3): Vector3
	if move2D.Magnitude <= 0.05 then
		return Vector3.zero
	end
	local forward = HitDetectionMath.safeHorizontalUnit(aimDir, Vector3.new(0, 0, -1))
	local right = Vector3.new(-forward.Z, 0, forward.X)
	-- Direction2D: +Y is Forward (W / stick up), +X is Right (D / stick right)
	local world = forward * move2D.Y + right * move2D.X
	if world.Magnitude > 1.0 then
		return world.Unit
	end
	return world
end

local function rotateToward(currentDir: Vector3, targetDir: Vector3, maxDeg: number): Vector3
	local cur = HitDetectionMath.safeHorizontalUnit(currentDir, Vector3.new(0, 0, -1))
	local tgt = HitDetectionMath.safeHorizontalUnit(targetDir, cur)
	local dot = math.clamp(cur:Dot(tgt), -1, 1)
	local angleDeg = math.deg(math.acos(dot))
	if angleDeg <= maxDeg or angleDeg < 1e-3 then
		return tgt
	end
	return HitDetectionMath.safeHorizontalUnit(cur:Lerp(tgt, maxDeg / angleDeg), cur)
end

local function isPointInSoftSand(pos: Vector3): boolean
	local zone = workspace:FindFirstChild("SoftSandZone")
	if zone and zone:IsA("BasePart") then
		local localPt = zone.CFrame:PointToObjectSpace(pos)
		local half = zone.Size * 0.5
		return math.abs(localPt.X) <= half.X and math.abs(localPt.Z) <= half.Z and math.abs(localPt.Y) <= half.Y + 4
	end
	return false
end

local function driveActuators(root: BasePart, state: PlayerSimState, moveWorldDir: Vector3)
	local moveForce = root:FindFirstChild("MoveForce")
	local facingAlign = root:FindFirstChild("FacingAlign")
	if not (moveForce and moveForce:IsA("VectorForce")) then
		return
	end

	local targetSpeed = 0
	local desiredMoveDir = Vector3.zero
	local sandMult = if state.SoftSand then CombatConfig.Movement.SoftSandMultiplier else 1.0

	if state.State == "Free" then
		local base = if state.Sprinting then CombatConfig.Movement.SprintSpeed else CombatConfig.Movement.BaseMoveSpeed
		targetSpeed = base * moveWorldDir.Magnitude * sandMult
		desiredMoveDir = if moveWorldDir.Magnitude > 1e-3 then moveWorldDir.Unit else Vector3.zero
	elseif state.State == "Dodge" then
		-- 12 studs over 0.60s -> 20 studs/s average; slight ease-out curve keeps total ~12 studs
		local frac = math.clamp(state.StateTimer / math.max(0.01, state.StateDur), 0, 1)
		local avgSpeed = CombatConfig.Combat.DodgeDistanceStuds / CombatConfig.Combat.DodgeDurationSec
		local curve = 1.25 - 0.5 * frac
		targetSpeed = avgSpeed * curve * sandMult
		desiredMoveDir = HitDetectionMath.safeHorizontalUnit(state.DodgeDir, state.Facing)
	elseif state.State == "Block" or state.State == "BlockStun" then
		targetSpeed = CombatConfig.Movement.BaseMoveSpeed * CombatConfig.Movement.BlockMoveMultiplier * moveWorldDir.Magnitude * sandMult
		desiredMoveDir = if moveWorldDir.Magnitude > 1e-3 then moveWorldDir.Unit else Vector3.zero
	elseif state.State == "AtkStart" or state.State == "AtkActive" or state.State == "AtkRec" then
		targetSpeed = CombatConfig.Movement.BaseMoveSpeed * CombatConfig.Movement.AttackMoveMultiplier * moveWorldDir.Magnitude * sandMult
		desiredMoveDir = if moveWorldDir.Magnitude > 1e-3 then moveWorldDir.Unit else Vector3.zero
	elseif state.State == "Drink" then
		targetSpeed = CombatConfig.Movement.BaseMoveSpeed * CombatConfig.Movement.DrinkMoveMultiplier * moveWorldDir.Magnitude * sandMult
		desiredMoveDir = if moveWorldDir.Magnitude > 1e-3 then moveWorldDir.Unit else Vector3.zero
	elseif state.State == "Downed" then
		targetSpeed = CombatConfig.Movement.CrawlSpeed * moveWorldDir.Magnitude * sandMult
		desiredMoveDir = if moveWorldDir.Magnitude > 1e-3 then moveWorldDir.Unit else Vector3.zero
	else
		-- Stagger / Interact / Dead -> zero driven horizontal displacement
		targetSpeed = 0
		desiredMoveDir = Vector3.zero
	end

	local desiredVelXZ = desiredMoveDir * targetSpeed
	local curVel = root.AssemblyLinearVelocity
	local curVelXZ = Vector3.new(curVel.X, 0, curVel.Z)
	local mass = root.AssemblyMass
	if mass <= 0 or not HitDetectionMath.isFiniteNumber(mass) then
		mass = CombatConfig.Movement.PlayerMassApprox
	end

	local accel = (desiredVelXZ - curVelXZ) * CombatConfig.Movement.AccelGain
	-- P13: Strictly horizontal force (Y = 0); gravity handles grounding without jumping
	moveForce.Force = Vector3.new(accel.X * mass, 0, accel.Z * mass)

	if facingAlign and facingAlign:IsA("AlignOrientation") then
		local f = HitDetectionMath.safeHorizontalUnit(state.Facing, Vector3.new(0, 0, -1))
		facingAlign.CFrame = CFrame.lookAt(Vector3.zero, f)
	end
end

function PlayerSimulation.Initialize()
	if initialized then
		return
	end
	initialized = true

	local isServer = RunService:IsServer()
	local localPlayer = Players.LocalPlayer

	if not isServer then
		RunService.Misprediction:Connect(function(simTime: number, instances: { Instance }, _stats: { [string]: any })
			if clientMispredictionHook then
				clientMispredictionHook(simTime, instances)
			end
		end)
	end

	RunService:BindToSimulation(function(dt: number)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if not character then
				continue
			end
			local root = character:FindFirstChild("HumanoidRootPart")
			if not (root and root:IsA("BasePart")) then
				continue
			end

			-- Skip simulation on remote non-predicted characters on client
			if not isServer and player ~= localPlayer then
				local status = RunService:GetPredictionStatus(root)
				if status ~= Enum.PredictionStatus.Predicted then
					continue
				end
			end

			local state = StateAttributes.read(root)
			state.SoftSand = isPointInSoftSand(root.Position)

			local moveWorldDir = Vector3.zero

			if isServer or player == localPlayer then
				local ctx = player:FindFirstChild(InputFactory.CONTEXT_NAME) :: InputContext?
				local move2D = readDirection2D(ctx, "Move")
				local rawAim = readDirection3D(ctx, "CameraAim")
				local acceptedAim = state.AimDir
				if rawAim then
					acceptedAim = clampAimTurn(state.AimDir, rawAim, dt)
				elseif acceptedAim.Magnitude < 1e-4 then
					acceptedAim = state.Facing
				end

				local inputs: PlayerInputs = {
					Move = move2D,
					AimDir = acceptedAim,
					LightDown = readBoolAction(ctx, "Light"),
					HeavyDown = readBoolAction(ctx, "Heavy"),
					BlockDown = readBoolAction(ctx, "Block"),
					DodgeDown = readBoolAction(ctx, "Dodge"),
					SprintDown = readBoolAction(ctx, "Sprint"),
					DrinkDown = readBoolAction(ctx, "Drink"),
					InteractDown = readBoolAction(ctx, "Interact"),
				}

				moveWorldDir = moveInputToWorld(inputs.Move, acceptedAim)
				state.InputSeq += 1

				CombatStateMachine.stepPlayer(state, inputs, dt, moveWorldDir)

				-- Update body facing separately from camera aim (Lock-on.md)
				local maxTurn = CombatConfig.Movement.BodyTurnRateDegPerSec * dt
				if state.State == "Block" or state.State == "BlockStun" then
					state.Facing = rotateToward(state.Facing, acceptedAim, maxTurn)
				elseif state.State == "Free" or state.State == "Drink" or state.State == "Downed" then
					if moveWorldDir.Magnitude > 0.1 then
						state.Facing = rotateToward(state.Facing, moveWorldDir, maxTurn)
					end
				end

				StateAttributes.write(root, state)
			else
				moveWorldDir = moveInputToWorld(state.MoveIntent, state.AimDir)
			end

			driveActuators(root, state, moveWorldDir)
		end

		if isServer and serverPostStepHook then
			serverPostStepHook(dt)
		end
	end, Enum.StepFrequency.Hz60, 2000)
end

return PlayerSimulation
