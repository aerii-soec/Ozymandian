--!strict
-- The client's read-only view of its own profile: essence counter, the dropped-essence beacon and notices.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Types = require(Shared.Types.GameTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local HudController = require(script.Parent.HudController)
local SoundController = require(script.Parent.SoundController)

local GOLD = Color3.fromRGB(240, 204, 120)

local player = Players.LocalPlayer
local janitor = Janitor.new()
local marker = Janitor.new()
local snapshot: Types.ProfileSnapshot? = nil
local listeners: { (Types.ProfileSnapshot) -> () } = {}
local counter: TextLabel

local ProfileController = {}

function ProfileController.get(): Types.ProfileSnapshot?
	return snapshot
end

function ProfileController.onChanged(listener: (Types.ProfileSnapshot) -> ()): () -> ()
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

-- Only this client sees its own dropped essence; the server checks the pickup distance.
local function showMarker(data: Types.ProfileData)
	marker:Cleanup()
	local saved = data.DeathMarker
	if not saved.Exists then
		return
	end
	local at = Vector3.new(saved.Position[1], saved.Position[2], saved.Position[3])
	local orb = marker:Add(Instance.new("Part"))
	orb.Name = "OzEssence"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.one * 1.6
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = false
	orb.Material = Enum.Material.Neon
	orb.Color = GOLD
	orb.Transparency = 0.25
	orb.CFrame = CFrame.new(at)
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 20
	light.Brightness = 2
	light.Parent = orb
	orb.Parent = workspace
	marker:Add(RunService.RenderStepped:Connect(function()
		orb.CFrame = CFrame.new(at + Vector3.new(0, math.sin(os.clock() * 2) * 0.4, 0))
	end))
end

local function apply(value: Types.ProfileSnapshot)
	snapshot = value
	counter.Text = `ESSENCE  {value.data.Essence}`
	showMarker(value.data)
	for _, listener in table.clone(listeners) do
		task.spawn(listener, value)
	end
end

local function onNotice(notice: Bridge.NoticePayload)
	if notice.kind == "EssenceLost" then
		HudController.banner(string.upper(notice.message), Color3.fromRGB(200, 120, 90), 3)
	elseif notice.kind == "Denied" then
		HudController.banner(notice.message, Color3.fromRGB(200, 190, 170), 1.2)
	else
		HudController.banner(notice.message, GOLD, 2)
		if notice.kind ~= "Essence" then
			SoundController.play("Discover")
		end
	end
end

function ProfileController.Init()
	local gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name = "OzProfile"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	counter = Instance.new("TextLabel")
	counter.BackgroundTransparency = 1
	counter.Position = UDim2.fromOffset(20, 52)
	counter.Size = UDim2.fromOffset(240, 20)
	counter.Font = Enum.Font.Antique
	counter.TextSize = 18
	counter.TextColor3 = GOLD
	counter.TextStrokeTransparency = 0.5
	counter.TextXAlignment = Enum.TextXAlignment.Left
	counter.Text = ""
	counter.Parent = gui
	janitor:Add(marker)
end

function ProfileController.Start()
	janitor:Add(Bridge.onProfile(apply))
	janitor:Add(Bridge.onNotice(onNotice))
	-- The first push may have happened before this script was listening.
	janitor:Add(task.spawn(function()
		local first = Bridge.getProfile()
		if first and not snapshot then
			apply(first)
		end
	end))
end

function ProfileController.Destroy()
	janitor:Cleanup()
end

return ProfileController
