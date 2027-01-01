--!strict
-- The client's read-only view of its own profile, and the server's notices.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Types = require(Shared.Types.GameTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)
local HudController = require(script.Parent.UI.HUDController)
local SoundController = require(script.Parent.SoundController)

local GOLD = Color3.fromRGB(240, 204, 120)

local janitor = Janitor.new()
local snapshot: Types.ProfileSnapshot? = nil
local listeners: { (Types.ProfileSnapshot) -> () } = {}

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

local function apply(value: Types.ProfileSnapshot)
	if snapshot and snapshot.revision > value.revision then return end
	snapshot = value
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

function ProfileController.Init() end

function ProfileController.Start()
	local player = game:GetService("Players").LocalPlayer
	janitor:Add(player:GetAttributeChangedSignal("OZ_SlotEpoch"):Connect(function()
		if not player:GetAttribute("OZ_SlotEpoch") then snapshot = nil end
	end))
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
