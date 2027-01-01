--!strict
-- Open-terrain framing for colossal enemies: the camera pulls back and a health bar appears while a
-- field boss is fighting nearby. Bosses are found by tag, so they may stream in and out freely.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Database = require(Shared.Data.FieldBossDatabase)
local Janitor = require(Shared.Util.Janitor)
local CameraController = require(script.Parent.Parent.CameraController)

local BAR_RANGE = 170
local FRAME_RANGE = 140

local player = Players.LocalPlayer
local janitor = Janitor.new()
local panel: Frame
local fill: Frame
local title: TextLabel
local elapsed = 0

local FieldBossController = {}

-- The nearest engaged (or retreating) field boss.
local function nearest(origin: Vector3): (Model?, number)
	local best: Model? = nil
	local bestDistance = BAR_RANGE
	for _, model in CollectionService:GetTagged("OZ_FieldBoss") do
		if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
			continue
		end
		local root = model.PrimaryPart
		if not root or not (model:GetAttribute("OZ_Engaged") or model:GetAttribute("OZ_Retreating")) then
			continue
		end
		local distance = (root.Position - origin).Magnitude
		if distance < bestDistance then
			best, bestDistance = model, distance
		end
	end
	return best, bestDistance
end

local function update(dt: number)
	elapsed += dt
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local model: Model? = nil
	local distance = math.huge
	if root and root:IsA("BasePart") then
		model, distance = nearest(root.Position)
	end
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local id = model and model:GetAttribute("OZ_FieldBoss")
	local def = if type(id) == "string" then Database.get(id) else nil
	if not model or not humanoid or not def or humanoid.Health <= 0 then
		panel.Visible = false
		if not player:GetAttribute("OZ_Arena") then
			CameraController.setPull(0) -- story arenas set their own framing
		end
		return
	end
	local retreating = model:GetAttribute("OZ_Retreating") == true
	panel.Visible = true
	title.Text = `{def.name}, {def.title}` .. (if retreating then "  (withdrawing)" else "")
	fill.Size = UDim2.fromScale(math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1), 1)
	fill.BackgroundColor3 = if retreating then Color3.fromRGB(110, 110, 120) else Color3.fromRGB(150, 44, 32)
	CameraController.setPull(if not retreating and distance < FRAME_RANGE then def.cameraPull else 0)
end

function FieldBossController.Init()
	local gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzFieldBoss"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 88)
	panel.Size = UDim2.new(0.36, 0, 0, 30)
	panel.BackgroundTransparency = 1
	panel.Visible = false
	panel.Parent = gui
	title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 20)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Garamond
	title.TextSize = 17
	title.TextColor3 = Color3.fromRGB(236, 220, 186)
	title.TextStrokeTransparency = 0.4
	title.Parent = panel
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(0, 22)
	track.Size = UDim2.new(1, 0, 0, 7)
	track.BackgroundColor3 = Color3.fromRGB(20, 16, 12)
	track.BorderSizePixel = 0
	track.Parent = panel
	fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = track
	gui.Parent = player:WaitForChild("PlayerGui")
end

function FieldBossController.Start()
	janitor:Add(RunService.Heartbeat:Connect(update))
end

function FieldBossController.Destroy()
	CameraController.setPull(0)
	janitor:Cleanup()
end

return FieldBossController
