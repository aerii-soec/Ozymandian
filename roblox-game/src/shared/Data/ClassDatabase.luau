--!strict
local Classes = {}
Classes.Stats = { "Strength", "Vigor", "Dexterity", "Critical", "Endurance", "Intelligence", "Resonance" }
Classes.Order = { "Knight", "Hunter", "Cleric", "Wizard" }
Classes.Colors = { Ochre = { 173, 100, 49 }, Indigo = { 61, 79, 133 }, Sage = { 71, 111, 94 }, Wine = { 128, 52, 63 } }
Classes.Limit = 30
type Preset = { stats: {number}, gear: {string}, alternate: string?, primary: string, role: string }
local presets: { [string]: Preset } = {
	Knight = { stats = {14,13,10,10,13,10,10}, gear = {"ruin_sword","bronze_shield","body_legion"}, primary = "Blade", role = "Hold your ground with sword and shield" },
	Hunter = { stats = {10,11,14,13,12,10,10}, gear = {"sand_dagger","body_scout"}, alternate = "threshold_bow", primary = "Dagger", role = "Strike quickly or switch to the bow" },
	Cleric = { stats = {12,13,10,10,10,15,10}, gear = {"pilgrim_censer_mace","body_sanctum"}, alternate = "rite_of_embers", primary = "Mace", role = "Break guards with a censer or channel embers" },
	Wizard = { stats = {10,10,10,11,11,18,10}, gear = {"glass_apprentice_staff","body_scholar"}, primary = "Staff", role = "Cast glass bolts or fight up close with the staff" },
}
function Classes.get(id: string): Preset?
	return presets[id]
end
function Classes.baseline(id: string): any
	local preset = presets[id]
	local values: { [string]: number } = {}
	for i, name in Classes.Stats do
		values[name] = if preset then preset.stats[i] else 10
	end
	return values
end
return Classes
