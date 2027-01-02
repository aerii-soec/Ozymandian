--!strict
-- Ruins on the old toll road. Small props never become cover or intercept an attack.
local K=require(script.Parent.Masonry)
local v,cf,rot=Vector3.new,CFrame.new,CFrame.Angles
local pi=math.pi
local function palm(m:Model,c:CFrame,scale:number)
	local crown=c*cf(1.8*scale,13*scale,0)
	K.span(m,"Date palm",c.Position-v(0,1,0),crown.Position,1.2*scale,1.2*scale,K.dusk,true).Material=Enum.Material.Wood
	for j=0,7 do
		local a=crown*rot(0,j*2.4,0)
		local b=a*cf(0,(1+j%3)*scale,4*scale)
		local t=a*cf(0,(j%3-2)*scale,(7+j%2)*scale)
		local leaf=if j%2==0 then Color3.fromRGB(93,108,65) else Color3.fromRGB(114,119,67)
		K.span(m,"Frond",a.Position,b.Position,1.8*scale,0.28,leaf,true).Material=Enum.Material.Grass
		K.span(m,"Blade",b.Position,t.Position,1.3*scale,0.24,leaf,true).Material=Enum.Material.Grass
	end
end

local function convoy(root:Instance)
	local m=K.group(root,"Caravan without a driver")
	local wagon=K.at(321,366,0.24)*rot(0,0,-0.23)
	K.part(m,"Axle bed",wagon*cf(0,2,0),v(7,1.2,11),K.dusk)
	for _,s in {-1,1} do
		for _,t in {-1,1} do
			local hub=wagon*cf(s*3.7,1.65,t*3.6)*rot(0,0,pi/2)
			if s==1 and t==1 then hub=K.at(328,357)*cf(0,0.36,0) end
			K.disc(m,hub,2.18,0.58,K.gold,true)
			K.disc(m,hub,1.77,0.63,K.iron,true)
			K.disc(m,hub,0.38,0.96,K.sun,true)
		end
		K.part(m,"Split rail",wagon*cf(s*3,3.6,0),v(0.5,2.6,11),K.stone,true,Enum.Material.WoodPlanks)
		K.part(m,"Silk",wagon*cf(s*1.75,5,0)*rot(0,0,-s*0.44),v(4.2,0.27,10.6),K.cloth,true)
		K.part(m,"Shaft",wagon*cf(s*2,1.55,-8)*rot(-0.2,0,0),v(0.4,0.4,10),K.dusk,true)
	end
	for _,p in {{312,364},{314,367},{309,368},{319,355}} do
		local c=K.at(p[1],p[2],p[1])
		K.part(m,"Broken cargo",c*cf(0,0.95,0),v(2.7,2,2),K.stone,true,Enum.Material.WoodPlanks)
		K.part(m,"Binding",c*cf(0,0.95,0),v(0.35,2.1,2.1),K.gold,true)
	end
	local altar=K.at(275,364)
	for j=0,5 do
		local c=altar*rot(0,pi*j/3,0)*cf(0,0,7)
		K.part(m,"Tide scale",c*cf(0,1.6,0),v(1.2,5,1.2),K.teal)
		for i=0,2 do K.part(m,"Water mark",c*cf(0,i+1,0),v(1.3,0.14,1.3),K.salt,true) end
	end
	for _,s in {-1,1} do
		local p=K.at(381+s*22,188)
		K.column(m,p,15,1.7)
		K.banner(m,p*cf(0,14,2),8,K.teal)
	end
end

local function processional(root:Instance)
	local m=K.group(root,"Toll of the dead")
	for _,x in {172,198} do
		for i=1,3 do
			local p=K.at(x,-370+i*15)
			K.column(m,p,if i==3 then 6 else 15,2)
			if i<3 then K.banner(m,p*cf(0,14,2.6),9) end
		end
	end
	local sentinel=K.at(-108,-370)
	K.part(m,"Bell beam",sentinel*cf(0,12,0),v(18,1.5,3),K.dusk)
	for _,s in {-1,1} do K.column(m,sentinel*cf(7*s,0,0),11,1.5) end
	for i=0,3 do K.disc(m,sentinel*cf(0,10-i,0),1.7+i*0.48,1.12,K.gold,true) end
	K.disc(m,sentinel*cf(0,6,0),0.57,1.6,K.iron,true)
	-- The toll road is broken. Its surviving upper walk bypasses the sentries.
	for i=0,3 do
		local z=-200-i*18
		K.arch(m,cf(142,0,z)*rot(0,pi/2,0),12,9,6)
	end
	K.part(m,"Aqueduct",cf(142,17,-227),v(9,2,74),K.sun)
	K.stair(m,v(142,0,-146),v(142,18,-190),9)
	K.stair(m,v(142,0,-308),v(142,18,-264),9)
	for _,x in {138,146} do K.part(m,"Walkway lip",cf(x,18.9,-227),v(0.7,1.8,74),K.dusk) end
end

local function trails(root:Instance)
	local m=K.group(root,"Caravan cairns")
	for _,p in {{-42,10,1},{-35,22,0.74},{37,18,1.2},{-212,-24,0.81},{-227,139,0.82},{187,243,1.2},{-428,-46,0.73},{-30,272,1}} do
		palm(m,K.at(p[1],p[2],p[2]),p[3])
	end
	for i,p in {{-76,53},{-119,-18},{-232,70},{-261,-10},{-405,141},{-190,190},{-106,235},{-79,423},{-23,423},{52,281},
		{140,395},{216,239},{112,154},{65,66},{166,49},{183,-38},{330,-80},{331,268},{-60,-232},{65,-211},{-156,-401}} do
		local c=K.at(p[1],p[2],i)
		local h=if i%3==0 then 6 else 3.6
		K.part(m,"Waystone",c*cf(0,h/2-0.5,0),v(2.4,h+1,2.4),K.dusk)
		K.part(m,"Band",c*cf(0,h-0.8,0),v(2.5,0.48,2.5),K.sun,true)
		K.lamp(m,c*cf(0,h,0),p[2]>180)
	end
	local ash=K.at(-202,-120)
	for _,s in {-1,1} do
		K.part(m,"Firepit",ash*cf(4*s,0.3,0),v(2,0.6,4),K.iron,true)
		K.part(m,"Charred post",ash*cf(4*s,2.5,3)*rot(0,0,s*0.2),v(0.62,7,0.62),K.iron,true)
	end
	K.part(m,"Torn awning",ash*cf(0,3,5)*rot(0.8,0,0.12),v(11,0.2,7),K.cloth,true)
	-- Wind-worn scree on the upper slopes only. A fixed seed keeps cover identical on reload.
	local rand=Random.new(186)
	for _=1,260 do
		local x,z=rand:NextInteger(-470,470),rand:NextInteger(-470,470)
		local a=K.at(x,z,rand:NextNumber(0,pi))
		if a.Position.Y<9 then continue end
		for j=1,3 do
			local w=rand:NextNumber(1.5,4)
			K.part(m,"Scree",a*cf(j*1.8-3,0,j-2)*rot(-0.26,j,0.34),v(w,0.84*w,1.2*w),
				if j==1 then K.dusk else K.stone,true)
		end
	end
end

return function(root:Instance)
	convoy(root)
	processional(root)
	trails(root)
end
