local Cfg=M("CombatConfig"); local SM=M("CombatStateMachine"); local SA=M("StateAttributes")
local Math=M("HitDetectionMath"); local AI=M("SweeperAI"); local R=M("ServerCombatResolver"); local Diag=M("M0Diagnostics")
local Aim=M("AimSource")
local dt=1/60
local pass,fail=0,0
local function check(name,cond) if cond then pass+=1; print("  PASS  "..name) else fail+=1; print("  FAIL  "..name) end end

local arena=Mock.inst("Folder","M0_Arena",workspace)
local enemies=Mock.inst("Folder","M0_Enemies",workspace)
local function makeSweeper()
	local m=Mock.inst("Model","Sweeper_M0",enemies); local r=Mock.inst("Part","HumanoidRootPart",m)
	r.CFrame=CFrame.new(Vector3.new(0,2.75,-16)); m.PrimaryPart=r
	for k,v in {IsEnemy=true,EnemyId="Sweeper_M0",HP=160,MaxHP=160,Fracture=0,MaxFracture=60,Dead=false} do m:SetAttribute(k,v) end
	return m
end
local sweeper=makeSweeper()
local function addPlayer(id,pos)
	local char=Mock.inst("Model","c"..id); local root=Mock.inst("Part","HumanoidRootPart",char)
	root.CFrame=CFrame.new(pos); SA.seedRoot(root,"Sword")
	local p={UserId=id,Name="P"..id,Character=char,Parent=game:GetService("Players")}
	table.insert(Mock.playerList,p); return p,root
end
local function step(n)
	for _=1,n or 1 do
		Mock.inSim=true; R.stepSimulation(dt); Mock.inSim=false
		Mock.PostSim:Fire(dt)
	end
end
local function reset() Mock.playerList={}; Mock.bodyInWay=nil; Mock.sent={}; step(1); AI.resetEncounter() end
local function neutral() return {Move=Vector2.zero,AimDir=Vector3.new(0,0,-1),LightDown=false,HeavyDown=false,BlockDown=false,DodgeDown=false,SprintDown=false,DrinkDown=false,InteractDown=false} end

print("Built-in M0 unit tests")
local rep=Diag.runUnitTests(); check(string.format("boot unit tests %d/%d",rep.PassedCount,rep.TotalCount),rep.PassedCount==rep.TotalCount)

print("Bug checks")
-- respawn must not run inside the simulation callback (Destroy is illegal there)
do reset(); local p,root=addPlayer(1,Vector3.new(60,3,40))
	local inside=false; local called=0
	R.setRespawnCallback(function() called+=1; inside=inside or Mock.inSim; root:SetAttribute("OzState","Free") end)
	root:SetAttribute("OzState","Dead"); Mock.errors={}; step(200)
	check("respawn runs outside the simulation step", called==1 and not inside)
	R.setRespawnCallback(function() end) end
-- party wipe fires once
do reset(); local _,root=addPlayer(2,Vector3.new(60,3,40)); root:SetAttribute("OzState","Dead"); Mock.sent={}; step(60)
	local n=0; for _,m in Mock.sent do if m.Type=="PartyWipe" then n+=1 end end
	check("party wipe fires exactly once (got "..n..")", n==1) end
-- teammate body must not count as a wall
do reset(); local _,a=addPlayer(3,Vector3.new(0,2.75,-11)); addPlayer(4,Vector3.new(0,2.75,-13))
	Mock.bodyInWay=Mock.playerList[2]
	a:SetAttribute("OzState","AtkActive"); a:SetAttribute("OzAtkKind","Light1"); a:SetAttribute("OzAtkSeq",501)
	local hp=sweeper:GetAttribute("HP"); step(1)
	check("melee hit lands with a teammate in the way", sweeper:GetAttribute("HP")<sweeper:GetAttribute("MaxHP")) end
-- sweeper target goes down: switch to the other player
do reset(); local _,a=addPlayer(5,Vector3.new(0,2.75,0)); local _,b=addPlayer(6,Vector3.new(12,2.75,0))
	step(20); a:SetAttribute("OzState","Downed"); a:SetAttribute("OzStateDur",99); step(20)
	check("Sweeper switches target instead of walking home", sweeper:GetAttribute("SweeperState")~="Return" and sweeper:GetAttribute("SweeperTargetId")==6) end
-- killing the sweeper releases combat status
do reset(); local _,a=addPlayer(7,Vector3.new(0,2.75,-11)); step(20)
	sweeper:SetAttribute("HP",1)
	a:SetAttribute("OzState","AtkActive"); a:SetAttribute("OzAtkKind","Light1"); a:SetAttribute("OzAtkSeq",601); step(1)
	a:SetAttribute("OzState","Free"); step(5)
	check("player leaves combat after the Sweeper dies", sweeper:GetAttribute("Dead")==true and a:GetAttribute("OzTargetedBy")==0) end
-- damage cancels a revive
do reset(); local _,a=addPlayer(8,Vector3.new(0,2.75,-10)); local _,b=addPlayer(9,Vector3.new(3,2.75,-8))
	b:SetAttribute("OzState","Downed"); b:SetAttribute("OzStateDur",99); a:SetAttribute("OzState","Interact")
	for _=1,200 do step(1); if a:GetAttribute("OzHP")<100 then break end end
	check("taking a hit drops the reviver out of Interact", a:GetAttribute("OzHP")<100 and a:GetAttribute("OzState")=="Free") end
-- stamina regen while sprinting out of combat
do local r=Mock.inst("Part","x"); SA.seedRoot(r,"Sword"); local s=SA.read(r); s.Stamina=10
	local i=neutral(); i.SprintDown=true; i.Move=Vector2.new(0,1)
	for _=1,120 do SM.stepPlayer(s,i,dt,Vector3.new(0,0,-1)) end
	check("stamina refills while sprinting out of combat", s.Stamina>50) end
-- 180 degree turn
do if Math.rotateTowardHorizontal then
		local d=Vector3.new(0,0,-1); for _=1,30 do d=Math.rotateTowardHorizontal(d,Vector3.new(0,0,1),12) end
		check("character can turn a full 180 degrees", d.Z>0.99)
	else -- original code: exercise the lerp-based rotateToward it shipped with
		local cur=Vector3.new(0,0,-1); for _=1,30 do cur=Math.safeHorizontalUnit(cur:Lerp(Vector3.new(0,0,1),12/180),cur) end
		check("character can turn a full 180 degrees", cur.Z>0.99) end end

print("Aim source checks")
-- The two modes must pick different inputs on the server
do local action,remote=Vector3.new(1,0,0),Vector3.new(0,0,1)
	local sample={Dir=remote,Seq=1,ReceivedAt=10}
	Aim.setRemoteProvider(function() return sample end)
	local a=Aim.resolve(false,action,1,true,10.1,0.5)
	local b=Aim.resolve(true,action,1,true,10.1,0.5)
	check("InputAction3D mode uses the action on the server", a.X==1 and a.Z==0)
	check("Remote mode uses the remote sample on the server", b.X==0 and b.Z==1)
	local c,tag=Aim.resolve(true,action,1,false,10.1,0.5)
	check("Remote mode still predicts locally on the client", c.X==1 and tag=="predicted")
	local d,why=Aim.resolve(true,action,1,true,10.6,0.5)
	check("stale remote sample is dropped, no action fallback", d==nil and why=="stale")
	local e=Aim.resolve(true,action,1,true,9.9,0.5)
	check("sample stamped in the future is dropped", e==nil)
	sample=nil
	local f,why2=Aim.resolve(true,action,1,true,10.1,0.5)
	check("missing remote sample gives no aim", f==nil and why2=="missing")
end
do local function sample(dir,seq,v) return {V=v or 2,Dir=dir,Seq=seq} end
	local ok,seq=Aim.validate(sample(Vector3.new(0,0,-1),5),4)
	check("valid remote sample accepted", ok~=nil and seq==5)
	check("replayed sequence rejected", Aim.validate(sample(Vector3.new(0,0,-1),5),5)==nil)
	check("fractional sequence rejected", Aim.validate(sample(Vector3.new(0,0,-1),5.5),1)==nil)
	check("NaN direction rejected", Aim.validate(sample(Vector3.new(0/0,0,-1),6),1)==nil)
	check("zero direction rejected", Aim.validate(sample(Vector3.zero,6),1)==nil)
	check("straight-up direction rejected", Aim.validate(sample(Vector3.new(0,1,0),6),1)==nil)
	check("oversized direction rejected", Aim.validate(sample(Vector3.new(50,0,0),6),1)==nil)
	check("wrong payload version rejected", Aim.validate(sample(Vector3.new(0,0,-1),6,1),1)==nil)
end

check("no remote was fired inside the simulation step", #Mock.errors==0)
print(string.format("%d passed, %d failed",pass,fail))
