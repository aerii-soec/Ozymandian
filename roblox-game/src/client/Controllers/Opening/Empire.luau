local Actors=require(script.Parent.Actors)
local v,C,R=Vector3.new,CFrame.new,CFrame.Angles
local sin,pi=math.sin,math.pi
local Empire={}
function Empire.bell(s)
	s:part("Floor",C(0,-.5,0),v(75,1,70),s.ink)
	s:part("Wall",C(0,10,-8),v(66,36,1),s.ink)
	for j=-4,4 do
		local panel=s:part("Kings list",C(j*3,9,-7.32),v(2.71,17,.42),s.rock)
		s:glyphs(panel,s.gold,17,.32)
	end
	for _,x in {-9,10} do s:pillar(C(x,0,-4),24,1.75) end
	local pivot=C(-1.6,14,0)
	local shell={}
	for _,spec in {{.48,.9},{.83,.75},{1.12,.3},{1.18,.4},{1.23,.65},{1.31,.91},{1.43,.45},{1.59,.38},{1.88,.29},{2.19,.19},{2.15,.15}} do
		local r,h=spec[1],spec[2]
		local y=if #shell==0 then 0 else shell[#shell].bottom
		local rel=C(0,y-h*.5,0)
		local b=s:disc("Cast bronze",pivot*rel,r,h,if h<.4 then s.gold else s.bronze,s.metal)
		table.insert(shell,{part=b,rel=rel*R(0,0,pi/2),bottom=y-h})
	end
	local bead=s:round("Clapper",pivot,v(.63,.84,.63),s.bronze,s.metal)
	for _,sign in {-1,1} do
		for j=0,10 do
			local frame=pivot*C(.38*j*sign,.86*j,0)*R(0,pi/2*(j%2),-sign*.4)
			for _,d in {-1,1} do
				s:part("Link",frame*C(.22*d,0,0),v(.14,1,.14),s.bronze,s.metal)
				s:part("Link",frame*C(0,.49*d,0),v(.55,.16,.16),s.gold,s.metal)
			end
		end
	end
	for i=0,4 do
		s:ribbon(v(8+i*.3,23,-3),v(-4+i,0,-3),s.fire,.17,2+i*.35,.84)
	end
	s:motes(v(0,10,1),v(17,13,7),s.fire,false,37,.16,.62)
	s:light(v(5,13,-3),s.fire,4,18)
	local glint=s:light(v(-4,8,4),s.fire,2,13)
	return function(t)
		local arc=.18*math.exp(-t*.35)*sin(t*2.9)
		local bell=s.base*pivot*R(0,0,arc)
		for _,p in shell do p.part.CFrame=bell*p.rel end
		bead.CFrame=bell*R(0,0,.24*sin(t*2.9-.78))*C(0,-5.5,0)
		glint.Brightness=1.8+.6*sin(t*2.9)
	end
end

local function dome(s,x,y,z,r)
	s:disc("Drum",C(x,y,z),r,r*.64,s.sand)
	s:round("Copper dome",C(x,y+r*.27,z),v(r*2,r*1.78,r*2),s.gold,s.metal)
	s:disc("Eave",C(x,y+r*.35,z),r*1.13,r*.08,s.bronze,s.metal)
	s:disc("Needle",C(x,y+r*1.32,z),r*.043,r*.61,s.gold,s.metal)
end

local function skyline(s)
	local rng=s.rng
	s:part("City ground",C(0,-1,-31),v(390,2,285),s.sand)
	for j=1,(s.lite and 66 or 116) do
		local x=rng:NextNumber(11,130)*(j%2==0 and 1 or -1)
		local z=rng:NextNumber(-138,22)
		local h=rng:NextNumber(4,18)+math.max(-z-56,0)*.11
		local w=rng:NextNumber(6,13)
		local tone=if j%3==0 then s.sand else s.rock
		s:part("Ward",C(x,h*.5,z),v(w,h,w),tone)
		s:part("Terrace",C(x,h,z),v(w+.73,.66,w+.73),s.salt)
		if j%7==0 then dome(s,x,h+1,z,w*.3)
		elseif j%3==0 then
			for k=-1,1 do s:part("Window",C(x+k*w*.28,h-2,z+w/2),v(1,2,.18),s.ink) end
		end
	end
	for _,side in {-1,1} do
		for j=1,4 do
			local x=side*(14+j^2*3)
			local h=36+j%3*8
			s:part("Obelisk",C(x,h/2,-77+j*9),v(2.3,h,2.3),s.rock)
			s:disc("Point",C(x,h+1,-77+j*9),.43,4,s.gold,s.metal)
		end
	end
	for j=0,3 do s:part("Citadel",C(0,4+j*7,-78),v(72-13*j,8,41-6*j),s.sand) end
	dome(s,0,32,-78,13)
	for _,x in {-22,-13,13,22} do dome(s,x,23,-70,4) end
	for j=-4,4 do s:pillar(C(j*3.6,14,-57),9,.84) end
end

function Empire.capital(s)
	s:sky(v(54,52,-172),13)
	skyline(s)
	for j=-5,5 do
		s:arch(C(13*j,0,-15-j*2.1)*R(0,.16,0),6.45,9,s.sand)
	end
	s:part("Aqueduct",C(0,16,-15)*R(0,.16,0),v(148,2.2,5),s.rock)
	s:part("Sun road",C(0,.05,-23),v(15,.15,110),s.salt)
	local procession={}
	-- Stagger the lanes so the R15 silhouettes do not overlap as they walk.
	for j=1,(s.lite and 16 or 36) do
		local lane=(j-1)%4
		local x=(lane-1.5)*3.38+s.rng:NextNumber(-.27,.27)
		local z=18-math.floor((j-1)/4)*7.4-lane*1.21+s.rng:NextNumber(-.65,.65)
		local tone=if j%4==0 then s.red elseif j%3==1 then s.sand else s.rock
		procession[j]=Actors.pilgrim(s,x,z,.51,tone,.72+lane*.055,j*2.3)
	end
	s:motes(v(-13,14,0),v(100,6,72),s.salt,true,9,10,1)
	return function(t)
		for _,walk in procession do walk(t) end
	end
end

function Empire.balcony(s)
	s:sky(v(-72,70,-168),16)
	local king=Actors.king(s,C(0,0,0)*R(0,.34,0))
	s:part("Balcony",C(0,-1.1,0),v(27,2.2,10),s.rock)
	s:part("Parapet",C(0,1,3),v(24,2,.9),s.rock)
	s:part("Cornice",C(0,2,3),v(24,.25,1.35),s.gold,s.metal)
	local flags={}
	for _,side in {-1,1} do
		s:pillar(C(12*side,-15,-16),31,1.44)
		s:part("Flagstaff",C(side*6,6,-3),v(.13,12,.13),s.gold,s.metal)
		for j=1,6 do
			local cloth=s:part("Imperial silk",CFrame.identity,v(2.8,1.2,.07),if j==5 then s.gold else s.red,s.cloth)
			table.insert(flags,{cloth,side,j})
		end
	end
	s:light(v(4,7,4),s.fire,2,11)
	s:motes(v(0,4,-7),v(30,12,8),s.fire,false,9,.13,.93)
	return function(t)
		king(t,false)
		for _,p in flags do
			local j=p[3]
			p[1].CFrame=s.base*C(p[2]*6+j*.13,12-j,.13*j*sin(t*2-j*.6)-3)*R(.31*sin(t*2-j*.55),0,.1)
		end
	end
end

function Empire.oath(s)
	s:sky(nil)
	s:part("Ritual floor",C(0,-.6,-10),v(160,1,170),s.rock)
	for j=0,4 do s:disc("Dais",C(0,.22*j,-13),12-j*.9,.32,if j%2==0 then s.bronze else s.ink) end
	local king=Actors.king(s,C(0,0,4)*R(0,pi,0))
	local prayers,streams,writing={},{},{}
	for j=1,5 do
		local x,z=({-24,-14,0,14,24})[j],({-6,-24,-37,-24,-6})[j]
		local a=C(x,0,z)*R(0,-x*.021,0)
		local mon=s:part("Covenant",a*C(0,17,0),v(6,35,6),s.ink,Enum.Material.Slate)
		table.insert(writing,s:glyphs(mon,s.fire,13))
		s:disc("Socket",a,5,2,s.bronze)
		table.insert(streams,s:ribbon(v(x,23,z+3),v(0,2,-13),s.fire,.08,.19,.14,12))
	end
	for _,side in {-1,1} do
		for j=1,(s.lite and 9 or 18) do
			local x=side*(5+(j%4)*3.2)
			local z=13-math.ceil(j/4)*4.6
			table.insert(prayers,Actors.figure(s,C(x,0,z)*R(0,side*.5,0),.86,if j%3==1 then s.salt else s.sand,true))
			if j%3==1 then table.insert(streams,s:ribbon(v(x,2,z),v(side*14,18,-20),s.fire,.05,.11,.18,side*7)) end
		end
	end
	for j=-3,3 do
		table.insert(streams,s:ribbon(v(j*.8,1,-13),v(-j,45,-14),s.fire,.28,.08,.13,j*5))
	end
	local light=s:light(v(0,6,-11),s.fire,1,43)
	s:light(v(1,6,8),s.fire,.95,12)
	s:motes(v(0,4,-10),v(35,8,32),s.fire,false,59,.23,6)
	return function(t)
		king(t,true)
		local power=math.clamp((t-3)/7,0,1)
		light.Brightness=1+power*5
		for j,move in prayers do move(.39+.28*sin(t*.9+j*.39),power*.54) end
		for j,b in streams do
			b.Enabled=t>1+j*.21
			b.CurveSize0=sin(j+t*.72)*(4+power*9)
			b.CurveSize1=-b.CurveSize0*.74
		end
		for j,label in writing do label.TextTransparency=.89-.82*math.clamp(power*2-j*.2,0,1) end
	end
end
return Empire
