--!strict
local Types = require(script.Parent.Parent.Types.GameTypes)
local Items = require(script.Parent.Parent.Data.ItemDatabase)
local Mastery = {}
Mastery.Families = {"Blade","Dagger","Spear","Great","Axe","Warhammer","Bow","Mace","Staff","Catalyst"}
Mastery.Thresholds = {10,20,30,40}
Mastery.Max = 50
-- Provisional discovery routes use existing personal monuments, independent of acquisition order.
Mastery.Discovery = {
	sovereign_khopesh="Legs", sunweaver_needle="Obelisk",gate_halberd="Colonnade",glass_cleaver="Obelisk",
	dune_reaver_axe="Visage",twin_sun_axe="Legs",quarry_maul="Pedestal",bell_of_ash="Legs",
	bonewind_bow="Visage",dawnkeeper_mace="Colonnade",orrery_shard_staff="Obelisk",mirror_scripture="Obelisk",
	ruin_sword = "Pedestal", sand_dagger = "Visage", pilgrim_spear = "Colonnade",
	colossus_greatsword = "Legs", threshold_bow = "Obelisk", pilgrim_censer_mace = "Visage",
	glass_apprentice_staff = "Obelisk", rite_of_embers = "Colonnade",
} :: { [string]: string }

function Mastery.cost(rank: number): number
	return 40 + rank * 4
end

function Mastery.repair(data: Types.ProfileData, primary: string?)
	for _, family in Mastery.Families do
		local record = data.Mastery[family]
		if type(record) ~= "table" then
			record = { rank = if family == primary then 5 else 1, xp = 0, selected = 0 }
			data.Mastery[family] = record
		end
		record.rank = math.clamp(math.floor(tonumber(record.rank) or 1), 1, 50)
		record.xp = if record.rank == 50 then 0 else math.clamp(math.floor(tonumber(record.xp) or 0), 0, Mastery.cost(record.rank) - 1)
		local selected = tonumber(record.selected) or 0
		record.selected = if Mastery.Thresholds[selected] and record.rank >= Mastery.Thresholds[selected] then selected else 0
	end
end

function Mastery.earn(data: Types.ProfileData, family: string, xp: number): boolean
	local row = data.Mastery[family]
	if not row or row.rank >= 50 or xp ~= xp or xp <= 0 or xp > 200 then return false end
	row.xp += math.floor(xp)
	while row.rank < 50 and row.xp >= Mastery.cost(row.rank) do
		row.xp -= Mastery.cost(row.rank)
		row.rank += 1
	end
	if row.rank == 50 then row.xp = 0 end
	return true
end

function Mastery.equipped(data: Types.ProfileData): (string?, Types.InventorySlot?)
	for _, slot in data.Inventory do
		if slot.uid == data.Equipment.MainHand then
			local item = Items.get(slot.itemId)
			if item and item.weapon then return item.weapon.class, slot end
		end
	end
	return nil, nil
end

-- Re-evaluate ownership and signature qualification on every use, including after a swap.
function Mastery.allowed(data: Types.ProfileData, weaponId: string, index: number): boolean
	local family, slot = Mastery.equipped(data)
	local required = Mastery.Thresholds[index]
	if not family or not slot or slot.itemId ~= weaponId or not required then return false end
	local site = Mastery.Discovery[weaponId]
	local row = data.Mastery[family]
	return row ~= nil and row.rank >= required and (index ~= 4 or slot.upgradeLevel >= 1
		or (site ~= nil and (data.DiscoveredLocations[site] == true or data.DiscoveredLocations["Monolith:"..site]==true))
		or data.DiscoveredLocations["Signature:" .. weaponId] == true)
end

return Mastery
