--!strict
--[[
	AimRemoteSender.client.luau
	While Action+Remote mode is on: flags the mode through the InputContext and streams the local
	CameraAim value at 30 Hz (also when unchanged, so a still camera does not go stale).
	Also shows whether the remote path is available.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AimSource = require(ReplicatedStorage.Shared.Input.AimSource)
local InputFactory = require(ReplicatedStorage.Shared.Input.InputFactory)
local LockOnController = require(script.Parent.Parent.Camera.LockOnController)

local SEND_INTERVAL = 1 / 30

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("AimInputRemote") :: RemoteEvent

local gui = Instance.new("ScreenGui")
gui.Name = "OzAimStatus"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0.5, 1)
label.Position = UDim2.new(0.5, 0, 1, -8)
label.Size = UDim2.fromOffset(360, 20)
label.BackgroundTransparency = 0.4
label.BackgroundColor3 = Color3.fromRGB(22, 18, 15)
label.TextColor3 = Color3.fromRGB(240, 230, 205)
label.Font = Enum.Font.Code
label.TextSize = 12
label.Parent = gui

local seq = 0
local elapsed = 0
local sentMode = false

RunService.Heartbeat:Connect(function(dt: number)
	local enabled = LockOnController.isUsingRemoteFallbackAim()
	if workspace:GetAttribute(AimSource.ALLOW_ATTRIBUTE) == true then
		label.Text = "Remote aim: UNVERIFIED test mode (" .. (if enabled then "on" else "off") .. ")"
	else
		label.Text = "Remote aim: UNAVAILABLE (not verified in Studio)"
	end

	local ctx = player:FindFirstChild(InputFactory.CONTEXT_NAME)
	if not ctx then
		return
	end

	if enabled ~= sentMode then
		local modeAction = ctx:FindFirstChild(AimSource.MODE_ACTION)
		local binding = modeAction and modeAction:FindFirstChild("ModeScriptable")
		if binding and binding:IsA("InputBinding") then
			binding:Fire(enabled)
			sentMode = enabled
		end
	end

	if not enabled then
		return
	end
	elapsed += dt
	if elapsed < SEND_INTERVAL then
		return
	end
	elapsed = 0

	local cameraAim = ctx:FindFirstChild("CameraAim")
	if cameraAim and cameraAim:IsA("InputAction") then
		local dir = cameraAim:GetState()
		if typeof(dir) == "Vector3" and dir.Magnitude > 1e-4 then
			seq += 1
			remote:FireServer({ V = AimSource.PAYLOAD_VERSION, Dir = dir.Unit, Seq = seq })
		end
	end
end)
