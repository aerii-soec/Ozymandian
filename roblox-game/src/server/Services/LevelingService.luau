--!strict
-- Attribute upgrades while resting. Cost = BaseCost * Level ^ Exponent (see Formulas.levelCost).
-- Vigor -> health, Endurance -> stamina and equip load, Strength / Dexterity -> weapon scaling.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Types = require(Shared.Types.GameTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local ProfileSchema = require(script.Parent.Parent.Data.ProfileSchema)
local DataService = require(script.Parent.DataService)
local InventoryService = require(script.Parent.InventoryService)

local LevelingService = {}

function LevelingService.levelUp(player: Player, stat: string): Types.RequestResult
	if player:GetAttribute("OZ_Resting") == nil then
		return { ok = false, error = "NotResting" }
	end
	local reason: string? = "Unavailable"
	local applied = DataService.update(player, function(data)
		local ok, why = ProfileSchema.levelUp(data, stat)
		reason = why
		return ok
	end)
	if not applied then
		return { ok = false, error = reason }
	end
	InventoryService.recalculate(player, true)
	return { ok = true }
end

function LevelingService.Start()
	Bridge.handle("LevelUp", function(player: Player, payload: any)
		return LevelingService.levelUp(player, payload.stat)
	end)
end

function LevelingService.Destroy() end

return LevelingService
