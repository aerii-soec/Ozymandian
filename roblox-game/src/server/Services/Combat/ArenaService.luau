--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Release = require(Shared.Config.ReleaseContent)
local Bridge = require(Shared.Network.NetworkBridge)
local BossDatabase = require(Shared.Data.BossDatabase)
local Janitor = require(Shared.Util.Janitor)
local Server = script.Parent.Parent.Parent
local Services = Server.Services
local CombatService = require(Services.CombatService)
local CharacterService = require(Services.CharacterService)
local DataService = require(Services.DataService)
local InteractionService = require(Services.InteractionService)
local ProgressionService = require(Services.Progression.ProgressionService)
local ProfileSchema = require(Server.Data.ProfileSchema)
local Guard = require(Server.Security.AntiExploitGuard)
local BossBase = require(Server.AI.BossBase)
local Types = require(Server.AI.BossTypes)

local ArenaTypes = require(script.Parent.ArenaTypes)

export type Dressing = ArenaTypes.Dressing
export type Definition = ArenaTypes.Definition

local Party=require(Services.PartyService)
local GATE_WIDTH=16
local janitor=Janitor.new()
local records:{[string]:any}={}
local forming:{[number]:any}={}
local active:{[string]:any}={}
local serial=0
local used:{[number]:boolean}={}
local ArenaService={}
function ArenaService.get(id:string):any return records[id] or active[id] end
function ArenaService.boss(scope:string):Types.Boss?
	local r=active[scope]
	return r and r.boss
end

local function gatePart(name: string, at: CFrame, color: Color3, material: Enum.Material, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanQuery = false
	part.Size = Vector3.new(GATE_WIDTH, 22, 2)
	part.CFrame = at
	part.Color = color
	part.Material = material
	part.Transparency = transparency
	return part
end

local function build(definition:Definition,scope:string?):any
	local folder=Instance.new("Model")
	folder.Name=scope or definition.id
	-- Deliver the floor and perimeter together on distant, same-server party warps.
	folder.ModelStreamingMode=Enum.ModelStreamingMode.Atomic
	folder:SetAttribute("OZ_Encounter",scope)
	local center, radius, entrance = definition.center, definition.radius, definition.entrance

	local function rimAt(direction: Vector3, height: number): CFrame
		local position = center + direction * radius + Vector3.new(0, height, 0)
		return CFrame.lookAt(position, Vector3.new(center.X, position.Y, center.Z))
	end
	local segments = math.floor(2 * math.pi * radius / 11)
	local gap = (GATE_WIDTH / 2 + 5) / radius
	local gateAngle = math.atan2(entrance.Z, entrance.X)
	for i = 0, segments - 1 do
		local angle = i / segments * math.pi * 2
		local open = false
		for _, door in { gateAngle, gateAngle + math.pi } do
			local delta = math.abs((angle - door + math.pi) % (2 * math.pi) - math.pi)
			open = open or delta < gap
		end
		if not open then
			definition.rim(folder, rimAt(Vector3.new(math.cos(angle), 0, math.sin(angle)), 0), i)
		end
	end

	local gate = gatePart("FogGate", rimAt(entrance, 11), Color3.fromRGB(236, 226, 200), Enum.Material.ForceField, 0.25)
	local exit = gatePart("ExitSeal", rimAt(-entrance, 11), Color3.fromRGB(120, 98, 70), Enum.Material.Slate, 0)
	local dressing = definition.dress(folder, center)

	local participants: { [Player]: boolean } = {}
	local arena: Types.Arena = {
		id = definition.id, center = center, radius = radius, entrance = entrance,
		participants = function()
			local list: { CombatService.Combatant } = {}
			for player in participants do
				local c = CombatService.combatantOf(player)
				if c and c.humanoid.Health > 0 and player:GetAttribute("OZ_Encounter")==scope then
					table.insert(list, c)
				end
			end
			return list
		end,
		smash = dressing.smash,
		blocked = dressing.blocked,
	}
	gate.Parent,exit.Parent=folder,folder
	if scope then
		local floor=Instance.new("Part")
		floor.Name="ArenaFloor"
		floor.Size=Vector3.new(radius*2+20,6,radius*2+20)
		floor.Anchored=true
		floor.Material=Enum.Material.Sandstone
		floor.Color=Color3.fromRGB(195,151,98)
		floor.Position=center-Vector3.yAxis*3
		floor.Parent=folder
	end
	folder.Parent=workspace
	return {definition=definition,arena=arena,folder=folder,gate=gate,participants=participants,scope=scope}
end

local function warp(player:Player,at:Vector3,toward:Vector3)
	local c=CombatService.combatantOf(player)
	if not c or c.humanoid.Health<=0 then return end
	Guard.allowTeleport(player)
	c.model:PivotTo(CFrame.lookAt(at,toward*Vector3.new(1,0,1)+Vector3.yAxis*at.Y))
	c.root.AssemblyLinearVelocity=Vector3.zero
	table.clear(c.history)
end

local function leave(r:any,p:Player)
	if not r.participants[p] then return end
	r.participants[p]=nil
	require(script.Parent.Parent.Scenes).leave(p)
	if p:GetAttribute("OZ_Encounter")~=r.scope then return end
	local c=CombatService.combatantOf(p)
	if c then
		c.model:SetAttribute("OZ_Encounter",nil)
		c.model:SetAttribute("OZ_SafeUntil",os.clock()+1)
	end
	p:SetAttribute("OZ_Encounter",nil)
	p:SetAttribute("OZ_Arena",nil)
	p:SetAttribute("OZ_Return",nil)
	p:SetAttribute("OZ_InputLagUntil",nil)
	if p.Parent==Players then
		Bridge.encounter({kind="Clear",boss=r.definition.script.id},p)
		Bridge.encounter({kind="Hide",boss=r.definition.script.id},p)
		warp(p,r.back,r.public.center)
	end
end

local function finish(r:any,won:boolean)
	if active[r.scope]~=r then return end
	active[r.scope]=nil
	used[r.cell]=nil
	local boss=r.boss
	local id=r.definition.script.id
	for p in table.clone(r.participants) do
		local signed=r.signed[p]
		local credit=won and boss and boss.combatant and CombatService.earned(boss.combatant,p)
			and signed and signed.epoch==p:GetAttribute("OZ_SlotEpoch") and p.Parent==Players
			and p:GetAttribute("OZ_Encounter")==r.scope
		leave(r,p)
		if credit then
			local first=ProgressionService:DefeatBoss(id,p)
			local def=boss.definition
			Bridge.encounter({kind="Felled",boss=id,name=def.name,epithet=def.epithet},p)
			Bridge.notify(p,{kind="Essence",message=if first then `First clear +{def.rewards.essence} Essence` else "Practice clear"})
		elseif won and p.Parent==Players then
			Bridge.notify(p,{kind="Denied",message="No contribution recorded"})
		end
	end
	if boss then BossBase.discard(boss) end
	r.folder:Destroy()
end

local function eligible(p:Player,d:Definition):boolean
	local c=CombatService.combatantOf(p)
	local gate=d.center+d.entrance*d.radius
	return p.Parent==Players and DataService.peek(p)~=nil and c~=nil and c.humanoid.Health>0
		and c.machine~=nil and c.machine.state=="Idle" and (c.root.Position-gate).Magnitude<=36
		and not p:GetAttribute("OZ_Arena") and not p:GetAttribute("OZ_Resting") and not p:GetAttribute("OZ_Cue")
end

local function launch(f:any,members:{Player})
	local cell=1
	while used[cell] do cell+=1 end
	local d=table.clone(f.definition)
	d.center=Vector3.new(4096+cell*1536,0,0)
	local scope="Fight_"..f.token
	local r=build(d,scope)
	r.cell,r.public,r.signed,r.started=cell,f.definition,f.signed,os.clock()
	r.back=f.definition.center+d.entrance*(d.radius+9)+Vector3.yAxis*4
	active[scope],used[cell]=r,true
	local ok,err=pcall(function()
		local boss=BossBase.new(d.script,r.arena)
		r.boss=boss
		local c=assert(boss.combatant)
		c.model:SetAttribute("OZ_Encounter",scope)
		c.model:SetAttribute("OZ_MasterySource","Boss/"..d.script.id)
		c.humanoid.MaxHealth=math.round(boss.definition.health*({1,1.55,2.1,2.65})[#members])
		c.humanoid.Health=c.humanoid.MaxHealth
		BossBase.onDefeated(boss,function() finish(r,true) end)
		local across=d.entrance:Cross(Vector3.yAxis)
		for i,p in members do
			local actor=assert(CombatService.combatantOf(p))
			r.participants[p]=true
			p:SetAttribute("OZ_Arena",d.id)
			p:SetAttribute("OZ_Return",r.back)
			p:SetAttribute("OZ_Encounter",scope)
			actor.model:SetAttribute("OZ_Encounter",scope)
			actor.model:SetAttribute("OZ_SafeUntil",os.clock())
			warp(p,d.center+d.entrance*(d.radius-10)+Vector3.yAxis*4+across*((i-(#members+1)/2)*4),d.center)
		end
		BossBase.engage(boss)
	end)
	if not ok then warn(err) finish(r,false) end
end

local function resolve(f:any,timeout:boolean)
	if forming[f.token]~=f then return end
	if not timeout then
		for _,s in f.signed do if s.answer==nil then return end end
	end
	forming[f.token]=nil
	local accepted={}
	for p,s in f.signed do
		if p:GetAttribute("OZ_Forming")~=f.token then continue end
		p:SetAttribute("OZ_Forming",nil)
		if p.Parent==Players then Bridge.world(p,{kind="ReadyEnd"}) end
		if s.answer=="Yes" and s.epoch==p:GetAttribute("OZ_SlotEpoch") and eligible(p,f.definition)
			and f.party==p:GetAttribute("OZ_Party") then table.insert(accepted,p) end
	end
	if #accepted>0 and #accepted<=4 then launch(f,accepted) end
end

function ArenaService.enter(player:Player,id:string):boolean
	local record=records[id]
	if not record or not eligible(player,record.definition) or player:GetAttribute("OZ_Forming") then return false end
	local d=record.definition
	serial+=1
	local f={token=serial,definition=d,party=player:GetAttribute("OZ_Party"),signed={} :: {[Player]:any},expires=os.clock()+18}
	forming[serial]=f
	for _,p in Party.members(player) do
		if eligible(p,d) and not p:GetAttribute("OZ_Forming") then
			f.signed[p]={epoch=p:GetAttribute("OZ_SlotEpoch")}
			p:SetAttribute("OZ_Forming",serial)
			Bridge.world(p,{kind="Ready",id=tostring(serial),title="Enter "..BossDatabase.get(d.script.id).name.."?",expires=workspace:GetServerTimeNow()+18})
		end
	end
	return true
end

function ArenaService.register(d:Definition)
	if not Release.boss(d.script.id,d.id) or records[d.id] then return end
	local r=build(d,nil)
	records[d.id]=r
	janitor:Add(r.folder)
	janitor:Add(InteractionService.register(r.gate,{id="FogGate:"..d.id,kind="Fog",action="Gather at fog",
		title=BossDatabase.get(d.script.id).name,range=11,hold=0.5,handler=function(p) ArenaService.enter(p,d.id) end}))
end
local function remove(p:Player)
	local f=forming[p:GetAttribute("OZ_Forming") or 0]
	if f and f.signed[p] then f.signed[p].answer="No" if p.Parent==Players then Bridge.world(p,{kind="ReadyEnd"}) end p:SetAttribute("OZ_Forming",nil) resolve(f,false) end
	local r=active[p:GetAttribute("OZ_Encounter") or ""]
	if r then leave(r,p) end
end

function ArenaService.update()
	local now=os.clock()
	for _,f in forming do if now>=f.expires then resolve(f,true) end end
	for _,r in active do
		local d=r.definition
		for p in r.participants do
			local c=CombatService.combatantOf(p)
			if not c or c.humanoid.Health<=0 or p:GetAttribute("OZ_SlotEpoch")~=r.signed[p].epoch then leave(r,p)
			elseif (c.root.Position-d.center).Magnitude>d.radius+1 or c.root.Position.Y < -4 then
				warp(p,d.center+d.entrance*(d.radius-9)+Vector3.yAxis*4,d.center)
			end
		end
		if not next(r.participants) or now-r.started>1800 then finish(r,false) end
	end
end
function ArenaService.Start()
	local arenas=script.Parent.Arenas
	ArenaService.register(require(arenas.GatesOfDustArena))
	ArenaService.register(require(arenas.BoneDunesArena))
	Bridge.handle("Ready",function(p,q)
		local f=forming[q.token]
		local s=f and f.signed[p]
		if not s or s.answer or f.expires<=os.clock() or p:GetAttribute("OZ_Forming")~=q.token then return {ok=false,error="Expired"} end
		s.answer=q.answer
		resolve(f,false)
		return {ok=true}
	end)
	janitor:Add(CharacterService.onDeath(remove))
	janitor:Add(DataService.onReleasing(remove))
	janitor:Add(Players.PlayerRemoving:Connect(remove))
	local elapsed=0
	janitor:Add(RunService.Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed>=0.1 then elapsed=0 ArenaService.update() end
	end))
end
function ArenaService.Destroy()
	for _,r in active do finish(r,false) end
	table.clear(forming)
	table.clear(records)
	janitor:Cleanup()
end
return ArenaService
