--!strict
local Shared=game:GetService("ReplicatedStorage").Ozymandian.Shared
local Map=require(Shared.Config.Districts)
local Dune=require(Shared.World.DuneMath)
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
local stone=Color3.fromRGB(171,126,79)
local shade=Color3.fromRGB(97,68,52)
local gold=Color3.fromRGB(227,170,71)
local ivory=Color3.fromRGB(235,211,166)
local glass=Color3.fromRGB(99,167,195)
local function block(name:string,p:Vector3,size:Vector3,color:Color3,angle:CFrame?,decor:boolean?):Part
	local part=Instance.new("Part")
	part.Name=name
	part.Size=size
	part.Anchored=true
	part.CanCollide=not decor
	part.CanQuery=not decor
	part.CanTouch=false
	part.Color=color
	part.Material=if color==gold then Enum.Material.Metal elseif color==glass then Enum.Material.Glass else Enum.Material.Sandstone
	part.CFrame=CFrame.new(p)*(angle or CFrame.identity)
	part.Parent=root
	return part
end
local function at(x:number,z:number,y:number):Vector3
	return v(x,Dune.ground(x,z)+y,z)
end
local function lintel(p:Vector3,width:number,yaw:number)
	local turn=CFrame.Angles(0,yaw,0)
	for _,side in {-1,1} do
		block("Pier",p+turn.RightVector*(width/2+2)*side+v(0,7,0),v(4,16,5),stone,turn)
	end
	block("Arch",p+v(0,15,0),v(width+10,3,6),shade,turn)
	block("Sun band",p+v(0,16.6,0),v(width+10,0.42,6),gold,turn,true)
end
local function reward(index:number,title:string,point:Vector3,item:string,tide:boolean?)
	local gem=block(title,point,v(1.55,2.3,1.55),gold,CFrame.Angles(0.3,0.7,0.55),true)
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
				if not Inventory.grantOnce(player,item,key) then Bridge.notify(player,{kind="Item",message="Already recovered"}) end
			end})
		end
	end
	if tide then janitor:Add(workspace:GetAttributeChangedSignal("OZ_SandTide"):Connect(expose)) end
	janitor:Add(function() Interact.unregister(key) end)
	expose()
end

local function fortress()
	-- Open southern court leads to the fog. A western breach bypasses the central squad.
	for _,x in {182,254} do
		for _,z in {34,91} do
			block("Rampart",v(x,8,z),v(5,18,41),stone)
			for j=-2,2 do block("Merlon",v(x,18,z+8*j),v(5,3,4),shade) end
		end
		lintel(v(x,0,62),14,math.pi/2)
		for _,z in {14,110} do
			block("Watchtower",v(x,13,z),v(13,28,13),shade)
			block("Crown",v(x,27,z),v(16,2,16),gold)
		end
	end
	for _,z in {14,78} do
		lintel(v(218,0,z),18,0)
		for _,x in {196,240} do block("Court wall",v(x,6,z),v(21,14,5),stone) end
	end
	block("Barracks roof",v(218,15,42),v(53,2,38),shade)
	for i=0,19 do block("Parapet stair",v(190,i*0.8,63-i*2),v(7,1.6,2.2),stone) end
	block("Upper crossing",v(219,16,25),v(57,1,7),gold)
	reward(1,"Watch captain's key",v(243,18,25),"gate_halberd")
end
local function sanctum()
	-- Voxel ramps descend at both ends. A walkable stone cap carries the upper shortcut.
	for _,z in {275,385} do lintel(at(-92,z,0),22,0) end
	block("Buried vault",v(-92,2,330),v(86,5,99),stone)
	for _,x in {-125,-59} do
		block("Gallery",v(x,-5,330),v(4,13,102),shade)
		for z=291,369,19 do block("Fluted column",v(x+(if x==-125 then 6 else -6),-5,z),v(4,13,4),stone) end
	end
	for i=1,5 do
		local x=if i%2==0 then -110 else -74
		block("Reliquary",v(x,-6,276+i*18),v(26,11,3),shade)
		local lamp=block("Salt lamp",v(x,-1.5,278+i*18),v(2,1,1),gold,nil,true)
		lamp.Material=Enum.Material.Neon
		local light=Instance.new("PointLight")
		light.Color=ivory
		light.Range=33
		light.Brightness=2
		light.Parent=lamp
	end
	for i=1,6 do block("Roof stair",v(-48+i*2,4.5-i*0.83,330),v(2.2,1.25,10),stone) end
	reward(2,"Salt archive",v(-96,-9,354),"rite_of_embers")
	reward(3,"Sealed scripture",v(-110,-9,310),"mirror_scripture")
end
local function landscape()
	for _,p in Map.Camps do
		for _,dx in {-9,9} do for _,dz in {-8,8} do
			block("Tent pole",p+v(dx,4,dz),v(0.5,9,0.5),shade)
		end end
		block("Shade cloth",p+v(0,10,0),v(21,0.5,19),Color3.fromRGB(151,65,40),nil,true).Material=Enum.Material.Fabric
	end
	for i=1,8 do
		for _,s in {-1,1} do
			local p=at(-367+11*i,216+s*16,0)
			block("Leviathan rib",p+v(0,9,0),v(3,24,3),ivory,CFrame.Angles(-s*0.41,0,0))
			block("Rib tip",p+v(0,21,-s*9),v(2,12,2),ivory,CFrame.Angles(-s*0.92,0,0),true)
		end
	end
	for i=1,14 do
		local x=if i%2==1 then 118 else 209
		local z=235+i*11
		local height=18+(i*17)%29
		block("Glass needle",at(x,z,height/2),v(9,height,9),glass,CFrame.Angles(0.1,i,0.13))
	end
	for i=0,5 do
		for _,s in {-1,1} do
			block("Court colonnade",at(s*37,-95-i*18,9),v(6,20+i%3*4,6),stone)
		end
	end
	lintel(at(0,-166,0),20,0)
	for i=0,4 do block("Giant knuckle",at(-316+i*10,-148,4+i),v(9,14+i*2,13),stone,CFrame.Angles(-0.42,0,0)) end
	for _,z in {-34,34} do
		block("Canal lock",at(-474,z,14),v(20,40,18),shade)
	end
	lintel(at(-476,0,0),29,math.pi/2)
	for _,s in {-1,1} do
		block("Boundary",v(s*511,35,0),v(2,100,1024),shade).Transparency=1
		block("Boundary",v(0,35,s*511),v(1024,100,2),shade).Transparency=1
	end
end

-- A switch on the far side lowers each barrier for everyone in the public world.
local function shortcut(i:number,x:number,z:number)
	local base=at(x,z,0)
	lintel(base,13,0)
	local door=block("Portcullis",base+v(0,6,0),v(14,15,2),shade)
	for _,s in {-1,1} do block("Ruin flank",base+v(16*s,5,0),v(14,13,6),stone) end
	local sign=if z>0 then 1 else -1
	local lever=block("Winch",base+v(6,3,sign*4),v(2,3,2),gold)
	local id="Winch:"..i
	janitor:Add(Interact.register(lever,{id=id,kind="Door",action="Lower barrier",title="Return passage",range=7,handler=function(p)
		local c=Combat.combatantOf(p)
		if not c or (c.root.Position.Z-z)*sign<1 then return end
		door.CanCollide=false
		door.Transparency=1
		Interact.unregister(id)
		Data.update(p,function(draft) draft.DiscoveredLocations[id]=true return true end)
	end}))
end

function DistrictService.Start()
	root=janitor:Add(Instance.new("Folder"))
	root.Name="DesolationRoutes"
	root.Parent=workspace
	fortress()
	sanctum()
	landscape()
	for i,p in {{-296,-116},{-115,73},{-172,208},{-40,431},{150,290},{319,315},{91,-268},{-171,-263}} do shortcut(i,p[1],p[2]) end
	local caches={
		{"Obsidian kiln",-334,-148,"quarry_maul"},{"Fallen diadem",12,-175,"sovereign_khopesh"},
		{"Glass observatory",166,350,"orrery_shard_staff"},{"Rib shrine",-302,215,"bonewind_bow"},
		{"Canal tally",-447,19,"king_seal"},{"Ash camp",-202,-120,"body_ashbound"},
		{"Bronze caravan",316,360,"dawnkeeper_mace"},{"Sunwell",136,405,"sunweaver_needle"},
		{"Procession",185,-369,"body_burial"},{"Last sentinel",-108,-363,"bell_of_ash"},
		{"Tide hollow",-244,273,"windstep_sigil"},{"Tide altar",275,364,"twin_sun_axe"},
	} :: {any}
	for i,p in caches do reward(i+3,p[1],at(p[2],p[3],2),p[4],i>=11) end
	for i=1,3 do block("Sky step",v(151+12*i,3*i,324),v(8,1,8),glass) end
	block("Sun ledge",v(209,10,324),v(9,2,9),stone)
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
