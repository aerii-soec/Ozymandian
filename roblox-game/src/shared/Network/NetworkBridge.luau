--!strict
-- The only place that knows where RemoteEvents live: ReplicatedStorage.Events.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type HitPayload = {
	kind: string, -- Hit | Block | Parry | GuardBreak | Stagger | Evade | Swing | Roll | Telegraph
	position: Vector3,
	attacker: Model?,
	target: Model?,
	amount: number?,
	heavy: boolean?,
}

export type StatePayload = {
	state: string,
	duration: number,
	stamina: number,
	poise: number,
	health: number,
	maxHealth: number,
	ack: number, -- last client input sequence the server processed
	rebuke: number, -- seconds left in the rebuke window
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

local NAMES = { "CombatAction", "HitReplicate", "StateSync", "BossStateSync" }

local NetworkBridge = {}

function NetworkBridge.Init()
	if not RunService:IsServer() then
		return
	end
	local existing = ReplicatedStorage:FindFirstChild("Events")
	local folder: Instance = existing or Instance.new("Folder")
	if not existing then
		folder.Name = "Events"
		folder.Parent = ReplicatedStorage
	end
	for _, name in NAMES do
		if not folder:FindFirstChild(name) then
			local remote = Instance.new("RemoteEvent")
			remote.Name = name
			remote.Parent = folder
		end
	end
end

local function get(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild("Events"):WaitForChild(name) :: RemoteEvent
end

-- Client -> Server
function NetworkBridge.sendAction(intent: string, dir: Vector3?, seq: number)
	get("CombatAction"):FireServer(intent, dir, seq)
end

function NetworkBridge.onAction(handler: (Player, unknown, unknown, unknown) -> ()): RBXScriptConnection
	return get("CombatAction").OnServerEvent:Connect(handler)
end

-- Server -> Clients
function NetworkBridge.replicateHit(payload: HitPayload, except: Player?)
	local remote = get("HitReplicate")
	for _, player in game:GetService("Players"):GetPlayers() do
		if player ~= except then
			remote:FireClient(player, payload)
		end
	end
end

function NetworkBridge.syncState(player: Player, payload: StatePayload)
	get("StateSync"):FireClient(player, payload)
end

function NetworkBridge.syncBoss(payload: BossPayload, player: Player?)
	if player then
		get("BossStateSync"):FireClient(player, payload)
	else
		get("BossStateSync"):FireAllClients(payload)
	end
end

function NetworkBridge.onHit(handler: (HitPayload) -> ()): RBXScriptConnection
	return get("HitReplicate").OnClientEvent:Connect(handler)
end

function NetworkBridge.onState(handler: (StatePayload) -> ()): RBXScriptConnection
	return get("StateSync").OnClientEvent:Connect(handler)
end

function NetworkBridge.onBoss(handler: (BossPayload) -> ()): RBXScriptConnection
	return get("BossStateSync").OnClientEvent:Connect(handler)
end

return NetworkBridge
