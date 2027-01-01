--!strict
-- Souls-like lock-on. Selection is purely local; the server never trusts a target id, only its own geometry.
--  Toggle: Q / Tab / Middle Mouse / R3, the touch LOCK button, or tapping a target.
--  Switch: mouse wheel or flick, right-stick flick, or a horizontal swipe on the right half.
--  Priority: line of sight, then screen alignment (dot product) weighed with distance.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Config = require(Shared.Config.WorldConfig)
local LockMath = require(Shared.LockOn.LockMath)
local Janitor = require(Shared.Util.Janitor)
local CameraController = require(script.Parent.CameraController)
local HudController = require(script.Parent.UI.HUDController)
local SoundController = require(script.Parent.SoundController)
local LockState = require(script.Parent.LockState)

local ACTION = "OzLockOn"
local GOLD = Color3.fromRGB(240, 204, 120)
local FLAT = Vector3.new(1, 0, 1)

type Candidate = {
	part: BasePart, model: Instance, title: string, enemy: boolean,
	acquire: number, breakAt: number, bonus: number,
}

local player = Players.LocalPlayer
local janitor = Janitor.new()
local session = Janitor.new() -- everything belonging to the current lock
local current: Candidate? = nil
local smoothed = CFrame.identity
local blockedSince: number? = nil
local deadSince: number? = nil
local lastSwitch = 0
local flick = 0
local flickAt = 0
local mouseX: number? = nil
local stickArmed = true
local swipes: { [InputObject]: number } = {}

local LockOnController = {}

local function body(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return character, nil, nil
	end
	return character, root, humanoid
end

local function inCourt(position: Vector3): boolean
	if not Release.legacyCourt then
		return false
	end
	return ((position - Vector3.new(Config.Arena.x, 0, Config.Arena.z)) * FLAT).Magnitude <= Config.Arena.radius
end

local function enemies(): { Candidate }
	local list: { Candidate } = {}
	for _, model in LockState.enemies() do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local isBoss = CollectionService:HasTag(model, "OZ_Boss") or CollectionService:HasTag(model, "OZ_StoryBoss")
			table.insert(list, {
				part = root, model = model :: Instance, title = model.Name, enemy = true,
				acquire = if isBoss then Config.Lock.bossAcquire else Config.Lock.acquire,
				breakAt = if isBoss then Config.Lock.bossBreakAt else Config.Lock.breakAt,
				bonus = if isBoss then Config.Lock.bossBonus else 0,
			})
		end
	end
	return list
end

local function landmarks(): { Candidate }
	local list: { Candidate } = {}
	for _, instance in CollectionService:GetTagged("OzLandmark") do
		local model = instance.Parent
		if instance:IsA("BasePart") and model and instance:IsDescendantOf(workspace) then
			table.insert(list, {
				part = instance, model = model, title = (instance:GetAttribute("OzTitle") :: string?) or model.Name,
				enemy = false, acquire = Config.Lock.acquire, breakAt = Config.Lock.breakAt, bonus = 0,
			})
		end
	end
	return list
end

-- Anything solid between the two, other than themselves, blocks sight.
-- `anyPart` also hits non-collidable parts, which taps need: the Colossus' body is all CanCollide = false.
local function raycast(from: Vector3, to: Vector3, ignore: { Instance }, anyPart: boolean?): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = not anyPart
	return workspace:Raycast(from, to - from, params)
end

-- Two rays, so a target peeking over a low wall still counts.
local function visible(candidate: Candidate, character: Model, root: BasePart): boolean
	local eye = root.Position + Vector3.new(0, 2, 0)
	local ignore = { character :: Instance, candidate.model }
	return raycast(eye, candidate.part.Position, ignore) == nil
		or raycast(eye, candidate.part.Position + Vector3.new(0, 2.5, 0), ignore) == nil
end

local function groundDistance(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

-- Inside the court only what is in the court counts, so a nearer dummy outside cannot steal the lock.
local function filtered(list: { Candidate }, root: BasePart): { Candidate }
	if not inCourt(root.Position) then
		return list
	end
	local inside: { Candidate } = {}
	for _, candidate in list do
		if inCourt(candidate.part.Position) then
			table.insert(inside, candidate)
		end
	end
	return inside
end

local function best(list: { Candidate }, character: Model, root: BasePart, cone: number, range: number?): Candidate?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local targets: { LockMath.Target } = {}
	for i, candidate in list do
		targets[i] = { point = candidate.part.Position, range = range or candidate.acquire, bonus = candidate.bonus }
	end
	local index = LockMath.best(root.Position, camera.CFrame.Position, camera.CFrame.LookVector, targets, cone, function(i)
		return visible(list[i], character, root)
	end)
	return if index then list[index] else nil
end

local function diamond(parent: Instance, scale: number, thickness: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale, scale)
	frame.BackgroundTransparency = 1
	frame.Rotation = 45
	frame.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = thickness
	stroke.Parent = frame
	-- four glyph notches riding the corners
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		local notch = Instance.new("Frame")
		notch.AnchorPoint = Vector2.new(0.5, 0.5)
		notch.Position = UDim2.fromScale(corner.X, corner.Y)
		notch.Size = UDim2.fromOffset(thickness * 3, thickness * 3)
		notch.BackgroundColor3 = GOLD
		notch.BorderSizePixel = 0
		notch.Parent = frame
	end
	return frame
end

local function showReticle(candidate: Candidate)
	local board = session:Add(Instance.new("BillboardGui"))
	board.Name = "OzReticle"
	board.Size = UDim2.fromOffset(76, 76)
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	board.Adornee = candidate.part
	local outer = diamond(board, 0.66, 2)
	local inner = diamond(board, 0.3, 2)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 1, 2)
	label.Size = UDim2.fromOffset(260, 20)
	label.Font = Enum.Font.Antique
	label.TextSize = 18
	label.TextColor3 = GOLD
	label.TextStrokeTransparency = 0.3
	label.Text = candidate.title
	label.Parent = board
	board.Parent = player:WaitForChild("PlayerGui")

	session:Add(RunService.RenderStepped:Connect(function()
		local now = os.clock()
		outer.Rotation = (now * 45) % 360
		inner.Rotation = (-now * 90) % 360
		local pulse = 0.66 + math.sin(now * 4) * 0.05
		outer.Size = UDim2.fromScale(pulse, pulse)
	end))
end

function LockOnController.isLocked(): boolean
	return current ~= nil
end

function LockOnController.release()
	current = nil
	blockedSince = nil
	deadSince = nil
	table.clear(swipes)
	session:Cleanup()
end

local function lock(candidate: Candidate)
	local camera = workspace.CurrentCamera
	local _, _, humanoid = body()
	if not camera or not humanoid then
		return
	end
	local previous = if current then smoothed else camera.CFrame
	LockOnController.release()
	current = candidate
	LockState.target = candidate.part
	humanoid.AutoRotate = false
	smoothed = previous
	camera.CameraType = Enum.CameraType.Scriptable
	session:Add(function()
		LockState.target = nil
		local now = workspace.CurrentCamera
		if now then
			now.CameraType = Enum.CameraType.Custom
		end
		local _, _, alive = body()
		if alive then
			alive.AutoRotate = true
		end
	end)
	showReticle(candidate)
	SoundController.play("LockOn")
end

-- With nothing to lock, turn the camera behind the character.
local function recenter(root: BasePart)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local forward = root.CFrame.LookVector * FLAT
	if forward.Magnitude < 0.1 then
		return
	end
	local pivot = root.Position + Vector3.new(0, 1.5, 0)
	local distance = (camera.CFrame.Position - pivot).Magnitude
	local position = pivot - forward.Unit * math.clamp(distance, 8, 20) + Vector3.new(0, 4, 0)
	camera.CFrame = CFrame.lookAt(position, pivot)
end

function LockOnController.toggle()
	if current then
		LockOnController.release()
		return
	end
	local character, root = body()
	if not character or not root then
		return
	end
	-- Enemies always outrank ruins.
	local found = best(filtered(enemies(), root), character, root, Config.Lock.cone)
		or (if inCourt(root.Position) then nil else best(landmarks(), character, root, Config.Lock.cone))
	if found then
		lock(found)
	else
		recenter(root)
		HudController.banner("Nothing within reach", Color3.fromRGB(200, 190, 170), 0.8)
	end
end

-- direction: 1 = next target to the right on screen, -1 = to the left.
function LockOnController.switch(direction: number)
	local candidate = current
	local character, root = body()
	local camera = workspace.CurrentCamera
	local now = os.clock()
	if not candidate or not character or not root or not camera or now - lastSwitch < Config.Lock.switchCooldown then
		return
	end
	local list: { Candidate } = {}
	for _, other in filtered(if candidate.enemy then enemies() else landmarks(), root) do
		if other.part ~= candidate.part and groundDistance(root.Position, other.part.Position) <= other.acquire then
			table.insert(list, other)
		end
	end
	local points = {}
	for i, other in list do
		points[i] = other.part.Position
	end
	local index = LockMath.adjacent(camera.CFrame.Position, candidate.part.Position, points, direction, function(i)
		return visible(list[i], character, root)
	end)
	if index then
		lastSwitch = now
		lock(list[index])
	end
end

-- Tap-to-lock: `hit` is whatever part the finger landed on.
function LockOnController.select(hit: Instance)
	local character, root = body()
	if not character or not root then
		return
	end
	local all = enemies()
	for _, candidate in landmarks() do
		table.insert(all, candidate)
	end
	for _, candidate in all do
		if hit == candidate.model or hit:IsDescendantOf(candidate.model) then
			local locked = current
			if locked and locked.part == candidate.part then
				LockOnController.release()
			elseif groundDistance(root.Position, candidate.part.Position) <= candidate.acquire and visible(candidate, character, root) then
				lock(candidate)
			end
			return
		end
	end
end

local function dead(candidate: Candidate): boolean
	if not candidate.part:IsDescendantOf(workspace) then
		return true -- destroyed or streamed out
	end
	local humanoid = candidate.model:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health <= 0
end

local function render(dt: number)
	local candidate = current
	if not candidate then
		return
	end
	local camera = workspace.CurrentCamera
	local character, root = body()
	if not camera or not character or not root then
		LockOnController.release()
		return
	end
	local part = candidate.part
	local now = os.clock()

	if dead(candidate) then
		local since = deadSince or now
		deadSince = since
		if now - since >= Config.Lock.retargetDelay then
			local others = filtered(enemies(), root)
			local nextTarget = best(others, character, root, Config.Lock.retargetCone, Config.Lock.retargetRange)
			if nextTarget then
				lock(nextTarget)
			else
				LockOnController.release()
			end
		end
		return -- hold the camera where it is while the kill registers
	end

	if groundDistance(root.Position, part.Position) > candidate.breakAt then
		LockOnController.release()
		return
	end
	if visible(candidate, character, root) then
		blockedSince = nil
	else
		local since = blockedSince or now
		blockedSince = since
		if now - since > Config.Lock.losGrace then
			LockOnController.release()
			return
		end
	end

	local framing = LockMath.frame(root.Position, part.Position)
	local position = framing.position
	-- keep the camera out of dunes and walls
	local pivot = root.Position + Vector3.new(0, 1.5, 0)
	local blocked = raycast(pivot, position, { character, candidate.model })
	if blocked then
		position = blocked.Position:Lerp(pivot, 0.08)
	end
	smoothed = smoothed:Lerp(CFrame.lookAt(position, framing.lookAt), 1 - math.exp(-10 * dt))
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = smoothed * CameraController.offset()
	camera.Focus = CFrame.new(pivot)
end

---------------------------------------------------------------- switching input

local function onInputChanged(input: InputObject)
	if not current then
		return
	end
	local now = os.clock()
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		if input.Position.Z ~= 0 then
			LockOnController.switch(if input.Position.Z > 0 then -1 else 1)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseMovement then
		if now - flickAt > 0.12 then
			flick = 0
			flickAt = now
		end
		-- Delta can read zero while the cursor is free, so fall back to the change in position.
		local dx = input.Delta.X
		if dx == 0 then
			dx = input.Position.X - (mouseX or input.Position.X)
		end
		mouseX = input.Position.X
		flick += dx
		if math.abs(flick) >= Config.Lock.mouseFlick then
			LockOnController.switch(math.sign(flick))
			flick = 0
		end
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		local x = input.Position.X
		if stickArmed and math.abs(x) > 0.75 then
			stickArmed = false
			LockOnController.switch(math.sign(x))
		elseif math.abs(x) < 0.3 then
			stickArmed = true
		end
	elseif input.UserInputType == Enum.UserInputType.Touch then
		local start = swipes[input]
		if start and math.abs(input.Position.X - start) >= Config.Lock.touchFlick then
			swipes[input] = nil -- one switch per swipe
			LockOnController.switch(math.sign(input.Position.X - start))
		end
	end
end

function LockOnController.Init() end

function LockOnController.Start()
	-- Tab would otherwise open the player list.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	ContextActionService:BindActionAtPriority(ACTION, function(_, state)
		if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		LockOnController.toggle()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1,
		Enum.KeyCode.Q, Enum.KeyCode.Tab, Enum.UserInputType.MouseButton3, Enum.KeyCode.ButtonR3)
	janitor:Add(function()
		ContextActionService:UnbindAction(ACTION)
	end)

	janitor:Add(UserInputService.TouchTapInWorld:Connect(function(position, processed)
		local camera = workspace.CurrentCamera
		local character = player.Character
		if processed or not camera or not character then
			return
		end
		local ray = camera:ViewportPointToRay(position.X, position.Y)
		local result = raycast(ray.Origin, ray.Origin + ray.Direction * 400, { character }, true)
		if result then
			LockOnController.select(result.Instance)
		end
	end))
	janitor:Add(UserInputService.InputBegan:Connect(function(input, processed)
		local camera = workspace.CurrentCamera
		if not processed and input.UserInputType == Enum.UserInputType.Touch and camera
			and input.Position.X > camera.ViewportSize.X / 2 then
			swipes[input] = input.Position.X
		end
	end))
	janitor:Add(UserInputService.InputEnded:Connect(function(input)
		swipes[input] = nil
	end))
	janitor:Add(UserInputService.InputChanged:Connect(onInputChanged))
	janitor:Add(player.CharacterRemoving:Connect(LockOnController.release))
	janitor:Add(RunService.RenderStepped:Connect(render))
	janitor:Add(session)
end

function LockOnController.Destroy()
	LockOnController.release()
	janitor:Cleanup()
end

return LockOnController
