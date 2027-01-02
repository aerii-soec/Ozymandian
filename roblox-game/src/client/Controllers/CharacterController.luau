--!strict
-- Locomotion (walk, sprint, directional dodge) weighted by equip load, plus local combat prediction.
-- The client predicts with the shared state machine; only intent is sent, and the server decides.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local SM = require(Shared.Combat.CharacterStateMachine)
local Hitbox = require(Shared.Combat.HitboxService)
local Bridge = require(Shared.Network.NetworkBridge)
local EquipLoad = require(Shared.Config.EquipLoadConfig)
local Locomotion = require(Shared.Movement.Locomotion)
local Types = require(Shared.Types.GameTypes)
local Janitor = require(Shared.Util.Janitor)
local IntegrityRules = require(Shared.Security.IntegrityRules)
local LockState = require(script.Parent.LockState)
local SoundController = require(script.Parent.SoundController)
local CameraController = require(script.Parent.CameraController)
local HudController = require(script.Parent.UI.HUDController)
local VFX = require(script.Parent.VFXSoundController)

local player = Players.LocalPlayer
local janitor = Janitor.new()
local characterJanitor = Janitor.new()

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
	serverAction: string?,
	soundedSwing: number,
	airDash: boolean,
	chargeCue: boolean,
	heading: Vector3, -- flat unit direction of the current dodge or slide
	dodgeDirection: Types.DodgeDirection,
}

local current: Local? = nil
local sequence = 0
local attackListener: ((action: string?, duration: number) -> ())? = nil

local SAND_STRIDER = 1.35 -- dodge distance once the Boundless Sentry has fallen
local airDashed = false
local SCREECH_LAG = 0.18
local delayed = 0 -- presses still in flight

local CharacterController = {}

function CharacterController.get(): Local?
	return current
end

-- AnimationController registers here so this module does not depend on it.
function CharacterController.onAttack(listener: (action: string?, duration: number) -> ())
	attackListener = listener
end

local function moveDirection(l: Local): Vector3
	local d = l.humanoid.MoveDirection
	return Vector3.new(d.X, 0, d.Z)
end

local function perform(intent: SM.Intent)
	-- No fighting from inside a cinematic; releasing a held button is still allowed.
	if (game:GetService("Players").LocalPlayer:GetAttribute("OZ_Cinematic") or game:GetService("Players").LocalPlayer:GetAttribute("OZ_Resting"))
		and intent ~= "BlockEnd" and intent ~= "SprintEnd" and intent ~= "HeavyRelease" then
		return
	end
	local l = current
	if not l or l.humanoid.Health <= 0 then
		return
	end
	local move = moveDirection(l)
	-- nil means "no input": a dodge becomes a backstep
	local dir: Vector3? = if move.Magnitude > 0.1 then move.Unit else nil
	local airborne = l.humanoid.FloorMaterial == Enum.Material.Air
	-- Sand-Strider: one dash per jump once Khem-Ra has fallen
	local me = game:GetService("Players").LocalPlayer
	if intent == "Art" and (me:GetAttribute("OZ_Mana") or 0) < (me:GetAttribute("OZ_ArtMana") or 0) then
		HudController.banner("Not enough mana", Color3.fromRGB(158,202,242), 1)
		return
	end
	if not airborne then
		airDashed = false
	end
	local airDash = airborne and intent == "Dodge" and not airDashed and me:GetAttribute("OZ_Unlock_airDash") == true
	if (intent == "Dodge" or intent == "Slide") and airborne and not airDash then
		return
	end
	if intent == "Slide" and move.Magnitude < 0.5 then
		return
	end
	if IntegrityRules.rejectReason(l.machine, intent, os.clock()) then
		return -- the server would throw it away
	end
	local result = SM.send(l.machine, intent, dir, os.clock(), airDash)
	if airDash then
		if result ~= "Executed" then
			return
		end
		airDashed = true
	end
	sequence += 1
	l.sentSeq = sequence
	Bridge.sendAction(intent, dir, sequence)
end

-- Ankh-Vor's screech: every press and release arrives a beat late, and stays in order.
function CharacterController.send(intent: SM.Intent)
	local lagUntil = game:GetService("Players").LocalPlayer:GetAttribute("OZ_InputLagUntil")
	if delayed == 0 and (type(lagUntil) ~= "number" or workspace:GetServerTimeNow() >= lagUntil) then
		perform(intent)
		return
	end
	delayed += 1
	task.delay(SCREECH_LAG, function()
		delayed -= 1
		perform(intent)
	end)
end

local function onState(p: Bridge.StatePayload)
	local l = current
	if not l then
		return
	end
	local m = l.machine
	local now = os.clock()
	local entered = p.state ~= l.serverState or p.action ~= l.serverAction
	l.serverState = p.state
	l.serverAction = p.action
	if p.maxStamina ~= m.maxStamina then
		SM.setLoad(m, m.tier, p.maxStamina)
	end

	-- Server authority wins for interruptions.
	if p.state=="Casting" then
		if entered then
			m.startup=l.character:GetAttribute("OZ_Startup") or 0.3
			SM.enter(m,"Casting",now,p.duration,p.action)
		end
	elseif m.state=="Casting" and p.state=="Idle" then
		SM.enter(m,"Idle",now)
	elseif p.state == "Dead" then
		if m.state ~= "Dead" then
			SM.kill(m, now)
		end
	elseif p.state == "Staggered" then
		if entered and m.state ~= "Staggered" then
			SM.stagger(m, now, p.duration)
		end
	elseif p.state == "Blocking" and p.action == "Stun" then
		if entered and m.action ~= "Stun" then
			SM.enter(m, "Blocking", now, p.duration, "Stun")
		end
	elseif p.rejected and p.ack >= l.sentSeq and m.state ~= "Idle" and m.state ~= "Blocking" and m.state ~= "Staggered" then
		m.buffer = nil
		SM.enter(m, "Idle", now)
	end

	if p.riposte > 0 then
		m.rebukeUntil = math.max(m.rebukeUntil, now + p.riposte)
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
	local move = moveDirection(l)
	SM.step(m, now, dt, move.Magnitude > 0.1)

	-- One-shot feedback on transitions.
	if m.swingId ~= l.seenSwing then
		l.seenSwing = m.swingId
		local attack = m.action and Config.Attacks[m.action]
		if attack then
			-- Equipping a different class replaces the entire weapon. Rebind at
			-- the next cut, after the new attachments have replicated.
			local trace = l.trace
			if not trace or not trace.points[1] or not trace.points[1]:IsDescendantOf(l.character) then
				l.trace = Hitbox.newTrace(l.character)
			else
				Hitbox.resetTrace(trace)
			end
			if attackListener then
				attackListener(m.action, m.duration)
			end
		end
	end
	if not m.charging then
		l.chargeCue = false
	elseif not l.chargeCue and now - m.enteredAt >= Config.Attacks.Heavy.startup then
		l.chargeCue = true
		SoundController.play("ChargeReady", r.Position)
		VFX.charge(l.character)
	end
	if m.swingId ~= l.soundedSwing and SM.isAttacking(m) and now - m.enteredAt >= m.startup - 0.045 then
		l.soundedSwing = m.swingId
		SoundController.swing(l.character, r.Position, m.action, m.action ~= nil and Config.Attacks[m.action].heavy)
	end
	if m.seq ~= l.seenSeq then
		l.seenSeq = m.seq
		if m.state == "Dodging" then
			local look = r.CFrame.LookVector * Vector3.new(1, 0, 1)
			look = if look.Magnitude > 0.05 then look.Unit else Vector3.new(0, 0, -1)
			local dir: Vector3? = m.dir
			l.heading = dir or -look
			l.dodgeDirection = Locomotion.direction(look.X, look.Z, l.heading.X, l.heading.Z)
			l.airDash = h.FloorMaterial == Enum.Material.Air and m.action ~= "Slide"
			VFX.dodge(r, l.heading, l.airDash, m.action)
		end
		-- A rejected or interrupted cut must not keep playing over a new guard or dodge.
		if not SM.isAttacking(m) and attackListener then
			attackListener(nil, 0)
		end
		if m.state == "Dead" then
			HudController.banner("YOU DIED", Color3.fromRGB(170, 40, 30), 3.5)
		end
	end

	local profile = SM.profile(m)
	local state = m.state
	local speed = 0
	if state == "Dodging" then
		local t = now - m.enteredAt
		if m.action == "Slide" then
			speed = Config.Slide.startSpeed + (Config.Slide.endSpeed - Config.Slide.startSpeed) * t / Config.Slide.duration
		else
			speed = Locomotion.dodgeSpeed(m.tier, m.action == "Backstep", t)
			if game:GetService("Players").LocalPlayer:GetAttribute("OZ_Unlock_dash") then
				speed *= SAND_STRIDER
			end
		end
	end
	l.dash.Enabled = speed > 0
	l.dash.PlaneVelocity = Vector2.new(l.heading.X, l.heading.Z) * speed

	local tuning = Config.Move
	if state == "LightAttacking" or state == "Riposting" then
		h.WalkSpeed = math.min(tuning.attack, profile.walk)
	elseif state == "HeavyAttacking" then
		h.WalkSpeed = math.min(tuning.charge, profile.walk)
	elseif state == "Parrying" or state == "Blocking" then
		h.WalkSpeed = math.min(tuning.block, profile.walk)
	elseif state=="Casting" or state == "Drinking" then
		h.WalkSpeed = math.min(Config.Flask.walk, profile.walk)
	elseif state == "Staggered" or state == "Dead" then
		h.WalkSpeed = tuning.stagger
	elseif m.gait == "Sprint" then
		h.WalkSpeed = profile.sprint
	else
		h.WalkSpeed = profile.walk
	end
	if (game:GetService("Players").LocalPlayer:GetAttribute("OZ_Cinematic") or game:GetService("Players").LocalPlayer:GetAttribute("OZ_Resting")) then
		h.WalkSpeed = 0
	end

	-- Face the camera while fighting so that strafing and hit volumes line up with aim.
	local fighting = SM.isAttacking(m) or m.charging or state == "Parrying" or state == "Blocking"
	-- Locked on: face the target so that A/D circle it. Sprinting and dodging keep their own heading.
	local target = LockState.target
	local sprinting = state == "Idle" and m.gait == "Sprint"
	local free = state ~= "Dodging" and state ~= "Staggered" and state ~= "Dead" and not sprinting
	h.AutoRotate = state == "Idle" and (target == nil or sprinting)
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

	if h.FloorMaterial ~= Enum.Material.Air then
		airDashed = false
	end
	h:SetStateEnabled(Enum.HumanoidStateType.Jumping, m.tier ~= "Overloaded" and state == "Idle"
		and not player:GetAttribute("OZ_Cinematic"))

	local fov = 70
	if state == "Dodging" and m.action ~= "Stumble" then
		fov = 80
	elseif sprinting then
		fov = 77
	elseif m.charging then
		fov = 63
	end
	CameraController.setFov(fov)
	HudController.vitals(h.Health, h.MaxHealth, m.stamina, m.poise, m.maxStamina)
	HudController.setState(m.state, now <= m.rebukeUntil)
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
		VFX.traceContact(model, position)
	end)
end

local function loadFromAttributes(): (Types.EquipLoadTier, number)
	local tier = player:GetAttribute("OZ_Tier")
	local maxStamina = player:GetAttribute("OZ_MaxStamina")
	local known: any = "Medium"
	if type(tier) == "string" and (EquipLoad.Tiers :: any)[tier] then
		known = tier
	end
	return known, if type(maxStamina) == "number" then maxStamina else Config.Stamina.max
end

local function onCharacter(character: Model)
	airDashed = false
	characterJanitor:Cleanup()
	local humanoid = character:WaitForChild("Humanoid", 15)
	local root = character:WaitForChild("HumanoidRootPart", 15)
	if player.Character ~= character or not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end
	humanoid.UseJumpPower = true
	humanoid.JumpPower = Config.Move.jumpPower

	local attachment = characterJanitor:Add(Instance.new("Attachment"))
	attachment.Parent = root
	local dash = characterJanitor:Add(Instance.new("LinearVelocity"))
	dash.Attachment0 = attachment
	dash.RelativeTo = Enum.ActuatorRelativeTo.World
	dash.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	dash.PrimaryTangentAxis = Vector3.xAxis
	dash.SecondaryTangentAxis = Vector3.zAxis
	dash.MaxForce = 100000
	dash.Enabled = false
	dash.Parent = root

	local tier: any, maxStamina = loadFromAttributes()
	local l: Local = {
		character = character, humanoid = humanoid, root = root, machine = SM.new(os.clock(), tier, maxStamina), dash = dash,
		trace = nil, sentSeq = sequence, seenSwing = 0, seenSeq = 0, serverState = "Idle", serverAction = nil,
		soundedSwing = 0, airDash = false, chargeCue = false, heading = Vector3.new(0, 0, 1), dodgeDirection = "Back",
	}
	current = l
	local function reload()
		l.machine.dodgeRate=player:GetAttribute("OZ_DodgeRate")
		l.machine.sprintRate=player:GetAttribute("OZ_SprintRate")
		local newTier: any, newMax = loadFromAttributes()
		SM.setLoad(l.machine, newTier, newMax)
		local speed, art = player:GetAttribute("OZ_Speed"), player:GetAttribute("OZ_Art")
		local poise, flask = player:GetAttribute("OZ_MaxPoise"), player:GetAttribute("OZ_Flask")
		l.machine.speed = if type(speed) == "number" then speed else 1
		l.machine.art = if type(art) == "string" and Config.Attacks[art] then art else "ArtCleave"
		l.machine.maxPoise = if type(poise) == "number" then poise else Config.Poise.max
		l.machine.flask = if type(flask) == "number" then flask else 0
	end
	characterJanitor:Add(player:GetAttributeChangedSignal("OZ_Tier"):Connect(reload))
	for _, name in { "OZ_DodgeRate","OZ_SprintRate","OZ_MaxStamina", "OZ_Speed", "OZ_Art", "OZ_MaxPoise", "OZ_Flask" } do
		characterJanitor:Add(player:GetAttributeChangedSignal(name):Connect(reload))
	end
	reload()
	characterJanitor:Add(function()
		if current == l then
			current = nil
		end
	end)

end

function CharacterController.Init() end

function CharacterController.Start()
	janitor:Add(Bridge.onState(onState))
	janitor:Add(RunService.PreSimulation:Connect(preSimulation))
	janitor:Add(RunService.PostSimulation:Connect(postSimulation))
	janitor:Add(player.CharacterAdded:Connect(onCharacter))
	janitor:Add(player.CharacterRemoving:Connect(function()
		characterJanitor:Cleanup()
	end))
	janitor:Add(characterJanitor)
	if player.Character then
		janitor:Add(task.spawn(onCharacter, player.Character))
	end
end

function CharacterController.Destroy()
	janitor:Cleanup()
end

return CharacterController
