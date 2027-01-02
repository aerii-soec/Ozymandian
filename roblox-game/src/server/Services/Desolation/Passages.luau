--!strict
local Services=script.Parent.Parent
local K=require(script.Parent.Masonry)
local Data=require(Services.DataService)
local Combat=require(Services.CombatService)
local Interact=require(Services.InteractionService)
local Bridge=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Network.NetworkBridge)
local v,cf,rot=Vector3.new,CFrame.new,CFrame.Angles
local gates={{-296,-116},{-115,73},{-172,208},{-40,431},{150,290},{319,315},{91,-268},{-171,-263}}

return function(root:Instance,janitor:any)
	local doors:{[string]:Model}={}
	local function open(id:string)
		local shutter=doors[id]
		if not shutter then return end
		doors[id]=nil
		Interact.unregister(id)
		shutter:Destroy()
	end
	for i,p in gates do
		local x,z=p[1],p[2]
		local sign=if z>0 then 1 else -1
		local id="Winch:"..i
		local m=K.group(root,id)
		local origin=K.at(x,z)
		K.arch(m,origin,13,10,5)
		for _,s in {-1,1} do
			local side=origin*cf(s*19,0,0)
			K.part(m,"Retaining wall",side*cf(0,3,0),v(21,21,6),K.dusk)
			K.part(m,"Cornice",side*cf(0,13.4,0),v(22,1.2,6.6),K.sun,true)
			local t=K.at(x+s*31,z)
			K.part(m,"Abutment",t*cf(0,2,0)*rot(0,s*0.28,s*0.09),v(9,25,10),K.stone)
			K.lamp(m,side*cf(-s*8,14,0))
		end
		local shutter=K.group(m,"Portcullis")
		doors[id]=shutter
		local stop=K.part(shutter,"Grate",origin*cf(0,5,0),v(13,15,1.4),K.iron)
		stop:AddTag("OZ_Wall")
		for j=-3,3 do K.part(shutter,"Bar",origin*cf(j*1.85,6,0),v(0.4,12,1.8),K.gold,true) end
		local lever=K.part(m,"Winch",origin*cf(7.6,3,sign*3),v(2.5,2.5,1.6),K.gold)
		K.disc(m,lever.CFrame*cf(0,0,sign)*rot(math.pi/2,0,0),1.1,0.52,K.fire,true)
		janitor:Add(Interact.register(lever,{id=id,kind="Door",action="Raise gate",title="Return passage",range=7,handler=function(player)
			local c=Combat.combatantOf(player)
			if not c or (c.root.Position.Z-z)*sign<1 or not doors[id] then return end
			if Data.update(player,function(draft) draft.DiscoveredLocations[id]=true return true end) then
				open(id)
				Bridge.notify(player,{kind="Door",message="Return passage opened"})
			end
		end}))
	end
	-- A loaded discovery opens the physical shortcut for this server, just like Sunken Gate.
	-- Crossing someone else's opened gate does not write their discovery to another slot.
	janitor:Add(Data.onLoaded(function(player)
		local data=Data.peek(player)
		if data then for id in doors do if data.DiscoveredLocations[id] then open(id) end end end
	end))
end
