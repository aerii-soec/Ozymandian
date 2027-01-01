--!strict
-- Spring-driven screen shake and FOV, layered after the default camera each frame.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Spring = require(ReplicatedStorage.Ozymandian.Shared.Util.Spring)

local BINDING = "OzCamera"

local pitch = Spring.new(420, 0.28)
local yaw = Spring.new(380, 0.3)
local roll = Spring.new(300, 0.35)
local punch = Spring.new(220, 0.7)
local baseFov = 70
local goalFov = 70

local offset = CFrame.identity
local pull, pullGoal = 0, 0

local CameraController = {}

-- The current shake, for cameras that write their own CFrame (lock-on).
function CameraController.offset(): CFrame
	return offset
end

-- strength: 0..1
function CameraController.shake(strength: number)
	local function kick(): number
		return (if math.random() < 0.5 then -1 else 1) * (0.6 + math.random() * 0.4) * strength
	end
	Spring.impulse(pitch, kick() * 1.1)
	Spring.impulse(yaw, kick() * 0.9)
	Spring.impulse(roll, kick() * 1.3)
end

function CameraController.punch(degrees: number)
	Spring.impulse(punch, degrees * 16)
end

-- A cleave can hit several victims on one frame. Apply only the extra weight
-- of a stronger contact in that interval, keeping lock-on readable.
local impactAt, impactWeight = -1, 0
function CameraController.impact(source: Vector3, strength: number, degrees: number)
	local camera = workspace.CurrentCamera
	if not camera or strength <= 0 then return end
	local now = os.clock()
	if now - impactAt >= 0.075 then impactAt, impactWeight = now, 0 end
	if strength <= impactWeight then return end
	local extra = strength - impactWeight
	impactWeight = strength
	local toSource = camera.CFrame:PointToObjectSpace(source)
	local side = math.clamp(toSource.X / math.max(4, math.abs(toSource.Z)*0.32), -1, 1)
	Spring.impulse(pitch, extra * (if degrees > 0 then -0.92 else 0.76))
	Spring.impulse(yaw, -side * extra * 0.78)
	Spring.impulse(roll, -side * extra * 0.96)
	CameraController.punch(degrees * extra / strength)
end

function CameraController.setFov(fov: number)
	goalFov = fov
end

-- Extra distance behind the usual viewpoint, eased in and out (colossal foes in open terrain).
function CameraController.setPull(studs: number)
	pullGoal = studs
end

function CameraController.Init() end

function CameraController.Start()
	RunService:BindToRenderStep(BINDING, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		pull += (pullGoal - pull) * math.min(1, dt * 2)
		offset = CFrame.Angles(Spring.step(pitch, dt), Spring.step(yaw, dt), Spring.step(roll, dt))
		if pull > 0.05 then
			offset = CFrame.new(0, pull * 0.18, pull) * offset
		end
		camera.CFrame *= offset
		baseFov += (goalFov - baseFov) * math.min(1, dt * 7)
		camera.FieldOfView = baseFov + Spring.step(punch, dt)
	end)
end

function CameraController.Destroy()
	RunService:UnbindFromRenderStep(BINDING)
end

return CameraController
