--!strict
--[[
	LockOnController.luau
	Client-side Lock-On selection, target switching, streaming-aware invalidation,
	shoulder camera with wall collision pull-in, and camera-to-simulation aim transport (T-04).
	Selection remains strictly local; server independently validates aim & hit geometry.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local InputFactory = require(ReplicatedStorage.Shared.Input.InputFactory)

local LockOnController = {}

local lockedEnemy: Model? = nil
local pausedTargetName: string? = nil -- Streaming-aware: remember name if streamed out while alive
local noLosElapsed: number = 0
local lastSwitchTime: number = 0
local deathWaitElapsed: number = -1
local useRemoteFallbackAim: boolean = false

local camYaw: number = 0
local camPitch: number = math.rad(-14)
local proxyPos: Vector3? = nil
local lastFiredAim: Vector3 = Vector3.zero
local sinceAimFire: number = 0
local aimRemoteSeq: number = 0

local markerBillboard: BillboardGui? = nil
local prevLockActionDown: boolean = false
local rightMouseDragging: boolean = false
local rightStickLastFlick: number = 0

function LockOnController.setUseRemoteFallbackAim(enabled: boolean)
	useRemoteFallbackAim = enabled
end

function LockOnController.isUsingRemoteFallbackAim(): boolean
	return useRemoteFallbackAim
end

function LockOnController.getLockedEnemy(): Model?
	return lockedEnemy
end

local function getAimPosition(enemy: Model): Vector3?
	if not enemy.Parent then
		return nil
	end
	local root = enemy.PrimaryPart or enemy:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	if enemy:GetAttribute("IsBossFixture") == true then
		local chest = root:FindFirstChild("BossAimChest")
		if chest and chest:IsA("Attachment") then
			return chest.WorldPosition
		end
	end
	local lockPt = root:FindFirstChild("LockOnPoint")
	if lockPt and lockPt:IsA("Attachment") then
		return lockPt.WorldPosition
	end
	return root.Position + Vector3.new(0, 1.0, 0)
end

local function hasLineOfSight(cameraPos: Vector3, targetPos: Vector3, localChar: Model?, targetModel: Model): boolean
	local delta = targetPos - cameraPos
	if delta.Magnitude < 0.5 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { targetModel }
	if localChar then
		table.insert(ignore, localChar)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local res = workspace:Raycast(cameraPos, delta, params)
	return res == nil
end

local function gatherEligibleCandidates(
	camera: Camera,
	playerRoot: BasePart,
	localChar: Model,
	maxRange: number,
	maxHalfAngleDeg: number
): { { Model: Model, AimPos: Vector3, ScreenPos: Vector3, Score: number, AngleDeg: number } }
	local out = {}
	local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
	if not enemiesFolder then
		return out
	end

	local camCF = camera.CFrame
	local camPos = camCF.Position
	local camLook = camCF.LookVector

	for _, child in enemiesFolder:GetChildren() do
		if not child:IsA("Model") or child:GetAttribute("IsEnemy") ~= true then
			continue
		end
		if child:GetAttribute("Dead") == true then
			continue
		end
		local aimPos = getAimPosition(child)
		if not aimPos then
			continue
		end
		local dist = (aimPos - playerRoot.Position).Magnitude
		if dist > maxRange then
			continue
		end
		local toTarget = (aimPos - camPos)
		if toTarget.Magnitude < 1e-3 then
			continue
		end
		local angleDeg = math.deg(math.acos(math.clamp(camLook:Dot(toTarget.Unit), -1, 1)))
		if angleDeg > maxHalfAngleDeg then
			continue
		end
		if not hasLineOfSight(camPos, aimPos, localChar, child) then
			continue
		end

		local isBossBonus = if child:GetAttribute("IsBossFixture") == true then CombatConfig.LockOn.BossScoreBonus else 0
		local score = CombatConfig.LockOn.AngleWeight * (angleDeg / CombatConfig.LockOn.AcquireHalfAngleDeg)
			+ CombatConfig.LockOn.DistanceWeight * (dist / CombatConfig.LockOn.AcquireRangeStuds)
			- isBossBonus

		local screenPt = camera:WorldToViewportPoint(aimPos)
		table.insert(out, {
			Model = child,
			AimPos = aimPos,
			ScreenPos = screenPt,
			Score = score,
			AngleDeg = angleDeg,
		})
	end

	table.sort(out, function(a, b)
		return a.Score < b.Score
	end)
	return out
end

local function updateMarkerVisual()
	if not markerBillboard then
		local bb = Instance.new("BillboardGui")
		bb.Name = "OzLockOnMarker"
		bb.Size = UDim2.fromOffset(34, 34)
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0

		local outer = Instance.new("Frame")
		outer.Name = "Diamond"
		outer.Size = UDim2.fromScale(0.7, 0.7)
		outer.Position = UDim2.fromScale(0.15, 0.15)
		outer.Rotation = 45
		outer.BackgroundColor3 = Color3.fromRGB(255, 232, 145)
		outer.BackgroundTransparency = 0.25
		outer.Parent = bb

		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(25, 20, 15)
		stroke.Thickness = 2.5
		stroke.Parent = outer

		markerBillboard = bb
	end

	local bb = markerBillboard :: BillboardGui
	if lockedEnemy and lockedEnemy.Parent then
		local root = lockedEnemy.PrimaryPart or lockedEnemy:FindFirstChild("HumanoidRootPart")
		local att = root and (root:FindFirstChild("BossAimChest") or root:FindFirstChild("LockOnPoint"))
		bb.Adornee = if att then att else root
		bb.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		bb.Enabled = true
	else
		bb.Enabled = false
		bb.Adornee = nil
	end
end

function LockOnController.toggleLock()
	local player = Players.LocalPlayer
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if not (char and root and root:IsA("BasePart") and camera) then
		return
	end

	if lockedEnemy then
		lockedEnemy = nil
		pausedTargetName = nil
		deathWaitElapsed = -1
		noLosElapsed = 0
		updateMarkerVisual()
		return
	end

	local candidates = gatherEligibleCandidates(
		camera,
		root,
		char,
		CombatConfig.LockOn.AcquireRangeStuds,
		CombatConfig.LockOn.AcquireHalfAngleDeg
	)
	if #candidates > 0 then
		lockedEnemy = candidates[1].Model
		pausedTargetName = nil
		deathWaitElapsed = -1
		noLosElapsed = 0
		updateMarkerVisual()
	else
		-- Recenter camera behind character facing (Lock-on.md)
		local facing = (root:GetAttribute("OzFacing") :: Vector3) or root.CFrame.LookVector
		camYaw = math.atan2(-facing.X, -facing.Z)
		camPitch = math.rad(-14)
	end
end

function LockOnController.switchTarget(screenDirectionX: number)
	if not lockedEnemy then
		return
	end
	local now = os.clock()
	if now - lastSwitchTime < CombatConfig.LockOn.SwitchCooldownSec then
		return
	end
	local player = Players.LocalPlayer
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if not (char and root and root:IsA("BasePart") and camera) then
		return
	end

	local curAim = getAimPosition(lockedEnemy)
	if not curAim then
		return
	end
	local curScreen = camera:WorldToViewportPoint(curAim)
	local candidates = gatherEligibleCandidates(
		camera,
		root,
		char,
		CombatConfig.LockOn.AcquireRangeStuds,
		85
	)

	local bestCandidate: Model? = nil
	local bestDelta = math.huge
	for _, c in candidates do
		if c.Model ~= lockedEnemy then
			local dx = c.ScreenPos.X - curScreen.X
			if (screenDirectionX > 0 and dx > 12) or (screenDirectionX < 0 and dx < -12) then
				if math.abs(dx) < bestDelta then
					bestDelta = math.abs(dx)
					bestCandidate = c.Model
				end
			end
		end
	end

	if bestCandidate then
		lockedEnemy = bestCandidate
		lastSwitchTime = now
		noLosElapsed = 0
		updateMarkerVisual()
	end
end

function LockOnController.applyTouchCameraDrag(deltaPixels: Vector2)
	if lockedEnemy then
		if math.abs(deltaPixels.X) > 22 then
			LockOnController.switchTarget(deltaPixels.X)
		end
	else
		camYaw -= deltaPixels.X * 0.0055
		camPitch = math.clamp(
			camPitch - deltaPixels.Y * 0.0045,
			math.rad(CombatConfig.LockOn.CameraMinPitchDeg),
			math.rad(CombatConfig.LockOn.CameraMaxPitchDeg)
		)
	end
end

function LockOnController.Initialize()
	local player = Players.LocalPlayer
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local aimRemote = remotes:WaitForChild("AimInputRemote") :: RemoteEvent

	-- Mouse / Gamepad free-camera rotation & flick-to-switch
	UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement and rightMouseDragging then
			if lockedEnemy then
				if math.abs(input.Delta.X) > 20 then
					LockOnController.switchTarget(input.Delta.X)
				end
			else
				camYaw -= input.Delta.X * 0.0045
				camPitch = math.clamp(
					camPitch - input.Delta.Y * 0.0038,
					math.rad(CombatConfig.LockOn.CameraMinPitchDeg),
					math.rad(CombatConfig.LockOn.CameraMaxPitchDeg)
				)
			end
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			if lockedEnemy and math.abs(input.Position.X) > 0.72 and os.clock() - rightStickLastFlick > 0.25 then
				rightStickLastFlick = os.clock()
				LockOnController.switchTarget(input.Position.X)
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton3 or input.KeyCode == Enum.KeyCode.LeftAlt then
			rightMouseDragging = true
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton3 or input.KeyCode == Enum.KeyCode.LeftAlt then
			rightMouseDragging = false
		end
	end)

	RunService:BindToRenderStep("OzymandianCameraAndLockOn", Enum.RenderPriority.Camera.Value, function(dt: number)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable

		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not (char and root and root:IsA("BasePart")) then
			return
		end

		-- Poll LockOn InputAction edge
		local ctx = player:FindFirstChild(InputFactory.CONTEXT_NAME) :: InputContext?
		local lockAction = ctx and ctx:FindFirstChild("LockOn")
		local lockDown = if lockAction and lockAction:IsA("InputAction") then (lockAction:GetState() == true) else false
		if lockDown and not prevLockActionDown then
			LockOnController.toggleLock()
		end
		prevLockActionDown = lockDown

		-- Also allow gentle unlocked mouse steer when cursor is locked or free-orbit keys
		local ozState = root:GetAttribute("OzState")
		if ozState == "Downed" or ozState == "Dead" then
			if lockedEnemy then
				lockedEnemy = nil
				pausedTargetName = nil
				updateMarkerVisual()
			end
		end

		-- Gamepad right stick continuous free-camera orbit
		if not lockedEnemy then
			for _, gpState in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if gpState.KeyCode == Enum.KeyCode.Thumbstick2 and gpState.Position.Magnitude > 0.18 then
					camYaw -= gpState.Position.X * 2.4 * dt
					camPitch = math.clamp(
						camPitch + gpState.Position.Y * 1.8 * dt,
						math.rad(CombatConfig.LockOn.CameraMinPitchDeg),
						math.rad(CombatConfig.LockOn.CameraMaxPitchDeg)
					)
				end
			end
		end

		-- Streaming-aware reacquisition if locked target streamed back in
		if not lockedEnemy and pausedTargetName then
			local enemiesFolder = workspace:FindFirstChild("M0_Enemies")
			local reappeared = enemiesFolder and enemiesFolder:FindFirstChild(pausedTargetName)
			if reappeared and reappeared:IsA("Model") and reappeared:GetAttribute("Dead") ~= true then
				lockedEnemy = reappeared
				pausedTargetName = nil
				noLosElapsed = 0
				updateMarkerVisual()
			end
		end

		-- Validate current locked target
		if lockedEnemy then
			if not lockedEnemy.Parent then
				-- Streamed out locally (not necessarily dead on server!)
				pausedTargetName = lockedEnemy.Name
				lockedEnemy = nil
				updateMarkerVisual()
			elseif lockedEnemy:GetAttribute("Dead") == true then
				if deathWaitElapsed < 0 then
					deathWaitElapsed = 0
				else
					deathWaitElapsed += dt
					if deathWaitElapsed >= CombatConfig.LockOn.DeathRetargetDelaySec then
						local nextCands = gatherEligibleCandidates(
							camera,
							root,
							char,
							CombatConfig.LockOn.DeathRetargetRangeStuds,
							CombatConfig.LockOn.DeathRetargetHalfAngleDeg
						)
						lockedEnemy = if #nextCands > 0 then nextCands[1].Model else nil
						deathWaitElapsed = -1
						noLosElapsed = 0
						updateMarkerVisual()
					end
				end
			else
				local aimPos = getAimPosition(lockedEnemy)
				if not aimPos or (aimPos - root.Position).Magnitude > CombatConfig.LockOn.BreakRangeStuds then
					lockedEnemy = nil
					pausedTargetName = nil
					noLosElapsed = 0
					updateMarkerVisual()
				else
					if hasLineOfSight(camera.CFrame.Position, aimPos, char, lockedEnemy) then
						noLosElapsed = 0
					else
						noLosElapsed += dt
						if noLosElapsed >= CombatConfig.LockOn.BreakLOSGraceSec then
							lockedEnemy = nil
							pausedTargetName = nil
							noLosElapsed = 0
							updateMarkerVisual()
						end
					end
				end
			end
		end

		-- Smooth camera follow proxy
		if not proxyPos then
			proxyPos = root.Position
		else
			local alpha = 1 - math.exp(-dt / math.max(0.01, CombatConfig.LockOn.CameraProxySmoothTime))
			proxyPos = (proxyPos :: Vector3):Lerp(root.Position, alpha)
		end
		local focusBase = (proxyPos :: Vector3) + Vector3.new(0, 2.2, 0)

		-- Compute target camera orientation
		local offset = CombatConfig.LockOn.CameraShoulderOffset
		if lockedEnemy and lockedEnemy.Parent then
			local tPos = getAimPosition(lockedEnemy)
			if tPos then
				local toTarget = tPos - focusBase
				local desiredYaw = math.atan2(-toTarget.X, -toTarget.Z)
				local horiz = math.max(0.1, Vector3.new(toTarget.X, 0, toTarget.Z).Magnitude)
				local desiredPitch = math.clamp(
					math.atan2(toTarget.Y, horiz) - math.rad(12),
					math.rad(CombatConfig.LockOn.CameraMinPitchDeg),
					math.rad(CombatConfig.LockOn.CameraMaxPitchDeg)
				)
				-- Smooth turn (never snaps faster than 0.2s envelope)
				local turnAlpha = math.clamp(dt / math.max(0.05, CombatConfig.LockOn.CameraMaxTurnTimeSec * 0.4), 0, 1)
				local yawDiff = math.atan2(math.sin(desiredYaw - camYaw), math.cos(desiredYaw - camYaw))
				camYaw += yawDiff * turnAlpha
				camPitch += (desiredPitch - camPitch) * turnAlpha

				-- Grow camera distance slightly for tall boss targets
				if lockedEnemy:GetAttribute("IsBossFixture") == true then
					offset = Vector3.new(offset.X, offset.Y + 1.5, offset.Z + 5.0)
				end
			end
		end

		local rotCF = CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
		local desiredCamPos = focusBase + rotCF:VectorToWorldSpace(offset)

		-- Camera wall pull-in collision check
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.FilterDescendantsInstances = { char }
		rayParams.IgnoreWater = true
		local camDelta = desiredCamPos - focusBase
		local hit = workspace:Raycast(focusBase, camDelta, rayParams)
		if hit then
			desiredCamPos = hit.Position - camDelta.Unit * 0.65
		end

		local lookTarget = if lockedEnemy and lockedEnemy.Parent
			then (getAimPosition(lockedEnemy) or (focusBase + rotCF.LookVector * 20))
			else (focusBase + rotCF.LookVector * 20)
		camera.CFrame = CFrame.lookAt(desiredCamPos, lookTarget)

		-- Camera-to-simulation aim conversion (Viewport center -> world ray direction)
		local vpSize = camera.ViewportSize
		local centerRay = camera:ViewportPointToRay(vpSize.X * 0.5, vpSize.Y * 0.5)
		local aimDir = centerRay.Direction.Unit

		sinceAimFire += dt
		if (aimDir - lastFiredAim).Magnitude > 0.015 or sinceAimFire >= 0.35 then
			lastFiredAim = aimDir
			sinceAimFire = 0

			-- Primary Server Authority path: InputAction Direction3D Scriptable binding
			local camAimAction = ctx and ctx:FindFirstChild("CameraAim")
			local binding = camAimAction and camAimAction:FindFirstChild("AimScriptable")
			if binding and binding:IsA("InputBinding") then
				binding:Fire(aimDir)
			end

			-- Optional explicitly rate-limited fallback transport for U3 comparison
			if useRemoteFallbackAim then
				aimRemoteSeq += 1
				aimRemote:FireServer({ Dir = aimDir, Seq = aimRemoteSeq })
			end
		end

		updateMarkerVisual()
	end)
end

return LockOnController
