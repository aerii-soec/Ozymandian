--!strict
-- SpatialQuery hit detection.
--  * Server: sweeps a box volume along the attack arc (GetPartBoundsInBox). Reach is measured
--    from the weapon attachments because client-side procedural poses never reach the server.
--  * Client: blockcasts the real blade attachments frame to frame for instant predicted feedback.
local Config = require(script.Parent.Parent.Config.CombatConfig)

local HitboxService = {}

function HitboxService.bladePoints(character: Model): { Attachment }
	local points: { Attachment } = {}
	local weapon = character:FindFirstChild("OzWeapon")
	if weapon then
		for _, d in weapon:GetDescendants() do
			if d:IsA("Attachment") and string.match(d.Name, "^DmgPoint%d+$") then
				table.insert(points, d)
			end
		end
	end
	table.sort(points, function(a, b)
		return (a.Name :: string) < (b.Name :: string)
	end)
	return points
end

function HitboxService.measureReach(character: Model): number
	local points = HitboxService.bladePoints(character)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if #points == 0 or not hand or not hand:IsA("BasePart") then
		return Config.Weapon.fallbackReach
	end
	local longest = 0
	for _, point in points do
		longest = math.max(longest, (point.WorldPosition - hand.Position).Magnitude)
	end
	return math.clamp(longest + Config.Weapon.armLength, 4, 10)
end

local function owningModel(part: BasePart, candidates: { [Model]: boolean }): Model?
	local node: Instance? = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and candidates[node] then
			return node
		end
		node = node.Parent
	end
	return nil
end

-- Sweep between two progress values of the active window. Sub-steps prevent tunnelling.
function HitboxService.sweep(root: BasePart, attack: Config.Attack, reach: number, fromAlpha: number, toAlpha: number, targets: { Model }): { [Model]: BasePart }
	local found: { [Model]: BasePart } = {}
	if #targets == 0 then
		return found
	end
	local candidates: { [Model]: boolean } = {}
	for _, model in targets do
		candidates[model] = true
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = (targets :: any) :: { Instance }

	local length = reach + attack.reachBonus
	local travel = math.max(math.abs(attack.yawTo - attack.yawFrom), math.abs(attack.pitchTo - attack.pitchFrom))
	local steps = math.max(1, math.ceil(travel * (toAlpha - fromAlpha) / 12))
	local flatLook = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local base = CFrame.lookAt(root.Position, root.Position + (if flatLook.Magnitude > 0.01 then flatLook else -Vector3.zAxis))

	for i = 0, steps do
		local alpha = fromAlpha + (toAlpha - fromAlpha) * i / steps
		local yaw = math.rad(attack.yawFrom + (attack.yawTo - attack.yawFrom) * alpha)
		local pitch = math.rad(attack.pitchFrom + (attack.pitchTo - attack.pitchFrom) * alpha)
		local box = base * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0, -length / 2)
		local size = Vector3.new(Config.Weapon.width, Config.Weapon.height, length)
		for _, part in workspace:GetPartBoundsInBox(box, size, params) do
			local model = owningModel(part, candidates)
			if model and not found[model] then
				found[model] = part
			end
		end
	end
	return found
end

export type Trace = {
	points: { Attachment },
	last: { [Attachment]: Vector3 },
	hit: { [Instance]: boolean },
	params: RaycastParams,
}

function HitboxService.newTrace(character: Model): Trace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	return { points = HitboxService.bladePoints(character), last = {}, hit = {}, params = params }
end

function HitboxService.resetTrace(trace: Trace)
	table.clear(trace.hit)
	table.clear(trace.last)
end

-- Returns at most one new (model, contact position) per blade point per frame.
function HitboxService.stepTrace(trace: Trace, onHit: (Model, Vector3) -> ())
	for _, point in trace.points do
		local now = point.WorldPosition
		local from = trace.last[point]
		trace.last[point] = now
		if not from or (now - from).Magnitude < 0.05 then
			continue
		end
		local result = workspace:Blockcast(CFrame.new(from), Vector3.one * 0.5, now - from, trace.params)
		if not result then
			continue
		end
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		while model and not model:FindFirstChildOfClass("Humanoid") do
			model = model:FindFirstAncestorOfClass("Model")
		end
		if model and not trace.hit[model] then
			trace.hit[model] = true
			onHit(model, result.Position)
		end
	end
end

function HitboxService.isFacing(root: BasePart, point: Vector3, arc: number): boolean
	local to = (point - root.Position) * Vector3.new(1, 0, 1)
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if to.Magnitude < 0.01 or look.Magnitude < 0.01 then
		return true
	end
	return look.Unit:Dot(to.Unit) >= math.cos(math.rad(arc / 2))
end

function HitboxService.hasLineOfSight(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return workspace:Raycast(from, to - from, params) == nil
end

return HitboxService
