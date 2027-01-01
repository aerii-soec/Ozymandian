--!strict
-- Local prediction: runs the shared state machine, drives movement and reconciles with the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local SM = require(Shared.Combat.CharacterStateMachine)
local Hitbox = require(Shared.Combat.HitboxService)
local Bridge = require(Shared.Network.NetworkBridge)
local Maid = require(Shared.Util.Maid)
local LockState = require(script.Parent.LockState)
local SoundController = require(script.Parent.SoundController)
local CameraController = require(script.Parent.CameraController)
local HudController = require(script.Parent.HudController)
local VFX = require(script.Parent.CombatVFXController)

local player = Players.LocalPlayer
local maid = Maid.new()
local characterMaid = Maid.new()

export type Local = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	machine: SM.Machine,
	dash: LinearVelocity,
	trace: Hitbox.Trace?,
	sentSeq: number,
	seenSwing: number,
	seenSeq: number,
	serverState: string,
	frozenUntil: number,
}

local current: Local? = nil
local sequence = 0
local attackListener: ((action: string?, duration: number) -> ())? = nil
local pauseListener: ((duration: number) -> ())? = nil

local CharacterController = {}

function CharacterController.get(): Local?
	return current
end

-- AnimationController registers here so this module does not depend on it.
function CharacterController.onAttack(listener: (action: string?, duration: number) -> ())
	attackListener = listener
end

function CharacterController.onHitStop(listener: (duration: number) -> ())
	pauseListener = listener
end

local function moveDirection(l: Local): Vector3
	local d = l.humanoid.MoveDirection
	return Vector3.new(d.X, 0, d.Z)
end

function CharacterController.send(intent: SM.Intent)
	local l = current
	if not l or l.humanoid.Health <= 0 then
		return
	end
	local dir = moveDirection(l)
	dir = if dir.Magnitude > 0.1 then dir.Unit else -l.root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if intent == "Slide" and (l.humanoid.FloorMaterial == Enum.Material.Air or moveDirection(l).Magnitude < 0.5) then
		return
	end
	SM.send(l.machine, intent, dir, os.clock())
	sequence += 1
	l.sentSeq = sequence
	Bridge.sendAction(intent, dir, sequence)
end

local function hitStop(l: Local, duration: number)
	local now = os.clock()
	if now < l.frozenUntil then
		return
	end
	l.frozenUntil = now + duration
	l.machine.enteredAt += duration
	CameraController.punch(-3)
	if pauseListener then
		pauseListener(duration)
	end
end

local function onState(p: Bridge.StatePayload)
	local l = current
	if not l then
		return
	end
	local m = l.machine
	local now = os.clock()
	local entered = p.state ~= l.serverState
	l.serverState = p.state

	-- Server authority wins for interruptions.
	if p.state == "Dead" then
		if m.state ~= "Dead" then
			SM.kill(m, now)
		end
	elseif p.state == "Staggered" then
		if entered and m.state ~= "Staggered" then
			SM.stagger(m, now, p.duration)
		end
	elseif p.state == "BlockStun" then
		if entered and m.state ~= "BlockStun" then
			SM.enter(m, "BlockStun", now, p.duration)
		end
	elseif p.rejected and p.ack >= l.sentSeq and not SM.isLocomotion(m.state) and m.state ~= "Block" and m.state ~= "Staggered" then
		m.buffer = nil
		SM.enter(m, "Idle", now)
	end

	if p.rebuke > 0 then
		m.rebukeUntil = math.max(m.rebukeUntil, now + p.rebuke)
	end
	-- Only accept stamina once the server has seen our latest input, otherwise the bar jitters.
	if p.ack >= l.sentSeq then
		m.stamina = p.stamina
	end
	m.poise = p.poise
end

local function preSimulation(dt: number)
	local l = current
	if not l then
		return
	end
	local m, h, r = l.machine, l.humanoid, l.root
	local now = os.clock()
	if h.Health <= 0 and m.state ~= "Dead" then
		SM.kill(m, now)
	end
	SM.step(m, now, dt, moveDirection(l).Magnitude > 0.1)

	-- One-shot feedback on transitions.
	if m.swingId ~= l.seenSwing then
		l.seenSwing = m.swingId
		local attack = m.action and Config.Attacks[m.action]
		if attack then
			SoundController.play(if attack.heavy then "HeavySwing" else "Swing", r.Position)
			if l.trace then
				Hitbox.resetTrace(l.trace)
			end
			if attackListener then
				attackListener(m.action, m.duration)
			end
		end
	end
	if m.seq ~= l.seenSeq then
		l.seenSeq = m.seq
		if m.state == "DodgeRoll" or m.state == "Slide" then
			SoundController.play("Dodge", r.Position)
			VFX.dashWind(r, m.dir)
		end
		if m.state == "DodgeRoll" or m.state == "Staggered" or m.state == "Dead" then
			if attackListener then
				attackListener(nil, 0)
			end
		end
		if m.state == "Dead" then
			HudController.banner("YOU DIED", Color3.fromRGB(170, 40, 30), 3.5)
		end
	end

	local t = now - m.enteredAt
	local speed = 0
	local dir: Vector3 = m.dir or Vector3.zero
	if m.state == "DodgeRoll" and t < Config.Dodge.travel then
		-- linear ease-out whose integral equals Config.Dodge.distance
		speed = 2 * Config.Dodge.distance / Config.Dodge.travel * (1 - math.max(0, t) / Config.Dodge.travel)
	elseif m.state == "Slide" then
		speed = Config.Slide.startSpeed + (Config.Slide.endSpeed - Config.Slide.startSpeed) * t / Config.Slide.duration
	end
	l.dash.Enabled = speed > 0
	l.dash.PlaneVelocity = Vector2.new(dir.X, dir.Z) * speed

	local move = Config.Move
	local state = m.state
	if state == "LightAttackCombo" then
		h.WalkSpeed = move.attack
	elseif state == "HeavyAttack" then
		h.WalkSpeed = move.charge
	elseif state == "Parry" or state == "Block" or state == "BlockStun" then
		h.WalkSpeed = move.block
	elseif state == "Staggered" or state == "Dead" then
		h.WalkSpeed = move.stagger
	elseif m.sprintHeld and m.stamina > 0 then
		h.WalkSpeed = move.sprint
	else
		h.WalkSpeed = move.walk
	end

	-- Face the camera while fighting so that strafing and hit volumes line up with aim.
	local fighting = state == "LightAttackCombo" or state == "HeavyAttack" or state == "Parry" or state == "Block" or state == "BlockStun"
	-- Locked on: always face the target so that A/D circle it. Rolls and slides keep their own heading.
	local target = LockState.target
	local free = state ~= "DodgeRoll" and state ~= "Slide" and state ~= "Staggered" and state ~= "Dead"
	h.AutoRotate = SM.isLocomotion(state) and target == nil
	local camera = workspace.CurrentCamera
	local look: Vector3? = nil
	if target and free then
		look = (target.Position - r.Position) * Vector3.new(1, 0, 1)
	elseif fighting and camera then
		look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	if look and look.Magnitude > 0.05 then
		r.CFrame = r.CFrame:Lerp(CFrame.lookAt(r.Position, r.Position + look), math.min(1, dt * 14))
	end

	-- No jumping near enemies (Space rolls there instead).
	h:SetStateEnabled(Enum.HumanoidStateType.Jumping, not LockState.inCombatZone(r.Position))

	local fov = 70
	if state == "DodgeRoll" or state == "Slide" then
		fov = 80
	elseif state == "Sprinting" then
		fov = 77
	elseif m.charging then
		fov = 63
	end
	CameraController.setFov(fov)
	HudController.vitals(h.Health, h.MaxHealth, m.stamina, m.poise)
end

-- Blade tracing runs after physics so attachments reflect this frame's pose.
local function postSimulation()
	local l = current
	if not l or not l.trace then
		return
	end
	if not SM.activeAlpha(l.machine, os.clock()) then
		table.clear(l.trace.last)
		return
	end
	Hitbox.stepTrace(l.trace, function(model, position)
		if Players:GetPlayerFromCharacter(model) then
			return
		end
		VFX.predictHit(model, position)
		hitStop(l, Config.Hitstop)
	end)
end

local function onCharacter(character: Model)
	characterMaid:Clean()
	current = nil
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.Move.jumpPower

	local attachment = characterMaid:Give(Instance.new("Attachment"))
	attachment.Parent = root
	local dash = characterMaid:Give(Instance.new("LinearVelocity"))
	dash.Attachment0 = attachment
	dash.RelativeTo = Enum.ActuatorRelativeTo.World
	dash.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	dash.PrimaryTangentAxis = Vector3.xAxis
	dash.SecondaryTangentAxis = Vector3.zAxis
	dash.MaxForce = 100000
	dash.Enabled = false
	dash.Parent = root

	local l: Local = {
		character = character, humanoid = humanoid, root = root, machine = SM.new(os.clock()), dash = dash,
		trace = nil, sentSeq = sequence, seenSwing = 0, seenSeq = 0, serverState = "Idle", frozenUntil = 0,
	}
	current = l

	local weapon = character:WaitForChild("OzWeapon", 10)
	if weapon and current == l then
		weapon:WaitForChild("Blade", 5)
		l.trace = Hitbox.newTrace(character)
	end
end

function CharacterController.Init() end

function CharacterController.Start()
	maid:Give(Bridge.onState(onState))
	maid:Give(RunService.PreSimulation:Connect(preSimulation))
	maid:Give(RunService.PostSimulation:Connect(postSimulation))
	maid:Give(player.CharacterAdded:Connect(onCharacter))
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

function CharacterController.Destroy()
	characterMaid:Clean()
	maid:Clean()
end

return CharacterController
