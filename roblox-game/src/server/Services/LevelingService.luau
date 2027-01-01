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

local CombatService = require(script.Parent.CombatService)
local Config = require(Shared.Config.CombatConfig)
local LevelingService = {}

function LevelingService.levelUp(player: Player, stat: string): Types.RequestResult
	local c = CombatService.combatantOf(player)
	if not c or not c.machine or c.humanoid.Health <= 0 or c.machine.state ~= "Idle" or c.session
		or player:GetAttribute("OZ_Arena") or os.clock() - c.machine.lastCombat < Config.CombatTimeout then
		return { ok = false, error = "InCombat" }
	end
	if player:GetAttribute("OZ_Resting") == nil then
		return { ok = false, error = "NotResting" }
	end
	local reason: string? = "Unavailable"
	local applied = DataService.update(player, function(data)
		if stat == "Respec" then
			local ok, why = ProfileSchema.respec(data)
			reason = why
			return ok
		end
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
		if payload.revision ~= DataService.revision(player) then return {ok=false, error="StaleCharacter"} end
		return LevelingService.levelUp(player, payload.stat)
	end)
end

function LevelingService.Destroy() end

return LevelingService
