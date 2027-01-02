--!strict
local Shared=game:GetService("ReplicatedStorage").Ozymandian.Shared
local Map=require(Shared.Config.Districts)
local ground=require(script.Parent.Desolation.Walkable)
local K=require(script.Parent.Desolation.Masonry)
local Bridge=require(Shared.Network.NetworkBridge)
local Janitor=require(Shared.Util.Janitor)
local Combat=require(script.Parent.CombatService)
local Data=require(script.Parent.DataService)
local Interact=require(script.Parent.InteractionService)
local Inventory=require(script.Parent.InventoryService)
local janitor=Janitor.new()
local DistrictService={}
local root:Folder
local v=Vector3.new
local function at(x:number,z:number,y:number):Vector3
	return v(x,ground(x,z)+y,z)
end
local function reward(index:number,title:string,point:Vector3,item:string,tide:boolean?)
	local gem=K.part(root,title,CFrame.new(point)*CFrame.Angles(0.3,0.7,0.55),v(1.55,2.3,1.55),K.fire,true)
	gem.Material=Enum.Material.Neon
	local key="Loot:Route:"..index
	local function expose()
		local visible=not tide or workspace:GetAttribute("OZ_SandTide")==true
		gem.Transparency=if visible then 0 else 1
		Interact.unregister(key)
		if visible then
			Interact.register(gem,{id=key,title=title,action="Recover relic",kind="Loot",range=7,handler=function(player)
				if tide and not workspace:GetAttribute("OZ_SandTide") then return end
				local actor=Combat.combatantOf(player)
				if not actor or (actor.root.Position-point).Magnitude>9 then return end
				if index==16 then
					local data=Data.peek(player)
					if actor.root.Position.Y<11 or not data or not data.Progression.movementUnlocks.airDashUnlocked then
						Bridge.notify(player,{kind="Denied",message="Reach the ledge with Sand-Strider."})
						return
					end
				end
				if index==1 and actor.root.Position.Y<16 then return end
				if (index==2 or index==3) and actor.root.Position.Y> -4 then return end
				if not Inventory.grantOnce(player,item,key) then Bridge.notify(player,{kind="Item",message="Already recovered"}) end
			end})
		end
	end
	if tide then janitor:Add(workspace:GetAttributeChangedSignal("OZ_SandTide"):Connect(expose)) end
	janitor:Add(function() Interact.unregister(key) end)
	expose()
end

function DistrictService.Start()
	root=janitor:Add(Instance.new("Folder"))
	root.Name="DesolationRoutes"
	root.Parent=workspace
	require(script.Parent.Desolation.Horizon)(root)
	require(script.Parent.Desolation.Dungeons)(root)
	require(script.Parent.Desolation.Passages)(root,janitor)
	require(script.Parent.Desolation.DistrictArt)(root)
	require(script.Parent.Desolation.Waystations)(root)
	require(script.Parent.Desolation.Sepulchre)(root,janitor)
	local bell=K.part(root,"Lock bell",CFrame.new(-450,2,-9),v(2,3,2),K.gold,true)
	janitor:Add(Interact.register(bell,{id="Canal:Bell",title="Inner Empire Canal",kind="Lore",action="Ring the bell",range=8,handler=function(p)
		local d=Data.peek(p)
		if not d then return end
		local b=d.Progression.bossesDefeated
		if d.ChapterCompleted then
			Bridge.world(p,{kind="Dialogue",title="The Maiden",text="The water is rising by a finger each day. Stay awhile. There are still names to find."})
		elseif b.khem_ra and b.ankh_vor then
			require(script.Parent.Scenes).begin({p},"Canal",30,bell.Position)
		else
			Bridge.notify(p,{kind="Denied",message="The watch and the storm still bind the lock."})
		end
	end}))
	local Schema=require(script.Parent.Parent.Data.ProfileSchema)
	for index,row in require(Shared.Data.Echoes) do
		local name,amount=row[1],row[2]
		for half=1,2 do
			local site=row[2+half]
			local key="Echo:"..name
			local marker=K.group(root,name.." fragment")
			local base=CFrame.new(at(site[1],site[2],0))
			local plaque=K.part(marker,"Half seal",base*CFrame.new(0,1.4,0),v(2.4,2.8,1),K.iron,true)
			for n=1,index do
				K.part(marker,"Tally",base*CFrame.new(-1+n*.23,1.5,.52),v(.09,1+.1*(n%3),.08),K.gold,true)
			end
			K.lamp(marker,base*CFrame.new(0,2.9,0),half==2)
			janitor:Add(Interact.register(plaque,{id=key..half,title=name.." • "..half,action="Read",kind="Lore",range=7,handler=function(p)
				local paired=false
				local fresh=Data.update(p,function(d)
					local f=d.Quest.flags
					if f[key..half] then return false end
					f[key..half]=true
					if f[key..(3-half)] and not f[key] then
						f[key],paired=true,true
						Schema.addEssence(d,amount)
					end
					return true
				end)
				local nextSite=row[5-half]
				local hint=if nextSite[1]>site[1] then "east" else "west"
				local d=Data.peek(p)
				local finish=if fresh and paired then "  +"..amount.." Essence" elseif d and d.Quest.flags[key] then "" else "  Another seal lies "..hint.."."
				Bridge.world(p,{kind="Dialogue",title=name,text=site[3]..finish})
			end}))
		end
	end
	reward(1,"Watch captain's key",v(243,18,25),"gate_halberd")
	reward(2,"Salt archive",v(-96,-9,354),"rite_of_embers")
	reward(3,"Sealed scripture",v(-110,-9,310),"mirror_scripture")
	local caches={
		{"Obsidian kiln",-334,-148,"quarry_maul"},{"Fallen diadem",12,-175,"sovereign_khopesh"},
		{"Glass observatory",166,350,"orrery_shard_staff"},{"Rib shrine",-302,215,"bonewind_bow"},
		{"Canal tally",-447,19,"king_seal"},{"Ash camp",-202,-120,"body_ashbound"},
		{"Bronze caravan",316,360,"dawnkeeper_mace"},{"Sunwell",136,405,"sunweaver_needle"},
		{"Procession",185,-369,"body_burial"},{"Last sentinel",-108,-363,"bell_of_ash"},
		{"Tide hollow",-244,273,"windstep_sigil"},{"Tide altar",275,364,"twin_sun_axe"},
	} :: {any}
	for i,p in caches do reward(i+3,p[1],at(p[2],p[3],2),p[4],i>=11) end
	reward(16,"Strider's ledge",v(209,13,324),"glass_cleaver")
	local elapsed=0
	local warned=""
	janitor:Add(game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed+=dt
		if elapsed<0.75 then return end
		elapsed=0
		local weather=workspace:GetAttribute("OZ_Weather")
		local remaining=(workspace:GetAttribute("OZ_WeatherEnds") or 0)-workspace:GetServerTimeNow()
		local warning=if remaining>0 and remaining<=10 and (weather=="SandTide" or weather=="Sandstorm") then "Storm approaching. Seek a camp or monolith."
			elseif weather=="SandTide" then "Sand Tide exposes relics south of the bones and glass." else ""
		for _,c in Combat.alivePlayers() do
			local p=c.player
			if not p or p:GetAttribute("OZ_Arena") then continue end
			local pos=c.root.Position
			local district=Map.at(pos.X,pos.Z)
			local data=Data.peek(p)
			if data and data.Quest.flags.Journey19 and not data.Quest.flags.LeftTomb and data.IntroCompleted then
				if pos.Z<59 or math.abs(pos.X+14)>25 or pos.Z>158 then
					Data.update(p,function(d) d.Quest.flags.LeftTomb=true return true end)
					Bridge.notify(p,{kind="District",message="THE WASTES OF DESOLATION"})
				else district="Sepulchre of Forgotten Names" end
			end
			if p:GetAttribute("OZ_District")~=district then
				p:SetAttribute("OZ_District",district)
				Bridge.notify(p,{kind="District",message=district})
			end
			if warning~="" and warning~=warned then Bridge.notify(p,{kind="Weather",message=warning}) end
		end
		warned=warning
	end))
end
function DistrictService.Destroy() janitor:Cleanup() end
return DistrictService
