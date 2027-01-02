-- Five simulated players, two concurrent copies of one fight and an isolated second boss.
local DT = 1 / 60
local checks = 0
local function check(c, name) if not c then error("FAILED: " .. name, 2) end checks += 1 print("  ok  " .. name) end
local function run(seconds, each) for _ = 1, math.ceil(seconds / DT) do if each then each() end SIM.frame(DT) end end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
UIS.TouchEnabled = false
local spawnPad = Instance.new("SpawnLocation"); spawnPad.CFrame = CFrame.new(0, 0.5, 0); spawnPad.Parent = workspace

local function makeCharacter()
	local char = Instance.new("Model")
	local function part(name, offset, size)
		local p = Instance.new("Part"); p.Name = name; p.Size = size or Vector3.new(1, 1, 1); p.CFrame = CFrame.new(offset); p.Parent = char; return p
	end
	local root = part("HumanoidRootPart", Vector3.new(0, 3, 0), Vector3.new(2, 2, 1))
	part("RightHand", Vector3.new(1.5, 2.5, 0)); part("LeftLowerArm", Vector3.new(-1.5, 3, 0))
	local h = Instance.new("Humanoid"); h.RigType = Enum.HumanoidRigType.R15; h.Parent = char
	h.MoveDirection = Vector3.zero; h.FloorMaterial = Enum.Material.Sand
	h.SeatPart = true -- exempt from movement checks while the test jumps around
	char.PrimaryPart = root
	return char
end

local function makePlayer(id, name)
	local player = Instance.new("Player"); player.Name = name; player.UserId = id
	player.CharacterAdded = SIM.signal(); player.CharacterRemoving = SIM.signal()
	local gui = Instance.new("PlayerGui"); gui.Parent = player
	player.Parent = Players
	table.insert(SIM.players, player)
	return player
end

SIM.spawner = function(p)
	if p.Character then p.CharacterRemoving:Fire(p.Character); p.Character:Destroy() end
	local char = makeCharacter(); char.Parent = workspace; p.Character = char; p.CharacterAdded:Fire(char)
end


local group={}
for i=1,5 do group[i]=makePlayer(i,"Pilgrim"..i) end
local lead,solo=group[1],group[5]
Players.LocalPlayer=lead
BOOT()
run(.1)
for _,p in group do SELECT_SLOT(p) end
run(1)
local Data=LOAD("DataService")
local Arena=SERVER("Services/Combat/ArenaService")
local Combat=LOAD("CombatService")
local Interact=LOAD("InteractionService")
local Party=LOAD("PartyService")
local remotes=game:GetService("ReplicatedStorage").Ozymandian.Remotes
local seq=0
local function send(p,name,payload)
	seq+=1
	return remotes[name].OnServerInvoke(p,{name=name,epoch=p:GetAttribute("OZ_SlotEpoch"),payload=payload,sentAt=SIM.time,seq=seq})
end
for _,p in group do
	check(send(p,"EndCue",{id=p:GetAttribute("OZ_Film")}).ok,"personal opening")
end
local function invite(p)
	return send(lead,"Party",{action="Invite",target=p.UserId,token=lead:GetAttribute("OZ_PartyRevision") or 0})
end
for i=2,4 do
	local p=group[i]
	check(invite(p).ok,"invite "..i)
	local token
	for _,msg in SIM.log do if msg.player==p and msg.data.kind=="Invite" then token=tonumber(msg.data.id) end end
	check(token and send(p,"Party",{action="Accept",token=token,target=0}).ok,"accept "..i)
end
check(#Party.members(lead)==4 and not invite(solo).ok,"party limit")
check(not Combat.canDamage(Combat.combatantOf(lead),Combat.combatantOf(solo)),"no public friendly fire")
local function approach(p,id)
	local d=Arena.get(id).definition
	p.Character:PivotTo(CFrame.new(d.center+d.entrance*(d.radius+7)+Vector3.yAxis*3))
end
local function ready(p)
	local token=p:GetAttribute("OZ_Forming")
	check(token and send(p,"Ready",{token=token,answer="Yes"}).ok,"ready "..p.Name)
	return token
end
local gates,bones="GatesOfDustArena","BoneDunesArena"
for _,p in group do approach(p,gates) end
check(Arena.enter(lead,gates) and Arena.enter(solo,gates),"two ready groups")
for i=1,3 do ready(group[i]) end
check(not lead:GetAttribute("OZ_Encounter"),"wait for the fourth")
ready(group[4])
local token=ready(solo)
local id=lead:GetAttribute("OZ_Encounter")
local other=solo:GetAttribute("OZ_Encounter")
check(id and other and id~=other and Arena.boss(id)~=Arena.boss(other),"distinct same-boss scopes")
check(#Arena.get(id).arena.participants()==4 and #Arena.get(other).arena.participants()==1,"locked rosters")
check(not send(solo,"Ready",{token=token,answer="Yes"}).ok,"late ready denied")
check(not Combat.canDamage(Combat.combatantOf(solo),Arena.boss(id).combatant),"no cross-scope damage")
local function skip(p)
	local film=p:GetAttribute("OZ_Film")
	check(film and send(p,"EndCue",{id=film}).ok,"finish "..tostring(film))
end
local boss=Arena.boss(id)
skip(lead)
run(.25)
check(lead:GetAttribute("OZ_Cue") and boss.state=="Intro" and solo:GetAttribute("OZ_Film"),"personal skip still waits")
for i=2,4 do skip(group[i]) end
run(.3)
check(boss.state=="Fighting" and not lead:GetAttribute("OZ_Cue"),"all finished")
local function breakPhase(p,b,threshold)
	b.combatant.receive(Combat.combatantOf(p),{damage=99999,poise=1},true,b.position)
	check(b.state=="Transition" and math.abs(b.combatant.humanoid.Health/b.combatant.humanoid.MaxHealth-threshold)<.001,"phase floor")
end
breakPhase(lead,boss,.6)
for i=1,4 do skip(group[i]) end
skip(solo)
run(.3)
check(boss.state=="Fighting","resume after transition")
local function clear(p)
	local b=Arena.boss(p:GetAttribute("OZ_Encounter")).combatant
	Combat.contribute(b,p,b.humanoid.MaxHealth)
	b.humanoid:TakeDamage(b.humanoid.MaxHealth)
	run(.15)
	if p:GetAttribute("OZ_Film") then skip(p) end
	run(SERVER("AI/BossBase").DissolveSeconds+.3)
	check(not p:GetAttribute("OZ_Encounter"),"returned to public space")
end
clear(lead)
check(Arena.get(id)==nil and Arena.get(other)~=nil,"one clear does not end other fight")
check(Data.peek(lead).Progression.movementUnlocks.airDashUnlocked and not Data.peek(group[2]).Progression.movementUnlocks.airDashUnlocked,"contribution required")
clear(solo)
approach(solo,bones)
check(Arena.enter(solo,bones),"second gate")
ready(solo)
local bird=Arena.boss(solo:GetAttribute("OZ_Encounter"))
check(solo:GetAttribute("OZ_Film"):find("ankh_vorIntro/full"),"first emergence")
skip(solo)
run(.25)
breakPhase(solo,bird,.7)
check(not bird.memory.vortexes,"no hazards during memory")
skip(solo)
run(.25)
check(bird.memory.vortexes and bird.state=="Fighting","sky opens on resume")
clear(solo)
check(Data.peek(solo).Quest.bossesSlain==2,"two personal clears")
local function use(p,key,offset)
	local at=assert(Interact.part(key),key).Position
	p.Character.HumanoidRootPart.CFrame=CFrame.lookAt(at+offset,at)
	check(Interact.trigger(p,key),"use "..key)
	SIM.time+=.28 -- advance the prompt cooldown without ticking enemy attacks during placement checks
end
use(lead,"Canal:Bell",Vector3.new(0,0,2))
check(not lead:GetAttribute("OZ_Film") and not Data.peek(lead).ChapterCompleted,"one victory insufficient")
use(solo,"Canal:Bell",Vector3.new(0,0,2))
check(solo:GetAttribute("OZ_Film"):find("Canal/full"),"personal conclusion")
skip(solo)
use(solo,"Canal:Bell",Vector3.new(0,0,2))
check(Data.peek(solo).ChapterCompleted and not solo:GetAttribute("OZ_Film") and not LOADSHARED("Config/ReleaseContent").region("Region2_Aethelgard"),"chapter persists without travel")
local start=Data.peek(lead).Essence
for _,row in LOADSHARED("Data/Echoes") do
	local key="Echo:"..row[1]
	for _,n in {2,1,2} do use(lead,key..n,Vector3.new(0,0,2)) end
	start+=row[2]
	check(Data.peek(lead).Essence==start and not Data.peek(solo).Quest.flags[key],"personal seal "..key)
end
for i=1,8 do
	local id="Winch:"..i
	local sign=if Interact.part(id).Position.Z<0 then -1 else 1
	use(lead,id,Vector3.new(0,0,sign*3))
	check(not Interact.part(id) and Data.peek(lead).DiscoveredLocations[id],"public open "..i)
end
use(lead,"Door:SunkenGate",Vector3.new(4,0,0))
check(LOAD("WorldObjectService").isDoorOpen(),"sunken gate")
local weather=SERVER("Services/OpenWorld/WeatherService")
check(not Interact.part("Loot:Route:14") and not Interact.part("Loot:Route:15"),"tide caches hidden")
check(weather.force("Region1_Desolation","SandTide"),"shared Sand Tide")
local cells=SERVER("AI/EncounterDatabase")
local mobs=LOADSHARED("Data/Hostiles")
local slots,types={},{}
local count,reserves,distinct=0,0,0
for _,cell in cells do for _,entry in cell do
	local id=entry.squad..":"..entry.slot
	assert(not slots[id] and mobs[entry.id],id)
	slots[id]=entry
	if not types[entry.id] then types[entry.id]=true distinct+=1 end
	count+=1
	if entry.reserve then reserves+=1 end
end end
check(count==60 and distinct==20 and reserves==2,"60 authored slots including two reserves and all 20 hostiles")
local function at(row,pos)
	check(math.abs(pos.X-row.x)<.02 and math.abs(pos.Z-row.z)<.02 and
		(type(row.y)~="number" or math.abs(pos.Y-row.y)<.02),row.code.." "..row.id)
end
local function pin(row,id)
	local part=assert(Interact.part(id or row.id),row.code.." missing")
	at(row,part.Position)
	return part
end
local relics=0
for _,row in manifest do
	local code,id=row.code:sub(1,1),row.id
	if row.status=="excluded" then
		check(not Interact.part(id),"excluded "..id)
	elseif code=="U" then
		local site=assert(slots[id],id)
		at(row,Vector3.new(site.x,0,site.z))
		assert(site.id==row.name and site.reserve==(row.detail:find("reserve")~=nil),id)
		assert((site.layer=="Vault")==(site.squad=="catacomb" or site.squad=="vault"),id)
	elseif code=="C" then at(row,LOADSHARED("Config/Districts").Camps[tonumber(id:sub(2))])
	elseif code=="M" then pin(row)
	elseif code=="I" or code=="P" then
		local key=if code=="I" then "Lore:"..id else "Read:"..id
		if code=="I" then pin(row,key) else
			for _,site in LOADSHARED("Config/WorldConfig").Sites do
				if site.id==id then at(row,Vector3.new(site.x,0,site.z)) end
			end
		end
		use(lead,key,Vector3.new(0,0,2))
		assert(Data.peek(lead).DiscoveredLocations[if code=="P" then id else key],key)
	elseif code=="F" then pin(row,"FogGate:"..id:split(":")[1])
	elseif code=="B" then at(row,Arena.get(id).definition.center)
	elseif code=="N" then pin(row,if id=="Traveller" then "Talk:Traveller" else "Npc:"..id)
	elseif code=="L" or code=="R" then
		pin(row)
		use(lead,id,Vector3.new(0,0,2))
		local data=Data.peek(lead)
		assert(data.DiscoveredLocations[id] and not Data.peek(solo).DiscoveredLocations[id],id)
		local before=#data.Inventory
		use(lead,id,Vector3.new(0,0,2))
		assert(#Data.peek(lead).Inventory==before,id.." duplicate")
		relics+=1
	end
end
check(relics==31,"all 31 rewards, repeated and slot isolated")
local mono=LOAD("MonolithService")
for _,row in manifest do
	if row.kind=="checkpoint" and row.status=="active" then
		local key=row.id:split(":")[2]
		use(lead,row.id,Vector3.new(0,0,4))
		check(mono.isResting(lead) and not mono.isResting(solo),"personal rest "..key)
		check(lead:GetAttribute("OZ_Cue") and not solo:GetAttribute("OZ_Cue"),"personal cue")
		SIM.time+=1
		check(send(lead,"EndCue",{id="Monolith"}).ok,"finish cue")
		mono.leave(lead)
	end
end
for _,row in manifest do
	if row.kind=="checkpoint" and row.status=="active" then
		local key=row.id:split(":")[2]
		check(mono.rest(lead,Data.peek(lead).CurrentMonolith) and mono.travel(lead,key).ok,"travel "..key)
	end
end
print("18R simulation checks",checks)
