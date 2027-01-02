-- A continuous tomb in the unused pocket between the two southern paths.
local services=script.Parent.Parent
local K=require(script.Parent.Masonry)
local Interact=require(services.InteractionService)
local Data=require(services.DataService)
local Schema=require(services.Parent.Data.ProfileSchema)
local Bridge=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Network.NetworkBridge)
local v,cf=Vector3.new,CFrame.new
return function(root,janitor)
	local m=K.group(root,"Sepulchre of Forgotten Names")
	local function block(name,x,y,z,w,h,d,color)
		return K.part(m,name,cf(x,y,z),v(w,h,d),color)
	end
	block("Ledger floor",-14,0,108,46,1,96,K.dusk)
	block("Burial vault",-14,8,155,46,16,2,K.iron)
	for _,x in {-36,8} do
		block("Ossuary",x,7,108,2,15,96,K.stone)
		for z=66,150,12 do
			local inner=if x<0 then x+2 else x-2
			block("Name niche",inner,3,z,2,6,4,K.iron)
			K.lamp(m,cf(inner,7,z),z%24==6,14)
		end
	end
	for _,z in {62,96,128} do
		for _,x in {-28,0} do block("Seal",x,7,z,16,14,2,K.stone) end
		block("Lintel",-14,13,z,14,3,3,K.gold)
		block("Vault",-14,15,z+11,46,2,24,K.iron)
	end
	block("Bier",-14,1,150,9,2,3,K.salt)
	block("Partition",-25,4,114,2,8,21,K.stone)
	block("Broken screen",-5,3,81,2,6,14,K.dusk)
	local function record(id,x,z,title,message,amount)
		local stone=block(title,x,2,z,2,3,2,K.gold)
		janitor:Add(Interact.register(stone,{id=id,title=title,action="Remember",kind="Lore",range=8,handler=function(p)
			local fresh=Data.update(p,function(d)
				if d.Quest.flags[id] then return false end
				d.Quest.flags[id]=true
				Schema.addEssence(d,amount)
				return true
			end)
			Bridge.notify(p,{kind="Item",message=message..(fresh and "  +"..amount.." Essence" or "")})
		end}))
	end
	record("Tomb:Bell",-18,134,"Voiceless bell","Touch the bronze. You remember your hand.",50)
	record("Tomb:Veil",-32,119,"A child's name","Someone hid this one from the census.",100)
	record("Tomb:Vial",2,80,"Empty vial","Drink after a missed blow. Rest restores vials.",50)
	record("Tomb:Seal",-19,65,"Last seal","The camp stone remembers where you fell.",50)
end
