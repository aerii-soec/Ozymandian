local R15=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Assets.R15Actor)
local v,C,R=Vector3.new,CFrame.new,CFrame.Angles
local pi,sin=math.pi,math.sin
local A={}
local function ease(t)
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end

-- The same funeral mask appears on the emperor and the toppled monument.
function A.mask(s,base,k,stone,actor)
	local metal=if stone then Enum.Material.Sandstone else s.metal
	local gold=if stone then s.sand else s.gold
	local dark=if stone then s.rock else s.bronze
	local function lay(name,pos,size,color,angle,ball)
		local rel=C(pos*k)*(angle or CFrame.identity)
		local b=s:part(name,base*rel,size*k,color,metal,if ball then Enum.PartType.Ball else nil)
		if actor then
			-- The sculpt faces +Z. The R15 head faces -Z.
			local mount=C(0,0,-.24)*R(0,pi,0)*rel
			b.Anchored=false
			b.Massless=true
			b.CFrame=actor.head.CFrame*mount
			b.Parent=actor.model
			local weld=Instance.new("Weld")
			weld.C0=mount
			weld.Part0,weld.Part1=actor.head,b
			weld.Parent=b
		end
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
end

function A.king(s,base)
	local king=R15.new("Ozymandias",s.base*base*R(0,pi,0),1.5,s.ink,s.ink,s.bronze)
	A.mask(s,base,1.09,false,king)
	local torso=king.torso
	king:wear(king.pelvis,"Belt",C(0,-.02,0),v(1.92,.31,1.18),s.gold,s.metal)
	king:wear(king.pelvis,"Seal",C(0,-.02,-.65)*R(0,0,pi/4),v(.39,.39,.12),s.ink,s.metal)
	for side=-1,1,2 do
		local arm,shin=king.arms[side],king.shins[side]
		for j=0,4 do
			king:wear(torso,"Pectoral",C(.47*side,.47-.17*j,-.55)*R(0,0,.54*side),
				v(1.12,.105,.14),if j%2==0 then s.gold else s.bronze,s.metal)
		end
		king:wear(arm,"Mantle",C(0,.26,0),v(1.05,.52,1.2),s.red,s.cloth)
		king:wear(arm,"Sun clasp",C(0,.23,-.63)*R(0,0,pi/4),v(.36,.36,.1),s.gold,s.metal)
		for j=0,2 do
			king:wear(king.forearms[side],"Lamellar",C(0,.25-j*.25,0),v(.88,.22,.92),if j%2==0 then s.bronze else s.gold,s.metal)
		end
		king:wear(king.hands[side],"Gauntlet",C(),v(.81,.38,.82),s.bronze,s.metal)
		king:wear(shin,"Greave",C(),v(.9,.77,.92),s.bronze,s.metal)
		king:wear(shin,"Gold trim",C(0,.27,0),v(.93,.11,.96),s.gold,s.metal)
	end
	-- Attach every strip to the torso and vary the fold down its length.
	local cape={}
	for j=-4,4 do
		cape[j]={}
		for k=1,5 do
			local tone=if math.abs(j)==4 then s.bronze elseif j%2==0 then s.red else Color3.fromRGB(78,12,19)
			local p=king:wear(torso,"Wine silk",C(j*.32,.42-k*.66,.82),v(.48,.88,.1),tone,s.cloth)
			cape[j][k]=p:FindFirstChildOfClass("Weld")
		end
	end
	king.model.Parent=s.folder
	return function(time,ritual)
		local rise=if ritual then ease((time-2)/5) else 0
		local lead=if ritual then ease((time-1.45)/4.3) else 0
		local settle=if ritual then ease((time-6.1)/1.7) else 0
		local breath=sin(time*1.46)
		local turn=.27-.53*ease((time-1)/4)
		king:rotate(king.waist,.024*breath+.09*lead,.27*turn-.15*lead,-.061*rise)
		king:look(-.115+.26*lead-.029*breath,.73*turn,.035)
		king:arm(1,.04+2.1*rise-.09*settle,.052+.32*rise,.21+.68*lead-.53*rise,-.12+.26*settle)
		king:arm(-1,.05+.25*lead+.02*breath,.06+.2*rise,.15+.24*rise,-.1)
		for j,ribbon in cape do
			local top=C(j*.47,.82,.97)
			for k,weld in ribbon do
				local fold=.07*k+.09*sin(time*2.15-k*.82+j*.5)
				local frame=top*R(-fold,.06*sin(k+j),j*.027+.08*sin(time*1.8-k*.53))
				weld.C0=frame*C(0,-.585,0)
				top=C((frame*C(0,-1.17,0)).Position)
			end
		end
	end
end

function A.figure(s,at,k,robe,kneel)
	local a=R15.new(if kneel then "Witness" else "Citizen",s.base*at,k,robe,robe:Lerp(s.ink,.4))
	a:wear(a.head,"Headwrap",C(0,.42,.05),v(1.43,.59,1.36),s.rock,s.cloth)
	a:wear(a.pelvis,"Sash",C(0,.07,0),v(1.88,.24,1.05),s.bronze,s.cloth)
	a:pose(0,kneel)
	a.model.Parent=s.folder
	return function(bow,reach)
		a:pose(bow,kneel)
		a:look(-bow*.4,0,0)
		for side=-1,1,2 do
			a:arm(side,.11+reach*1.82,.14+.25*reach,.36+.41*reach,-.09-.13*reach)
		end
	end
end

function A.pilgrim(s,x,z,k,tone,speed,phase)
	local a=R15.new("Pilgrim",s.base*C(x,.12,z),k,tone,s.ink)
	a.model.Parent=s.folder
	return function(t)
		a.root.CFrame=s.base*C(x,.12+3*k,z-speed*t)
		a:walk(speed*t/k,phase/(2*pi))
	end
end

function A.guard(s,at)
	local a=R15.new("Last Sentry",s.base*at,1.18,s.ink,s.rock)
	a:features()
	a:uniform(s.gold)
	a:wear(a.head,"Helmet",C(0,.41,0),v(1.51,.63,1.46),s.bronze,s.metal)
	a:wear(a.head,"Helmet band",C(0,.19,0),v(1.54,.14,1.5),s.gold,s.metal)
	for side=-1,1,2 do
		a:wear(a.arms[side],"Shoulder",C(0,.24,0),v(1.06,.52,1.19),s.bronze,s.metal)
	end
	local hand,grip=a:grip(1)
	a:wear(hand,"Pike",grip*C(0,1.37,0),v(.14,7.37,.14),s.bronze,s.metal)
	a:wear(hand,"Spear",grip*C(0,5.09,0)*R(0,0,pi/4),v(.55,.55,.15),s.gold,s.metal)
	local banner={}
	for j=1,9 do
		local p=a:wear(hand,"Last colours",grip,v(.45,1.53-.1*j,.06),s.red,s.cloth)
		banner[j]=p:FindFirstChildOfClass("Weld")
	end
	a.model.Parent=s.folder
	return function(t)
		a:look(-.13+.022*sin(t*1.6),.09*sin(t*.64),0)
		a:arm(-1,.06+.04*sin(t*1.6),.09)
		for j,weld in banner do
			local wave=t*3-j*.59
			weld.C0=C(grip.Position*a.scale)*grip.Rotation*C(-j*.43,4.47-j*.07+.15*sin(wave),.37*sin(wave))*R(0,-.44*math.cos(wave),0)
		end
	end
end
return A
