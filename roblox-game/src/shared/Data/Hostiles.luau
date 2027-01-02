--!strict
-- Distances in studs, durations in seconds. Each explicit beat has its own hit set.
export type Attack = {
	id:string, shape:string, range:number, arc:number, wind:number, active:number, recovery:number,
	cooldown:number, damage:number, poise:number, guard:number, travel:number, beats:number,
	interval:number, armor:boolean, magic:boolean, cue:string, sound:string,
}
export type BehaviorStrategy = {
	family:string, speed:number, notice:number, turn:number, spacing:number, altitude:number,
}
export type EnemyDefinition = {
	id:string, name:string, index:number, health:number, posture:number, essence:number, loot:string,
	color:string, strategy:BehaviorStrategy, attacks:{Attack},
}
local roster:{[string]:EnemyDefinition}={}
local function move(id:string,shape:string,range:number,arc:number,wind:number,recovery:number,damage:number,poise:number,
	travel:number?,beats:number?,interval:number?,armor:boolean?,magic:boolean?):Attack
	local heavy=poise>=50
	return {id=id,shape=shape,range=range,arc=arc,wind=wind,active=if travel then 0.42 else 0.18,
		recovery=recovery,cooldown=if heavy then 1.35 else 0.85,damage=damage,poise=poise,guard=math.ceil(poise*0.62),
		travel=travel or 0,beats=beats or 1,interval=interval or 0.5,armor=armor==true,magic=magic==true,
		cue=if shape=="Shot" then "Line" elseif shape=="Zone" or arc==360 then "Circle" else "Arc",
		sound=if shape=="Horn" then "Roar" else "Windup"}
end
local function add(index:number,id:string,name:string,family:string,color:string,hp:number,posture:number,essence:number,
	loot:string,speed:number,spacing:number,attacks:{Attack})
	local strategy={family=family,speed=speed,spacing=spacing,notice=if family=="Zoner" then 56 elseif family=="Ambush" then 18 else 39,
		turn=if family=="Heavy" then 58 elseif family=="Mounted" then 106 else 250,
		altitude=if family=="Air" then 10 elseif index==8 then 7 else 0}
	roster[id]={index=index,id=id,name=name,health=hp,posture=posture,essence=essence,loot=loot,color=color,strategy=strategy,attacks=attacks}
end
add(1,"dustfang_jackal","Dustfang Jackal","Pack","50392F",78,32,72,"dune_runner_sash",16,10,{
	move("Fang leap","Arc",5,82,0.62,1.1,14,21,7)})
add(2,"brass_scarab","Brass Scarab","Pack","B87729",70,52,64,"scarab_relic",10,5,{
	move("Shell roll","Arc",4,105,0.68,1.55,12,26,4)})
add(3,"dune_husk","Dune Husk","Pack","AB885C",105,44,95,"body_wanderer",10,7,{
	move("Ragged rush","Arc",6,105,0.82,1.2,16,29,4)})
add(4,"buried_legionary","Buried Legionary","Garrison","925734",144,63,135,"pilgrim_spear",11,9,{
	move("Rank thrust","Arc",10,44,0.78,1.14,19,36,2),move("Haft","Arc",7,126,0.65,1,14,30)})
add(5,"tally_guard","Tally Guard","Garrison","7F6953",202,90,185,"tally_bulwark",8,6,{
	move("Shield shove","Arc",6,95,0.85,1.3,18,52,2),move("Stone fist","Arc",7,115,0.92,1.5,23,42)})
add(6,"dune_horncaller","Dune Horncaller","Garrison","935639",112,34,140,"bronze_shield",12,14,{
	move("Muster","Horn",32,360,1.8,1,0,0),move("Horn jab","Arc",6,98,0.65,1,14,21)})
add(7,"sand_husk","Sand Husk","Ambush","CBA472",108,42,105,"desert_headwrap",12,6,{
	move("Sand claw","Arc",6,130,0.73,1.25,17,28,3)})
add(8,"dune_stalker","Dune Stalker","Ambush","6D5540",125,48,146,"sand_dagger",16,12,{
	move("Rafter drop","Circle",6,360,1,1.8,21,38,12),move("Rake","Arc",6,100,0.63,1.15,17,22)})
add(9,"false_idol","False Idol","Ambush","B29972",188,85,182,"sandheart_knot",7,8,{
	move("Split stone","Circle",8,360,1.05,1.7,24,53)})
add(10,"jar_runner","Jar Runner","Rush","A86137",82,28,99,"husk_knot",19,5,{
	move("Jar burst","Circle",8,360,1.05,1.9,24,37)})
add(11,"redmaw_ravager","Redmaw Ravager","Rush","963B29",184,68,174,"body_boneweaver",16,10,{
	move("Red pounce","Arc",6,100,0.92,1.5,21,39,8,1,nil,true),move("Double claw","Arc",7,128,0.71,1.4,14,25,nil,2,0.48)})
add(12,"forsworn_executioner","Forsworn Executioner","Rush","633C37",225,82,225,"dune_reaver_axe",13,8,{
	move("Pursuit","Arc",7,135,0.8,1.2,20,34,5),move("Sentence","Arc",9,192,1.05,2.1,22,44,nil,2,0.74)})
add(13,"sunblind_archer","Sunblind Archer","Zoner","885237",98,35,128,"threshold_bow",11,30,{
	move("Sun arrow","Shot",62,10,1.05,1.36,18,23),move("Bow strike","Arc",6,105,0.72,1.25,13,18)})
add(14,"glass_scribe","Glass Scribe","Zoner","436E80",128,41,174,"glass_ward",9,25,{
	move("Glass dart","Shot",55,10,0.95,1.2,19,25,nil,1,nil,false,true),move("Prism pool","Zone",7,360,1.3,1.4,10,13,nil,3,0.82,false,true)})
add(15,"salt_pilgrim","Salt Pilgrim","Zoner","E6D5B2",138,46,160,"sanctum_ward",8,20,{
	move("Salt ward","Ward",18,360,1.2,1,0,0),move("Salt seal","Zone",8,360,1.26,1.45,22,31,nil,1,nil,false,true)})
add(16,"bone_vulture","Bone Vulture","Air","D6C4A5",112,44,144,"bonewind_bow",16,14,{
	move("Talon dive","Arc",6,126,1.15,2.35,20,34,15)})
add(17,"mirage_wisp","Mirage Wisp","Air","E9AC41",91,32,155,"mirage_thread",18,13,{
	move("Searing swoop","Circle",6,360,1.02,2.2,18,24,14,1,nil,false,true)})
add(18,"sunscorched_cavalier","Sunscorched Cavalier","Mounted","AC6D32",252,85,250,"gate_halberd",20,18,{
	move("Sun charge","Arc",8,175,1.28,1.78,27,55,21),move("Unhorsed thrust","Arc",9,65,0.86,1.3,18,33,2)})
add(19,"sweeper","Sweeper","Heavy","9C7650",276,115,282,"glass_cleaver",8,10,{
	move("Court sweep","Arc",12,234,1.35,2.15,32,61),move("Reverse cut","Arc",11,171,1.07,1.92,27,51)})
add(20,"monument_breaker","Monument Breaker","Heavy","876248",335,142,340,"quarry_maul",7,10,{
	move("Pillar slam","Arc",13,91,1.55,2.35,37,72),move("Ankle quake","Circle",8,360,1.15,1.9,24,54)})
return roster
