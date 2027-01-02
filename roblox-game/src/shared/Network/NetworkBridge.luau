--!strict
-- The only module that touches RemoteEvents / RemoteFunctions (ReplicatedStorage.Ozymandian.Remotes).
-- Client -> server traffic is a NetworkPacket that must pass, in order:
--   1. the per-player rate limit, 2. the envelope schema, 3. the payload schema.
-- Anything else is dropped, and a player who keeps sending garbage is removed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = script.Parent.Parent
local Types = require(Shared.Types.GameTypes)
local DialogueTypes = require(Shared.Types.DialogueTypes)
local ProgressionFlags = require(Shared.Data.ProgressionFlags)
local Guard = require(script.Parent.Guard)
local RateLimiter = require(script.Parent.RateLimiter)

export type HitPayload = {
	kind: string, -- Hit | Block | Parry | GuardBreak | Stagger | Evade | Swing | Roll | Telegraph
	position: Vector3,
	action: string?, -- action at the time of the effect
	direction: Vector3?, -- roll burst can arrive before the replicated attributes
	airDash: boolean?,
	attacker: Model?,
	target: Model?,
	amount: number?,
	heavy: boolean?,
}

export type StatePayload = {
	state: Types.CombatState,
	action: string?,
	duration: number,
	stamina: number,
	maxStamina: number,
	poise: number,
	health: number,
	maxHealth: number,
	ack: number, -- last client input sequence the server processed
	riposte: number, -- seconds left in the riposte window
	rejected: boolean?,
}

export type BossPayload = {
	type: string, -- Status | Telegraph | Strike | Shockwave | Phase | Defeated | Reset
	name: string?,
	title: string?,
	engaged: boolean?,
	health: number?,
	maxHealth: number?,
	poise: number?,
	maxPoise: number?,
	phase: number?,
	state: string?,
	move: string?,
	shape: string?,
	cframe: CFrame?,
	radius: number?,
	angle: number?,
	width: number?,
	duration: number?,
	unblockable: boolean?,
	speed: number?,
}

-- Server -> client for story bosses: the bar, the title card and every telegraphed effect.
export type EncounterPayload = {
	kind: string, -- Bar | Intro | Phase | Death | Felled | Hide | Circle | Arc | Line | Geyser | Shadow | Feathers | Screech | Storm | Slam | Clear
	boss: string?,
	name: string?,
	epithet: string?,
	health: number?,
	maxHealth: number?,
	posture: number?,
	maxPosture: number?,
	phase: number?,
	phaseName: string?,
	thresholds: { number }?,
	staggered: boolean?,
	invulnerable: boolean?,
	duration: number?,
	cframe: CFrame?,
	position: Vector3?,
	points: { Vector3 }?,
	target: Model?,
	radius: number?,
	angle: number?,
	width: number?,
	length: number?,
	speed: number?,
	music: string?,
}

export type NoticePayload = {
	kind: string, -- Essence | EssenceLost | Recovered | Rested | Denied
	message: string,
	amount: number?,
}

export type IntentName =
	"Light" | "HeavyStart" | "HeavyRelease" | "Dodge" | "Slide" | "BlockStart" | "BlockEnd"
	| "SprintStart" | "SprintEnd" | "Art" | "Heal"

-- Server -> client world UI: monolith menu, dialogue, session roster.
export type WorldPayload = {
	expires:number?,
	kind: string, -- Monolith | Close | Dialogue | Session
	id: string?,
	title: string?,
	text: string?,
	destinations: { { id: string, title: string } }?,
	role: string?,
	members: { { name: string, role: string } }?,
	open: boolean?,
}

export type ActionPayload = { intent: IntentName, dir: Vector3? }

type Connection = RBXScriptConnection

local FOLDER = "Remotes"
local EVENTS = { "CombatAction", "HitReplicate", "StateSync", "BossStateSync", "ProfileSync", "Notice", "WorldSync", "Interact", "Story", "ProgressionSync", "BossEncounter" }
local FUNCTIONS = { "Party","Ready","EndCue", "Forge", "Cast", "Roster", "GetProfile", "EquipItem", "UnequipItem", "LevelUp", "Deposit", "Withdraw", "Travel", "LeaveRest", "StoryAction", "MapTravel" }

local KICK_AFTER = 150 -- violations inside one 10 s window

local RULES: { [string]: RateLimiter.Rule } = {
	CombatAction = { rate = 20, burst = 30 },
	CombatRelease = { rate = 25, burst = 40 }, -- separate, so a flood of presses cannot leave a key "held"
	Party={rate=2,burst=6}, Ready={rate=2,burst=4}, EndCue={rate=2,burst=4},
	Forge = {rate=3,burst=5}, Cast = {rate=4,burst=6},
	Roster = { rate = 2, burst = 6 },
	GetProfile = { rate = 1, burst = 8 }, -- several client controllers ask once at start
	EquipItem = { rate = 3, burst = 6 },
	UnequipItem = { rate = 3, burst = 6 },
	Interact = { rate = 4, burst = 8 },
	LevelUp = { rate = 6, burst = 12 },
	Deposit = { rate = 4, burst = 8 },
	Withdraw = { rate = 4, burst = 8 },
	Travel = { rate = 1, burst = 3 },
	MapTravel = { rate = 0.5, burst = 3 },
	LeaveRest = { rate = 3, burst = 6 },
	StoryAction = { rate = 5, burst = 12 },
}

local RELEASES: { [string]: boolean } = { HeavyRelease = true, BlockEnd = true, SprintEnd = true }

local INTENTS = { "Light", "HeavyStart", "HeavyRelease", "Dodge", "Slide", "BlockStart", "BlockEnd", "SprintStart", "SprintEnd", "Art", "Heal" }

local SCHEMAS: { [string]: Guard.Check } = {
	CombatAction = Guard.shape({ intent = Guard.literal(INTENTS), dir = Guard.optional(Guard.vector3(1.05)) }),
	Party=Guard.shape({action=Guard.literal({"Invite","Accept","Decline","Promote","Leave","Kick","Disband"}),target=Guard.integer(-2^52,2^52),token=Guard.integer(0,2^52)}),
	Ready=Guard.shape({token=Guard.integer(1,2^52),answer=Guard.literal({"Yes","No"})}),
	EndCue=Guard.shape({id=Guard.string(48)}),
	Forge = Guard.shape({action=Guard.literal({"Buy","Upgrade","Avatar"}),id=Guard.string(48),socket=Guard.literal({"Stock","MainHand","Accessory1","Accessory2","Body"}),revision=Guard.integer(0,2^52)}),
	Cast = Guard.shape({uid=Guard.string(24),weapon=Guard.string(48),index=Guard.integer(1,4)}),
	Roster = Guard.shape({
		action = Guard.literal({"List","Create","Continue","Return","Delete","Confirm"}),
		slot = Guard.optional(Guard.integer(1,3)),
		revision = Guard.optional(Guard.integer(0, 2^52)),
		class = Guard.optional(Guard.literal({"Knight","Hunter","Cleric","Wizard"})),
		color = Guard.optional(Guard.literal({"Ochre","Indigo","Sage","Wine"})),
		confirm = Guard.optional(Guard.integer(1, 2^31)),
	}),
	GetProfile = Guard.shape({}),
	EquipItem = Guard.shape({ uid = Guard.string(24) }),
	UnequipItem = Guard.shape({ slot = Guard.literal({ "MainHand", "OffHand", "Body", "Accessory1", "Accessory2", "Talisman" }) }),
	Interact = Guard.shape({ id = Guard.string(48) }),
	LevelUp = Guard.shape({ stat = Guard.literal({ "Vigor", "Endurance", "Strength", "Dexterity", "Resonance", "Critical", "Intelligence", "Respec" }), revision = Guard.integer(0, 2^52) }),
	Deposit = Guard.shape({ uid = Guard.string(24) }),
	Withdraw = Guard.shape({ uid = Guard.string(24) }),
	Travel = Guard.shape({ id = Guard.string(32) }),
	MapTravel = Guard.shape({ id = Guard.string(32) }),
	LeaveRest = Guard.shape({}),
	StoryAction = Guard.shape({
		action = Guard.literal({ "Choose", "Close", "Continue", "UseItem", "Transpose" }),
		id = Guard.optional(Guard.string(48)),
		option = Guard.optional(Guard.string(32)),
	}),
}

local NetworkBridge = {}

local limiter = RateLimiter.new()
local sequence = 0

local function envelope(name: string): Guard.Check
	return Guard.shape({
		name = Guard.literal({ name }),
		seq = Guard.integer(0, 2 ^ 31),
		epoch = Guard.optional(Guard.integer(0, 2 ^ 31)),
		sentAt = Guard.number(-1e12, 1e12),
		payload = SCHEMAS[name],
	})
end

local ENVELOPES: { [string]: Guard.Check } = {}
for name in SCHEMAS do
	ENVELOPES[name] = envelope(name)
end

-- Exposed for tests and for any future remote: true when the packet is well formed.
function NetworkBridge.validate(name: string, packet: unknown): boolean
	local check = ENVELOPES[name]
	return check ~= nil and check(packet)
end

local function bucketFor(name: string, packet: unknown): string
	if name == "CombatAction" and type(packet) == "table" then
		local payload = (packet :: any).payload
		if type(payload) == "table" and RELEASES[payload.intent] then
			return "CombatRelease"
		end
	end
	return name
end

local function punish(player: Player, now: number)
	if limiter:violate(player, now) == KICK_AFTER then
		warn(`[NetworkBridge] removing {player.Name}: too many invalid packets`)
		player:Kick("Connection closed: invalid network traffic.")
	end
end

-- Returns the packet when it may be handled, otherwise the reason it may not.
local function admit(name: string, player: Player, packet: unknown): (Types.NetworkPacket<any>?, string?)
	local now = os.clock()
	local bucket = bucketFor(name, packet)
	if not limiter:allow(player, bucket, RULES[bucket], now) then
		punish(player, now)
		return nil, "RateLimited"
	end
	if not NetworkBridge.validate(name, packet) then
		punish(player, now)
		return nil, "InvalidPayload"
	end
	if name ~= "Roster" and name ~= "GetProfile" then
		local epoch = player:GetAttribute("OZ_SlotEpoch")
		if not epoch or (packet :: any).epoch ~= epoch then return nil, "StaleCharacter" end
	end
	return packet :: Types.NetworkPacket<any>, nil
end

local function folder(): Instance
	local root = ReplicatedStorage:WaitForChild("Ozymandian")
	return root:WaitForChild(FOLDER)
end

local function event(name: string): RemoteEvent
	return folder():WaitForChild(name) :: RemoteEvent
end

local function func(name: string): RemoteFunction
	return folder():WaitForChild(name) :: RemoteFunction
end

-- Server: creates the remotes. Idempotent.
function NetworkBridge.Init()
	if not RunService:IsServer() then
		return
	end
	local root = ReplicatedStorage:WaitForChild("Ozymandian")
	local container = root:FindFirstChild(FOLDER)
	if not container then
		local created = Instance.new("Folder")
		created.Name = FOLDER
		created.Parent = root
		container = created
	end
	local parent = container :: Instance
	local function ensure(class: string, names: { string })
		for _, name in names do
			if not parent:FindFirstChild(name) then
				local remote = Instance.new(class :: any) :: Instance
				remote.Name = name
				remote.Parent = parent
			end
		end
	end
	ensure("RemoteEvent", EVENTS)
	ensure("RemoteFunction", FUNCTIONS)
end

function NetworkBridge.forget(player: Player)
	limiter:forget(player)
end

local function packet(name: string, payload: any, seq: number?): Types.NetworkPacket<any>
	sequence += 1
	return { name = name, epoch = Players.LocalPlayer:GetAttribute("OZ_SlotEpoch"), seq = seq or sequence, sentAt = os.clock(), payload = payload }
end

---------------------------------------------------------------- client -> server

function NetworkBridge.sendAction(intent: IntentName, dir: Vector3?, seq: number)
	event("CombatAction"):FireServer(packet("CombatAction", { intent = intent, dir = dir }, seq))
end

function NetworkBridge.onAction(handler: (Player, ActionPayload, number) -> ()): Connection
	return event("CombatAction").OnServerEvent:Connect(function(player: Player, ...: unknown)
		if select("#", ...) ~= 1 then
			punish(player, os.clock())
			return
		end
		local accepted = admit("CombatAction", player, (...))
		if accepted then
			handler(player, accepted.payload, accepted.seq)
		end
	end)
end

local function serve(name: string, handler: (Player, any) -> any)
	local remote = func(name)
	remote.OnServerInvoke = function(player: Player, ...: unknown): any
		if select("#", ...) ~= 1 then
			punish(player, os.clock())
			return { ok = false, error = "InvalidPayload" }
		end
		local accepted, reason = admit(name, player, (...))
		if not accepted then
			return { ok = false, error = reason }
		end
		if player:GetAttribute("OZ_Cue") and name~="EndCue" and name~="GetProfile" and name~="Roster" then
			return {ok=false,error="Cinematic"}
		end
		if player:GetAttribute("OZ_Arena") and name~="Cast" and name~="GetProfile" and name~="EndCue" then
			return {ok=false,error="In arena"}
		end
		local ok, result = pcall(handler, player, accepted.payload)
		if not ok then
			warn(`[NetworkBridge] {name} handler failed: {result}`)
			return { ok = false, error = "ServerError" }
		end
		return result
	end
end

function NetworkBridge.handleGetProfile(handler: (Player) -> Types.ProfileSnapshot?)
	serve("GetProfile", function(player)
		local snapshot = handler(player)
		return { ok = snapshot ~= nil, snapshot = snapshot }
	end)
end

function NetworkBridge.handleEquip(handler: (Player, string) -> Types.RequestResult)
	serve("EquipItem", function(player, payload)
		return handler(player, payload.uid)
	end)
end

function NetworkBridge.handleUnequip(handler: (Player, Types.EquipmentSlotName) -> Types.RequestResult)
	serve("UnequipItem", function(player, payload)
		return handler(player, payload.slot)
	end)
end

-- Client side of the RemoteFunctions. Yields; never throws.
local function invoke(name: string, payload: any): any
	local ok, result = pcall(function()
		return func(name):InvokeServer(packet(name, payload))
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, error = "Network" }
	end
	return result
end

function NetworkBridge.getProfile(): Types.ProfileSnapshot?
	return invoke("GetProfile", {}).snapshot
end

function NetworkBridge.equip(uid: string): Types.RequestResult
	return invoke("EquipItem", { uid = uid })
end

function NetworkBridge.unequip(slot: Types.EquipmentSlotName): Types.RequestResult
	return invoke("UnequipItem", { slot = slot })
end

---------------------------------------------------------------- server -> client

function NetworkBridge.replicateHit(payload: HitPayload, except: Player?)
	local remote = event("HitReplicate")
	for _, player in Players:GetPlayers() do
		if player ~= except then
			local source=payload.attacker or payload.target
			local scope=source and source:GetAttribute("OZ_Encounter")
			if scope==player:GetAttribute("OZ_Encounter") then remote:FireClient(player,payload) end
		end
	end
end

function NetworkBridge.syncState(player: Player, payload: StatePayload)
	event("StateSync"):FireClient(player, payload)
end

function NetworkBridge.syncBoss(payload: BossPayload, player: Player?)
	if player then
		event("BossStateSync"):FireClient(player, payload)
	else
		event("BossStateSync"):FireAllClients(payload)
	end
end

function NetworkBridge.syncProgression(player: Player, replica: ProgressionFlags.Replica)
	event("ProgressionSync"):FireClient(player, replica)
end

function NetworkBridge.onProgression(handler: (ProgressionFlags.Replica) -> ()): Connection
	return event("ProgressionSync").OnClientEvent:Connect(handler)
end

-- Without a player, everyone hears it (telegraphs must be seen by bystanders too).
function NetworkBridge.encounter(payload: EncounterPayload, player: Player?)
	if player then
		event("BossEncounter"):FireClient(player, payload)
	else
		event("BossEncounter"):FireAllClients(payload)
	end
end

function NetworkBridge.onEncounter(handler: (EncounterPayload) -> ()): Connection
	return event("BossEncounter").OnClientEvent:Connect(handler)
end

function NetworkBridge.syncProfile(player: Player, snapshot: Types.ProfileSnapshot)
	event("ProfileSync"):FireClient(player, snapshot)
end

function NetworkBridge.notify(player: Player, payload: NoticePayload)
	event("Notice"):FireClient(player, payload)
end

function NetworkBridge.onHit(handler: (HitPayload) -> ()): Connection
	return event("HitReplicate").OnClientEvent:Connect(handler)
end

function NetworkBridge.onState(handler: (StatePayload) -> ()): Connection
	return event("StateSync").OnClientEvent:Connect(handler)
end

function NetworkBridge.onBoss(handler: (BossPayload) -> ()): Connection
	return event("BossStateSync").OnClientEvent:Connect(handler)
end

function NetworkBridge.onProfile(handler: (Types.ProfileSnapshot) -> ()): Connection
	return event("ProfileSync").OnClientEvent:Connect(handler)
end

function NetworkBridge.onNotice(handler: (NoticePayload) -> ()): Connection
	return event("Notice").OnClientEvent:Connect(handler)
end

function NetworkBridge.onWorld(handler: (WorldPayload) -> ()): Connection
	return event("WorldSync").OnClientEvent:Connect(handler)
end

function NetworkBridge.world(player: Player, payload: WorldPayload)
	event("WorldSync"):FireClient(player, payload)
end

-- Generic request / response, validated and rate limited like every other packet.
function NetworkBridge.handle(name: string, handler: (Player, any) -> Types.RequestResult)
	serve(name, handler)
end

function NetworkBridge.call(name: string, payload: any): Types.RequestResult
	return invoke(name, payload)
end

function NetworkBridge.sendInteract(id: string)
	event("Interact"):FireServer(packet("Interact", { id = id }))
end

function NetworkBridge.onInteract(handler: (Player, string) -> ()): Connection
	return event("Interact").OnServerEvent:Connect(function(player: Player, ...: unknown)
		if select("#", ...) ~= 1 then
			punish(player, os.clock())
			return
		end
		local accepted = admit("Interact", player, (...))
		if accepted then
			handler(player, accepted.payload.id)
		end
	end)
end

---------------------------------------------------------------- story

function NetworkBridge.story(player: Player, payload: DialogueTypes.StoryPayload)
	if payload.kind=="Cinematic" and payload.cue then
		local cue=payload.cue.id
		local deadline=workspace:GetServerTimeNow()+5
		player:SetAttribute("OZ_Cue",cue)
		player:SetAttribute("OZ_CueDeadline",deadline)
		task.delay(5,function()
			if player.Parent and player:GetAttribute("OZ_CueDeadline")==deadline then
				player:SetAttribute("OZ_Cue",nil)
				player:SetAttribute("OZ_CueDeadline",nil)
			end
		end)
	end
	event("Story"):FireClient(player, payload)
end

function NetworkBridge.onStory(handler: (DialogueTypes.StoryPayload) -> ()): Connection
	return event("Story").OnClientEvent:Connect(handler)
end

function NetworkBridge.storyAction(action: string, id: string?, option: string?): Types.RequestResult
	return invoke("StoryAction", { action = action, id = id, option = option })
end

-- Server teardown: drop every RemoteFunction callback so nothing keeps a service alive.
function NetworkBridge.release()
	local root = ReplicatedStorage:FindFirstChild("Ozymandian")
	local container = root and root:FindFirstChild(FOLDER)
	if not container then
		return
	end
	for _, name in FUNCTIONS do
		local remote = container:FindFirstChild(name)
		if remote then
			(remote :: any).OnServerInvoke = nil
		end
	end
end

return NetworkBridge
