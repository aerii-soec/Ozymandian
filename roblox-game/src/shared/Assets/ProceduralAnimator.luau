--!strict
-- Layered procedural posing on top of the default Animator.
-- Works with Motor6D (R6, legacy R15) and AnimationConstraint (current R15), using .Transform only.
-- Call :update() from RunService.PreSimulation, after the Animator has written its pose.
local Config = require(script.Parent.Parent.Config.CombatConfig)

export type View = {
	speed: number?, -- weapon animation speed
	state: string,
	action: string?,
	t: number,            -- seconds in the current state
	startup: number,      -- attack startup (varies with heavy charge)
	dodgeDir: Vector3,    -- world space
	strafe: boolean,      -- facing locked to the camera
}

type Joint = { inst: any, lastWritten: CFrame?, base: CFrame }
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
	lean: Vector3, lastYaw: number, sway: number, clock: number, feet: Vector3,
}, Animator))

function Animator.new(character: Model): Rig?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return nil end
	local joints: { [string]: Joint } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			local part1 = (d :: any).Part1
			if part1 and part1.Parent == character then
				local logical = (PART_TO_JOINT :: any)[part1.Name]
				if logical then joints[logical] = { inst = d, lastWritten = nil, base = CFrame.identity } end
			end
		end
	end
	if not joints.RShoulder then return nil end
	return setmetatable({
		character = character, root = root, humanoid = humanoid, joints = joints,
		r6 = humanoid.RigType == Enum.HumanoidRigType.R6,
		current = {}, weights = {}, drop = 0, lean = Vector3.zero, lastYaw = 0, sway = 0, clock = 0, feet = Vector3.zero,
	}, Animator)
end

local function nearly(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-4
		and (a.LookVector - b.LookVector).Magnitude < 1e-4
		and (a.UpVector - b.UpVector).Magnitude < 1e-4
end

-- Rotate/translate a joint in parent space, keeping (1 - override) of the base animation.
local function write(joint: Joint, degrees: Vector3, offset: Vector3, override: number)
	local inst = joint.inst
	local current: CFrame = inst.Transform
	-- If nobody rewrote Transform since our last frame, reuse the stored base (no accumulation).
	if not (joint.lastWritten and nearly(current, joint.lastWritten)) then
		joint.base = current
	end
	local c0: CFrame = inst.C0
	local frame: CFrame = c0.Rotation
	local spin = CFrame.fromEulerAnglesYXZ(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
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

local function attackPose(view: View): (Pose, number)
	local name = view.action or "Light1"
	local keys = SWINGS[name] or SWINGS.Light1
	local a = Config.Attacks[name] or Config.Attacks.Light1
	local t = view.t
	local speed = view.speed or 1
	local active, recovery = a.active / speed, a.recovery / speed
	if t < view.startup then
		local x = math.clamp(t / view.startup, 0, 1)
		return blendPose({}, keys[1], 1 - (1 - x) ^ 2), math.min(x * 2, 1)
	elseif t < view.startup + active then
		local x = (t - view.startup) / active
		return blendPose(keys[1], keys[2], x * x * (3 - 2 * x)), 1
	end
	local x = math.clamp((t - view.startup - active) / recovery, 0, 1)
	local back = math.max(0, (x - 0.35) / 0.65)
	return blendPose(keys[2], {}, back), 1 - back
end

-- Foot planting: returns (pelvis drop, right lift, left lift) in studs.
local function footIK(self: Rig): (number, number, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { self.character }
	params.RespectCanCollide = true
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

	local target: Pose = {}
	local weight = 0      -- how strongly arm animation is replaced
	local dropTarget = 0
	local spin = Vector3.zero

	if view.state == "Attack" then
		target, weight = attackPose(view)
	elseif view.state == "Charge" then
		local x = math.clamp(view.t / Config.Attacks.Heavy.startup, 0, 1)
		target, weight = blendPose({}, SWINGS.Heavy[1], x), x
		if view.t > Config.Attacks.Heavy.startup then
			target.RWrist = v(math.sin(self.clock * 45) * 5, 0, 0) -- full-charge tremble
		end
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
	elseif view.state == "Dodge" and view.t < Config.Dodge.travel then
		local x = math.clamp(view.t / Config.Dodge.travel, 0, 1)
		local curl = math.sin(x * math.pi)
		-- Tumble toward the travel direction. Applied after smoothing so 360 degrees never unwinds.
		local d = root.CFrame:VectorToObjectSpace(view.dodgeDir)
		local turned = (x * x * (3 - 2 * x)) * 360
		spin = v(d.Z * turned, 0, -d.X * turned)
		target = { Waist = v(-35, 0, 0) * curl, Neck = v(-25, 0, 0) * curl,
			RShoulder = v(70, 0, 0) * curl, LShoulder = v(70, 0, 0) * curl, RElbow = v(90, 0, 0) * curl, LElbow = v(90, 0, 0) * curl,
			RHip = v(95, 0, 0) * curl, LHip = v(80, 0, 0) * curl, RKnee = v(-115, 0, 0) * curl, LKnee = v(-105, 0, 0) * curl }
		weight = curl
		dropTarget = -1.3 * curl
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

	-- R6 has no elbows or wrists, so fold part of them into the shoulders.
	if self.r6 then
		add("RShoulder", ((target.RElbow or Vector3.zero) + (target.RWrist or Vector3.zero)) * 0.25)
		local elbow: Vector3 = target.LElbow or Vector3.zero
		add("LShoulder", elbow * 0.5)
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
		local posed = if name == "Root" then value + spin else value
		write(joint, posed, if name == "Root" then v(0, self.drop, 0) else Vector3.zero, override)
	end
end

return Animator
