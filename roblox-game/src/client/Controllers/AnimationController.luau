--!strict
-- Roblox core tool animations for the local character, plus the procedural pose layer on every rig.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local Assets = require(Shared.Config.AssetIds)
local Animator = require(Shared.Assets.ProceduralAnimator)
local Janitor = require(Shared.Util.Janitor)
local CharacterController = require(script.Parent.CharacterController)
local BossAnimator = require(script.Parent.BossAnimator)
local VFX = require(script.Parent.VFXSoundController)

local player = Players.LocalPlayer
local janitor = Janitor.new()

local tracks: { [string]: AnimationTrack } = {}
local rigs: { [Model]: Animator.Rig } = {}
local bosses: { [Model]: BossAnimator.Rig } = {}
local remote: { [Model]: { seq: number, at: number } } = {}

local AnimationController = {}

local VIEW_STATE: { [string]: string } = {
	LightAttacking = "Attack", HeavyAttacking = "Attack", Riposting = "Attack",
	Parrying = "Block", Blocking = "Block", Staggered = "Stagger", Drinking = "Drink",
}

-- The procedural pose names for states that depend on the action as well.
local function viewState(state: string, action: string?): string
	if state == "Dodging" then
		return if action == "Slide" then "Slide" elseif action == "Stumble" then "Free" else "Dodge"
	elseif state == "Blocking" and action == "Stun" then
		return "BlockStun"
	end
	return VIEW_STATE[state] or "Free"
end

local function loadTracks(character: Model)
	table.clear(tracks)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local animator = humanoid:WaitForChild("Animator", 10)
	if not animator or not animator:IsA("Animator") then
		return
	end
	local ids: any = if humanoid.RigType == Enum.HumanoidRigType.R15 then Assets.Animations.R15 else Assets.Animations.R6
	for name, id in ids do
		if id == "" then
			continue
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if ok then
			tracks[name] = track
		end
	end
	local hold = tracks.Hold
	if hold then
		hold.Priority = Enum.AnimationPriority.Movement
		hold.Looped = true
		hold:Play()
	end
end

-- Tracks played on your own character replicate to everyone automatically.
local function playAttack(action: string?, duration: number)
	for name, track in tracks do
		if name ~= "Hold" then
			track:Stop(0.1)
		end
	end
	if not action then
		return
	end
	local track = tracks[if Config.Attacks[action].heavy then "Lunge" else "Slash"]
	if track then
		track.Priority = Enum.AnimationPriority.Action
		local speed = if track.Length > 0 and duration > 0 then track.Length / duration else 1
		track:Play(0.05, 1, speed)
	end
end

local function hitStop(duration: number)
	local paused: { [AnimationTrack]: number } = {}
	for _, track in tracks do
		if track.IsPlaying then
			paused[track] = track.Speed
			track:AdjustSpeed(0)
		end
	end
	task.delay(duration, function()
		for track, speed in paused do
			track:AdjustSpeed(speed)
		end
	end)
end

local function viewFor(model: Model, humanoid: Humanoid, now: number): Animator.View
	local l = CharacterController.get()
	if l and model == l.character then
		local m = l.machine
		local state = if m.charging then "Charge" else viewState(m.state, m.action)
		return {
			state = state, action = m.action, t = now - m.enteredAt, startup = m.startup,
			dodgeDir = l.heading, strafe = not humanoid.AutoRotate, speed = m.speed,
		}
	end
	local seq = model:GetAttribute("OZ_Seq")
	local sequence = if type(seq) == "number" then seq else 0
	local info: any = remote[model]
	if not info or info.seq ~= sequence then
		info = { seq = sequence, at = now }
		remote[model] = info
	end
	local raw = model:GetAttribute("OZ_State")
	local action = model:GetAttribute("OZ_Action")
	local startup = model:GetAttribute("OZ_Startup")
	local dir = model:GetAttribute("OZ_Dir")
	local speed = model:GetAttribute("OZ_Speed")
	local state = if model:GetAttribute("OZ_Charging") == true then "Charge"
		else viewState(if type(raw) == "string" then raw else "Idle", if type(action) == "string" then action else nil)
	return {
		state = state, action = if type(action) == "string" then action else nil, t = now - info.at,
		startup = if type(startup) == "number" then startup else 0,
		dodgeDir = if typeof(dir) == "Vector3" then dir else Vector3.zero, strafe = true,
		speed = if type(speed) == "number" then speed else 1,
	}
end

local function preSimulation(dt: number)
	local now = os.clock()
	local l = CharacterController.get()
	for _, model in CollectionService:GetTagged("OZ_Combatant") do
		if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
			continue
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			continue
		end
		local weapon = model:FindFirstChild("OzWeapon")
		local rig = rigs[model]
		if not rig then
			if not weapon then
				continue
			end
			local created = Animator.new(model)
			if not created then
				continue
			end
			rig = created
			rigs[model] = created
		end
		local view = viewFor(model, humanoid, now)
		local frozen = l ~= nil and model == l.character and now < l.frozenUntil
		Animator.update(rig, if frozen then 0 else dt, view)

		local attack = view.action and Config.Attacks[view.action]
		VFX.trail(weapon, view.state == "Attack" and attack ~= nil
			and view.t >= view.startup - 0.03 and view.t <= view.startup + attack.active / (view.speed or 1) + 0.03)
	end
	for model in rigs do
		if not model:IsDescendantOf(workspace) then
			rigs[model] = nil
			remote[model] = nil
		end
	end

	for _, model in CollectionService:GetTagged("OZ_Boss") do
		if not model:IsA("Model") then
			continue
		end
		local rig = bosses[model] or BossAnimator.new(model)
		if rig then
			bosses[model] = rig
			BossAnimator.update(rig, dt)
		end
	end
	for model in bosses do
		if not model:IsDescendantOf(workspace) then
			bosses[model] = nil
		end
	end
end

function AnimationController.Init()
	CharacterController.onAttack(playAttack)
	CharacterController.onHitStop(hitStop)
end

function AnimationController.Start()
	janitor:Add(RunService.PreSimulation:Connect(preSimulation))
	janitor:Add(player.CharacterAdded:Connect(loadTracks))
	if player.Character then
		task.spawn(loadTracks, player.Character)
	end
end

function AnimationController.Destroy()
	janitor:Cleanup()
end

return AnimationController
