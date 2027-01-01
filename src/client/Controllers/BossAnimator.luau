--!strict
-- Procedural Motor6D posing for the Colossus, timed against the server clock.
local SoundController = require(script.Parent.SoundController)

type Pose = { [string]: Vector3 } -- degrees: x pitch (+ raises forward), y yaw (+ left), z roll

export type Rig = {
	model: Model,
	motors: { [string]: Motor6D },
	current: Pose,
	stride: number,
	step: number,
}

local JOINTS = { "Waist", "Neck", "RightShoulder", "LeftShoulder", "RightHip", "LeftHip" }
local v = Vector3.new

local ATTACKS: { [string]: { Pose } } = { -- { windup, follow-through }
	Sweep = {
		{ Waist = v(0, -55, 0), RightShoulder = v(85, -55, 0), LeftShoulder = v(30, 0, -30) },
		{ Waist = v(-8, 55, 0), RightShoulder = v(75, 60, 0), LeftShoulder = v(-25, 0, -35) },
	},
	Backhand = {
		{ Waist = v(0, 55, 0), RightShoulder = v(90, 70, 0), LeftShoulder = v(-10, 0, -30) },
		{ Waist = v(-8, -55, 0), RightShoulder = v(75, -60, 0), LeftShoulder = v(35, 0, -20) },
	},
	Overhead = {
		{ Waist = v(18, 0, 0), RightShoulder = v(175, 0, 0), LeftShoulder = v(165, 0, 0), Neck = v(-12, 0, 0) },
		{ Waist = v(-38, 0, 0), RightShoulder = v(30, 0, 0), LeftShoulder = v(40, 0, 0), Neck = v(20, 0, 0) },
	},
	Slam = {
		{ Waist = v(22, 0, 0), RightShoulder = v(170, 0, 25), LeftShoulder = v(170, 0, -25), Neck = v(-18, 0, 0) },
		{ Waist = v(-45, 0, 0), RightShoulder = v(25, 0, 10), LeftShoulder = v(55, 0, -10), Neck = v(25, 0, 0),
			RightHip = v(35, 0, 0), LeftHip = v(-20, 0, 0) },
	},
	Raise = {
		{ Waist = v(8, 15, 0), LeftShoulder = v(170, 0, -15), RightShoulder = v(20, 0, 20), Neck = v(-20, 0, 0) },
		{ Waist = v(-12, -10, 0), LeftShoulder = v(60, 0, -10), RightShoulder = v(10, 0, 15), Neck = v(10, 0, 0) },
	},
}

local HELD: { [string]: Pose } = {
	Detect = { Neck = v(-15, 0, 0), RightShoulder = v(40, 0, 15), LeftShoulder = v(10, 0, -15) },
	Roar = { Waist = v(20, 0, 0), Neck = v(-35, 0, 0), RightShoulder = v(60, 0, 75), LeftShoulder = v(60, 0, -75) },
	Stun = { Waist = v(-40, 12, 0), Neck = v(-25, 0, 0), RightShoulder = v(15, 0, 10), LeftShoulder = v(35, 0, -5),
		RightHip = v(70, 0, 0), LeftHip = v(-25, 0, 0) },
	Dead = { Waist = v(-75, 25, 10), Neck = v(-40, 30, 0), RightShoulder = v(-10, 0, 60), LeftShoulder = v(20, 0, -50),
		RightHip = v(85, 0, 15), LeftHip = v(80, 0, -20) },
}

local BossAnimator = {}

function BossAnimator.new(model: Model): Rig?
	local motors: { [string]: Motor6D } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	for _, name in JOINTS do
		if not motors[name] then
			return nil -- still replicating
		end
	end
	return { model = model, motors = motors, current = {}, stride = 0, step = 0 }
end

local function lerpPose(a: Pose, b: Pose, alpha: number): Pose
	local out: Pose = {}
	for _, name in JOINTS do
		out[name] = (a[name] or Vector3.zero):Lerp(b[name] or Vector3.zero, alpha)
	end
	return out
end

function BossAnimator.update(rig: Rig, dt: number)
	local model = rig.model
	local poseName = model:GetAttribute("OZ_BossPose")
	local windup = model:GetAttribute("OZ_BossWindup")
	local start = model:GetAttribute("OZ_BossStart")
	local root = model.PrimaryPart
	if type(poseName) ~= "string" or type(windup) ~= "number" or type(start) ~= "number" or not root then
		return
	end
	local t = math.max(0, workspace:GetServerTimeNow() - start)
	local target: Pose = {}
	local sharpness = 6

	local attack = ATTACKS[poseName]
	if attack then
		if t < windup then
			local x = math.clamp(t / math.max(0.05, windup * 0.75), 0, 1)
			target = lerpPose({}, attack[1], 1 - (1 - x) ^ 2)
			sharpness = 14
		elseif t < windup + 0.5 then
			target = lerpPose(attack[1], attack[2], math.clamp((t - windup) / 0.14, 0, 1))
			sharpness = 40
		else
			target = lerpPose(attack[2], {}, math.clamp((t - windup - 0.5) / 0.8, 0, 1))
		end
	elseif HELD[poseName] then
		target = table.clone(HELD[poseName])
		if poseName == "Roar" then
			target.Neck += v(0, math.sin(t * 30) * 4, 0)
		end
	end

	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	if (poseName == "Walk" or poseName == "Idle") and speed > 1 then
		rig.stride += dt * speed * 0.38
		local swing = math.sin(rig.stride)
		target.RightHip = v(swing * 28, 0, 0)
		target.LeftHip = v(-swing * 28, 0, 0)
		target.LeftShoulder = v(swing * 16, 0, -8)
		target.RightShoulder = v(-swing * 8 + 12, 0, 8)
		local footfall = math.floor(rig.stride / math.pi)
		if footfall ~= rig.step then
			rig.step = footfall
			SoundController.play("Footstep", root.Position - Vector3.new(0, 9, 0))
		end
	elseif poseName == "Walk" or poseName == "Idle" then
		target.Waist = v(math.sin(os.clock() * 1.6) * 3, 0, 0)
		target.RightShoulder = v(8, 0, 8)
		target.LeftShoulder = v(0, 0, -8)
	end

	local blend = math.min(1, dt * sharpness)
	for _, name in JOINTS do
		local value = (rig.current[name] or Vector3.zero):Lerp(target[name] or Vector3.zero, blend)
		rig.current[name] = value
		rig.motors[name].Transform = CFrame.fromEulerAnglesYXZ(math.rad(value.X), math.rad(value.Y), math.rad(value.Z))
	end
end

return BossAnimator
