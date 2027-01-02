--!strict
local K=require(script.Parent.Masonry)
local v,cf,rot=Vector3.new,CFrame.new,CFrame.Angles
local function escarpment(parent:Instance,origin:CFrame,seed:number)
	local random=Random.new(seed)
	for _,side in {-1,1} do
		local m=K.group(parent,"Rift wall")
		for j=1,17 do
			local h=random:NextNumber(34,62)
			local t=origin*cf(side*(13+j*29),0,random:NextNumber(0,7))*rot(0,random:NextNumber(-0.22,0.22),0)
			K.part(m,"Scarp",t*cf(0,h/2-3,0),v(37,h+6,28),K.dusk)
			K.part(m,"Cap rock",t*cf(0,h-2,0),v(38,5,30),K.stone,true)
			K.part(m,"Talus",t*cf(1,9,14)*rot(-0.18,0.21*side,0.12),v(24,h*0.66,18),K.stone)
		end
		K.tower(m,origin*cf(side*23,0,9),39,13)
		K.banner(m,origin*cf(side*23,32,15.65),14)
	end
	local m=K.group(parent,"Seal of exile")
	for i=-3,3 do
		K.part(m,"Grille",origin*cf(i*4,18,2.6),v(0.72,38,1.25),K.iron,true)
	end
	for _,y in {5,30,34} do K.part(m,"Lock brace",origin*cf(0,y,3),v(33,1.2,1.6),K.gold,true) end
	K.part(m,"Seal",origin*cf(0,20,4)*rot(0,0,math.pi/4),v(10,10,2),K.dusk,true)
	K.part(m,"Burning keyhole",origin*cf(0,20,5.1)*rot(0,0,math.pi/4),v(5,5,0.4),K.fire,true)
end

return function(root:Instance)
	for i=0,3 do
		local face=rot(0,i*math.pi/2,0)*cf(0,0,-512)
		escarpment(root,face,i+135)
		-- Physical stop behind the rock and gate lintels, including the four corners.
		K.part(root,"Boundary",face*cf(0,65,0.5),v(1026,170,2),K.iron).Transparency=1
	end
	local court=K.group(root,"Road of the petitioners")
	K.arch(court,cf(0,0,-166),22,14,6)
	for _,s in {-1,1} do
		for i=0,5 do
			local p=cf(s*37,0,-95-i*18)
			local h=if i==2 and s<0 then 7 else 23
			K.column(court,p,h,2.6)
			if i==0 or i==4 then K.banner(court,p*rot(0,-s*math.pi/2,0)*cf(0,h-1,3.4),10) end
			if i==0 or i==4 then K.part(court,"Frieze",p*cf(0,h+1.5,-9),v(6.7,2,23),K.sun) end
		end
	end
	local lock=K.group(root,"The dry lock")
	for _,s in {-1,1} do
		K.tower(lock,cf(-474,0,s*34)*rot(0,math.pi/2,0),35,17)
		K.part(lock,"Quay",cf(-467,-3,s*15.5),v(88,6.5,3),K.stone)
		K.part(lock,"Towing rail",cf(-478,0.4,s*15.5),v(60,0.4,1),K.gold,true)
	end
	K.arch(lock,cf(-476,-6,0)*rot(0,math.pi/2,0),27,20,7)
	for i=-5,5 do K.part(lock,"Locked teeth",cf(-476,5,i*2.4),v(2,24,1.1),K.iron) end
	for _,y in {-3,6,15} do K.part(lock,"Crossbolt",cf(-475,y,0),v(2.5,1,27),K.gold) end
	-- A towpath crosses the trench before the lock.
	K.part(lock,"Gangway",cf(-447,0,0),v(10,0.68,35),K.dusk)
	for _,x in {-452,-442} do K.part(lock,"Bronze edge",cf(x,0.34,0),v(0.3,0.24,35),K.gold,true) end
end
