--!strict
local Shared=game:GetService("ReplicatedStorage").Ozymandian.Shared
local Hostiles=require(Shared.Data.Hostiles)
local Bridge=require(Shared.Network.NetworkBridge)
local Base=require(script.Parent.Parent.Services.EnemyBase)
local Combat=require(script.Parent.Parent.Services.CombatService)
local Rig=require(script.Parent.HostileRig)
local Nav=require(script.Parent.HostileNavigation)
local Controller={}
local flat=Vector3.new(1,0,1)
local up=Vector3.yAxis
local brains:{[Model]:any}={}
local squads:{[string]:{[Model]:any}}={}
local tokens:{[Model]:{[Model]:boolean}}={}

local function release(b:any)
	if not b.token then return end
	local held=tokens[b.token]
	if held then
		held[b.c.model]=nil
		if not next(held) then tokens[b.token]=nil end
	end
	b.token=nil
end

local function reserve(b:any,target:Model):boolean
	local held=tokens[target] or {}
	local count=0
	for _ in held do count+=1 end
	if count>=2 then return false end
	tokens[target]=held
	held[b.c.model]=true
	b.token=target
	return true
end

local function phase(b:any,state:string,untilTime:number?)
	if state~=b.state then
		b.c.model:SetAttribute("OZ_AI",state)
		b.c.model:SetAttribute("OZ_AIAt",workspace:GetServerTimeNow())
		b.state=state
	end
	b.untilTime=untilTime or 0
	if state~="Active" then b.c.model:SetAttribute("OZ_Armor",nil) end
	if state~="Active" and state~="Tell" then release(b) end
end

local function hide(b:any,value:boolean)
	b.hidden=value
	b.c.model:SetAttribute("OZ_Concealed",if value then true else nil)
	b.c.humanoid.DisplayDistanceType=if value then Enum.HumanoidDisplayDistanceType.None else Enum.HumanoidDisplayDistanceType.Viewer
end

local function reset(b:any)
	b.generation+=1
	b.path,b.blocked,b.shot,b.enemy.target=nil,nil,nil,nil
	b.threat={}
	b.lastSeen=0
	b.c.root.CFrame=b.enemy.home+up*b.perch
	b.c.humanoid.Health=b.c.humanoid.MaxHealth
	b.c.machine.poise=b.c.machine.maxPoise
	table.clear(b.c.contributors)
	table.clear(b.c.credit)
	b.c.model:SetAttribute("OZ_SaltWard",nil)
	hide(b,b.def.strategy.family=="Ambush" and not b.quest)
	phase(b,"Idle")
	b.next=os.clock()+1.25
	b.scan=b.next-0.9+b.slot*0.05
end

local function eligible(b:any,t:any):boolean
	return t and t.player and t.humanoid.Health>0 and t.model.Parent and Combat.combatantOf(t.player)==t
		and Combat.canDamage(b.c,t) and not t.player:GetAttribute("OZ_Resting")
		and (t.model:GetAttribute("OZ_SafeUntil") or 0)<=os.clock()
		and (t.root.Position-b.enemy.home.Position).Magnitude<75
end

local function choose(b:any,now:number)
	local p=b.c.root.Position
	local best,score=nil,-math.huge
	for _,t in Combat.targetsFor(b.c) do
		if not eligible(b,t) then continue end
		local distance=(t.root.Position-p).Magnitude
		local recent=(b.threat[t.model] or 0)>now
		local same=b.enemy.target==t
		local notice=if recent or same then 68 else b.def.strategy.notice
		if distance>notice or not Nav.clear(b,p,t.root.Position) then continue end
		local load=0
		for _ in tokens[t.model] or {} do load+=1 end
		local value=(if recent then 22 else 0)+(if same then 10 else 0)-distance-7*load
		if value>score then best,score=t,value end
	end
	if best then
		b.enemy.target=best
		b.lastSeen,b.memory=now,best.root.Position
	elseif now-b.lastSeen>2.5 or not eligible(b,b.enemy.target) then b.enemy.target=nil end
end

local function signal(b:any,at:Vector3,duration:number,a:Hostiles.Attack?)
	Bridge.replicateHit({kind="Telegraph",attacker=b.c.model,target=b.c.model,position=at,
		amount=duration,action=if a then a.id else "Reveal",direction=b.c.root.CFrame.LookVector})
end

local function aid(b:any,now:number)
	if b.move.shape=="Horn" then
		Base.muster(b.squad,b.c.root.Position,b.move.range,b.params)
	end
	for _,other in squads[b.squad] do
		if other==b or not other.c.model.Parent or other.c.humanoid.Health<=0 then continue end
		local p=other.c.root.Position
		if (p-b.c.root.Position).Magnitude>b.move.range or not Nav.clear(b,b.c.root.Position,p) then continue end
		if b.move.shape=="Horn" then
			other.reserve=false
			other.threat[b.enemy.target.model]=now+8
		else
			other.c.model:SetAttribute("OZ_SaltWard",now+6)
			Combat.emit("Block",p,b.c.model,other.c.model)
		end
	end
end

local function damage(b:any,t:any)
	local a=b.move
	b.hits[t.model]=true
	Combat.dealDamage(b.c,t,{damage=a.damage,guard=a.guard,poise=a.poise,unblockable=false,
		unparryable=a.shape=="Zone",magic=a.magic,projectile=a.shape=="Shot"},a.poise>=50)
end

local function launch(b:any)
	local start=b.c.root.Position
	local dir=b.aim-start
	if dir.Magnitude<0.1 then return end
	b.shot={p=start,dir=dir.Unit,left=b.move.range,move=b.move}
	Bridge.replicateHit({kind="HostileShot",attacker=b.c.model,position=start,direction=dir.Unit,amount=b.move.range,action=b.move.id})
end

local function projectile(b:any,dt:number)
	local shot=b.shot
	if not shot then return end
	local dist=math.min(shot.left,dt*54)
	local stop=workspace:Raycast(shot.p,shot.dir*dist,b.params)
	local near=if stop then stop.Distance else dist
	local victim=nil
	for _,t in Combat.targetsFor(b.c) do
		if not eligible(b,t) then continue end
		local delta=t.root.Position-shot.p
		local along=math.clamp(delta:Dot(shot.dir),0,near)
		if (delta-shot.dir*along).Magnitude<=2 and Nav.clear(b,shot.p,t.root.Position) then
			near,victim=along,t
		end
	end
	if victim then damage(b,victim) end
	shot.p+=shot.dir*dist
	shot.left-=dist
	if stop or victim or shot.left<=0 then b.shot=nil end
end

local function strike(b:any,now:number,dt:number)
	local a=b.move
	local p=b.c.root.Position
	if a.shape=="Shot" or a.shape=="Horn" or a.shape=="Ward" then return end
	if a.travel>0 and not b.stopped then
		local left=(b.goal-p).Magnitude
		b.stopped=not Nav.move(b,b.goal,math.min(left,dt*b.velocity),0,now,true)
		if b.stopped then return end
	end
	if b.stopped then return end
	p=b.c.root.Position
	local origin=if a.shape=="Zone" then b.aim else p
	if a.shape=="Zone" and not Nav.clear(b,p,origin) then return end
	for _,t in Combat.targetsFor(b.c) do
		if b.c.machine.seq~=b.seq or not eligible(b,t) or b.hits[t.model] then continue end
		local delta=t.root.Position-origin
		if delta.Magnitude>a.range or math.abs(delta.Y)>5 then continue end
		local facing=delta*flat
		if a.arc<360 and facing.Magnitude>0.1 and b.direction:Dot(facing.Unit)<math.cos(math.rad(a.arc/2)) then continue end
		if Nav.clear(b,origin,t.root.Position) then damage(b,t) end
	end
end

local function attack(b:any,t:any,a:Hostiles.Attack,now:number)
	if not reserve(b,t.model) then return end
	local p=b.c.root.Position
	b.move,b.aim,b.direction=a,t.root.Position,b.c.root.CFrame.LookVector
	b.seq,b.beat,b.stopped=b.c.machine.seq,1,false
	b.goal=p+b.direction*math.min(a.travel,((b.aim-p)*flat).Magnitude+1)
	b.velocity=(a.travel+b.def.strategy.altitude)/a.active
	b.path=nil
	b.c.model:SetAttribute("OZ_Move",a.id)
	phase(b,"Tell",now+a.wind)
	signal(b,if a.shape=="Zone" then b.aim else p,a.wind,a)
end

local function sequence(b:any,now:number,dt:number)
	local a=b.move
	if b.state=="Tell" then
		if now<b.untilTime then return end
		b.hits={}
		phase(b,"Active",now+a.active)
		if a.armor then b.c.model:SetAttribute("OZ_Armor",true) end
		if a.shape=="Horn" then b.called=true aid(b,now)
		elseif a.shape=="Ward" then aid(b,now)
		elseif a.shape=="Shot" then launch(b)
		else Combat.emit("Swing",b.c.root.Position,b.c.model,nil,nil,a.poise>=50) end
	end
	strike(b,now,dt)
	if now<b.untilTime then return end
	if b.beat<a.beats then
		b.beat+=1
		local delay=math.max(0.14,a.interval-a.active)
		phase(b,"Tell",now+delay)
		signal(b,if a.shape=="Zone" then b.aim else b.c.root.Position,delay,a)
	else
		b.cycle+=1
		b.next=now+a.recovery+a.cooldown
		phase(b,"Recovery",now+a.recovery)
	end
end

local function separation(b:any):Vector3
	local push=Vector3.zero
	for _,other in squads[b.squad] do
		if other==b or not other.c.model.Parent then continue end
		local gap=(b.c.root.Position-other.c.root.Position)*flat
		if gap.Magnitude<5 and gap.Magnitude>0.01 then push+=gap.Unit*(5-gap.Magnitude) end
	end
	return push
end

local function pursue(b:any,t:any,now:number,dt:number)
	local d=b.def
	local s,n=d.strategy,d.index
	local pos=b.c.root.Position
	local aim=t.root.Position
	local gap=(aim-pos)*flat
	local dist=gap.Magnitude
	local dir=if dist>0.1 then gap.Unit else b.c.root.CFrame.LookVector
	local side=Vector3.new(-dir.Z,0,dir.X)*b.sign
	local facing=Nav.turn(b,aim,dt)
	local speed=if b.unhorsed then 10 else s.speed
	if (b.c.model:GetAttribute("OZ_Pinned") or 0)>now then speed*=0.6 end
	local function go(goal:Vector3,alt:number?)
		phase(b,"Pursue")
		Nav.move(b,goal+separation(b),speed*dt,alt or 0,now)
	end
	if not Nav.clear(b,pos,aim) then go(b.memory) return end
	if n==13 and dist>16 and now<b.engaged+0.9 then
		local high=pos
		for _,offset in {side*8,-side*8,-dir*8} do
			local point=Nav.floor(b,pos+offset)
			if point and point.Y>high.Y+0.3 and Nav.clear(b,point,aim) then high=point end
		end
		if high~=pos then go(high) return end
	end
	local move=d.attacks[1+b.cycle%#d.attacks]
	if n==17 and now<(b.evadeUntil or 0) then go(pos+b.evade*6,s.altitude) return end
	if n==6 then
		move=if b.called then d.attacks[2] else d.attacks[1]
		if not b.called and dist<13 and now<b.engaged+1.1 then go(pos-dir*7) return end
	elseif n==13 then move=if dist<7 then d.attacks[2] else d.attacks[1]
	elseif n==18 then move=d.attacks[if b.unhorsed then 2 else 1]
	elseif n==20 then move=d.attacks[if dist<6 then 2 else 1] end
	local ready=now>=b.next
	if s.family=="Air" or (n==18 and not b.unhorsed) then
		if now<b.orbit or dist>move.travel+2 or dist<3 then
			local angle=(now-b.engaged)*b.sign*(if n==17 then 1.6 else 1)
			go(aim+Vector3.new(math.cos(angle),0,math.sin(angle))*s.spacing,s.altitude)
			return
		end
	elseif s.family=="Zoner" and dist<11 and now>=b.escape then
		b.escape=now+7
		if n==14 and b.blinks<2 then
			b.blinks+=1
			if Nav.move(b,pos-dir*7+side*4,9,0,now,true) then Combat.emit("Evade",pos,b.c.model,b.c.model) end
		else b.retreat=now+0.72 end
	elseif n==12 and now>=b.escape then b.escape=now+5 b.retreat=now+0.48 end
	if now<b.retreat then go(pos+side*6-dir*(if n==12 then 0 else 5)) return end
	if n==8 and move.travel>0 and pos.Y-aim.Y>4 and dist>move.travel then
		go(aim-dir*9,s.altitude)
		return
	end
	local reach=if s.family=="Zoner" and move.shape~="Arc" then s.spacing+9 else move.range+move.travel-0.6
	if n==6 and not b.called then reach=31 end
	if dist>reach then go(aim-dir*math.min(3,reach*0.45)) return end
	if ready and facing and not b.shot and (now>=(b.group.ready or 0)) then
		attack(b,t,move,now)
		if b.token then b.group.ready=now+0.48 return end
	end
	if s.family=="Pack" or n==4 or n==12 then
		local angle=b.slot*2.4+now*b.sign*0.55
		go(aim+Vector3.new(math.cos(angle),0,math.sin(angle))*s.spacing)
	elseif s.family=="Air" then go(pos+side*5,s.altitude)
	else phase(b,"Guard") end
end

local function tickEnemy(enemy:Base.Enemy,now:number)
	local c=enemy.combatant
	if not c then return end
	local b=brains[c.model]
	if not b then return end
	local dt=math.clamp(now-b.last,0,0.16)
	b.last=now
	local m=c.machine
	if not m then return end
	if b.shot then projectile(b,dt) end
	if m.state=="Staggered" then
		if b.def.strategy.altitude>0 then Nav.move(b,c.root.Position,dt*32,0,now,true) end
		if b.def.index==18 and not b.unhorsed then
			b.unhorsed=true
			for _,part in c.model:GetChildren() do if part.Name=="Mount" then part:Destroy() end end
		end
		phase(b,"Stagger")
		b.next=now+0.7
		return
	end
	if b.state=="Tell" or b.state=="Active" then
		if m.seq==b.seq and eligible(b,enemy.target) then sequence(b,now,dt) return end
		phase(b,"Recovery",now+0.55)
	end
	if b.state=="Recovery" or b.state=="Reveal" then
		if now<b.untilTime then
			if b.state=="Recovery" and b.def.strategy.altitude>0 then Nav.move(b,c.root.Position,dt*36,0,now,true) end
			return
		end
		if b.state=="Recovery" then
			b.orbit=now+2.25
			if b.def.index==8 then b.retreat=now+0.7 end
		end
		phase(b,"Idle")
	end
	local p=c.root.Position
	local home=enemy.home.Position
	if b.blocked and now-b.blocked>6 then reset(b) return end
	if b.state=="Return" and ((p-home)*flat).Magnitude<2 then reset(b) return end
	if (p-home).Magnitude>71 or b.state=="Return" then
		enemy.target=nil
		phase(b,"Return")
		if (p-home).Magnitude<3 then reset(b) else Nav.turn(b,home,dt) Nav.move(b,home,dt*14,0,now) end
		return
	end
	if now>=b.scan then
		for model,expiry in b.threat do if now>expiry or not model.Parent then b.threat[model]=nil end end
		b.scan=now+(if enemy.target then 0.23 else 0.42)
		local prior=enemy.target
		choose(b,now)
		if (not prior or b.lastSeen==0) and enemy.target then
			b.engaged,b.orbit,b.escape=now,now+1.65,now+0.3
			b.next=math.max(b.next,now+0.38+b.slot*0.1)
		elseif prior and not enemy.target then
			phase(b,"Return")
			return
		end
	end
	local target=enemy.target
	if not eligible(b,target) then
		if not b.hidden and not b.reserve and (b.def.index==4 or b.def.index==3) then
			local goal=home+b.patrol[b.waypoint]*(if workspace:GetAttribute("OZ_SandTide") then 0.45 else 1)
			if ((goal-p)*flat).Magnitude<2 then b.waypoint=b.waypoint%#b.patrol+1 end
			Nav.turn(b,goal,dt)
			Nav.move(b,goal,dt*4,0,now)
		end
		return
	end
	if b.reserve and not next(b.threat) and (target.root.Position-p).Magnitude>7 then return end
	b.reserve=false
	if b.hidden then
		hide(b,false)
		phase(b,"Reveal",now+1.25)
		signal(b,p,1.25,nil)
		return
	end
	pursue(b,target,now,dt)
end

function Controller.provoke(victim:Combat.Combatant,attacker:Combat.Combatant)
	local b=brains[victim.model]
	if not b or not attacker.player then return end
	b.threat[attacker.model]=os.clock()+7
	b.scan=0
	if b.state=="Tell" and (b.move.shape=="Horn" or b.move.shape=="Shot" or b.def.index==10 or b.def.index==14) then
		b.next=os.clock()+1.5
		phase(b,"Recovery",os.clock()+0.95)
	end
end

function Controller.spawn(site:any,height:number?,alias:string?,owner:Player?):Base.Enemy
	local d=Hostiles[site.id]
	local name=alias or d.name
	return Base.new({name=name,reserveFor=if site.reserve then site.squad else nil,position=Vector3.new(site.x,0,site.z),color=Color3.fromHex(d.color),
		respawn=if owner then nil else 65+d.index*2,mobile=true,aggressive=true,autoRespawn=false,reward=if owner then 1200 elseif alias then 300 else d.essence,
		damage=d.attacks[1].damage,poise=d.attacks[1].poise,maxHealth=d.health,
		builder=function(_,home) return Rig.build(d,name,home) end,controller=tickEnemy,
		onSuspend=function(e)
			if e.model and brains[e.model] then reset(brains[e.model]) end
		end,
		onSpawn=function(e,c)
			local squad=site.squad
			c.model:SetAttribute("OZ_Spawn",squad..":"..site.slot)
			c.model:SetAttribute("OZ_Layer",site.layer or "Surface")
			local members=squads[squad] or {}
			squads[squad]=members
			local now=os.clock()
			local _,first=next(members)
			local b:any={def=d,enemy=e,perch=if site.layer=="Vault" then math.min(d.strategy.altitude,3.5) else d.strategy.altitude,c=c,squad=squad,group=if first then first.group else {},slot=site.slot,
				patrol=site.patrol or {Vector3.zero},waypoint=1,sign=if site.slot%2==0 then -1 else 1,
				generation=0,retry=0,last=now,scan=now+0.06*site.slot,lastSeen=0,cycle=0,blinks=0,
				volume=if d.index>=18 then Vector3.new(3.5,4.7,3) else Vector3.new(2,3.5,1.8),
				params=Nav.params(c.model),reserve=site.reserve,quest=alias~=nil,retreat=0,escape=0,orbit=0,engaged=now,memory=e.home.Position}
			brains[c.model],members[c.model]=b,b
			if d.index==17 then
				c.onProjectile=function(dir:Vector3)
					local stamp=os.clock()
					if b.state~="Pursue" or stamp<(b.dodgeReady or 0) then return end
					b.evade=Vector3.new(-dir.Z,0,dir.X)*b.sign
					b.evadeUntil,b.dodgeReady=stamp+0.34,stamp+4.5
				end
			end
			if owner then c.model:SetAttribute("OZ_Owner",owner.UserId) end
			if c.machine then c.machine.maxPoise=d.posture end
			reset(b)
			e.janitor:Add(c.humanoid.Died:Connect(function() release(b) phase(b,"Dead") end))
			e.janitor:Add(function()
				release(b)
				b.generation+=1
				brains[c.model],members[c.model]=nil,nil
				if not next(members) then squads[squad]=nil end
			end)
		end},height)
end
return Controller
