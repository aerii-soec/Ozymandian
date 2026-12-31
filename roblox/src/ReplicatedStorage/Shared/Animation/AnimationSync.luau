--!strict
--[[
	AnimationSync.luau
	Rollback-safe animation synchronization for Ozymandian M0 (T-05).
	Rules from Combat.md & Roblox Architecture.md:
	  1. NEVER retain AnimationTrack references across simulation frames.
	     Always query live tracks via Animator:GetTrackByAnimationId() / GetPlayingAnimationTracks().
	  2. Animation markers NEVER authorize damage or combat outcomes.
	  3. Server interruption (OzAnimVer / Stagger / Downed / Dead) immediately stops/reselects animations.
	  4. Includes procedural R15 Motor6D pose rendering in RenderStepped so T-05 is visually testable
	     even with placeholder empty AnimationIds (no fabricated external asset IDs).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CombatConfig = require(script.Parent.Parent.Config.CombatConfig)

local AnimationSync = {}

local initialized = false
local animInstances: { [string]: Animation } = {}
local lastAnimVerByChar: { [Model]: number } = {}
local lastStateByChar: { [Model]: string } = {}
local baseC0ByJoint: { [Motor6D]: CFrame } = {}

local function getOrCreateAnimationInstance(key: string, animId: string): Animation?
	if animId == "" then
		return nil
	end
	local existing = animInstances[key]
	if existing then
		return existing
	end
	local anim = Instance.new("Animation")
	anim.Name = "OzAnim_" .. key
	anim.AnimationId = animId
	animInstances[key] = anim
	return anim
end

local function resolveAnimKey(state: string, atkKind: string, isMoving: boolean): string
	if state == "AtkStart" or state == "AtkActive" or state == "AtkRec" then
		if atkKind == "Light2" then
			return "AttackLight2"
		elseif atkKind == "Light3" then
			return "AttackLight3"
		elseif atkKind == "Heavy" then
			return "AttackHeavy"
		elseif atkKind == "Rebuke" then
			return "AttackRebuke"
		end
		return "AttackLight1"
	elseif state == "Block" then
		return "Block"
	elseif state == "BlockStun" then
		return "BlockStun"
	elseif state == "Dodge" then
		return "Dodge"
	elseif state == "Stagger" then
		return "Stagger"
	elseif state == "Drink" then
		return "Drink"
	elseif state == "Downed" then
		return "Downed"
	elseif state == "Dead" then
		return "Dead"
	elseif isMoving then
		return "Move"
	end
	return "Idle"
end

-- Runs inside BindToSimulation on both client and server (never caches AnimationTrack across frames!)
local function syncAnimatorTracks(character: Model, root: BasePart)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end

	local state = (root:GetAttribute("OzState") :: string) or "Free"
	local atkKind = (root:GetAttribute("OzAtkKind") :: string) or ""
	local moveIntent = (root:GetAttribute("OzMoveIntent") :: Vector2) or Vector2.zero
	local animKey = resolveAnimKey(state, atkKind, moveIntent.Magnitude > 0.1)
	local animId = CombatConfig.PlaceholderAnimationIds[animKey] or ""

	if animId == "" then
		-- Placeholder mode (procedural R15 pose rendering handles visuals without fabricated asset IDs);
		-- still stop any stray tracks cleanly on Stagger/Downed/Dead.
		if state == "Stagger" or state == "Downed" or state == "Dead" then
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0.05)
			end
		end
		return
	end

	local animObj = getOrCreateAnimationInstance(animKey, animId)
	if not animObj then
		return
	end

	-- Query live tracks without storing track references
	local activeTrack = animator:GetTrackByAnimationId(animObj.AnimationId)
	for _, track in animator:GetPlayingAnimationTracks() do
		if track ~= activeTrack then
			track:Stop(0.08)
		end
	end

	if not activeTrack then
		activeTrack = animator:LoadAnimation(animObj)
	end
	if activeTrack and not activeTrack.IsPlaying then
		activeTrack.Priority = if state == "Free" then Enum.AnimationPriority.Core else Enum.AnimationPriority.Action
		activeTrack.Looped = (state == "Free" or state == "Block" or state == "Downed")
		activeTrack:Play(0.06)
	end
end

-- Procedural placeholder pose updater (RenderStepped only; purely visual, reads synchronized attributes)
local function applyProceduralPose(character: Model, root: BasePart)
	local state = (root:GetAttribute("OzState") :: string) or "Free"
	local atkKind = (root:GetAttribute("OzAtkKind") :: string) or ""
	local timer = (root:GetAttribute("OzStateTimer") :: number) or 0
	local dur = math.max(0.05, (root:GetAttribute("OzStateDur") :: number) or 0.25)
	local animVer = (root:GetAttribute("OzAnimVer") :: number) or 1
	local moveIntent = (root:GetAttribute("OzMoveIntent") :: Vector2) or Vector2.zero

	-- Detect authoritative interruption / correction recovery
	local prevVer = lastAnimVerByChar[character]
	local prevState = lastStateByChar[character]
	if prevVer ~= animVer or prevState ~= state then
		lastAnimVerByChar[character] = animVer
		lastStateByChar[character] = state
		-- Force crisp pose reset on interruption/correction
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator and (state == "Stagger" or state == "Downed" or state == "Dead") then
			for _, track in animator:GetPlayingAnimationTracks() do
				track:Stop(0.04)
			end
		end
	end

	local rightShoulder = character:FindFirstChild("RightShoulder", true)
	local leftShoulder = character:FindFirstChild("LeftShoulder", true)
	local waist = character:FindFirstChild("Waist", true)

	local function poseJoint(jointInst: Instance?, offset: CFrame)
		if jointInst and jointInst:IsA("Motor6D") then
			if not baseC0ByJoint[jointInst] then
				baseC0ByJoint[jointInst] = jointInst.C0
			end
			jointInst.C0 = baseC0ByJoint[jointInst] * offset
		end
	end

	local frac = math.clamp(timer / dur, 0, 1)
	local rOffset = CFrame.identity
	local lOffset = CFrame.identity
	local wOffset = CFrame.identity

	if state == "AtkStart" then
		local wind = frac
		if atkKind == "Heavy" or atkKind == "Rebuke" then
			rOffset = CFrame.Angles(math.rad(125 * wind), math.rad(-25 * wind), math.rad(15))
			wOffset = CFrame.Angles(0, math.rad(-35 * wind), 0)
		elseif atkKind == "Light2" then
			rOffset = CFrame.Angles(math.rad(60 * wind), math.rad(55 * wind), 0)
			wOffset = CFrame.Angles(0, math.rad(30 * wind), 0)
		else
			rOffset = CFrame.Angles(math.rad(95 * wind), math.rad(-30 * wind), 0)
			wOffset = CFrame.Angles(0, math.rad(-25 * wind), 0)
		end
	elseif state == "AtkActive" then
		local swing = frac
		if atkKind == "Heavy" or atkKind == "Rebuke" then
			rOffset = CFrame.Angles(math.rad(125 - 165 * swing), math.rad(-25 + 65 * swing), 0)
			wOffset = CFrame.Angles(math.rad(-15 * swing), math.rad(-35 + 80 * swing), 0)
		elseif atkKind == "Light2" then
			rOffset = CFrame.Angles(math.rad(60 - 70 * swing), math.rad(55 - 115 * swing), 0)
			wOffset = CFrame.Angles(0, math.rad(30 - 65 * swing), 0)
		else
			rOffset = CFrame.Angles(math.rad(95 - 125 * swing), math.rad(-30 + 80 * swing), 0)
			wOffset = CFrame.Angles(0, math.rad(-25 + 65 * swing), 0)
		end
	elseif state == "AtkRec" then
		local rec = 1 - frac
		rOffset = CFrame.Angles(math.rad(-25 * rec), math.rad(40 * rec), 0)
		wOffset = CFrame.Angles(0, math.rad(25 * rec), 0)
	elseif state == "Block" or state == "BlockStun" then
		local kick = if state == "BlockStun" then math.sin(frac * math.pi) * 20 else 0
		lOffset = CFrame.Angles(math.rad(65 - kick), math.rad(40), math.rad(-20))
		rOffset = CFrame.Angles(math.rad(35), math.rad(-15), 0)
		wOffset = CFrame.Angles(math.rad(-8), math.rad(-15), 0)
	elseif state == "Dodge" then
		wOffset = CFrame.Angles(math.rad(-32 * math.sin(frac * math.pi)), 0, 0)
		rOffset = CFrame.Angles(math.rad(-35), 0, 0)
		lOffset = CFrame.Angles(math.rad(-35), 0, 0)
	elseif state == "Stagger" then
		local recoil = math.sin(frac * math.pi)
		wOffset = CFrame.Angles(math.rad(28 * recoil), 0, math.rad(12 * recoil))
		rOffset = CFrame.Angles(math.rad(45 * recoil), 0, math.rad(35 * recoil))
		lOffset = CFrame.Angles(math.rad(45 * recoil), 0, math.rad(-35 * recoil))
	elseif state == "Drink" then
		lOffset = CFrame.Angles(math.rad(105), math.rad(25), 0)
	elseif state == "Downed" then
		wOffset = CFrame.Angles(math.rad(-55), 0, 0)
		rOffset = CFrame.Angles(math.rad(40), 0, 0)
		lOffset = CFrame.Angles(math.rad(40), 0, 0)
	elseif state == "Dead" then
		wOffset = CFrame.Angles(math.rad(-85), 0, 0)
	elseif moveIntent.Magnitude > 0.1 then
		local stride = math.sin(os.clock() * 10) * 22
		rOffset = CFrame.Angles(math.rad(stride), 0, 0)
		lOffset = CFrame.Angles(math.rad(-stride), 0, 0)
	end

	poseJoint(rightShoulder, rOffset)
	poseJoint(leftShoulder, lOffset)
	poseJoint(waist, wOffset)
end

function AnimationSync.Initialize()
	if initialized then
		return
	end
	initialized = true

	-- Simulation-bound Animator synchronization (runs on both Client and Server at Hz60)
	RunService:BindToSimulation(function(_dt: number)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			if character then
				local root = character:FindFirstChild("HumanoidRootPart")
				if root and root:IsA("BasePart") then
					syncAnimatorTracks(character, root)
				end
			end
		end
	end, Enum.StepFrequency.Hz60, 2200)

	-- Render-only procedural placeholder pose recovery (Client only)
	if RunService:IsClient() then
		RunService.RenderStepped:Connect(function(_dt: number)
			for _, player in Players:GetPlayers() do
				local character = player.Character
				if character then
					local root = character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						applyProceduralPose(character, root)
					end
				end
			end
		end)
	end
end

return AnimationSync
