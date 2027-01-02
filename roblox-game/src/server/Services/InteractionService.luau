--!strict
-- Registry of everything in the world that can be used. The client proposes an id; this validates
-- range, facing, ownership and life before any handler runs.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Bridge = require(Shared.Network.NetworkBridge)
local Janitor = require(Shared.Util.Janitor)

local LATENCY_SLACK = 5
local COOLDOWN = 0.25

export type Spec = {
	id: string,
	kind: string, -- Monolith | Bloodstain | Loot | Door | Fog | Dialogue | Sign | Inscription
	action: string,
	title: string,
	range: number?,
	hold: number?,
	owner: number?, -- UserId: only this player may use (and see) it
	except: number?, -- UserId: this player may not
	handler: (Player) -> (),
}

type Entry = { part: BasePart, spec: Spec }

local janitor = Janitor.new()
local entries: { [string]: Entry } = {}
local lastUse: { [Player]: number } = {}

local InteractionService = {}

function InteractionService.unregister(id: string)
	local entry = entries[id]
	if entry then
		entries[id] = nil
		CollectionService:RemoveTag(entry.part, "OZ_Interact")
	end
end

function InteractionService.register(part: BasePart, spec: Spec): () -> ()
	InteractionService.unregister(spec.id)
	local entry: Entry = { part = part, spec = spec }
	entries[spec.id] = entry
	part:SetAttribute("OZ_Id", spec.id)
	part:SetAttribute("OZ_Kind", spec.kind)
	part:SetAttribute("OZ_Action", spec.action)
	part:SetAttribute("OZ_Title", spec.title)
	part:SetAttribute("OZ_Range", spec.range or 10)
	part:SetAttribute("OZ_Hold", spec.hold or 0)
	part:SetAttribute("OZ_Owner", spec.owner)
	part:SetAttribute("OZ_Except", spec.except)
	CollectionService:AddTag(part, "OZ_Interact")
	return function()
		if entries[spec.id] == entry then
			InteractionService.unregister(spec.id)
		end
	end
end

function InteractionService.part(id: string): BasePart?
	local entry = entries[id]
	return if entry then entry.part else nil
end

function InteractionService.trigger(player: Player, id: string): boolean
	if player:GetAttribute("OZ_Arena") or player:GetAttribute("OZ_Forming") or player:GetAttribute("OZ_Cue") then return false end
	local entry = entries[id]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not entry or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local spec, part = entry.spec, entry.part
	if (spec.owner and spec.owner ~= player.UserId) or spec.except == player.UserId then
		return false
	end
	local offset = (part.Position - root.Position) * Vector3.new(1, 0, 1)
	local distance = offset.Magnitude
	local reach = (spec.range or 10) + LATENCY_SLACK
	if distance > reach or math.abs(part.Position.Y - root.Position.Y) > 14 then
		return false
	end
	-- You have to face what you use. Lenient here (latency); the client is stricter.
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if distance > 3 and look.Magnitude > 0.1 and look.Unit:Dot(offset.Unit) < -0.1 then
		return false
	end
	local now = os.clock()
	if now - (lastUse[player] or -10) < COOLDOWN then
		return false
	end
	lastUse[player] = now
	spec.handler(player)
	return true
end

function InteractionService.Start()
	janitor:Add(Bridge.onInteract(function(player, id)
		InteractionService.trigger(player, id)
	end))
	janitor:Add(game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastUse[player] = nil
	end))
end

function InteractionService.Destroy()
	for id in table.clone(entries) do
		InteractionService.unregister(id)
	end
	janitor:Cleanup()
	table.clear(lastUse)
end

return InteractionService
