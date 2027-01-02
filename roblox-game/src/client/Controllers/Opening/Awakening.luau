local Actors=require(script.Parent.Actors)
local C,R,v=CFrame.new,CFrame.Angles,Vector3.new
local sin,pi=math.sin,math.pi
local Awakening={}
local function smooth(u)
	u=math.clamp(u,0,1)
	return u*u*(3-2*u)
end

-- Pose a private copy. Follow the character's actual welds so a mantle, hat or
-- weapon follows the same body segment. Never change the live character's joints.
local function effigy(s,wearMantle)
	local hero=game:GetService("Players").LocalPlayer.Character
	if not hero then return end
	local previous=hero.Archivable
	hero.Archivable=true
	local ok,copy=pcall(function() return hero:Clone() end)
	hero.Archivable=previous
	if not ok or not copy then return end
	local root=copy:FindFirstChild("HumanoidRootPart")
	local head=copy:FindFirstChild("Head")
	if not root or not head then copy:Destroy() return end
	local hum=copy:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.RequiresNeck=false
		hum.BreakJointsOnDeath=false
		hum.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
		hum.EvaluateStateMachine=false
	end
	copy:RemoveTag("OZ_Combatant")
	local parts,links,pivots={},{},{}
	local start=root.CFrame
	local bottom=0
	local function link(a,b)
		if not a or not b then return end
		links[a]=links[a] or {}
		links[b]=links[b] or {}
		table.insert(links[a],b)
		table.insert(links[b],a)
	end
	-- Read actual scaled pivots before removing the clone's physics. Both
	-- joint systems are in use. Accessory welds can run in either direction.
	for _,item in copy:GetDescendants() do
		if item:IsA("Motor6D") and item.Part0 and item.Part1 then
			pivots[item.Part1.Name]=start:PointToObjectSpace((item.Part0.CFrame*item.C0).Position)
		elseif item:IsA("AnimationConstraint") and item.Attachment0 and item.Attachment1 then
			pivots[item.Attachment1.Parent.Name]=start:PointToObjectSpace(item.Attachment0.WorldPosition)
		elseif item:IsA("WeldConstraint") or item:IsA("JointInstance") then
			link(item.Part0,item.Part1)
		elseif item:IsA("RigidConstraint") and item.Attachment0 and item.Attachment1 then
			link(item.Attachment0.Parent,item.Attachment1.Parent)
		end
	end
	local neck=pivots.Head or start:PointToObjectSpace(head.Position)-v(0,head.Size.Y*.42,0)
	local hip=if pivots.LeftUpperLeg then pivots.LeftUpperLeg.Y else -1
	local owners,queue={},{}
	for _,item in copy:GetChildren() do
		if item:IsA("BasePart") then
			owners[item]=item.Name
			table.insert(queue,item)
		end
	end
	local i=1
	while i<=#queue do
		local limb=queue[i]
		for _,piece in links[limb] or {} do
			if not owners[piece] then
				owners[piece]=owners[limb]
				table.insert(queue,piece)
			end
		end
		i+=1
	end
	for _,item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored=true
			item.CanTouch,item.CanQuery,item.CanCollide=false,false,false
			item.LocalTransparencyModifier=0
			local rest=start:ToObjectSpace(item.CFrame)
			table.insert(parts,{item,rest,owners[item] or "UpperTorso"})
			if item.Parent==copy and (item.Name:find("Foot") or item.Name:find("Leg")) then
				bottom=math.min(bottom,rest.Y-item.Size.Y/2)
			end
		elseif item:IsA("WeldConstraint") or item:IsA("JointInstance") then
			item:Destroy()
		elseif item:IsA("LuaSourceContainer") or item:IsA("Constraint") or item:IsA("Sound") or item:IsA("BillboardGui")
			or item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam") or item:IsA("Animator")
			or item:IsA("Highlight") or item:IsA("ForceField") then item:Destroy() end
	end
	copy.Name="Unremembered"
	copy.Parent=s.folder
	-- The red burial mantle belongs only to the vision. Its hem trails the
	-- shoulder motion, with the lower panels drifting further in the wind.
	local cloak,clasps={},{}
	local height=math.max(1.6,hip-bottom)
	local shoulder=neck.Y-.12
	local span=math.clamp((shoulder-hip+height-.21)/4,.54,1.08)
	if wearMantle then
		for side=-1,1,2 do
			clasps[side]=s:part("Gilt clasp",CFrame.identity,v(.39,.39,.16),s.gold,s.metal)
		end
		for column=-3,3 do
			local panels={}
			for k=1,4 do
				local h=if k==4 then span*(.55+.42*math.abs(sin(column*7+4))) else span
				local color=if column%2==0 then s.red else Color3.fromRGB(76,14,21)
				panels[k]={s:part("Burial mantle",CFrame.identity,v(.44,h+.08,.098),color,s.cloth),h}
			end
			cloak[column]=panels
		end
	end
	return function(pelvis,spine,look,brace,t)
		local function pivot(frame,point,rotation)
			return frame*C(point)*rotation*C(-point)
		end
		local legs=pelvis*C(0,-hip,0)
		local lower=pelvis*R(spine*.67,0,0)*C(0,-hip,0)
		local upper=pivot(lower,pivots.UpperTorso or v(0,-.28,0),R(spine*.33,0,.03*brace))
		local offsets={
			LowerTorso=lower,UpperTorso=upper,Head=pivot(upper,neck,R(look,.11*brace,0)),
		}
		for _,side in {-1,1} do
			local prefix=if side<0 then "Left" else "Right"
			local shoulder=pivots[prefix.."UpperArm"] or v(side*1.28,.66,0)
			local elbow=pivots[prefix.."LowerArm"] or shoulder-v(0,.75,0)
			local wrist=pivots[prefix.."Hand"] or elbow-v(0,.78,0)
			local load=brace*(if side<0 then .85 else 1)
			local arm=pivot(upper,shoulder,R(-load*.94,0,side*(.06+.23*load)))
			local forearm=pivot(arm,elbow,R(.085+.74*load,0,0))
			offsets[prefix.."UpperArm"]=arm
			offsets[prefix.."LowerArm"]=forearm
			offsets[prefix.."Hand"]=pivot(forearm,wrist,R(-.32*load,0,side*.09*load))
			offsets[prefix.." Arm"]=arm
			local flex=if wearMantle then 0 else (if side<0 then .56 else .36)*brace
			local thigh=pivot(legs,pivots[prefix.."UpperLeg"] or v(0,hip,0),R(flex,0,0))
			local shin=pivot(thigh,pivots[prefix.."LowerLeg"] or v(0,hip-.85,0),R(-2*flex,0,0))
			offsets[prefix.."UpperLeg"]=thigh
			offsets[prefix.."LowerLeg"]=shin
			offsets[prefix.."Foot"]=pivot(shin,pivots[prefix.."Foot"] or v(0,hip-1.72,0),R(flex,0,0))
			offsets[prefix.." Leg"]=legs
		end
		for _,p in parts do p[1].CFrame=s.base*(offsets[p[3]] or upper)*p[2] end
		if wearMantle then
			local shoulders=s.base*upper*C(0,shoulder,.64)
			for side,clasp in clasps do
				clasp.CFrame=shoulders*C(side*.92,-.13,.14)*R(0,0,pi/4)
			end
			for j,panels in cloak do
				local edge=(shoulders*C(.32*j,0,0)).Position
				for k,panel in panels do
					local wave=sin(2.65*t-k*.85+j*.44)
					local joint=C(edge)*R(-.19-.044*k*wave,0,j*.03+.035*k*wave)
					panel[1].CFrame=joint*C(0,-panel[2]/2,0)
					edge=(joint*C(0,-panel[2],0)).Position
				end
			end
		end
	end,height
end

local function coffin(s,x,z,royal)
	local a=C(x,0,z)
	s:part("Casket",a*C(0,.48,0),v(5.7,.96,9.6),s.rock)
	for _,side in {-1,1} do
		s:part("Rim",a*C(2.61*side,1.32,0),v(.5,1.08,9.6),s.sand)
		s:part("Inlaid bronze",a*C(2.62*side,1.88,0),v(.13,.07,9.6),s.gold,s.metal)
		s:part("End",a*C(0,1.32,4.55*side),v(5.6,1.16,.52),s.rock)
	end
	if not royal then
		s:round("Shroud",a*C(0,1.29,0),v(2.55,1.14,6.4),s.sand,s.cloth)
		s:round("Mask",a*C(0,1.53,2.56),v(1.25,.94,1.3),s.bronze,s.metal)
		for j=-2,2 do
			s:part("Binding",a*C(0,1.81,j*.71),v(2.1,.08,.13),s.bronze,s.metal)
		end
	end
end

function Awakening.tomb(s)
	s:part("Floor",C(0,-1,0),v(80,2,94),s.ink)
	s:part("Crypt",C(0,10,25),v(74,28,2),s.ink)
	for i=-2,2 do
		for j=0,1 do coffin(s,i*8,j*13, i==0 and j==0) end
		s:pillar(C(i*8,0,20),17,1.6)
		s:light(v(i*8,2,16),s.fire,1.8,10)
	end
	local pose=effigy(s)
	if not pose then
		s:round("Shrouded traveller • fallback",C(0,1.56,0),v(2.8,1.2,6),s.salt,s.cloth)
	end
	local tablet=s:part("Erased name",C(0,1.54,-4.86),v(3,.58,.17),s.bronze,s.metal)
	for j=-3,3 do
		s:part("Chisel marks",C(j*.26,1.54,-4.96)*R(0,0,-.68),v(.034,.61,.04),s.ink)
	end
	local strands={}
	for j=1,(s.lite and 9 or 21) do
		strands[j]=s:round("Returning name",CFrame.identity,v(.064,.064,.11),s.fire,s.glow)
	end
	local light=s:light(v(0,3,1),s.fire,.2,10)
	s:light(v(-6,7,-3),s.fire,1.5,15)
	s:motes(v(0,2,0),v(6,1,9),s.fire,false,23,.095,.48)
	return function(t)
		local lift=smooth((t-8.2)/3.7)
		local inhale=smooth((t-5.6)/1.9)
		if pose then
			pose(C(0,1.84,-.78)*R(pi/2,0,0),-lift*1.18-.05*inhale,-.24*inhale+.19*lift,.64*lift+.09*inhale)
		end
		light.Brightness=.38+2.8*inhale-1.6*lift
		for j,b in strands do
			local f=smooth((t-1-j%6*.51)/5)
			local a=j*2.4+f*2
			b.CFrame=s.base*C(math.cos(a)*(1-f)*4,2.51+sin(f*pi)*1.8,.65+sin(a)*(1-f)*5)
			b.Transparency=math.abs(2*f-1)
		end
	end
end

local function standingHero(s)
	local pose,height=effigy(s,true)
	if pose then
		return function(t,spine,look,brace)
			pose(C(0,height,0),spine,look,brace,t)
		end
	end
	-- A streamed-out character can still have a silhouette in the wide shots.
	local standIn=Actors.figure(s,CFrame.identity,1,s.red,false)
	return function(_,spine,_,brace) standIn(-spine,brace) end
end

local function colonnade(s,night)
	for _,side in {-1,1} do
		for j=0,4 do
			local at=C(side*(10+j*.6),0,3-j*11)
			s:pillar(at,if night then 26 else 19+j%2*5,1.94)
			if not night then
				local statue=at*C(-side*2,0,0)*R(0,-side*pi/2,0)
				s:part("Plinth",statue*C(0,1.6,0),v(4.5,3.2,5),s.rock)
				s:part("Processional guardian",statue*C(0,7,0),v(3.4,8,3.4),s.sand)
				s:round("Visor",statue*C(0,12,0),v(3.2,4,3.2),s.sand)
				s:disc("Crown",statue*C(0,13.1,0),1.9,.57,s.bronze)
				s:disc("Staff",statue*C(1.6,7,1.9),.16,14,s.bronze)
			end
		end
	end
end

function Awakening.name(s)
	s:part("Vault",C(0,13,-34),v(92,70,2),s.ink)
	s:part("Slate",C(0,-.5,0),v(86,1,88),s.ink,Enum.Material.Slate)
	colonnade(s,true)
	local pose=standingHero(s)
	local gate=s:part("Name stone",C(0,12,-18),v(9,25,4),s.ink,Enum.Material.Slate)
	local letters=s:glyphs(gate,s.cold,11)
	for _,x in {-7,7} do
		local m=s:part("Witness",C(x,9,-15)*R(0,0,x*.009),v(3,18,3),s.ink)
		s:glyphs(m,s.cold,16,.38)
		s:ribbon(v(x,.1,-13),v(x,24,-15),s.cold,.6,.08,.6)
	end
	for j=1,3 do s:disc("Halo",C(0,.05*j,-12),7-j,.11,s.cold,s.glow) end
	local light=s:light(v(0,5,-9),s.cold,1,25)
	s:light(v(-2,6,3),s.fire,.54,8)
	s:motes(v(0,6,-8),v(22,14,11),s.cold,false,42,.11,1.65)
	s:motes(v(0,2,-11),v(21,3,10),s.cold,true,5,5,.55)
	return function(t)
		local stand=smooth(t/2.8)
		pose(t,-.41*(1-stand),-.28+.54*smooth(t/3),.25*(1-stand))
		light.Brightness=.72+4*smooth(t/2.3)+.25*sin(t*2)
		letters.TextTransparency=.9-.84*smooth(t/2)
	end
end

function Awakening.road(s)
	s:sky(v(8,53,-163),10)
	s:part("Sun road",C(0,-.61,-30),v(125,1,141),s.sand)
	for i=-2,2 do
		for j=-1,12 do
			s:part("Paving",C(i*3.15,-.12,-j*4),v(3.1,.25,3.93),if (i+j)%3==0 then s.salt else s.sand)
		end
	end
	colonnade(s,false)
	s:arch(C(0,0,-47),7,11,s.rock)
	s:part("Portal",C(0,19,-47),v(28,3,6),s.sand)
	local pose=standingHero(s)
	s:motes(v(0,2,-10),v(21,4,20),s.salt,true,4,4,.52)
	s:light(v(3,6,1),s.fire,1.26,13)
	return function(t)
		pose(t,.02*sin(t*2),.17*(1-smooth(t/2)),0)
	end
end
return Awakening
