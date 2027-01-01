--!strict
-- Server authority over which stanzas a player holds: a bitmask in the "OzStanzas" attribute.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Ozymandian.Shared.Config.WorldConfig)
local StanzaData = require(ReplicatedStorage.StanzaData)
local Janitor = require(ReplicatedStorage.Ozymandian.Shared.Util.Janitor)
local DataService = require(script.Parent.DataService)

local janitor = Janitor.new()

local DiscoveryService = {}

local function award(player: Player, prompt: ProximityPrompt, id: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local point = prompt.Parent
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or not point or not point:IsA("BasePart") then
		return
	end
	-- slack for latency
	if (root.Position - point.Position).Magnitude > Config.Prompt.distance + 8 then
		return
	end
	for index, stanza in StanzaData do
		if stanza.id == id then
			local mask = (player:GetAttribute("OzStanzas") :: number?) or 0
			player:SetAttribute("OzStanzas", bit32.bor(mask, bit32.lshift(1, index - 1)))
			-- bumps even on a repeat visit so the journal reopens
			player:SetAttribute("OzExamined", `{index}:{os.clock()}`)
			DataService.update(player, function(data)
				if data.DiscoveredLocations[id] then
					return false
				end
				data.DiscoveredLocations[id] = true
				return true
			end)
		end
	end
end

-- Rebuilds the journal from the saved profile.
function DiscoveryService.restore(player: Player, discovered: { [string]: boolean })
	local mask = 0
	for index, stanza in StanzaData do
		if discovered[stanza.id] then
			mask = bit32.bor(mask, bit32.lshift(1, index - 1))
		end
	end
	player:SetAttribute("OzStanzas", mask)
end

function DiscoveryService.Start(monuments: Folder)
	for _, descendant in monuments:GetDescendants() do
		if descendant:IsA("ProximityPrompt") then
			local id = descendant:GetAttribute("OzId") :: string
			janitor:Add(descendant.Triggered:Connect(function(player)
				award(player, descendant, id)
			end))
		end
	end
end

function DiscoveryService.Destroy()
	janitor:Cleanup()
end

return DiscoveryService
