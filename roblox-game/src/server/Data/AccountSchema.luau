--!strict
-- Slots use string keys so holes serialize as an ordinary dictionary.
local Shared = game:GetService("ReplicatedStorage").Ozymandian.Shared
local Types = require(Shared.Types.GameTypes)
local Classes = require(Shared.Data.ClassDatabase)
local Avatars=require(Shared.Data.Avatars)
local Formulas = require(Shared.Stats.Formulas)
local ProfileSchema = require(script.Parent.ProfileSchema)
local AccountSchema = {}
export type Account = {
	Version: number, ActiveSlot: number, Revision: number, MigratedFrom: number,
	Entitlements: {[string]:boolean}, Slots: { [string]: Types.ProfileData },
}

function AccountSchema.template(): Account
	return { Version = 4, ActiveSlot = 0, Revision = 0, MigratedFrom = 0, Entitlements = {}, Slots = {} }
end

local function indexValid(index: number): boolean
	return index == 1 or index == 2 or index == 3
end

-- Work on a copy. Never turn an unreadable account into three empty slots.
function AccountSchema.load(raw: any): Account?
	if type(raw) ~= "table" or type(raw.Version) ~= "number" or raw.Version % 1 ~= 0 or raw.Version < 1 or raw.Version > 4 then return nil end
	if raw.Version < 4 then
		if raw.Slots ~= nil or type(raw.Inventory) ~= "table" or type(raw.Stats) ~= "table" then return nil end
		local account = AccountSchema.template()
		local slot = ProfileSchema.clone(raw)
		slot.ClassId, slot.StarterGranted, slot.Unspent = "Legacy", true, 0
		slot.Baseline = Classes.baseline("Legacy")
		slot.Created, slot.IntroCompleted = true, true
		ProfileSchema.sanitize(slot)
		account.Slots["1"] = slot
		account.MigratedFrom, account.ActiveSlot = raw.Version, 1
		return account
	end
	if type(raw.Slots) ~= "table" or type(raw.Revision) ~= "number" or raw.Revision < 0
		or raw.Revision % 1 ~= 0 or (raw.ActiveSlot ~= 0 and not indexValid(raw.ActiveSlot)) then return nil end
	local account = ProfileSchema.clone(raw)
	if type(account.Entitlements)~="table" then account.Entitlements={} end
	for key, slot in account.Slots do
		if key ~= "1" and key ~= "2" and key ~= "3" then return nil end
		if type(slot) ~= "table" or slot.Version ~= 4 or slot.Created ~= true or type(slot.Inventory) ~= "table"
			or type(slot.Stats) ~= "table" or (slot.ClassId ~= "Legacy" and not Classes.get(slot.ClassId)) then return nil end
		ProfileSchema.sanitize(slot)
		if not slot.Quest.flags.Journey19 then slot.IntroCompleted = true end
		local family=Formulas.derive(slot).weaponClass
		for key,id in slot.Avatar do
			if account.Entitlements[id]~=true or not Avatars.fits(id,key,family) or not (slot.Equipment :: any)[key] then slot.Avatar[key]=nil end
		end
	end
	return account
end

function AccountSchema.create(account: Account, index: number, id: string, color: string): boolean
	local preset = Classes.get(id)
	local key = tostring(index)
	if not indexValid(index) or account.Slots[key] or not preset or not (Classes.Colors :: any)[color] then return false end
	local slot = ProfileSchema.template()
	slot.ClassId, slot.Appearance, slot.IntroCompleted = id, color, false
	slot.Quest.flags.Journey19 = true
	slot.Baseline = Classes.baseline(id)
	slot.StarterGranted = true
	for _, item in preset.gear do
		local entry = ProfileSchema.addItem(slot, item)
		if not entry or not ProfileSchema.equip(slot, entry.uid) then return false end
	end
	if preset.alternate and not ProfileSchema.addItem(slot, preset.alternate) then return false end
	ProfileSchema.sanitize(slot)
	local derived = Formulas.derive(slot)
	if #derived.unmet > 0 or derived.tier == "Overloaded" then return false end
	account.Slots[key] = slot
	account.ActiveSlot = index
	account.Revision += 1
	return true
end

function AccountSchema.remove(account: Account, index: number, revision: number): boolean
	if not indexValid(index) or account.Revision ~= revision or not account.Slots[tostring(index)] then return false end
	account.Slots[tostring(index)] = nil
	if account.ActiveSlot == index then account.ActiveSlot = 0 end
	account.Revision += 1
	return true
end

return AccountSchema
