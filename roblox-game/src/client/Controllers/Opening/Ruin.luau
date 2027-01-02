local Actors=require(script.Parent.Actors)
local C,R,v=CFrame.new,CFrame.Angles,Vector3.new
local sin,cos,pi=math.sin,math.cos,math.pi
local Ruin={}
function Ruin.fracture(s)
	s:sky(nil)
	s:part("Processional way",C(0,-.51,0),v(145,1,210),s.rock)
	local origin=v(0,43,-85)
	s:round("Corona",C(origin),v(35,35,1),s.fire,s.glow)
	s:round("Black sun",C(origin+v(0,0,.65)),v(34,34,.48),Color3.fromRGB(88,43,29),Enum.Material.Slate)
	local cracks,fall,crowd,stones={},{},{},{}
	for arm=1,8 do
		local a=arm*pi/4
		local p=origin+v(0,0,1)
		for j=1,6 do
			local q=origin+v(cos(a)*j*2.91,sin(a)*j*2.91,1)+v(-sin(a),cos(a),0)*sin(arm*7+j*2)*1.35
			local shard=s:span("Fault",p,q,if arm%2==0 then .37 else .2,s.fire,s.glow)
			shard.Transparency=1
			table.insert(cracks,{shard,arm*.34+j*.24})
			if j==4 then
				local branch=s:span("Fissure",p,p+v(cos(a+.47),sin(a+.47),0)*8,.16,s.fire,s.glow)
				branch.Transparency=1
				table.insert(cracks,{branch,arm*.34+1.65})
			end
			p=q
		end
	end
	for _,side in {-1,1} do
		for j=1,7 do
			local x=side*(16+sin(j*7)*3)
			local z=15-j*9
			local h=15+cos(j*3)*4
			local a=s:part("Falling pier",C(x,h/2,z),v(4,h,4),s.sand)
			local b=s:part("Lintel",C(x,h,z),v(5,2,9),s.salt)
			table.insert(fall,{a,b,x,z,h,side,2.5+j*.41})
		end
		for j=1,7 do
			table.insert(crowd,Actors.figure(s,C(side*(3+j%3*3),0,17-4*j)*R(0,side*.3,0),1,s.ink,false))
		end
	end
	for j=1,(s.lite and 30 or 68) do
		local r=s.rng
		local size=r:NextNumber(.23,2.8)
		local block=s:part("Rubble",CFrame.identity,v(1,.55,1.2)*size,if j%6==0 then s.gold else s.rock)
		table.insert(stones,{block,v(r:NextNumber(-22,22),-.5,r:NextNumber(-55,3)),r:NextNumber(2.4,5.6),r:NextNumber(7,19)})
	end
	s:arch(C(0,0,-47),8,7,s.ink)
	local grit=s:motes(v(0,1,-18),v(45,4,34),s.fire,false,48,.25,8)
	local haze=s:motes(v(0,1,-18),v(48,1,25),s.sand,true,8,9,3)
	local light=s:light(v(0,12,-6),s.fire,.5,46)
	return function(t)
		light.Brightness=.5+3*math.max(0,1-math.abs(t-4)*.44)
		haze.Enabled=t>3.6
		grit.Enabled=t>2
		for _,p in cracks do p[1].Transparency=1-math.clamp((t-p[2])*3,0,1) end
		for _,p in fall do
			local f=math.clamp((t-p[7])*.48,0,1)^2
			local pivot=s.base*C(p[3],0,p[4])*R(0,0,p[6]*f*1.49)
			p[1].CFrame=pivot*C(0,p[5]*.5,0)
			p[2].CFrame=pivot*C(0,p[5]-f*4,0)*R(f,0,f)
		end
		for j,move in crowd do
			local reach=math.clamp((t-j*.15)*.7,0,1)
			move(-.23*reach+math.clamp(t-6-.07*j,0,1)*.9,reach)
		end
		for j,p in stones do
			local u=math.max(0,t-p[3])
			local height=math.max(0,p[4]*u-2.75*u*u)
			p[1].CFrame=s.base*C(p[2]+v(sin(j)*u,height,u*1.3))*R(u,j*u*.4,0)
		end
	end
end

function Ruin.silence(s)
	s:sky(v(84,52,-172),10)
	s:part("Desert",C(0,-1.3,0),v(340,2,280),s.sand,Enum.Material.Sand)
	for j=1,29 do
		local x=s.rng:NextNumber(-65,65)
		local z=s.rng:NextNumber(-77,-7)
		s:round("Drift",C(x,-1,z)*R(.07,j,.05),v(28,5,15),if j%2==0 then s.sand else s.salt,Enum.Material.Sand)
	end
	Actors.mask(s,C(-13,8,-25)*R(.34,.37,-.42),12,true)
	for j=1,6 do
		s:pillar(C(11+j*4,0,-44+j*3)*R(0,0,.11*sin(j)),12+j%3*5,1.7)
	end
	s:arch(C(9,0,-35),6,8,s.rock)
	s:part("Last needle",C(4,15,-61)*R(0,0,.03),v(3.1,34,3.1),s.rock)
	local guard=Actors.figure(s,C(5,-.15,4)*R(0,pi-.45,0),1.3,s.ink,false)
	s:disc("Helmet",C(5,5.47,4),.95,.4,s.bronze,s.metal)
	s:disc("Helmet band",C(5,5.26,4),.94,.13,s.gold,s.metal)
	s:disc("Pike",C(3.63,4,4.38),.09,9,s.bronze,s.metal)
	s:part("Spear",C(3.63,8.44,4.38)*R(0,0,pi/4),v(.66,.66,.19),s.gold,s.metal)
	local banner={}
	for j=1,9 do
		banner[j]=s:part("Last colours",CFrame.identity,v(.52,1.8-.13*j,.07),s.red,s.cloth)
	end
	s:motes(v(0,1,-7),v(46,3,25),s.sand,true,12,5,.7)
	s:motes(v(0,3,7),v(23,7,13),s.salt,false,12,.1,.6)
	return function(t)
		guard(.08+.017*sin(t*1.6),.12)
		for j,p in banner do
			p.CFrame=s.base*C(3.64+j*.43,7-j*.07+.17*sin(t*3-j*.5),4.4+.37*sin(t*3-j*.7))*R(0,.44*cos(t*3-j*.7),0)
		end
	end
end
return Ruin
