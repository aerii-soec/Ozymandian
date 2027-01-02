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
local Avatars=require(Shared.Data.Avatars)
local Account = require(script.Parent.Parent.Data.AccountSchema)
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
local returnAllowed: ((Player) -> boolean)? = nil
function DataService.setReturnGuard(guard: (Player) -> boolean)
	returnAllowed = guard
end
local selected: { [Player]: { slot: number, epoch: number } } = {}
local pending: { [Player]: { index: number, revision: number, nonce: number, expires: number } } = {}
local writing: { [Player]: boolean } = {}
local serial = 0
local function nextId(): number
	serial += 1
	return serial
end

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
	local pick = selected[player]
	return if profile and pick then profile.Data.Slots[tostring(pick.slot)] else nil
end

function DataService.owns(player:Player, id:string):boolean
	local profile=sessions[player]
	return profile~=nil and profile.Data.Entitlements[id]==true
end

function DataService.snapshot(player: Player): Types.ProfileSnapshot?
	local data = DataService.peek(player)
	if not data then
		return nil
	end
	local copy = ProfileSchema.clone(data)
	local pick = selected[player]
	local owned={} :: {[string]:boolean}
	for id in Avatars.Skins do if DataService.owns(player,id) then owned[id]=true end end
	return { ownedSkins=owned, data = copy, derived = Formulas.derive(copy), slot = pick.slot, epoch = pick.epoch, revision = sessions[player].Data.Revision }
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
	local data = DataService.peek(player)
	if not data then return false end
	local draft = ProfileSchema.clone(data)
	local ok, commit = pcall(mutate, draft)
	if not ok then
		warn(`[DataService] update for {player.Name} failed: {commit}`)
		return false
	end
	if commit ~= true or DataService.peek(player) ~= data or not profile:IsActive() then
		return false
	end
	ProfileSchema.sanitize(draft)
	profile.Data.Revision += 1
	for key, value in draft :: any do
		data[key] = value
	end
	fire("changed", player)
	sync(player)
	return true
end

function DataService.revision(player: Player): number
	return if sessions[player] then sessions[player].Data.Revision else -1
end

local function closeCharacter(player: Player)
	if not selected[player] then return end
	player:SetAttribute("OZ_SlotEpoch", nil)
	selected[player] = nil
	fire("releasing", player)
end

local function release(player: Player)
	local profile = sessions[player]
	if profile then
		closeCharacter(player)
		sessions[player], pending[player], writing[player] = nil, nil, nil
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
	-- Reconcile would insert empty Slots into a v3 save before migration.
	local readable, account = pcall(Account.load, profile.Data)
	if not readable or not account then
		profile:Release()
		player:Kick("Unable to safely read this save. Your characters have been preserved.")
		return
	end
	profile:AddUserId(player.UserId)
	profile.Data = account
	profile:ListenToRelease(function()
		-- another server took the session lock (or we released it ourselves)
		if sessions[player] == profile then
			closeCharacter(player)
			sessions[player], pending[player], writing[player] = nil, nil, nil
			player:Kick("Your save was opened elsewhere.")
		end
	end)

	if not player:IsDescendantOf(Players) then -- left while we were yielding
		profile:Release()
		return
	end
	sessions[player] = profile
end

local function roster(account: Account.Account): any
	local cards = {}
	for i = 1, 3 do
		local slot = account.Slots[tostring(i)]
		if slot then
			table.insert(cards, { slot = i, class = slot.ClassId, color = slot.Appearance, level = slot.Level,
				essence = slot.Essence, shrine = slot.CurrentMonolith })
		end
	end
	return { ok = true, cards = cards, active = account.ActiveSlot, revision = account.Revision }
end

-- Save schedules a write. Only an echoed tag confirms durable creation/deletion.
local function persist(player: Player, profile: any, draft: Account.Account): boolean
	writing[player] = true
	local tag = tostring(draft.Revision)
	profile.Data = draft
	local ok, saved = pcall(function()
		profile:SetMetaTag("CharacterRevision", tag)
		for _ = 1, 3 do
			profile:Save()
			for _ = 1, 40 do
				if sessions[player] ~= profile or not profile:IsActive() then return false end
				if profile.MetaData.MetaTagsLatest.CharacterRevision == tag then return true end
				task.wait(0.2)
			end
		end
		return false
	end)
	writing[player] = nil
	if not ok or not saved then
		if sessions[player] == profile then
			release(player)
			player:Kick("Save confirmation delayed. Rejoin to reload your character list.")
		end
		return false
	end
	return true
end

local function rosterRequest(player: Player, request: any): any
	local profile = sessions[player]
	if not profile or not profile:IsActive() or writing[player] then return {ok=false, error="Loading"} end
	local account: Account.Account = profile.Data
	local action = request.action
	if action == "List" then return roster(account) end
	if request.revision ~= account.Revision then return {ok=false, error="StaleCharacter"} end
	if action == "Return" then
		if player:GetAttribute("OZ_Film") then return {ok=false,error="Cinematic"} end
		if not selected[player] or not returnAllowed or not returnAllowed(player) or not player:GetAttribute("OZ_Resting") or player:GetAttribute("OZ_Arena")
			or player:GetAttribute("OZ_Role") ~= "Solo" then return {ok=false, error="NotResting"} end
		local character = player.Character
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then return {ok=false, error="Dead"} end
		closeCharacter(player)
		if character then
			player.Character = nil
			character:Destroy()
		end
		account.Revision += 1
		return roster(account)
	end
	if selected[player] or not request.slot then return {ok=false, error="Unavailable"} end
	local index = request.slot
	local slot = account.Slots[tostring(index)]
	local check = pending[player]
	pending[player] = nil
	if action == "Delete" and slot then
		local nonce = nextId()
		pending[player] = {index=index, revision=account.Revision, nonce=nonce, expires=os.clock()+20}
		return {ok=true, confirm=nonce}
	elseif action == "Confirm" then
		if not check or check.index ~= index or check.nonce ~= request.confirm or check.expires < os.clock()
			or check.revision ~= account.Revision then return {ok=false, error="Expired"} end
		local draft = ProfileSchema.clone(account)
		if not Account.remove(draft, index, request.revision) or not persist(player, profile, draft) then
			return {ok=false, error="Unavailable"}
		end
		return roster(draft)
	elseif action == "Create" and not slot and request.class and request.color then
		local draft = ProfileSchema.clone(account)
		if not Account.create(draft, index, request.class, request.color) or not persist(player, profile, draft) then
			return {ok=false, error="Unavailable"}
		end
		account = draft
	elseif action == "Continue" and slot then
		account.ActiveSlot = index
		account.Revision += 1
	else
		return {ok=false, error="Unavailable"}
	end
	local epoch = nextId()
	selected[player] = {slot=index, epoch=epoch}
	player:SetAttribute("OZ_SlotEpoch", epoch)
	fire("loaded", player)
	sync(player)
	return {ok=true, epoch=epoch}
end

function DataService.Init()
	local name = if RunService:IsStudio() then STUDIO_STORE else STORE
	-- With Studio API access disabled, ProfileService switches to an in-memory store by itself.
	store = (ProfileService :: any).GetProfileStore(name, Account.template())
end

function DataService.Start()
	Bridge.handleGetProfile(DataService.snapshot)
	Bridge.handle("Roster", rosterRequest)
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
