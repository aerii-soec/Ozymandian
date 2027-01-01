--!strict
-- Target lock: Q / Tab / Middle Mouse / R3, the touch LOCK button, or tapping a ruin.
-- While locked the camera frames player and target, and CharacterController faces the target.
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
local Maid = require(Shared.Util.Maid)
local CameraController = require(script.Parent.CameraController)
local HudController = require(script.Parent.HudController)
local SoundController = require(script.Parent.SoundController)
local LockState = require(script.Parent.LockState)

local ACTION = "OzLockOn"
local GOLD = Color3.fromRGB(240, 204, 120)
local FLAT = Vector3.new(1, 0, 1)

type Candidate = { part: BasePart, model: Instance, title: string, acquire: number, breakAt: number }

local player = Players.LocalPlayer
local maid = Maid.new()
local current: Candidate? = nil
local reticle: BillboardGui? = nil
local outer: Frame? = nil
local inner: Frame? = nil
local smoothed = CFrame.identity
local blockedSince: number? = nil

local TargetLockController = {}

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

local function candidates(): { Candidate }
	local list: { Candidate } = {}
	for _, instance in CollectionService:GetTagged("OzLandmark") do
		local model = instance.Parent
		if instance:IsA("BasePart") and model and instance:IsDescendantOf(workspace) then
			table.insert(list, {
				part = instance, model = model, title = (instance:GetAttribute("OzTitle") :: string?) or model.Name,
				acquire = Config.Lock.acquire, breakAt = Config.Lock.breakAt,
			})
		end
	end
	for _, model in LockState.enemies() do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local isBoss = CollectionService:HasTag(model, "OZ_Boss") or CollectionService:HasTag(model, "OZ_StoryBoss")
			table.insert(list, {
				part = root, model = model, title = model.Name,
				acquire = if isBoss then Config.Lock.bossAcquire else Config.Lock.acquire,
				breakAt = if isBoss then Config.Lock.bossBreakAt else Config.Lock.breakAt,
			})
		end
	end
	return list
end

-- Anything solid between the player and the target, other than the two of them, blocks sight.
-- `anyPart` also hits non-collidable parts, which taps need: the Colossus' body is all CanCollide = false.
local function raycast(from: Vector3, to: Vector3, ignore: { Instance }, anyPart: boolean?): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = not anyPart
	return workspace:Raycast(from, to - from, params)
end

local function visible(candidate: Candidate, character: Model, root: BasePart): boolean
	return raycast(root.Position + Vector3.new(0, 2, 0), candidate.part.Position, { character, candidate.model }) == nil
end

-- Range is measured along the ground so that tall monuments are not penalised.
local function groundDistance(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

local function inCourt(position: Vector3): boolean
	if not Release.legacyCourt then
		return false
	end
	return groundDistance(position, Vector3.new(Config.Arena.x, 0, Config.Arena.z)) <= Config.Arena.radius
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
	local board = Instance.new("BillboardGui")
	board.Name = "OzReticle"
	board.Size = UDim2.fromOffset(76, 76)
	board.AlwaysOnTop = true
	board.ResetOnSpawn = false
	board.Adornee = candidate.part
	outer = diamond(board, 0.66, 2)
	inner = diamond(board, 0.3, 2)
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
	reticle = board
end

function TargetLockController.isLocked(): boolean
	return current ~= nil
end

function TargetLockController.release()
	if not current then
		return
	end
	current = nil
	blockedSince = nil
	LockState.target = nil
	if reticle then
		reticle:Destroy()
		reticle = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
	local _, _, humanoid = body()
	if humanoid then
		humanoid.AutoRotate = true
	end
end

local function lock(candidate: Candidate)
	local camera = workspace.CurrentCamera
	local _, _, humanoid = body()
	if not camera or not humanoid then
		return
	end
	TargetLockController.release()
	current = candidate
	LockState.target = candidate.part
	humanoid.AutoRotate = false
	smoothed = camera.CFrame
	camera.CameraType = Enum.CameraType.Scriptable
	showReticle(candidate)
	SoundController.play("LockOn")
end

function TargetLockController.toggle()
	if current then
		TargetLockController.release()
		return
	end
	local character, root = body()
	if not character or not root then
		return
	end
	local list = candidates()
	local points = {}
	local reach = 0
	for i, candidate in list do
		points[i] = candidate.part.Position * FLAT
		reach = math.max(reach, candidate.acquire)
	end
	-- Inside the court only what is in the court counts, so a nearer dummy outside cannot steal the lock.
	local fighting = inCourt(root.Position)
	local index = LockMath.nearest(root.Position * FLAT, points, reach, function(i)
		local candidate = list[i]
		if fighting and not inCourt(candidate.part.Position) then
			return false
		end
		return groundDistance(root.Position, candidate.part.Position) <= candidate.acquire
			and visible(candidate, character, root)
	end)
	if index then
		lock(list[index])
	else
		HudController.banner("Nothing within reach", Color3.fromRGB(200, 190, 170), 0.8)
	end
end

-- Tap-to-lock: `hit` is whatever part the finger landed on.
function TargetLockController.select(hit: Instance)
	local character, root = body()
	if not character or not root then
		return
	end
	for _, candidate in candidates() do
		if hit == candidate.model or hit:IsDescendantOf(candidate.model) then
			local locked = current
			if locked and locked.part == candidate.part then
				TargetLockController.release()
			elseif groundDistance(root.Position, candidate.part.Position) <= candidate.acquire and visible(candidate, character, root) then
				lock(candidate)
			end
			return
		end
	end
end

local function render(dt: number)
	local candidate = current
	if not candidate then
		return
	end
	local camera = workspace.CurrentCamera
	local character, root = body()
	local part = candidate.part
	local enemy = candidate.model:FindFirstChildOfClass("Humanoid")
	if not camera or not character or not root or not part:IsDescendantOf(workspace) or (enemy and enemy.Health <= 0) then
		TargetLockController.release()
		return
	end
	if groundDistance(root.Position, part.Position) > candidate.breakAt then
		TargetLockController.release()
		return
	end
	local now = os.clock()
	if visible(candidate, character, root) then
		blockedSince = nil
	else
		local since = blockedSince or now
		blockedSince = since
		if now - since > Config.Lock.losGrace then
			TargetLockController.release()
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

	if outer and inner then
		outer.Rotation = (now * 45) % 360
		inner.Rotation = (-now * 90) % 360
		local pulse = 0.66 + math.sin(now * 4) * 0.05
		outer.Size = UDim2.fromScale(pulse, pulse)
	end
end

function TargetLockController.Init() end

function TargetLockController.Start()
	-- Tab would otherwise open the player list.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	ContextActionService:BindActionAtPriority(ACTION, function(_, state)
		if state ~= Enum.UserInputState.Begin or UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		TargetLockController.toggle()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 1,
		Enum.KeyCode.Q, Enum.KeyCode.Tab, Enum.UserInputType.MouseButton3, Enum.KeyCode.ButtonR3)

	maid:Give(UserInputService.TouchTapInWorld:Connect(function(position, processed)
		local camera = workspace.CurrentCamera
		local character = player.Character
		if processed or not camera or not character then
			return
		end
		local ray = camera:ViewportPointToRay(position.X, position.Y)
		local result = raycast(ray.Origin, ray.Origin + ray.Direction * 400, { character }, true)
		if result then
			TargetLockController.select(result.Instance)
		end
	end))
	maid:Give(player.CharacterRemoving:Connect(TargetLockController.release))
	maid:Give(RunService.RenderStepped:Connect(render))
end

function TargetLockController.Destroy()
	TargetLockController.release()
	ContextActionService:UnbindAction(ACTION)
	maid:Clean()
end

return TargetLockController
