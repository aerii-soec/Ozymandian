--!strict
local Shared=game:GetService("ReplicatedStorage").Ozymandian.Shared
local Districts=require(Shared.Config.Districts)
local K=require(script.Parent.Masonry)
local v,cf,rot=Vector3.new,CFrame.new,CFrame.Angles
local pi=math.pi

local function camp(root:Instance,i:number,center:Vector3)
	local m=K.group(root,"Shelter "..i)
	local c=cf(center)
	-- A vent down the middle lets the cyan light from the shrine show through the sail.
	for _,s in {-1,1} do
		for _,z in {-8,8} do
			local pole=c*cf(s*9,0,z)
			K.disc(m,pole*cf(0,4.4,0),0.24,9.6,K.iron,true)
			K.disc(m,pole*cf(0,9.3,0),0.42,0.86,K.gold,true)
		end
		local sail=c*cf(5.7*s,10.5,0)*rot(0,0,-0.39*s)
		K.part(m,"Sail",sail,v(9.5,0.3,19),if i==5 or i==6 then K.teal else K.cloth,true,Enum.Material.Fabric)
		for _,z in {-8.4,8.4} do K.part(m,"Selvedge",sail*cf(0,0,z),v(9.6,0.37,0.48),K.sun,true) end
		K.part(m,"Valance",c*cf(s*10,7.92,0),v(0.2,1.9,19),K.cloth,true)
		K.span(m,"Guy rope",center+v(s*10,8,8),center+v(s*13,0,12),0.13,0.13,K.salt,true)
	end
	K.part(m,"Woven rug",c*cf(0,0.13,0),v(15,0.16,14),K.cloth,true)
	for _,s in {-1,1} do K.part(m,"Braid",c*cf(6*s,0.23,0),v(0.5,0.05,14),K.gold,true) end
	for j=1,3 do
		local urn=c*cf(6,0,-6+j*2)
		K.disc(m,urn*cf(0,0.9,0),0.86,1.8,K.stone,true)
		K.disc(m,urn*cf(0,1.94,0),0.6,0.38,K.dusk,true)
	end
	K.lamp(m,c*cf(-6,0.3,-5),false,14)
end

local function threshold(root:Instance)
	local m=K.group(root,"The last cistern")
	for i=0,15 do
		local c=rot(0,i*pi/8,0)*cf(0,0,10)
		K.part(m,"Compass paving",c*cf(0,0.12,0),v(3.86,0.28,2),if i%4==0 then K.gold else K.stone,true)
		K.part(m,"Compass ray",c*cf(0,0.26,-2.4),v(0.28,0.12,3.2),K.salt,true)
	end
	K.disc(m,cf(0,0.35,0),6,0.64,K.dusk)
	K.disc(m,cf(0,0.72,0),5,0.12,K.gold,true)
	for _,s in {-1,1} do
		local alcove=cf(s*34,0,-17)*rot(0,-s*pi/2,0)
		K.arch(m,alcove,11,8,4)
		K.part(m,"Niche",alcove*cf(0,4,-5),v(16,11,2),K.dusk)
		K.part(m,"Counter",alcove*cf(0,1.7,-1),v(8,3.4,3),K.stone)
		K.banner(m,alcove*cf(0,12,-3.75),6)
		K.lamp(m,alcove*cf(3,3.5,-1))
	end
	local well=K.at(-29,15)
	K.disc(m,well*cf(0,0.55,0),6,1.1,K.iron)
	for i=0,11 do
		K.part(m,"Cracked wellhead",well*rot(0,i*pi/6,0)*cf(0,1.3,5.5),v(2.72,2+i%3*0.24,1),K.sun)
	end
	K.span(m,"Broken yoke",well.Position+v(-5,2,0),well.Position+v(5,3,1),0.65,0.74,K.dusk,true)
	for _,x in {-20,23} do
		K.column(m,cf(x,0,-31),13,1.35)
		K.banner(m,cf(x,12,-29),7)
	end
end

local function quarry(root:Instance)
	local m=K.group(root,"Under the hand")
	-- Four hooked fingertips and a detached thumb frame the quarry's north-south footpath.
	for i,x in {-316,-306,-286,-276,-267} do
		local h=({12,19,23,17,9})[i]
		local knuckle=v(x,h,-148)
		local toe=v(x,1,-137)
		K.span(m,"Phalanx",v(x,-4,-164),knuckle,8,10,K.stone)
		K.span(m,"Crooked finger",knuckle,toe,8.2,9,K.sun)
		K.span(m,"Nail",toe+v(0,1,3),toe+v(0,4,1),6,1,K.salt,true)
		K.disc(m,cf(knuckle)*rot(0,0,pi/2),5,8.5,K.stone)
	end
	K.part(m,"Wrist",cf(-296,15,-157)*rot(-0.2,0,0.04),v(52,7,17),K.stone)
	K.part(m,"Cuff",cf(-296,17,-162)*rot(-0.2,0,0.04),v(54,7,3),K.gold,true)
	for _,s in {-1,1} do
		for i=0,3 do
			local c=K.at(-242-i*17,-15+s*19-i*2)
			K.column(m,c,if i%3==0 then 12 else 5,1.8)
		end
	end
	local kiln=K.at(-334,-148,pi/2)
	K.arch(m,kiln*cf(0,0,-3),10,7,4)
	K.part(m,"Kiln throat",kiln*cf(0,4,-8),v(15,12,4),K.iron)
	for i=-2,2 do
		K.part(m,"Kiln grate",kiln*cf(i*1.6,3,-5.9),v(0.35,5,0.3),K.fire,true)
	end
	K.lamp(m,kiln*cf(0,0.4,-4),false,17)
	K.tower(m,K.at(-352,-164),18,10)
	K.part(m,"Fallen architrave",K.at(-192,-116)*cf(0,2,0)*rot(0.14,0.41,0),v(4,4,14),K.stone)
	K.banner(m,K.at(-196,-124)*cf(0,6,0),5)
end

local function bones(root:Instance)
	local m=K.group(root,"The leviathan road")
	for j=1,12 do
		local p=K.at(-229-2.7*j,102-1.5*j)
		K.part(m,"Snapped mooring",p*cf(0,1.2,0)*rot(j%2,0,-.45),v(2.9,.8,1.3),K.iron,true)
	end
	local wreck=K.at(-239,113)
	K.part(m,"Overturned cart",wreck*cf(0,2,0)*rot(0,.4,1),v(8,2,5),K.dusk,true)
	K.disc(m,wreck*cf(3,2,2)*rot(0,0,1),2.2,.6,K.gold,true)
	for i=1,8 do
		local x=-367+11*i
		local h=19+8*math.sin(i*pi/9)
		for _,s in {-1,1} do
			local a=K.at(x,216+17*s).Position
			local b=v(x,h*0.55,216+19*s)
			local c=v(x-2,h*0.86,216+12*s)
			local d=v(x-4,h,216+s*(if i==3 and s>0 then 10 else 3))
			K.span(m,"Rib",a-v(0,3,0),b,3.6,4,K.salt)
			K.span(m,"Elbow",b,c,3,3,K.salt,true)
			K.span(m,"Tip",c,d,2.4,2,K.salt,true)
		end
		if i>2 and i<7 then
			K.part(m,"Vertebra",cf(x-4,h,216)*rot(0,0,0.13),v(9.9,4.3,7.4),K.salt,true)
		end
	end
	for i=1,6 do
		local c=K.at(-280-10*i,265+math.sin(i)*6)
		K.part(m,"Fossil fang",c*cf(0,3,0)*rot(-0.29,i,0.3),v(3,9+i%3,3),K.salt)
	end
	for _,s in {-1,1} do
		K.lamp(m,cf(-302,0.5,215+s*5),true,14)
		K.span(m,"Votive tusk",v(-244+s*7,-1,273),v(-244+s*4,9,273),2.5,2.5,K.salt)
	end
end

local function glass(root:Instance)
	local m=K.group(root,"The fractured meridian")
	for i=1,14 do
		local x=if i%2==1 then 118 else 209
		-- Split the ridge at the landing so the cleaver and the player fit on the shelf.
		local z=if i==8 then 315 else 235+i*11
		local height=14+(i*17)%23
		local t=K.at(x,z)
		local slant=if i==8 then 0 else math.sin(i*3.4)*0.2
		local core=t*rot(0,i,slant)
		K.part(m,"Prism",core*cf(0,height/2-2,0),v(5,height+4,5),K.teal,false,Enum.Material.Marble)
		K.part(m,"Facet",core*cf(2.5,height/2,0),v(0.32,height,0.65),K.light,true)
		K.part(m,"Crystal crown",core*cf(0,height,0)*rot(0,0,pi/4),v(3.54,3.54,5),K.light,true)
		K.part(m,"Shard",t*rot(-0.3,i+0.8,0.5)*cf(0,4,0),v(2.8,13,3),K.teal,true,Enum.Material.Glass)
	end
	for i=1,3 do
		local s=cf(151+12*i,3*i,324)
		K.part(m,"Sky step",s,v(8,1,8),K.teal)
		K.part(m,"Glass lip",s*cf(0,0.5,0),v(7.6,0.08,0.44),K.light,true)
	end
	K.part(m,"Sun ledge",cf(209,10,324),v(9,2,9),K.iron)
	-- Twin access slopes take the player across the basin, with a clear road below.
	K.stair(m,v(80,0,257),v(113,12,257),9)
	K.part(m,"Crystal viaduct",cf(133,11,257),v(40,2,9),K.dusk)
	K.stair(m,v(153,12,257),v(184,0,257),9)
	for _,x in {113,153} do K.column(m,cf(x,0,257),9.6,1.8) end
	local o=K.at(166,350)
	for i=0,7 do
		local t=o*rot(0,i*pi/4,0)*cf(0,0,13)
		K.column(m,t,12,1.1)
		K.span(m,"Armillary",t.Position+v(0,12,0),o.Position+v(0,21,0),0.8,0.8,K.gold,true)
		K.part(m,"Eaves",t*cf(0,12,0),v(11,1.3,2),K.gold,true)
	end
	local dome=K.part(m,"Celestial vault",o*cf(0,12.7,0),v(26,15,26),K.teal,true,Enum.Material.Glass)
	dome.Shape=Enum.PartType.Ball
	dome.Transparency=0.22
	K.lamp(m,o*cf(0,21,0),true)
	for i=0,9 do
		local t=K.at(136,405)*rot(0,i*pi/5,0)*cf(0,0,9)
		K.part(m,"Sunwell rim",t*cf(0,0.42,0),v(5.65,0.85,1.6),K.sun)
		K.part(m,"Luminous script",t*cf(0,0.9,0),v(4.2,0.1,0.42),K.light,true)
	end
end

local function court(root:Instance)
	local m=K.group(root,"Audience of dust")
	for _,s in {-1,1} do
		local x=22*s
		K.tower(m,cf(x,0,-137),24,11)
		K.banner(m,cf(x,19,-131),11)
		for i=0,3 do K.lamp(m,cf(s*10,0.7,-92-12*i)) end
		K.stair(m,v(s*31,0,-201),v(s*31,9,-231),9)
		K.part(m,"Balcony",cf(s*31,8,-242),v(15,2,22),K.dusk)
		K.stair(m,v(s*31,0,-283),v(s*31,9,-253),9)
		K.column(m,cf(s*7,0,-216),17,2)
		K.part(m,"Armrest",cf(4*s,3,-212),v(2,6,8),K.dusk)
	end
	K.disc(m,cf(0,0.18,-124),16,0.38,K.dusk)
	K.disc(m,cf(0,0.39,-124),14,0.12,K.gold,true)
	K.disc(m,cf(0,0.5,-124),13,0.12,K.stone,true)
	K.part(m,"Vacant seat",cf(0,2,-212),v(7,4,7),K.stone)
	K.part(m,"Broken throne",cf(0,7,-215)*rot(0,0,-0.08),v(9,15,2),K.dusk)
	K.disc(m,cf(0,11,-213.7)*rot(pi/2,0,0),3,0.4,K.gold,true)
	for i=0,5 do
		local c=K.at(-68-13*i,-310-13*i,0.45)
		K.part(m,"Funerary stele",c*cf(0,3,0),v(4,8,2),K.stone)
		K.part(m,"Blank cartouche",c*cf(0,4,1.1),v(2,4,0.35),K.iron,true)
	end
	for _,x in {172,198} do K.column(m,K.at(x,-370),16,2) end
	K.arch(m,K.at(0,-449),24,15,6)
end

return function(root:Instance)
	for i,p in Districts.Camps do camp(root,i,p) end
	threshold(root)
	quarry(root)
	bones(root)
	glass(root)
	court(root)
end
