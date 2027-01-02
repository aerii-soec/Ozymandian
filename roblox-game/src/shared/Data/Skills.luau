--!strict
local Skills={}
export type Move={id:string,name:string,description:string,range:number,arc:number,hits:number,damage:number,poise:number,
	wind:number,gap:number,recovery:number,stamina:number,mana:number,cooldown:number,cap:number,pose:number}
Skills.ById={} :: {[string]:Move}
local lists={} :: {[string]:{Move}}
local function add(key:string,id:string,name:string,description:string,range:number,arc:number,hits:number,damage:number,poise:number,
	wind:number,gap:number,recovery:number,stamina:number,mana:number,cooldown:number,cap:number,pose:number)
	local move={id=id,name=name,description=description,range=range,arc=arc,hits=hits,damage=damage,poise=poise,
		wind=wind,gap=gap,recovery=recovery,stamina=stamina,mana=mana,cooldown=cooldown,cap=cap,pose=pose}
	Skills.ById[id]=move
	lists[key]=lists[key] or {}
	table.insert(lists[key],move)
end
add("Blade","cross","Crosscut","two staggerable opposing arcs",7,112,2,16,12,0.24,0.32,0.32,15,0,4,5,1)
add("Blade","counter","Guard Reversal","time a guarded impact then short counter lunge",8,80,1,41,32,0.33,0.32,0.41,20,0,7,5,2)
add("Blade","spin","Ring of Dust","spinning space-making sweep with long recovery",9,360,1,38,30,0.42,0.32,0.5,24,0,10,5,3)
add("Dagger","needle","Needle Step","short directional sidestep + puncture",6,45,1,27,10,0.14,0.16,0.32,15,0,4,1,4)
add("Dagger","stitch","Sand Stitch","three close staggered thrusts, low poise",6,38,3,12,4,0.23,0.16,0.41,20,0,7,1,5)
add("Dagger","feint","Vanishing Angle","feint then real backstep strike, no true invisibility",8,68,1,37,15,0.32,0.16,0.5,24,0,10,5,6)
add("Spear","line","Linebreaker","long straight thrust",12,27,1,34,18,0.28,0.32,0.32,15,0,4,1,7)
add("Spear","brace","Crescent Brace","plant shaft, intercept charging foe, interrupt if posture breaks",10,52,1,33,56,0.37,0.32,0.41,20,0,7,5,8)
add("Spear","pivot","Pivot Sweep","broad haft rotation then reposition",10,250,1,34,30,0.46,0.32,0.5,24,0,10,5,9)
add("Great","stone","Weight of Stone","charged overhead slam",8,58,1,46,44,0.52,0.32,0.48,15,0,4,5,10)
add("Great","shatter","Shattered Arc","wide delayed sweep with high posture",10,170,1,44,55,0.61,0.32,0.57,20,0,7,5,11)
add("Great","burden","Burden's Turn","commit to slow advancing cleave, counterable recovery",9,126,1,52,48,0.7,0.32,0.66,24,0,10,5,12)
add("Axe","hook","Hook and Hew","inward hook then diagonal chop",7,96,2,19,17,0.33,0.32,0.32,15,0,4,5,13)
add("Axe","twin","Twin Arc","two spaced cleaves",8,125,2,22,21,0.42,0.32,0.41,20,0,7,5,14)
add("Axe","debris","Splintering Ground","short cone of debris after heavy chop",11,86,2,24,23,0.51,0.32,0.5,24,0,10,5,15)
add("Warhammer","fault","Fault Strike","narrow crushing strike",8,44,1,38,52,0.46,0.32,0.48,15,0,4,1,16)
add("Warhammer","stomp","Resonant Stomp","hammer hits ground for short radial posture pulse",8,360,1,21,62,0.55,0.32,0.57,20,0,7,5,17)
add("Warhammer","anvil","Anvil Raise","braced lift then slow rising blow",7,90,1,52,64,0.64,0.32,0.66,24,0,10,5,18)
add("Bow","split","Split Fletching","limited spread volley (separate projectiles capped per target)",70,24,1,21,10,0.3,0.32,0.32,15,0,4,1,19)
add("Bow","pin","Pinning Shot","mark target movement briefly, bosses resist hard slow",80,10,1,32,15,0.39,0.32,0.41,20,0,7,1,20)
add("Bow","retreat","Retreating Draw","short backstep then single aimed shot",75,12,1,40,16,0.48,0.32,0.5,24,0,10,1,21)
add("Mace","censer","Censer Strike","physical hit + minor sacred damage",7,105,1,28,17,0.32,0.32,0.32,10,10,4,5,22)
add("Mace","ring","Sanctified Ring","short defensive pulse, converts spent mana into temporary mitigation",9,360,1,0,0,0.41,0.32,0.41,0,14,7,5,23)
add("Mace","bell","Bellward","timed ward against one incoming hit, limited duration",4,360,1,0,0,0.5,0.32,0.5,0,18,10,5,24)
add("Staff","lance","Glass Lance","aimed traveling bolt",85,10,1,38,16,0.34,0.32,0.32,0,10,4,1,25)
add("Staff","field","Refraction Field","short telegraphed circular hazard",8,360,3,16,9,0.43,0.55,0.41,0,14,7,5,26)
add("Staff","orbit","Orbit Step","limited lateral relocation with trailing projectile, no wall crossing",75,10,1,42,18,0.52,0.32,0.5,10,18,10,1,27)
add("Catalyst","ember","Ember Rite","durable small area damage, timed",7,360,4,10,5,0.36,0.55,0.32,0,10,4,5,28)
add("Catalyst","ward","Warding Verse","visible brief shield for target/ally, nonstacking",15,360,1,0,0,0.45,0.32,0.41,0,14,7,5,29)
add("Catalyst","mirror","Mirror Pulse","cone of stagger/cleanse utility, capped effect",12,116,1,23,48,0.54,0.32,0.5,0,18,10,5,30)
add("ruin_sword","oath","Oath of Ruin","parry-window empowered single forward cleave, requires successful guard timing",9,82,1,68,54,0.51,0.32,0.59,30,0,16,5,31)
add("sovereign_khopesh","recall","King's Recall","hooked blade draws a short arc inward then sweeping gold slash; heavy foes resist pull",9,144,2,28,22,0.51,0.32,0.59,30,0,16,5,32)
add("sand_dagger","mark","Scavenger's Mark","precision cut tags target; next successful rear hit consumes mark for bonus",6,62,1,32,15,0.41,0.16,0.59,30,0,16,5,33)
add("sunweaver_needle","thread","Daybreak Thread","rapid thin light-line strike along aimed opening, narrow and interruptible",15,16,1,63,14,0.41,0.16,0.59,30,0,16,1,34)
add("pilgrim_spear","road","Long Road","sustained forward thrust with measured short advance and endpoint recovery",12,26,3,19,13,0.55,0.32,0.59,30,0,16,1,35)
add("gate_halberd","vigil","Ninefold Vigil","stationary two-stage guard sweep then overhead finisher after posture hit",10,164,2,30,39,0.55,0.32,0.59,30,0,16,5,36)
add("colossus_greatsword","monument","Fallen Monument","massive slab drop, delayed fracture ring; early preview, late requirements",10,65,2,36,43,0.79,0.55,0.75,30,0,16,5,37)
add("glass_cleaver","moon","Shattered Moon","glass edge breaks into short fan of shards after charged slash, limited range",9,132,1,45,36,0.79,0.32,0.75,30,0,16,5,38)
add("dune_reaver_axe","ravager","Ravager's Crescent","leaping chop with angled recovery step",8,108,1,61,42,0.6,0.32,0.59,30,0,16,5,39)
add("twin_sun_axe","zenith","Double Zenith","opposed horizontal crescents separated by beat; second may be canceled before commitment",9,150,2,32,27,0.6,0.32,0.59,30,0,16,5,40)
add("quarry_maul","quarry","Quarry Split","overhead blow drives narrow ground crack, posture focus",16,30,1,62,75,0.73,0.32,0.75,30,0,16,1,41)
add("bell_of_ash","toll","Ashen Toll","hammer bell rings three diminishing nearby posture waves, clear warning",12,360,3,27,37,0.73,0.55,0.75,30,0,16,5,42)
add("threshold_bow","eye","Wayfarer's Eye","brace for aimed bolt against marked weakpoint, movement cancels charge",85,8,1,68,32,1.1,0.32,0.59,30,0,16,1,43)
add("bonewind_bow","flight","Bonewind Flight","arcing shot descends at marked position after visible delay, no homing lock",7,360,1,61,34,1.1,0.32,0.59,30,0,16,5,44)
add("pilgrim_censer_mace","shelter","Pilgrim's Shelter","strike then short protective incense circle around self; no invulnerability",9,130,1,43,34,0.59,0.32,0.59,10,23,16,5,45)
add("dawnkeeper_mace","judgment","Dawn's Judgment","telegraphed sacred descending fan after slow raise",13,102,1,60,50,0.59,0.32,0.59,10,23,16,5,46)
add("glass_apprentice_staff","prism","Apprentice's Prism","single bolt splits when it meets the first legal target, lower secondary damage",80,8,1,44,20,0.61,0.32,0.59,0,23,16,1,47)
add("orrery_shard_staff","eclipse","Measured Eclipse","orbiting glyph releases timed radial bolts around a marked point",10,360,1,19,14,1.1,0.32,0.59,0,23,16,5,48)
add("rite_of_embers","phoenix","Phoenix Seal","delayed rite that heals eligible allies modestly then extinguishes, no revive",15,360,1,0,0,1.1,0.32,0.59,0,23,16,5,49)
add("mirror_scripture","verse","Unwritten Verse","reflect one eligible minor magical projectile as reduced pulse; bosses/heavy attacks not reflected",9,360,1,0,0,0.63,0.32,0.59,0,23,16,5,50)

function Skills.get(family:string,id:string,index:number):Move?
	local list=lists[if index==4 then id else family]
	return list and list[if index==4 then 1 else index]
end
return Skills
