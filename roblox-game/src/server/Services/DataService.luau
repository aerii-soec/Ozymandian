--!strict
-- Player profiles on ProfileService: session-locked, reconciled, autosaved, released on leave.
-- ProfileService itself autosaves, writes with UpdateAsync and releases every profile on BindToClose.
-- Gameplay code changes data only through DataService.update, which is all-or-nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Types = require(Shared.Types.GameTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Formulas = require(Shared.Stats.Formulas)
local Janitor = require(Shared.Util.Janitor)
local ProfileSchema = require(script.Parent.Parent.Data.ProfileSchema)
local ProfileService = require(script.Parent.Parent.Vendor.ProfileService)

local STORE = "OzymandianPlayers_v1"
local STUDIO_STORE = "OzymandianPlayers_Studio" -- Studio tests never touch live saves

type Listener = (Player) -> ()

local janitor = Janitor.new()
local store: any = nil
local sessions: { [Player]: any } = {} -- player -> ProfileService profile
local loading: { [Player]: boolean } = {}
local listeners: { [string]: { Listener } } = { loaded = {}, changed = {}, releasing = {} }

local DataService = {}

local function fire(kind: string, player: Player)
	for _, listener in table.clone(listeners[kind]) do
		task.spawn(listener, player)
	end
end

local function listen(kind: string, listener: Listener): () -> ()
	table.insert(listeners[kind], listener)
	return function()
		local index = table.find(listeners[kind], listener)
		if index then
			table.remove(listeners[kind], index)
		end
	end
end

function DataService.onLoaded(listener: Listener): () -> ()
	return listen("loaded", listener)
end

function DataService.onChanged(listener: Listener): () -> ()
	return listen("changed", listener)
end

function DataService.onReleasing(listener: Listener): () -> ()
	return listen("releasing", listener)
end

-- The live table. Read only: write through DataService.update.
function DataService.peek(player: Player): Types.ProfileData?
	local profile = sessions[player]
	return if profile then profile.Data else nil
end

function DataService.snapshot(player: Player): Types.ProfileSnapshot?
	local data = DataService.peek(player)
	if not data then
		return nil
	end
	local copy = ProfileSchema.clone(data)
	return { data = copy, derived = Formulas.derive(copy) }
end

local function sync(player: Player)
	local snapshot = DataService.snapshot(player)
	if snapshot then
		Bridge.syncProfile(player, snapshot)
	end
end

-- Atomic: `mutate` works on a copy, and the profile changes only if it returns true without erroring.
-- `mutate` must not yield.
function DataService.update(player: Player, mutate: (Types.ProfileData) -> boolean): boolean
	local profile = sessions[player]
	if not profile or not profile:IsActive() then
		return false
	end
	local data = profile.Data
	local draft = ProfileSchema.clone(data)
	local ok, commit = pcall(mutate, draft)
	if not ok then
		warn(`[DataService] update for {player.Name} failed: {commit}`)
		return false
	end
	if commit ~= true then
		return false
	end
	ProfileSchema.sanitize(draft)
	-- keep the table identity: ProfileService saves profile.Data itself
	for key, value in draft :: any do
		data[key] = value
	end
	fire("changed", player)
	sync(player)
	return true
end

local function release(player: Player)
	local profile = sessions[player]
	if profile then
		fire("releasing", player)
		sessions[player] = nil
		profile:Release()
	end
end

local function load(player: Player)
	if sessions[player] or loading[player] then
		return
	end
	loading[player] = true
	local ok, profile = pcall(function()
		return store:LoadProfileAsync(`Player_{player.UserId}`, "ForceLoad")
	end)
	loading[player] = nil

	if not ok or not profile then
		-- Never substitute a blank profile: that would overwrite the real save.
		warn(`[DataService] could not load {player.Name}: {profile}`)
		player:Kick("Your data could not be loaded. Nothing was changed; please rejoin.")
		return
	end
	if ProfileSchema.isFromFuture(profile.Data) then
		profile:Release()
		player:Kick("Your save is from a newer version of the game. Please rejoin.")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile() -- fills fields added since this profile was written
	ProfileSchema.sanitize(profile.Data)
	ProfileSchema.grantStarter(profile.Data)
	profile:ListenToRelease(function()
		-- another server took the session lock (or we released it ourselves)
		if sessions[player] == profile then
			fire("releasing", player)
			sessions[player] = nil
			player:Kick("Your save was opened elsewhere.")
		end
	end)

	if not player:IsDescendantOf(Players) then -- left while we were yielding
		profile:Release()
		return
	end
	sessions[player] = profile
	fire("loaded", player)
	sync(player)
end

function DataService.Init()
	local name = if RunService:IsStudio() then STUDIO_STORE else STORE
	-- With Studio API access disabled, ProfileService switches to an in-memory store by itself.
	store = (ProfileService :: any).GetProfileStore(name, ProfileSchema.template())
end

function DataService.Start()
	Bridge.handleGetProfile(DataService.snapshot)
	janitor:Add(Players.PlayerAdded:Connect(load))
	janitor:Add(Players.PlayerRemoving:Connect(function(player)
		release(player)
		Bridge.forget(player)
	end))
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
end

function DataService.Destroy()
	for player in sessions do
		release(player)
	end
	janitor:Cleanup()
end

return DataService
