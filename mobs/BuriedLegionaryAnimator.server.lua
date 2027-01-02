-- Script placed inside the imported Buried Legionary Model. Animation only; it deals no damage.
-- Your NPC code sets the attributes "Dead" and "Combat" and fires "Attack", "HeavyAttack" and "Hit".
local RunService = game:GetService("RunService")
local model = script.Parent
local root = model.PrimaryPart -- the part your movement code drives

local IDS = { Idle = "", Walk = "", Advance = "", Thrust = "", HeavyThrust = "", Hit = "", Death = "" } -- published IDs
local HEIGHT = model:GetExtentsSize().Y -- approximate; replace with the visible height if needed
-- speed each gait was authored for, in studs/s per stud of height
local GAIT = { Walk = 0.22, Advance = 0.30 }

local controller = model:FindFirstChildOfClass("Humanoid")
	or model:FindFirstChildOfClass("AnimationController")
	or Instance.new("AnimationController", model)
local animator = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator", controller)

local PRIORITY = {
	Idle = Enum.AnimationPriority.Idle,
	Walk = Enum.AnimationPriority.Movement,
	Advance = Enum.AnimationPriority.Movement,
	Thrust = Enum.AnimationPriority.Action,
	HeavyThrust = Enum.AnimationPriority.Action,
	Hit = Enum.AnimationPriority.Action2,
	Death = Enum.AnimationPriority.Action3,
}
local tracks = {}
for name, id in IDS do
	if id == "" then warn("Legionary: no asset ID for " .. name) continue end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local t = animator:LoadAnimation(anim)
	t.Looped = name == "Idle" or GAIT[name] ~= nil
	t.Priority = PRIORITY[name]
	tracks[name] = t
end

local function dead() return model:GetAttribute("Dead") == true end
local function event(name)
	local e = model:FindFirstChild(name) or Instance.new("BindableEvent")
	e.Name, e.Parent = name, model
	return e.Event
end
local function attacking()
	return (tracks.Thrust and tracks.Thrust.IsPlaying) or (tracks.HeavyThrust and tracks.HeavyThrust.IsPlaying)
end
local function attack(name)
	if not dead() and not attacking() and tracks[name] then tracks[name]:Play(0.1) end
end
event("Attack"):Connect(function() attack("Thrust") end)
event("HeavyAttack"):Connect(function() attack("HeavyThrust") end)
event("Hit"):Connect(function()
	if not dead() and not attacking() and tracks.Hit then tracks.Hit:Play(0.05) end
end)
model:GetAttributeChangedSignal("Dead"):Connect(function()
	local d = tracks.Death
	if not dead() then if d then d:Stop(0) end return end
	for name, t in tracks do if name ~= "Death" then t:Stop(0.15) end end
	if d then
		d:Play(0.15)
		d:GetMarkerReachedSignal("Settled"):Once(function() d:AdjustSpeed(0) end)
	end
end)

local state
local conn = RunService.Heartbeat:Connect(function()
	if dead() then state = nil return end
	local v = root.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local rel = speed / HEIGHT
	local moving = rel > ((state == "Walk" or state == "Advance") and 0.03 or 0.06)
	-- Advance is the combat stance; it holds its guard pose when standing still
	local now = model:GetAttribute("Combat") and "Advance" or (moving and "Walk" or "Idle")
	if now ~= state then
		if state and tracks[state] then tracks[state]:Stop(0.2) end
		if tracks[now] then tracks[now]:Play(0.2) end
		state = now
	end
	if GAIT[state] and tracks[state] then
		local rate = rel > 0.03 and math.clamp(rel / GAIT[state], 0.5, 1.8) or 0
		tracks[state]:AdjustSpeed(rate)
	end
end)
model.Destroying:Once(function() conn:Disconnect() end)
