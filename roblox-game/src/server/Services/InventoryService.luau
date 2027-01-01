--!strict
-- Equipment engine: equip, store, grant, and re-derive every stat whenever any of it changes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local Types = require(Shared.Types.GameTypes)
local Bridge = require(Shared.Network.NetworkBridge)
local Formulas = require(Shared.Stats.Formulas)
local Classes = require(Shared.Data.ClassDatabase)
local SM = require(Shared.Combat.CharacterStateMachine)
local ItemDatabase = require(Shared.Data.ItemDatabase)
local ItemLore = require(Shared.Data.ItemLoreDatabase)
local Hitbox = require(Shared.Combat.HitboxService)
local WeaponBuilder = require(Shared.Assets.WeaponBuilder)
local ProfileSchema = require(script.Parent.Parent.Data.ProfileSchema)
local DataService = require(script.Parent.DataService)
local CombatService = require(script.Parent.CombatService)

local InventoryService = {}

local function inCombat(c: CombatService.Combatant): boolean
	local m = c.machine
	return m ~= nil and os.clock() - m.lastCombat < Config.CombatTimeout
end

-- Publishes derived values and applies them to the live character. `heal` also refills the bars.
function InventoryService.recalculate(player: Player, heal: boolean?)
	local data = DataService.peek(player)
	if not data then
		return
	end
	local derived = Formulas.derive(data)
	player:SetAttribute("OZ_MaxMana", derived.maxMana)
	player:SetAttribute("OZ_ArtMana", derived.artMana)
	local mana = player:GetAttribute("OZ_Mana")
	player:SetAttribute("OZ_Mana", if heal or not mana then derived.maxMana else math.min(mana, derived.maxMana))
	player:SetAttribute("OZ_Tier", derived.tier)
	player:SetAttribute("OZ_MaxStamina", derived.maxStamina)
	player:SetAttribute("OZ_Weight", derived.equipWeight)
	player:SetAttribute("OZ_Capacity", derived.equipCapacity)
	player:SetAttribute("OZ_Speed", derived.attackSpeed)
	player:SetAttribute("OZ_Art", derived.weaponArt)
	player:SetAttribute("OZ_MaxPoise", derived.maxPoise)
	player:SetAttribute("OZ_Flask", data.FlaskCharges)

	local c = CombatService.combatantOf(player)
	local m = c and c.machine
	if not c or not m then
		return
	end
	SM.setLoad(m, derived.tier, derived.maxStamina)
	m.speed = derived.attackSpeed
	m.art = derived.weaponArt
	m.maxPoise = derived.maxPoise
	m.poise = math.min(m.poise, derived.maxPoise)
	m.flask = data.FlaskCharges
	c.derived = derived
	c.damageMultiplier = derived.damageMultiplier
	c.impact = if derived.weaponMet then 1 else Formulas.UnmetEffectiveness
	c.defense = derived.defense
	c.shield = derived.shieldMet

	local humanoid = c.humanoid
	local alive = humanoid.Health > 0
	humanoid.MaxHealth = derived.maxHealth
	if alive then
		humanoid.Health = if heal then derived.maxHealth else math.min(humanoid.Health, derived.maxHealth)
	end
	if heal then
		m.stamina, m.poise = derived.maxStamina, derived.maxPoise
	end
	c.dirty = true

	local palette = (Classes.Colors :: any)[data.Appearance] or Classes.Colors.Ochre
	local worn: {[string]: string} = {}
	for _, item in data.Inventory do
		for key, uid in data.Equipment :: any do
			if uid == item.uid then worn[key] = item.itemId end
		end
	end
	WeaponBuilder.dress(c.model, worn, Color3.fromRGB(palette[1], palette[2], palette[3]))
	local shield = c.model:FindFirstChild("OzShield")
	local wanted = data.Equipment.OffHand ~= nil
	if shield and not wanted then
		shield:Destroy()
	elseif wanted and not shield then
		WeaponBuilder.buildShield(c.model)
	end
	local weapon = c.model:FindFirstChild("OzWeapon")
	if weapon and c.model:GetAttribute("OZ_WeaponClass") ~= derived.weaponClass then
		weapon:Destroy()
		WeaponBuilder.buildSword(c.model, derived.weaponClass)
		c.reach = Hitbox.measureReach(c.model)
	end
	c.model:SetAttribute("OZ_WeaponClass", derived.weaponClass)
	c.model:SetAttribute("OZ_Speed", derived.attackSpeed)
end

local function change(player: Player, mutate: (Types.ProfileData) -> (boolean, string?)): Types.RequestResult
	local reason: string? = "Unavailable"
	local applied = DataService.update(player, function(data)
		local ok, why = mutate(data)
		reason = why
		return ok
	end)
	if not applied then
		return { ok = false, error = reason }
	end
	InventoryService.recalculate(player)
	return { ok = true }
end

local function changeEquipment(player: Player, mutate: (Types.ProfileData) -> (boolean, string?)): Types.RequestResult
	local c = CombatService.combatantOf(player)
	if not c or not c.machine or c.humanoid.Health <= 0 then
		return { ok = false, error = "Dead" }
	end
	if c.machine.state ~= "Idle" or inCombat(c) then
		return { ok = false, error = "InCombat" }
	end
	return change(player, mutate)
end

function InventoryService.equip(player: Player, uid: string): Types.RequestResult
	return changeEquipment(player, function(data)
		return ProfileSchema.equip(data, uid)
	end)
end

function InventoryService.unequip(player: Player, slot: Types.EquipmentSlotName): Types.RequestResult
	return changeEquipment(player, function(data)
		return ProfileSchema.unequip(data, slot)
	end)
end

-- Storage is only reachable while resting (OZ_Resting is written by the server alone).
local function stored(player: Player, mutate: (Types.ProfileData) -> (boolean, string?)): Types.RequestResult
	if player:GetAttribute("OZ_Resting") == nil then
		return { ok = false, error = "NotResting" }
	end
	return change(player, mutate)
end

function InventoryService.deposit(player: Player, uid: string): Types.RequestResult
	return stored(player, function(data)
		return ProfileSchema.deposit(data, uid)
	end)
end

function InventoryService.withdraw(player: Player, uid: string): Types.RequestResult
	return stored(player, function(data)
		return ProfileSchema.withdraw(data, uid)
	end)
end

-- Adds an item once per `flag` (a looted corpse), atomically.
function InventoryService.grantOnce(player: Player, itemId: string, flag: string): boolean
	local granted = DataService.update(player, function(data)
		if data.DiscoveredLocations[flag] or not ProfileSchema.addItem(data, itemId) then
			return false
		end
		data.DiscoveredLocations[flag] = true
		return true
	end)
	if granted then
		local item = ItemDatabase.get(itemId)
		Bridge.notify(player, { kind = "Item", message = `{if item then item.name else itemId} obtained` })
		InventoryService.recalculate(player)
	end
	return granted
end

function InventoryService.Start()
	Bridge.handleEquip(InventoryService.equip)
	Bridge.handleUnequip(InventoryService.unequip)
	Bridge.handle("Deposit", function(player: Player, payload: any)
		return InventoryService.deposit(player, payload.uid)
	end)
	Bridge.handle("Withdraw", function(player: Player, payload: any)
		return InventoryService.withdraw(player, payload.uid)
	end)
end

-- Drinks, crushes or unties a consumable. Not in the middle of a fight.
function InventoryService.use(player: Player, uid: string): Types.RequestResult
	return changeEquipment(player, function(data)
		for index, slot in data.Inventory do
			if slot.uid == uid then
				local item = ItemDatabase.get(slot.itemId)
				local effect = item and item.use
				if not effect then
					return false, "NotUsable"
				end
				table.remove(data.Inventory, index)
				if effect.flask then
					data.FlaskCharges = data.FlaskMax
				end
				if effect.essence then
					ProfileSchema.addEssence(data, effect.essence)
				end
				return true, nil
			end
		end
		return false, "NotOwned"
	end)
end

-- Gives up a boss remembrance for one of its two rewards. Only while resting: it cannot be undone.
function InventoryService.transpose(player: Player, uid: string, optionId: string): Types.RequestResult
	return stored(player, function(data)
		for index, slot in data.Inventory do
			if slot.uid == uid then
				local option = ItemLore.transposeOption(slot.itemId, optionId)
				if not option then
					return false, "NotUsable"
				end
				table.remove(data.Inventory, index)
				for _, itemId in option.items do
					ProfileSchema.addItem(data, itemId)
				end
				if option.essence > 0 then
					ProfileSchema.addEssence(data, option.essence)
				end
				return true, nil
			end
		end
		return false, "NotOwned"
	end)
end

function InventoryService.Destroy()
	for _, player in Players:GetPlayers() do
		player:SetAttribute("OZ_Resting", nil)
	end
end

return InventoryService
