-- Script placed inside the imported scarab Model. Animation only; it deals no damage.
-- Your NPC code sets the model attribute "Dead" and fires the BindableEvents "Attack" and "Hit".
local RunService = game:GetService("RunService")
local model = script.Parent
local root = model.PrimaryPart -- the part your movement code drives

local IDS = { Idle = "", Walk = "", Attack = "", Hit = "", Death = "" } -- paste your published IDs
local WIDTH = model:GetExtentsSize().X -- approximate, used to match stride to speed
local WALK_SPEED_PER_STUD = 0.25 -- (0.12 stride / (0.6 * 0.8 s)) over a 1.0 wide model

local controller = model:FindFirstChildOfClass("Humanoid")
	or model:FindFirstChildOfClass("AnimationController")
	or Instance.new("AnimationController", model)
local animator = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator", controller)

local tracks = {}
for name, id in IDS do
	if id == "" then warn("Scarab: no asset ID for " .. name) continue end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local t = animator:LoadAnimation(anim)
	t.Looped = name == "Idle" or name == "Walk"
	t.Priority = (name == "Idle" and Enum.AnimationPriority.Idle)
		or (name == "Walk" and Enum.AnimationPriority.Movement)
		or (name == "Hit" and Enum.AnimationPriority.Action2)
		or (name == "Death" and Enum.AnimationPriority.Action3)
		or Enum.AnimationPriority.Action
	tracks[name] = t
end

local function play(name, fade) if tracks[name] then tracks[name]:Play(fade) end end
local function stop(name, fade) if tracks[name] then tracks[name]:Stop(fade) end end
local function dead() return model:GetAttribute("Dead") == true end

local function event(name)
	local e = model:FindFirstChild(name) or Instance.new("BindableEvent")
	e.Name, e.Parent = name, model
	return e.Event
end
event("Attack"):Connect(function()
	if not dead() then play("Attack", 0.08) end
end)
event("Hit"):Connect(function()
	-- a committed attack is not interrupted by a light hit
	local attacking = tracks.Attack and tracks.Attack.IsPlaying
	if not dead() and not attacking then play("Hit", 0.05) end
end)
model:GetAttributeChangedSignal("Dead"):Connect(function()
	if not dead() then stop("Death", 0) return end
	for name in tracks do if name ~= "Death" then stop(name, 0.1) end end
	local d = tracks.Death
	if d then
		d:Play(0.1)
		d:GetMarkerReachedSignal("Settled"):Once(function() d:AdjustSpeed(0) end)
	end
end)

local moving = nil
local conn = RunService.Heartbeat:Connect(function()
	if dead() then moving = nil return end
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local now = speed > (moving and 0.3 or 0.8)
	if now ~= moving then
		moving = now
		stop(now and "Idle" or "Walk", 0.2)
		play(now and "Walk" or "Idle", 0.2)
	end
	local walk = tracks.Walk
	if walk and moving then
		walk:AdjustSpeed(math.clamp(speed / (WALK_SPEED_PER_STUD * WIDTH), 0.5, 2.5))
	end
end)
model.Destroying:Once(function() conn:Disconnect() end)
