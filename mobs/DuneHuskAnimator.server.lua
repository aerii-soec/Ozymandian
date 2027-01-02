-- Script placed inside the imported Dune Husk Model. Animation only; it deals no damage.
-- Your NPC code sets the model attribute "Dead" and fires the BindableEvents "Attack" and "Hit".
local RunService = game:GetService("RunService")
local model = script.Parent
local root = model.PrimaryPart -- the part your movement code drives

local IDS = { Idle = "", Shamble = "", Pursue = "", Swipe = "", Hit = "", Death = "" } -- published IDs
local HEIGHT = model:GetExtentsSize().Y -- approximate; replace with the visible height if needed
-- speed each gait was authored for, in studs/s per stud of height
local GAIT = { Shamble = 0.17, Pursue = 0.42 }

local controller = model:FindFirstChildOfClass("Humanoid")
	or model:FindFirstChildOfClass("AnimationController")
	or Instance.new("AnimationController", model)
local animator = controller:FindFirstChildOfClass("Animator") or Instance.new("Animator", controller)

local PRIORITY = {
	Idle = Enum.AnimationPriority.Idle,
	Shamble = Enum.AnimationPriority.Movement,
	Pursue = Enum.AnimationPriority.Movement,
	Swipe = Enum.AnimationPriority.Action,
	Hit = Enum.AnimationPriority.Action2,
	Death = Enum.AnimationPriority.Action3,
}
local tracks = {}
for name, id in IDS do
	if id == "" then warn("DuneHusk: no asset ID for " .. name) continue end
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
event("Attack"):Connect(function()
	if not dead() and tracks.Swipe and not tracks.Swipe.IsPlaying then tracks.Swipe:Play(0.1) end
end)
event("Hit"):Connect(function()
	local attacking = tracks.Swipe and tracks.Swipe.IsPlaying
	if not dead() and not attacking and tracks.Hit then tracks.Hit:Play(0.05) end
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
	-- two thresholds per change stop the gaits from flickering
	local now = "Idle"
	if rel > (state == "Pursue" and 0.25 or 0.30) then now = "Pursue"
	elseif rel > (state == "Idle" and 0.06 or 0.03) then now = "Shamble" end
	if now ~= state then
		if state and tracks[state] then tracks[state]:Stop(0.2) end
		if tracks[now] then tracks[now]:Play(0.2) end
		state = now
	end
	if GAIT[state] and tracks[state] then
		tracks[state]:AdjustSpeed(math.clamp(rel / GAIT[state], 0.5, 1.8))
	end
end)
model.Destroying:Once(function() conn:Disconnect() end)
