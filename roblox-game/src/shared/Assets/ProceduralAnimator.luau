--!strict
-- Layered procedural posing on top of the default Animator.
-- Works with Motor6D (R6, legacy R15) and AnimationConstraint (current R15), using .Transform only.
-- Call :update() from RunService.PreSimulation, after the Animator has written its pose.
local Skills=require(script.Parent.Parent.Data.Skills)
local Config = require(script.Parent.Parent.Config.CombatConfig)

local Presentation = require(script.Parent.Parent.Config.CombatPresentation)

export type View = {
	class: string?,
	travel: number?,
	reaction: Vector3?, -- pitch, yaw and roll from a confirmed contact
	airDash: boolean?,
	speed: number?, -- weapon animation speed
	state: string,
	action: string?,
	t: number,            -- seconds in the current state
	startup: number,      -- attack startup (varies with heavy charge)
	dodgeDir: Vector3,    -- world space
	strafe: boolean,      -- facing locked to the camera
}

type Joint = { inst: any, frame: CFrame, lastWritten: CFrame?, base: CFrame }
-- A pose maps a logical joint to parent-space degrees (x = pitch, y = yaw, z = roll).
type Pose = { [string]: Vector3 }

local PART_TO_JOINT = {
	LowerTorso = "Root", UpperTorso = "Waist", Head = "Neck",
	RightUpperArm = "RShoulder", RightLowerArm = "RElbow", RightHand = "RWrist",
	LeftUpperArm = "LShoulder", LeftLowerArm = "LElbow",
	RightUpperLeg = "RHip", RightLowerLeg = "RKnee", RightFoot = "RAnkle",
	LeftUpperLeg = "LHip", LeftLowerLeg = "LKnee", LeftFoot = "LAnkle",
	-- R6 fallback
	Torso = "Root", ["Right Arm"] = "RShoulder", ["Left Arm"] = "LShoulder",
	["Right Leg"] = "RHip", ["Left Leg"] = "LHip",
}
local ARMS = { "RShoulder", "RElbow", "RWrist", "LShoulder", "LElbow" }
local v = Vector3.new

-- windup -> strike keyframes for each attack
local SWINGS: { [string]: { Pose } } = {
	Light1 = {
		{ Waist = v(0,-40,0), RShoulder = v(85,-85,0), RElbow = v(25,0,0), RWrist = v(-90,0,0), LShoulder = v(30,0,-20) },
		{ Waist = v(0,45,0),  RShoulder = v(85,60,0),  RElbow = v(10,0,0), RWrist = v(-95,0,0), LShoulder = v(-15,0,-30) },
	},
	Light2 = {
		{ Waist = v(0,45,0),  RShoulder = v(90,70,0),  RElbow = v(45,0,0), RWrist = v(-110,0,0), LShoulder = v(10,0,-30) },
		{ Waist = v(0,-45,0), RShoulder = v(80,-75,0), RElbow = v(0,0,0),  RWrist = v(-85,0,0),  LShoulder = v(35,0,-15) },
	},
	Light3 = {
		{ Waist = v(18,0,0),  RShoulder = v(170,10,0), RElbow = v(45,0,0), LShoulder = v(160,-20,0), LElbow = v(45,0,0), Neck = v(-10,0,0) },
		{ Waist = v(-30,0,0), RShoulder = v(45,15,0),  RElbow = v(0,0,0),  RWrist = v(-70,0,0), LShoulder = v(45,-30,0), Neck = v(15,0,0) },
	},
	Heavy = {
		{ Waist = v(15,-55,0),  RShoulder = v(165,-45,0), RElbow = v(55,0,0), LShoulder = v(120,-55,0), LElbow = v(50,0,0) },
		{ Waist = v(-30,40,0),  RShoulder = v(35,35,0),   RElbow = v(0,0,0),  RWrist = v(-80,0,0), LShoulder = v(20,0,-20) },
	},
	ArtCleave = {
		{ Waist = v(8,-75,0), RShoulder = v(95,-100,0), RElbow = v(20,0,0), RWrist = v(-95,0,0), LShoulder = v(60,-60,0), LElbow = v(30,0,0) },
		{ Waist = v(-12,80,0), RShoulder = v(90,85,0), RElbow = v(0,0,0), RWrist = v(-95,0,0), LShoulder = v(-30,0,-40) },
	},
	ArtGale = {
		{ Waist = v(0,-65,0), RShoulder = v(40,-30,0), RElbow = v(120,0,0), RWrist = v(-100,0,0), LShoulder = v(95,-40,0) },
		{ Waist = v(-18,35,0), RShoulder = v(100,10,0), RElbow = v(0,0,0), RWrist = v(-95,0,0), LShoulder = v(-40,0,-30) },
	},
	Rebuke = {
		{ Waist = v(0,-55,0), RShoulder = v(20,-40,0), RElbow = v(110,0,0), RWrist = v(-100,0,0), LShoulder = v(85,-60,0), LElbow = v(30,0,0) },
		{ Waist = v(-10,30,0), RShoulder = v(95,15,0), RElbow = v(0,0,0),   RWrist = v(-95,0,0),  LShoulder = v(-20,0,-35) },
	},
}
local GUARD: Pose = { Waist = v(0,15,0), RShoulder = v(25,15,0), RElbow = v(70,0,0), RWrist = v(-20,0,0),
	LShoulder = v(35,-70,0), LElbow = v(65,0,0) }
local STAGGER: Pose = { Waist = v(22,-12,0), Neck = v(20,0,8), RShoulder = v(-20,0,35), LShoulder = v(-20,0,-35), RElbow = v(25,0,0) }

local Animator = {}
Animator.__index = Animator

export type Rig = typeof(setmetatable({} :: {
	character: Model, root: BasePart, humanoid: Humanoid,
	joints: { [string]: Joint }, r6: boolean,
	current: Pose, weights: { [string]: number }, drop: number,
	previousCut: string?, carry: Pose?,
	lean: Vector3, lastYaw: number, sway: number, clock: number, feet: Vector3, params: RaycastParams,
}, Animator))

function Animator.new(character: Model): Rig?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return nil end
	local joints: { [string]: Joint } = {}
	for _, d in character:GetDescendants() do
		local child: Instance? = nil
		local frame: CFrame? = nil
		if d:IsA("Motor6D") then
			child, frame = d.Part1, d.C0
		elseif d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			if a0 and a1 then
				child, frame = a1.Parent, a0.CFrame
			end
		end
		if child and child.Parent == character and frame then
			local logical = (PART_TO_JOINT :: any)[child.Name]
			if logical then
				joints[logical] = { inst = d, frame = frame.Rotation, lastWritten = nil, base = CFrame.identity }
			end
		end
	end
	if not joints.RShoulder then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	return setmetatable({
		params = params, character = character, root = root, humanoid = humanoid, joints = joints,
		r6 = humanoid.RigType == Enum.HumanoidRigType.R6,
		previousCut = nil, carry = nil,
		current = {}, weights = {}, drop = 0, lean = Vector3.zero, lastYaw = 0, sway = 0, clock = 0, feet = Vector3.zero,
	}, Animator)
end

local function nearly(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-4
		and (a.LookVector - b.LookVector).Magnitude < 1e-4
		and (a.UpVector - b.UpVector).Magnitude < 1e-4
end

-- Rotate/translate a joint in parent space, keeping (1 - override) of the base animation.
local function write(joint: Joint, degrees: Vector3, offset: Vector3, override: number, tumble: Vector3?)
	local inst = joint.inst
	local current: CFrame = inst.Transform
	-- If nobody rewrote Transform since our last frame, reuse the stored base (no accumulation).
	if not (joint.lastWritten and nearly(current, joint.lastWritten)) then
		joint.base = current
	end
	local frame = joint.frame
	local spin = CFrame.fromEulerAnglesYXZ(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
	if tumble and tumble.Magnitude > 0.01 then
		spin = CFrame.fromAxisAngle(tumble.Unit, math.rad(tumble.Magnitude)) * spin
	end
	local shift: Vector3 = frame:VectorToObjectSpace(offset)
	local result = CFrame.new(shift)
		* (frame:Inverse() * spin * frame)
		* joint.base:Lerp(CFrame.identity, override)
	inst.Transform = result
	joint.lastWritten = result
end

local function blendPose(a: Pose, b: Pose, alpha: number): Pose
	local out: Pose = {}
	for k, value in a do out[k] = value:Lerp(b[k] or Vector3.zero, alpha) end
	for k, value in b do
		if not a[k] then out[k] = Vector3.zero:Lerp(value, alpha) end
	end
	return out
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x*x*(3-2*x)
end

-- The first two attacks still traverse the server's opposing arcs. The third
-- drops vertically. A thrust is reserved for Rebuke and Piercing Gale.
local function attackPose(view: View): (Pose, number, number)
	local name = view.action or "Light1"
	local keys = SWINGS[name] or SWINGS.Light1
	local a = Config.Attacks[name] or Config.Attacks.Light1
	local style = Presentation.style(view.class)
	local speed = view.speed or 1
	local active, recovery = a.active / speed, a.recovery / speed
	local t = view.t
	local charging = view.state == "Charge"
	local start = if charging then a.startup else view.startup
	local ready = math.clamp(t / math.max(start, 0.001), 0, 1)
	if name == "Heavy" and not charging then
		-- A held attack releases from its raised pose instead of lifting twice.
		local raised = if start * speed <= Config.Heavy.minRelease + 0.001 then 1
			else math.clamp(1 - start * speed / a.startup, 0, 1)
		ready = raised + (1 - raised) * ready
	end
	local wind = ease(ready)
	local stroke = if charging then 0 else ease((t - start) / active)
	local recoveryT = if charging then 0 else math.clamp((t - start - active) / recovery, 0, 1)
	local settle = 1 - ease((recoveryT - 0.14*style.carry) / (1 - 0.14*style.carry))
	local follow = math.sin(math.min(1, recoveryT * 2.65) * math.pi) * style.carry
	local weight = wind * settle
	local target = blendPose(keys[1], keys[2], stroke)
	local sign = if name == "Light2" then -1 else 1
	local thrust = name == "Rebuke" or name == "ArtGale"
	local down = name == "Heavy" or name == "Light3"
	local drive = if thrust then 1.35 elseif down then 1.1 else 0.76
	local turn = (2*stroke-1)*sign
	local load = 1 - stroke
	local step = (0.36*load + stroke + 0.38*follow) * drive
	target.Root = v(-3*step, if thrust then -6*load else 8*turn*style.wind, -3*turn)
	target.RHip = v(-9*step, -6*turn, 3*step)
	target.LHip = v(19*step, -5*turn, -3*step)
	target.RKnee = v(-12*load, 0, 0)
	target.LKnee = v(-24*step, 0, 0)
	target.LAnkle = v(9*step, 0, 0)
	target.Neck = (target.Neck or Vector3.zero) + v(4*step, -turn*12, 2*turn)
	local waist = target.Waist
	target.Waist = v(waist.X - 7*follow, waist.Y*style.wind + sign*7*follow, waist.Z - 5*turn)
	if view.class == "Bow" and name == "ArtGale" then
		target.Waist = v(-4, -24, 0)
		target.RShoulder = v(90, 10, 12)
		target.RWrist = v(-85, 0, 0)
		target.LShoulder = v(76 - 36*load, 30, -18)
		target.LElbow = v(38 + 76*load, 0, 0)
	elseif (view.class == "Staff" or view.class == "Catalyst") and name == "ArtGale" then
		target.RShoulder = v(96 + 32*load, -8, 12)
		target.RElbow = v(46*load, 0, 0)
		target.LShoulder = v(84*stroke, 30, -40)
		target.Waist += v(-11*stroke, 0, 3)
	elseif view.class == "Dagger" then
		-- Lead with the elbow and snap the wrist from a low guard.
		target.RElbow = (target.RElbow or Vector3.zero) + v(31*load, 0, 0)
		target.RShoulder += v(-16*load, -4*turn, 16*sign*load)
		target.LShoulder = v(24-42*stroke, 14, -38)
		target.Waist += v(-11*stroke, 0, 7*sign)
	elseif view.class == "Spear" then
		-- Pull the shaft past the ribs, then extend beyond the lead knee.
		target.RElbow = v((if thrust then 119 else 66)*load, 0, 0)
		target.LShoulder = v(68-45*stroke, -38+30*stroke, -13)
		target.LElbow = v(48*load, 0, 0)
		target.Waist += v(-12*stroke, -8*sign*load, 0)
		if not down then target.RWrist = v(-93 + 18*load, 0, 0) end
	elseif view.class=="Warhammer" or view.class=="Axe" or view.class == "Great" or view.class == "Mace" then
		-- The free arm braces the lift and opens as the blade carries through.
		target.LShoulder = v((if down then 140 else 83)*load + 34*stroke, -51*load, -22*stroke)
		target.LElbow = v(65*load, 0, 0)
		target.RShoulder += v(-14*follow, 0, 13*load)
		target.Waist += v(6*load-9*stroke, 0, -6*turn)
	else
		target.RWrist = (target.RWrist or Vector3.zero) + v(-11*follow, 0, 9*turn)
	end
	if charging and t > a.startup then
		local tension = math.clamp((t - a.startup) / (Config.Heavy.maxCharge - a.startup), 0, 1)
		target.RWrist = (target.RWrist or Vector3.zero) + v(math.sin(t * 42) * 4 * tension, 0, 0)
	end
	for joint, degrees in target do
		target[joint] = degrees * weight
	end
	return target, math.min(1, ready * 2) * settle, -style.sink * step * weight
end

-- Reapply only the last rendered pose. The simulation, network clock and
-- locomotion keep advancing and can immediately interrupt the hold.
function Animator.hold(self: Rig)
	for _, joint in self.joints do
		if joint.lastWritten then
			joint.inst.Transform = joint.lastWritten
		end
	end
end

-- Foot planting: returns (pelvis drop, right lift, left lift) in studs.
local function footIK(self: Rig): (number, number, number)
	local params = self.params
	local soleY = self.root.Position.Y - self.root.Size.Y / 2 - self.humanoid.HipHeight
	local function offset(side: number): number
		local origin = self.root.CFrame * CFrame.new(side * 0.5, 0, 0)
		local hit = workspace:Raycast(origin.Position, Vector3.new(0, -(self.humanoid.HipHeight + 3), 0), params)
		return if hit then math.clamp(hit.Position.Y - soleY, -0.8, 0.8) else 0
	end
	local r, l = offset(1), offset(-1)
	local drop = math.min(0, r, l)
	return drop, r - drop, l - drop
end

function Animator.update(self: Rig, dt: number, view: View)
	self.clock += dt
	local root = self.root
	local velocity = root.AssemblyLinearVelocity
	local localVel = root.CFrame:VectorToObjectSpace(Vector3.new(velocity.X, 0, velocity.Z))
	local speed = localVel.Magnitude
	local forward, right = -localVel.Z, localVel.X

	-- Carry the outgoing arm position into a buffered cut. A late press after
	-- returning to idle gets the usual lift from rest.
	local cut = if view.state == "Attack" then view.action else nil
	if cut ~= self.previousCut then
		local chained = (cut == "Light2" and self.previousCut == "Light1")
			or (cut == "Light3" and self.previousCut == "Light2")
		self.carry = if chained then table.clone(self.current) else nil
		self.previousCut = cut
	end
	if view.t >= view.startup then self.carry = nil end
	local target: Pose = {}
	local weight = 0      -- how strongly arm animation is replaced
	local dropTarget = 0
	local spin = Vector3.zero

	local skill=Skills.ById[view.action or ""]
	if view.state=="Casting" and skill then
		local t=view.t-skill.wind
		local beat=math.clamp(math.floor((t+0.06)/skill.gap),0,skill.hits-1)
		local strike=ease((t-beat*skill.gap+0.08)/0.2)
		local turn=(if beat%2==0 then 1 else -1)*(strike*2-1)
		local sweep=math.min(85,skill.arc/2)
		local lift=if view.class=="Bow" then 86 elseif skill.mana>0 then 125 else 95+skill.pose%6*12
		target={Waist=v(-9+18*strike,turn*sweep*0.55,skill.pose%13-6),
			RShoulder=v(lift-strike*49,-turn*sweep*0.7,22+skill.pose%7*5),
			LShoulder=v(if view.class=="Bow" then 90 else 46,-25,-28),
			RElbow=v(if view.class=="Bow" then 100*(1-strike) else 30*(1-strike),0,0),
			RHip=v(-14*strike,0,0),LHip=v(19*strike,0,0)}
		weight=ease(view.t/skill.wind)* (1-ease((t-(skill.hits-1)*skill.gap-0.12)/skill.recovery))
		dropTarget=-0.16*weight
	elseif view.state == "Attack" or view.state == "Charge" then
		target, weight, dropTarget = attackPose(view)
	elseif view.state == "Parry" then
		local snap = math.sin(math.pi * math.clamp(view.t / Config.Parry.window, 0, 1))
		target, weight = table.clone(GUARD), 1
		target.Waist = v(-9*snap, 15-39*snap, 6*snap)
		target.LShoulder = v(35+49*snap, -70+48*snap, -24*snap)
		target.LElbow = v(65-41*snap, 0, 0)
		target.RShoulder = v(25, 15-30*snap, 24*snap)
		dropTarget = -0.14*snap
	elseif view.state == "Block" or view.state == "BlockStun" then
		target, weight = table.clone(GUARD), 1
		if view.state == "BlockStun" then
			local kick = math.max(0, 1 - view.t / Config.Block.stun)
			target.Waist = v(18 * kick, 15, 0)
			target.LShoulder = v(35 - 20 * kick, -70, 0)
		end
	elseif view.state == "Stagger" then
		target, weight = table.clone(STAGGER), 1
	elseif view.state == "Drink" then
		-- The vial comes up with the free hand, head tipped back.
		local lift = math.clamp(view.t / Config.Flask.healAt, 0, 1)
		target = { LShoulder = v(95, -25, 0) * lift, LElbow = v(110, 0, 0) * lift, Neck = v(18, 0, 0) * lift }
		weight = lift
	elseif view.state == "Dodge" and view.t < (view.travel or Config.Dodge.travel) then
		local x = math.clamp(view.t / (view.travel or Config.Dodge.travel), 0, 1)
		local curl = math.sin(x * math.pi)
		if view.airDash then
			target = { Root = v(-26, 0, -8)*curl, Waist = v(-14, -13, 0)*curl, Neck = v(23, 0, 0)*curl,
				RShoulder = v(-50, 15, 32)*curl, LShoulder = v(-35, -10, -24)*curl,
				RHip = v(-24, 0, 0)*curl, LHip = v(62, 0, 0)*curl, LKnee = v(-91, 0, 0)*curl }
			weight = curl
		elseif view.action == "Backstep" or view.action == "Stumble" then
			local stumble = view.action == "Stumble"
			target = { Root = v(if stumble then -26 else 14, 0, 0)*curl, RHip = v(36,0,0)*curl,
				LHip = v(-18,0,0)*curl, RKnee = v(-52,0,0)*curl, LKnee = v(-28,0,0)*curl,
				RShoulder = v(15,0,38)*curl, LShoulder = v(25,0,-29)*curl }
			weight = curl
			dropTarget = (if stumble then -0.55 else 0.16)*curl
		else
			-- Tumble toward the travel direction. Applied after smoothing so 360 degrees never unwinds.
			local d = root.CFrame:VectorToObjectSpace(view.dodgeDir)
			local turned = (x * x * (3 - 2 * x)) * 360
			-- One axis-angle rotation avoids a diagonal roll unwinding on two Euler axes.
			spin = v(d.Z, 0, -d.X) * turned
			target = { Waist = v(-35, 0, 0) * curl, Neck = v(-25, 0, 0) * curl,
				RShoulder = v(70, 0, 0) * curl, LShoulder = v(70, 0, 0) * curl, RElbow = v(90, 0, 0) * curl, LElbow = v(90, 0, 0) * curl,
				RHip = v(95, 0, 0) * curl, LHip = v(80, 0, 0) * curl, RKnee = v(-115, 0, 0) * curl, LKnee = v(-105, 0, 0) * curl }
			weight = curl
			dropTarget = -1.3 * curl
		end
	elseif view.state == "Slide" then
		target = { Root = v(22,0,0), Waist = v(-8,0,0), Neck = v(-12,0,0), RHip = v(75,0,0), LHip = v(35,0,0),
			RKnee = v(-8,0,0), LKnee = v(-85,0,0), LShoulder = v(-35,0,-30), RShoulder = v(-10,0,25) }
		dropTarget = -1.2
	end

	-- Velocity lean, directional strafing and weapon sway (additive).
	local grounded = self.humanoid.FloorMaterial ~= Enum.Material.Air
	local yaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)
	local turn = math.atan2(math.sin(yaw - self.lastYaw), math.cos(yaw - self.lastYaw)) / math.max(dt, 1 / 240)
	self.lastYaw = yaw
	self.sway += (math.clamp(turn * 3, -18, 18) - self.sway) * math.min(1, dt * 8)

	local strafeYaw = 0
	if view.strafe and speed > 2 and view.state ~= "Dodge" then
		local angle = math.deg(math.atan2(right, math.abs(forward)))
		strafeYaw = math.clamp(angle, -50, 50) * (if forward < -1 then -1 else 1)
	end
	local leanGoal = v(-math.clamp(forward * 0.45, -8, 11), strafeYaw, -math.clamp(right * 0.4, -9, 9))
	self.lean = self.lean:Lerp(leanGoal, math.min(1, dt * 10))

	local function add(name: string, value: Vector3)
		target[name] = (target[name] or Vector3.zero) + value
	end
	add("Root", v(self.lean.X * 0.5, -self.lean.Y, self.lean.Z * 0.5))
	add("Waist", v(self.lean.X * 0.5, self.lean.Y, self.lean.Z * 0.5))
	add("Neck", v(-self.lean.X * 0.4, 0, -self.lean.Z * 0.5))
	local bob = math.sin(self.clock * (if speed > 1 then 9 else 2))
	add("RShoulder", v(bob * (if speed > 1 then 3 else 1.2), self.sway * 0.5, 0))
	add("RWrist", v(bob * 2, self.sway, 0))

	-- Foot IK only while standing still on the ground.
	if not self.r6 and grounded and speed < 1 and view.state ~= "Dodge" and view.state ~= "Slide" then
		local drop, r, l = footIK(self)
		self.feet = self.feet:Lerp(v(drop, r, l), math.min(1, dt * 10))
	else
		self.feet = self.feet:Lerp(Vector3.zero, math.min(1, dt * 10))
	end
	local legLength = 2
	for _, side in { { "R" :: any, self.feet.Y :: any }, { "L" :: any, self.feet.Z :: any } } do
		local prefix, lift = (side[1] :: any) :: string, (side[2] :: any) :: number
		if lift > 0.02 then
			local bend = math.deg(math.acos(math.clamp(1 - lift / legLength, -1, 1)))
			add(prefix .. "Hip", v(bend, 0, 0))
			add(prefix .. "Knee", v(-2 * bend, 0, 0))
			add(prefix .. "Ankle", v(bend, 0, 0))
		end
	end

	if view.reaction then
		add("Waist", view.reaction)
		add("Neck", view.reaction * 0.52)
		add("RShoulder", view.reaction * 0.4)
		add("LShoulder", view.reaction * 0.4)
	end

	-- R6 has no elbows or wrists, so fold part of them into the shoulders.
	if self.r6 then
		add("Root", (target.Waist or Vector3.zero) * 0.78)
		add("RShoulder", ((target.RElbow or Vector3.zero) + (target.RWrist or Vector3.zero)) * 0.25)
		local elbow: Vector3 = target.LElbow or Vector3.zero
		add("LShoulder", elbow * 0.5)
	end

	if self.carry then
		local remaining = 1 - ease(view.t / math.max(0.001, view.startup))
		for _, arm in ARMS do
			add(arm, (self.carry[arm] or Vector3.zero) * remaining)
		end
		local pivot = if self.r6 then "Root" else "Waist"
		add(pivot, (self.carry[pivot] or Vector3.zero) * (remaining * 0.85))
		weight = math.max(weight, (self.weights.RShoulder or 0) * remaining)
	end
	self.drop += (dropTarget + self.feet.X - self.drop) * math.min(1, dt * 14)
	local smooth = math.min(1, dt * (if view.state == "Attack" then 45 else 18))
	for name, joint in self.joints do
		local value = (self.current[name] or Vector3.zero):Lerp(target[name] or Vector3.zero, smooth)
		self.current[name] = value
		local override = 0
		if table.find(ARMS, name) then
			local w = self.weights[name] or 0
			w += (weight - w) * math.min(1, dt * 20)
			self.weights[name] = w
			override = w * Config.ProceduralArmWeight
		end
		write(joint, value, if name == "Root" then v(0, self.drop, 0) else Vector3.zero, override, if name == "Root" then spin else nil)
	end
end

return Animator
