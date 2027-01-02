--!strict
-- Stable per-member cells. Vault and catacomb patrols belong beneath the roof.
export type Spawn={id:string,x:number,z:number,squad:string,slot:number,patrol:{Vector3},reserve:boolean,layer:string}
local grid=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.World.SpatialMath)
local cells:{[string]:{Spawn}}={}
local function group(name:string,x:number,z:number,ids:{string},reserve:number?)
	for i,id in ids do
		local a=x+({0,9,-9,16,-17})[i]
		local b=z+({0,6,8,-9,-11})[i]
		local key=grid.key(grid.chunkOf(a,b))
		cells[key]=cells[key] or {}
		table.insert(cells[key],{id=id,x=a,z=b,squad=name,slot=i,reserve=i==reserve,
			layer=if name=="vault" or name=="catacomb" then "Vault" else "Surface",
			patrol={Vector3.zero,Vector3.new(12,0,6),Vector3.new(6,0,-11),Vector3.new(-9,0,-6)}})
	end
end
group("threshold",75,56,{"dune_husk","dune_husk"})
group("colossi",-108,126,{"dustfang_jackal","dustfang_jackal","dustfang_jackal"})
group("brass",-152,-52,{"brass_scarab","brass_scarab","jar_runner"})
group("legs",-211,-137,{"jar_runner","dustfang_jackal","brass_scarab"})
group("gate",222,44,{"dune_horncaller","tally_guard","buried_legionary","buried_legionary"},4)
group("watch",350,-60,{"sunblind_archer","buried_legionary","tally_guard"})
group("road",381,221,{"sunscorched_cavalier"})
group("bones",-172,43,{"sand_husk","sand_husk"})
group("carrion",-318,-68,{"bone_vulture","redmaw_ravager"})
group("bone_ridge",-402,203,{"bone_vulture","sand_husk"})
group("ravine",101,174,{"dune_stalker","mirage_wisp"})
group("glass",151,327,{"glass_scribe","dune_stalker"})
group("sanctum",-66,217,{"false_idol","salt_pilgrim","false_idol"})
group("vault",-122,335,{"salt_pilgrim","buried_legionary"})
group("catacomb",-96,299,{"false_idol","salt_pilgrim","dune_stalker"})
group("parapet",205,90,{"sunblind_archer","dune_husk"})
group("march",349,327,{"sunscorched_cavalier","buried_legionary","dune_horncaller","tally_guard"},4)
group("graveyard",-323,245,{"redmaw_ravager","bone_vulture","jar_runner"})
group("shards",347,405,{"glass_scribe","mirage_wisp","brass_scarab"})
group("ruin",-331,-185,{"sand_husk","forsworn_executioner","dustfang_jackal"})
group("northwall",-173,-428,{"monument_breaker","dune_husk"})
group("northpost",211,-415,{"sweeper","tally_guard"})
group("court",84,-223,{"forsworn_executioner","dune_husk"})
group("throne",112,-359,{"sweeper"})
group("monument",-82,-340,{"monument_breaker"})
return cells
