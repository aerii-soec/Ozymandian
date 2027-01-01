--!strict
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Mastery = require(Shared.Stats.Mastery)
local Bridge = require(Shared.Network.NetworkBridge)
local Data = require(script.Parent.DataService)

-- Damage credit belongs to one life of a target and one activation of the player's slot.
type Credit = { epoch: number, family: string, damage: number, last: number }
local credit: {[Model]: {[Player]: Credit}} = setmetatable({}, { __mode = "k" }) :: any
local Service = {}

function Service.record(model: Model, humanoid: Humanoid, player: Player, family: string, amount: number)
	local source = model:GetAttribute("OZ_MasterySource")
	local epoch = player:GetAttribute("OZ_SlotEpoch")
	if not source or not epoch or amount <= 0 then return end
	local now = os.clock()
	local ledger = credit[model] or {}
	credit[model] = ledger
	local row = ledger[player]
	if not row or row.epoch ~= epoch or row.family ~= family or now - row.last > 25 then
		row = { epoch = epoch, family = family, damage = 0, last = now }
		ledger[player] = row
	end
	row.damage += amount
	row.last = now
	if humanoid.Health > 0 then return end
	credit[model] = nil
	local boss = model:GetAttribute("OZ_StoryBoss") ~= nil
	local amountXP = if boss then 180 else 32
	local stamp = os.time()
	for actor, entry in ledger do
		if actor:GetAttribute("OZ_SlotEpoch") ~= entry.epoch or now - entry.last > 25
			or entry.damage < humanoid.MaxHealth * 0.08 then continue end
		local changed = Data.update(actor, function(draft)
			local history = draft.MasteryHistory
			-- Persist cooldowns through rest, streaming and rejoin. Count one reward per target.
			local recent = 0
			for id, time in history do
				if type(time) ~= "number" or stamp - time >= 600 then
					history[id] = nil
				elseif stamp - time < 60 then
					recent += 1
				end
			end
			if history[source] or (not boss and recent >= 8) then return false end
			if not Mastery.earn(draft, entry.family, amountXP) then return false end
			history[source] = stamp
			return true
		end)
		if changed then
			Bridge.notify(actor, { kind = "Essence", message = `{entry.family} mastery  +{amountXP} XP` })
		end
	end
end

return Service
