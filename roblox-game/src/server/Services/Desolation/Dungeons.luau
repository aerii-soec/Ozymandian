--!strict
local K=require(script.Parent.Masonry)
local v,cf,rot=Vector3.new,CFrame.new,CFrame.Angles
local function fortress(root:Instance)
	local m=K.group(root,"Gates fortress")
	-- Evacuation route through the barracks beneath the upper crossing.
	for _,side in {-1,1} do
		local x=218+side*13
		for _,z in {36,47,56} do
			K.part(m,"Vacant cot",cf(x,0.6,z),v(5,1,2.4),K.dusk,true)
			K.part(m,"Folded shroud",cf(x+side*1.5,1.3,z),v(1.7,.4,2),K.salt,true)
		end
		K.banner(m,cf(x,13,31),6)
		K.lamp(m,cf(x,1,51),false,12)
	end
	K.part(m,"Discarded standard",cf(229,1,102)*rot(0,0,1.3),v(.5,9,.5),K.gold,true)
	for _,s in {-1,1} do
		local x=218+s*36
		for _,z in {34,91} do
			local bay=cf(x,0,z)
			K.part(m,"Curtain wall",bay*cf(0,8,0),v(5,18,41),K.stone)
			K.part(m,"Coping",bay*cf(0,16,0),v(6,1,41),K.sun,true)
			for j=-2,2 do K.part(m,"Merlon",bay*cf(0,18,8*j),v(5,3,4),K.dusk) end
			for _,j in {-10,10} do
				K.part(m,"Buttress",bay*cf(3*s,6,j)*rot(0,0,s*0.12),v(3,16,5),K.dusk)
			end
		end
		K.arch(m,cf(x,0,62)*rot(0,math.pi/2,0),15,11,5)
		for _,z in {14,110} do
			local c=cf(x,0,z)*rot(0,if z==14 then math.pi else 0,0)
			K.tower(m,c,28,13)
			K.banner(m,c*cf(0,23,6.9),13)
		end
		for _,z in {14,78} do
			local c=cf(218+s*22,0,z)
			K.part(m,"Ward",c*cf(0,6,0),v(21,14,5),K.stone)
			K.part(m,"String course",c*cf(0,12.6,0),v(22,1,6),K.sun,true)
			K.banner(m,c*rot(0,math.pi,0)*cf(0,11,2.7),7)
		end
		K.stair(m,v(218+28*s,0,63),v(218+28*s,16,28),8)
		K.part(m,"Low rail",cf(218+s*21,17.1,60),v(5,2.2,1.6),K.sun)
		for _,z in {30,58} do
			K.column(m,cf(218+s*19,0,z),13.5,1.7)
		end
		K.lamp(m,cf(218+s*12,1,76),false,19)
	end
	for _,z in {14,78} do K.arch(m,cf(218,0,z),18,10,6) end
	K.part(m,"Barracks roof",cf(218,15,45),v(46,2,33),K.stone)
	K.part(m,"Upper crossing",cf(219,15,25),v(57,2,7),K.dusk)
	K.part(m,"West landing",cf(188.25,15,25),v(4.5,2,7),K.dusk)
	K.part(m,"East landing",cf(248.75,15,25),v(2.5,2,7),K.dusk)
	K.part(m,"Parapet",cf(218,17,21.7),v(64,2,0.9),K.sun)
	for i=-3,3 do
		K.part(m,"Inlay",cf(218+7*i,16.04,25),v(0.23,0.08,6),K.gold,true)
	end
	for _,x in {200,236} do
		K.lamp(m,cf(x,16.1,33))
		K.part(m,"Collapsed rack",cf(x,1.3,43),v(3,3,9),K.dusk)
		for i=-1,1 do K.part(m,"Shield",cf(x+1.5,1.7,43+2.8*i)*rot(0,0,0.18),v(0.4,3,2.2),K.gold,true) end
	end
	-- The broken south wall leaves an unobstructed view of the fog from the lower yard.
	for _,x in {200,236} do
		K.column(m,cf(x,0,110),9,2.2)
		K.lamp(m,cf(x,10,110))
	end
end

local function vault(root:Instance)
	local m=K.group(root,"Archive of salt")
	K.part(m,"Archive pavement",cf(-92,-11.5,330),v(66,1,110),K.dusk)
	K.part(m,"Sun roof",cf(-92,2,330),v(86,5,99),K.stone)
	for _,s in {-1,1} do
		local z=330+s*55
		local gate=cf(-92,-11,z)*rot(0,if s==1 then 0 else math.pi,0)
		K.arch(m,gate,22,10,4)
		for _,side in {-1,1} do
			K.part(m,"Facade",gate*cf(side*24,7,-3),v(21,16,6),K.stone)
			K.part(m,"Crown",gate*cf(side*24,15,-3),v(21,1,7),K.sun,true)
			K.banner(m,gate*cf(side*16,13,0.25),8,K.teal)
			K.lamp(m,gate*cf(side*9,1,1),false,25)
		end
		local x=-92+33*s
		K.part(m,"Gallery",cf(x,-5,330),v(2,13,105),K.dusk)
		for i=0,4 do
			local wall=cf(x-s*1,-11,291+19*i)
			K.part(m,"Flute",wall*cf(0,5,0),v(0.72,11,3),K.sun,true)
			K.part(m,"Tally",wall*cf(-s*0.42,5,0),v(0.1,4,0.3),K.light,true)
		end
		for _,dz in {-33,33} do
			K.column(m,cf(-92+s*33,4.5,330+dz),if s==1 then 6 else 10,1.9)
		end
	end
	-- Offset the cases from the wall for a second passage behind the stacks on both sides.
	for i=1,5 do
		local s=if i%2==0 then -1 else 1
		local x,z=-92+16*s,276+18*i
		local c=cf(x,-11,if i==2 then z+2 else z)
		K.part(m,"Reliquary",c*cf(0,5.2,0),v(15,10.4,2),K.stone)
		for _,y in {1,4,7,9.8} do
			K.part(m,"Shelf",c*cf(0,y,0),v(15.4,0.38,2.4),K.sun,true)
		end
		for j=-2,2 do
			K.part(m,"Record",c*cf(j*2.7,5.5,0),v(1.9,2.52,2.09),if j==0 then K.gold else K.dusk,true)
		end
		K.lamp(m,c*cf(-s*7,7,1.6),true,28)
		K.part(m,"Lamp bracket",c*cf(-s*7,6.64,1.4),v(2,0.32,2),K.gold,true)
	end
	for i=0,11 do
		local c=cf(-92,4.5,330)*rot(0,i*math.pi/6,0)
		K.part(m,"Meridian",c*cf(0,0.06,17),v(1.3,0.12,15),K.sun,true)
		K.part(m,"Guide",cf(-92,-10.95,285+i*8),v(0.46,0.12,5),K.gold,true)
	end
	K.disc(m,cf(-92,4.56,330),9,0.15,K.gold,true)
	K.disc(m,cf(-92,4.66,330),7.6,0.17,K.iron,true)
	K.stair(m,v(-31,0,330),v(-49,4.5,330),11)
	for _,z in {323,337} do K.lamp(m,cf(-49,4.6,z),true) end
end
return function(root:Instance)
	fortress(root)
	vault(root)
end
