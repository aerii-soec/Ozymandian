local v,C,R=Vector3.new,CFrame.new,CFrame.Angles
local pi,sin=math.pi,math.sin
local A={}
local function ease(t)
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end

-- The same funeral mask appears on the emperor and the toppled monument.
function A.mask(s,base,k,stone)
	local metal=if stone then Enum.Material.Sandstone else s.metal
	local gold=if stone then s.sand else s.gold
	local dark=if stone then s.rock else s.bronze
	local pieces={}
	local function lay(name,pos,size,color,angle,ball)
		local rel=C(pos*k)*(angle or CFrame.identity)
		local b=s:part(name,base*rel,size*k,color,metal,if ball then Enum.PartType.Ball else nil)
		table.insert(pieces,{b,rel})
	end
	lay("Brow",v(0,.15,0),v(1.7,2.05,1.42),gold,nil,true)
	lay("Chin",v(0,-.61,.19),v(1.21,1,.97),gold,nil,true)
	lay("Bridge",v(0,.01,.76),v(.17,.61,.21),gold,R(.18,0,0))
	lay("Nose",v(0,-.27,.84),v(.35,.16,.24),dark,nil,true)
	lay("Mouth",v(0,-.55,.73),v(.62,.08,.1),s.ink,nil,true)
	lay("Lower lip",v(0,-.64,.705),v(.55,.105,.11),gold,nil,true)
	for _,side in {-1,1} do
		lay("Hollow",v(side*.36,.18,.649),v(.58,.23,.15),s.ink,R(0,.38*side,.09*side),true)
		lay("Kohl",v(side*.44,.36,.65),v(.72,.11,.15),dark,R(0,.48*side,.12*side))
		lay("Cheek",v(side*.49,-.17,.54),v(.54,.43,.21),gold,R(.13,.56*side,-.3*side),true)
		lay("Lappet",v(side*.83,-.38,-.1),v(.31,2.05,.92),dark,R(0,0,.17*side))
		for j=1,4 do lay("Inlay",v(side*(.77+j*.055),.22-.33*j,.365),v(.32,.08,.08),gold) end
	end
	for j=0,11 do
		local a=j*pi/6
		local turn=R(0,a,0)
		lay("Diadem",turn:VectorToWorldSpace(v(0,.83,.78)),v(.48,.35,.16),gold,turn)
		if not stone then
			local h=if j%2==0 then .93 else .51
			lay("Point",turn:VectorToWorldSpace(v(0,1+h*.33,.84)),v(.22,h,.2),gold,turn*R(.22,0,pi/8))
			lay("Onyx",turn:VectorToWorldSpace(v(0,.85,.9)),v(.19,.19,.1),s.ink,turn*R(0,0,pi/4))
		end
	end
	return function(pose)
		local world=s.base*base*pose
		for _,p in pieces do p[1].CFrame=world*p[2] end
	end
end

function A.king(s,base)
	local function plate(name,offset,size,color,material)
		return s:part(name,base*offset,size,color,material or s.metal)
	end
	local mask=A.mask(s,base*C(0,6.96,0),1,false)
	plate("Vestment",C(0,3.12,0),v(3,5.7,1.65),s.ink,s.cloth)
	for j=-3,3 do
		plate("Pleat",C(j*.42,1.68,.86)*R(0,0,j*.021),v(.42,3,.17),if j==0 then s.gold else s.bronze)
	end
	for _,side in {-1,1} do
		for j=0,4 do
			plate("Pectoral",C(.72*side,5.42-.26*j,1)*R(0,0,.54*side),v(1.75,.16,.25),if j%2==0 then s.gold else s.bronze)
		end
		s:round("Mantle",base*C(side*1.49,5.72,-.25),v(2.27,1.21,2.34),s.red,s.cloth)
		s:disc("Sun clasp",base*C(side*1.48,5.58,.99)*R(pi/2,0,0),.43,.19,s.gold,s.metal)
	end
	plate("Belt",C(0,3.23,0),v(3.28,.51,2.05),s.gold)
	plate("Seal",C(0,3.23,1.12)*R(0,0,pi/4),v(.59,.59,.21),s.ink)
	local arms,cape={},{}
	for _,side in {-1,1} do
		local pieces={}
		for j=1,5 do
			pieces[j]=plate("Lamellar",CFrame.identity,v(.88,.66,1.1),if j%2==1 then s.bronze else s.gold)
		end
		pieces[6]=plate("Hand",CFrame.identity,v(.63,.76,.69),s.bronze)
		arms[side]=pieces
	end
	for j=-4,4 do
		cape[j]={}
		for k=1,5 do
			cape[j][k]=plate("Wine silk",CFrame.identity,v(.72,1.33,.16),if math.abs(j)==4 then s.bronze elseif j%2==0 then s.red else Color3.fromRGB(78,12,19),s.cloth)
		end
	end
	local root=s.base*base
	return function(time,ritual)
		local rise=if ritual then ease((time-2)/5) else 0
		mask(R(-.13+.28*rise+.055*sin(time*.8),.27-.53*ease((time-1)/4),-.035))
		for side,parts in arms do
			local lift=if side<0 then rise else rise*.28
			local joint=root*C(side*1.93,5.34,0)*R(-lift*1.96,0,side*(.11+.44*lift))
			for j,p in parts do
				if j==4 then joint*=R(-.25-.47*lift,0,0) end
				p.CFrame=joint*C(0,-.27,0)
				joint*=C(0,-.56,0)
			end
		end
		for j,ribbon in cape do
			local top=root*C(j*.48,5.76,-1.03)
			for k,p in ribbon do
				local fold=.07*k+.09*sin(time*2.15-k*.82+j*.5)
				local frame=top*R(fold,.06*sin(k+j),j*.027+.08*sin(time*1.8-k*.53))
				p.CFrame=frame*C(0,-.585,0)
				top=C((frame*C(0,-1.17,0)).Position)*root.Rotation
			end
		end
	end
end

function A.figure(s,at,k,robe,kneel)
	local height=if kneel then 2.35 else 3.65
	local torso=s:part("Robe",at*C(0,height*k/2,0),v(1.55,height,1.16)*k,robe,s.cloth)
	local hood=s:round("Hood",at*C(0,(height+.47)*k,0),v(1.27,1.5,1.23)*k,s.rock,s.cloth)
	local sleeves={}
	for _,side in {-1,1} do
		sleeves[side]=s:part("Sleeve",at,v(.47,1.83,.55)*k,robe,s.cloth)
	end
	local home=s.base*at
	return function(bow,reach)
		local body=home*R(-bow,0,0)
		torso.CFrame=body*C(0,height*k/2,0)
		hood.CFrame=body*C(0,(height+.47)*k,-.15*k)*R(-bow*.5,0,0)
		for side,p in sleeves do
			p.CFrame=body*C(.93*k*side,(height-.32)*k,0)*R(.27+reach*2.15,0,side*(.14+.25*reach))*C(0,-.77*k,0)
		end
	end
end
return A
