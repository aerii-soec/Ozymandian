--!strict
-- Server authority over which stanzas a player holds: a bitmask in the "OzStanzas" attribute.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Ozymandian.Shared.Config.WorldConfig)
local StanzaData = require(ReplicatedStorage.StanzaData)
local Janitor = require(ReplicatedStorage.Ozymandian.Shared.Util.Janitor)
local DataService = require(script.Parent.DataService)
local InteractionService = require(script.Parent.InteractionService)

local janitor = Janitor.new()

local DiscoveryService = {}

local function award(player: Player, point: BasePart, id: string)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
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
	local ids: { string } = {}
	for _, descendant in monuments:GetDescendants() do
		if descendant:IsA("ProximityPrompt") then
			-- MonumentBuilder marks the spot; the shared interaction system drives it.
			local id = descendant:GetAttribute("OzId") :: string
			local point = descendant.Parent :: BasePart
			descendant:Destroy()
			table.insert(ids, "Read:" .. id)
			InteractionService.register(point, {
				id = "Read:" .. id, kind = "Inscription", action = "Examine", title = "Inscription",
				range = Config.Prompt.distance, hold = Config.Prompt.hold,
				handler = function(player)
					award(player, point, id)
				end,
			})
		end
	end
	janitor:Add(function()
		for _, id in ids do
			InteractionService.unregister(id)
		end
	end)
end

function DiscoveryService.Destroy()
	janitor:Cleanup()
end

return DiscoveryService
