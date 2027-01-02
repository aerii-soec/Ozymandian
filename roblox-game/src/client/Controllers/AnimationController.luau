--!strict
-- Core Animate owns base travel. One procedural layer reads local prediction or the replicated move clock.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local Skills = require(Shared.Data.Skills)
local Load = require(Shared.Config.EquipLoadConfig)
local Presentation = require(Shared.Config.CombatPresentation)
local Bridge = require(Shared.Network.NetworkBridge)
local Animator = require(Shared.Assets.ProceduralAnimator)
local Janitor = require(Shared.Util.Janitor)
local CharacterController = require(script.Parent.CharacterController)
local BossAnimator = require(script.Parent.BossAnimator)
local VFX = require(script.Parent.VFXSoundController)

local player = Players.LocalPlayer
local janitor = Janitor.new()

local rigs: { [Model]: Animator.Rig } = {}
local bosses: { [Model]: BossAnimator.Rig } = {}
local remote: { [Model]: { seq: number, at: number } } = {}

type Reaction = { at: number, kick: Vector3, duration: number }
local reactions: { [Model]: Reaction } = {}
local windups: { [Model]: { at: number, duration: number } } = {}
local hinges: { [Model]: Motor6D } = {}
local holdUntil, holdSeq = 0, -1
local HostileAnimator=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Assets.HostileAnimator)
local AnimationController = {}

local VIEW_STATE: { [string]: string } = {
	LightAttacking = "Attack", HeavyAttacking = "Attack", Riposting = "Attack",
	Parrying = "Parry", Blocking = "Block", Staggered = "Stagger", Drinking = "Drink",
}

-- The procedural pose names for states that depend on the action as well.
local function viewState(state: string, action: string?): string
	if state=="Casting" then return "Casting" end
	if state == "Dodging" then
		return if action == "Slide" then "Slide" else "Dodge"
	elseif state == "Blocking" and action == "Stun" then
		return "BlockStun"
	end
	return VIEW_STATE[state] or "Free"
end

local function recoil(model: Model, source: Model?, strength: number, duration: number)
	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local hinge = root:FindFirstChild("OzRecoil")
	if hinge and hinge:IsA("Motor6D") then
		hinges[model] = hinge
		windups[model] = nil
	elseif not model:FindFirstChild("OzWeapon") then
		return -- colossal rigs have their own posture reactions
	end
	local from = source and source:FindFirstChild("HumanoidRootPart")
	local localDir = Vector3.new(0,0,-1)
	if from and from:IsA("BasePart") then
		local delta = root.CFrame:VectorToObjectSpace(from.Position - root.Position)
		local planar = Vector3.new(delta.X,0,delta.Z)
		if planar.Magnitude > 0.01 then localDir = planar.Unit end
	end
	local kick = Vector3.new(-localDir.Z*22, -localDir.X*15, localDir.X*24) * strength
	reactions[model] = { at = os.clock(), kick = kick, duration = duration }
end

local function contact(p: Bridge.HitPayload)
	local target, attacker = p.target, p.attacker
	if not target then return end
	local camera = workspace.CurrentCamera
	if camera and attacker ~= player.Character and target ~= player.Character
		and (p.position - camera.CFrame.Position).Magnitude > 165 then return end
	if p.kind == "Telegraph" then
		local root = target:FindFirstChild("HumanoidRootPart")
		local motor = root and root:FindFirstChild("OzRecoil")
		if motor and motor:IsA("Motor6D") then
			windups[target] = { at = os.clock(), duration = p.amount or 0.7 }
			hinges[target] = motor
		end
		return
	end
	local duration = Presentation.response(p.kind, p.heavy == true, p.action)
	if duration <= 0 then return end
	local l = CharacterController.get()
	if l and (attacker == l.character or target == l.character) then
		-- Never hold a new move for a late response to the previous one.
		local m = l.machine
		local mine = attacker == l.character
		local matching = if mine then not Config.shotRange(l.character:GetAttribute("OZ_WeaponClass"),p.action) and p.action ~= nil and p.action == m.action and not m.charging
			else m.state ~= "Dodging" and m.state ~= "Dead"
		if matching and (holdSeq ~= m.seq or os.clock() >= holdUntil) then
			holdSeq, holdUntil = m.seq, os.clock() + duration
		end
	end
	if p.kind == "Parry" then
		if attacker then recoil(attacker, target, 1.45, 0.38) end
	elseif p.kind == "GuardBreak" then
		recoil(target, attacker, 1.55, 0.44)
	elseif p.kind == "Block" then
		recoil(target, attacker, 0.36, 0.18)
	else
		recoil(target, attacker, if p.heavy then 1.16 else 0.65, if p.heavy then 0.32 else 0.22)
	end
end

local function recoilAt(reaction: Reaction, now: number): Vector3
	local x = math.clamp((now - reaction.at)/reaction.duration, 0, 1)
	return reaction.kick * (math.sin(1.45*math.pi*x) * (1-x)^2 * 2.05)
end

local function poseEnemies(now: number)
	for model, motor in hinges do
		local wind, hit = windups[model], reactions[model]
		if not motor.Parent or not model:IsDescendantOf(workspace) then
			hinges[model], windups[model], reactions[model] = nil, nil, nil
			continue
		end
		local angles = Vector3.zero
		if wind then
			local t = now - wind.at
			if t >= wind.duration + 0.36 or model:GetAttribute("OZ_State") == "Staggered" then
				windups[model] = nil
			else
				local load = math.min(1, t / math.max(0.01, wind.duration - 0.12))
				local hitAt = math.clamp((t - wind.duration + 0.12) / 0.15, 0, 1)
				local settle = 1 - math.clamp((t - wind.duration - 0.03) / 0.33, 0, 1)
				angles = Vector3.new(19*load-48*hitAt, 24*load-37*hitAt, 0)*settle
			end
		end
		if hit then angles += recoilAt(hit, now) end
		motor.Transform = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
		if not windups[model] and not hit then hinges[model] = nil end
	end
end

local function viewFor(model: Model, humanoid: Humanoid, now: number): Animator.View
	local l = CharacterController.get()
	if l and model == l.character then
		local m = l.machine
		local state = if m.charging then "Charge" else viewState(m.state, m.action)
		local age = now-m.enteredAt
		-- Skill casts are acknowledged by the server. Catch up presentation without moving gameplay time.
		if state=="Casting" and model:GetAttribute("OZ_Action")==m.action then
			local stamp=model:GetAttribute("OZ_MotionStart")
			if type(stamp)=="number" then
				local elapsed=workspace:GetServerTimeNow()-stamp
				if elapsed>=0 and elapsed<m.duration then age=math.max(age,elapsed) end
			end
		end
		return {
			state = state, action = m.action, t = age, startup = m.startup,
			class = model:GetAttribute("OZ_WeaponClass"), travel = Load.Tiers[m.tier].dodgeTravel,
			airDash = l.airDash, dodgeDir = l.heading, strafe = not humanoid.AutoRotate, speed = m.speed,
		}
	end
	local seq = model:GetAttribute("OZ_Seq")
	local sequence = if type(seq) == "number" then seq else 0
	local info: any = remote[model]
	if not info or info.seq ~= sequence then
		local stamp = model:GetAttribute("OZ_MotionStart")
		local age = if type(stamp)=="number" then math.max(0,workspace:GetServerTimeNow()-stamp) else 0
		info = { seq = sequence, at = now-age }
		remote[model] = info
	end
	local raw = model:GetAttribute("OZ_State")
	local action = model:GetAttribute("OZ_Action")
	local startup = model:GetAttribute("OZ_Startup")
	local dir = model:GetAttribute("OZ_Dir")
	local speed = model:GetAttribute("OZ_Speed")
	local tier = (Load.Tiers :: any)[model:GetAttribute("OZ_Tier") or "Medium"]
	local state = if model:GetAttribute("OZ_Charging") == true then "Charge"
		else viewState(if type(raw) == "string" then raw else "Idle", if type(action) == "string" then action else nil)
	return {
		state = state, action = if type(action) == "string" then action else nil, t = now - info.at,
		class = model:GetAttribute("OZ_WeaponClass"), travel = if tier then tier.dodgeTravel else nil,
		airDash = model:GetAttribute("OZ_AirDash") == true,
		startup = if type(startup) == "number" then startup else 0,
		dodgeDir = if typeof(dir) == "Vector3" then dir else Vector3.zero, strafe = true,
		speed = if type(speed) == "number" then speed else 1,
	}
end

local function preSimulation(dt: number)
	local now = os.clock()
	local l = CharacterController.get()
	for model, hit in reactions do
		if now >= hit.at + hit.duration or not model.Parent then reactions[model] = nil end
	end
	poseEnemies(now)
	for _, model in CollectionService:GetTagged("OZ_Combatant") do
		if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
			continue
		end
		if model:GetAttribute("OZ_Hostile") then HostileAnimator.pose(model,now) continue end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local weapon = model:FindFirstChild("OzWeapon")
		if not humanoid or humanoid.Health <= 0 then
			VFX.trail(weapon,nil,nil,false)
			if weapon then VFX.draw(weapon,nil,0,false) end
			rigs[model],remote[model]=nil,nil
			continue
		end
		local rig = rigs[model]
		if not rig then
			if not weapon and not Players:GetPlayerFromCharacter(model) then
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
		view.stowed = not weapon or weapon:GetAttribute("Stowed")==true
		local hit = reactions[model]
		if hit then view.reaction = recoilAt(hit, now) end
		if l and model == l.character and now < holdUntil and holdSeq == l.machine.seq then
			Animator.hold(rig)
		else
			Animator.update(rig, dt, view)
		end

		local attack = view.action and Config.Attacks[view.action]
		local shot = Config.shotRange(view.class,view.action)
		if weapon and Config.shotRange(view.class,"Light1") then
			local skill = Skills.ById[view.action or ""]
			local charge = view.state=="Charge"
			local fire = (view.state=="Attack" and shot~=nil) or (view.state=="Casting" and skill~=nil)
			local release = if skill then skill.wind elseif charge then Config.Attacks.Heavy.startup else view.startup
			local load = math.clamp(view.t/math.max(.01,release),0,1)
			if not charge and view.action=="Heavy" then
				local remaining = release*(view.speed or 1)
				local lift = if remaining<=Config.Heavy.minRelease+.001 then 1 else 1-remaining/Config.Attacks.Heavy.startup
				load = math.max(0,lift)+(1-math.max(0,lift))*load
			end
			local draw = if charge then load elseif fire then load*(1-math.clamp((view.t-release)/.065,0,1)) else 0
			local visible = not view.stowed and model:GetAttribute("OZ_Encounter")==player:GetAttribute("OZ_Encounter")
			VFX.draw(weapon,view.class,if visible then draw else 0,visible and (charge or (fire and view.t<release)))
		end
		VFX.trail(weapon, view.class, view.action, not view.stowed and not shot and view.state == "Attack" and attack ~= nil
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
	holdUntil,holdSeq = 0,-1
end

function AnimationController.Start()
	janitor:Add(CollectionService:GetInstanceRemovedSignal("OZ_Combatant"):Connect(HostileAnimator.forget))
	janitor:Add(RunService.PreSimulation:Connect(preSimulation))
	janitor:Add(Bridge.onHit(contact))
	janitor:Add(player.CharacterRemoving:Connect(function(character)
		holdUntil,holdSeq = 0,-1
		rigs[character],remote[character],reactions[character]=nil,nil,nil
	end))
end

function AnimationController.Destroy()
	HostileAnimator.clear()
	janitor:Cleanup()
	for _, motor in hinges do
		if motor.Parent then motor.Transform = CFrame.identity end
	end
	table.clear(hinges)
	table.clear(windups)
	table.clear(reactions)
	table.clear(rigs)
	table.clear(remote)
	table.clear(bosses)
end

return AnimationController
