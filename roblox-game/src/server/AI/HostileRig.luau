--!strict
local Hostiles=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Data.Hostiles)
local Rig={}
local v=Vector3.new
local gold,bone,red,dark=Color3.fromHex("DFAC54"),Color3.fromHex("E4CDA2"),Color3.fromHex("842F25"),Color3.fromHex("372C2A")
function Rig.build(d:Hostiles.EnemyDefinition,name:string,home:CFrame):Model
	local n=d.index
	local color=Color3.fromHex(d.color)
	local glow=if n==14 then Color3.fromHex("78EDFF") else Color3.fromHex("FFBF4D")
	local model=Instance.new("Model")
	model.Name=name
	model:SetAttribute("OZ_Hostile",d.id)
	local root=Instance.new("Part")
	root.Name="HumanoidRootPart"
	root.Size=if n>=18 then v(3.8,6,3) elseif n==2 then v(2.7,2.8,2.7) else v(2.4,4.8,2)
	root.CFrame=home
	root.Transparency=1
	root.Anchored=true
	root.CanCollide,root.CanTouch=false,false
	root.Parent=model
	model.PrimaryPart=root
	local base:BasePart=root
	local pivot=Vector3.zero
	local function piece(label:string,p:Vector3,size:Vector3,tint:Color3,roll:number?,pitch:number?,shape:string?,joint:string?):BasePart
		local node=Instance.new(if shape=="wedge" then "WedgePart" else "Part") :: BasePart
		node.Name=label
		node.Size=size
		node.Color=tint
		node.Material=if tint==glow then Enum.Material.Neon elseif tint==gold then Enum.Material.Metal else Enum.Material.Sandstone
		node.Massless=true
		node.CanCollide,node.CanTouch,node.CanQuery,node.CastShadow=false,false,false,false
		if shape=="ball" then (node :: Part).Shape=Enum.PartType.Ball end
		local offset=CFrame.new(p-pivot)*CFrame.Angles(math.rad(pitch or 0),0,math.rad(roll or 0))
		node.CFrame=base.CFrame*offset
		local bond:JointInstance=if joint then Instance.new("Motor6D") else Instance.new("Weld")
		bond.Name=joint or "Fit"
		bond.Part0,bond.Part1,bond.C0=base,node,offset
		bond.Parent=base
		node.Parent=model
		return node
	end
	local beast=n==1 or n==11
	local low=beast or n==2 or n==8
	local big=n>=19
	local y=if n==2 then -1.88 elseif low then -1 elseif big then 0.75 else 0
	local wide=if n==20 then 4.3 elseif big or n==5 then 2.8 elseif n==17 then 0.8 else 1.8
	local pos=v(0,y,0)
	base=piece("Torso",pos,if low then v(if n==2 then 2.9 else 1.8,1.55,3.15) else v(wide,2.3,1.35),color,0,0,if low or n==17 then "ball" else nil,"OzRecoil")
	pivot=pos
	local head=pos+v(0,if low then 0.44 else 1.59,if low then -1.6 else -0.12)
	piece("Head",head,v(1.15,1.19,1.23),if n==16 then bone else color,0,0,if low or n==17 then "ball" else nil)
	piece("Visor",head+v(0,0,-0.625),v(0.88,0.14,0.09),glow)
	for _,s in {-1,1} do
		local side=if s==1 then "R" else "L"
		if n~=17 and n~=9 then
			local length=if low then 3+y else 2.42+y
			piece("Leg",v(s*wide*0.32,-3+length/2,if low then 0.95 else 0),v(wide*0.31,length,0.71),if n==16 then bone else color,4*s,0,nil,"Stride"..side)
		end
		if n~=17 and n~=16 then
			piece("Arm",pos+v(s*(wide/2+0.29),if low then -0.66 else -0.14,if low then -1 else 0),
				v(if n==20 then 1.4 else 0.61,if n==2 then 1.22 else 2.37,0.78),color,12*s,if low then 17 else 0,nil,"Arm"..side)
		end
		if beast then
			piece("Ear",head+v(s*0.38,0.74,0),v(0.39,1.13,0.44),dark,-s*12,14,"wedge")
			piece("Fang",head+v(s*0.32,-0.42,-0.62),v(0.19,0.61,0.22),bone,180,0,"wedge")
		elseif n==2 then
			for k=-1,1 do piece("Claw",pos+v(s*1.5,-0.26,k),v(0.34,1.44,0.47),gold,39*s,0,"wedge") end
		elseif n==16 or n==17 then
			for k=1,3 do
				piece("Wing",v(s*(1.35+k*0.56),0.5+(3-k)*0.56,0.32),v(0.68,3.3-k*0.25,0.41),if n==16 then bone else glow,-s*(23+10*k),0,"wedge","Wing"..side)
			end
		elseif n==20 or n==19 or n==5 or n==12 then
			piece("Mantle",pos+v(s*wide*0.54,1,0),v(1.4,1.2,1.9),gold,-s*12,0,"wedge")
			if n==20 then piece("Fist",v(s*2.7,-0.73,-0.36),v(1.69,1.62,1.63),color) end
		end
	end
	if n==1 or n==8 or n==11 then
		piece("Tail",pos+v(0,-0.2,2.3),v(0.42,0.45,2.7),color,0,26,"wedge")
		if n~=1 then for i=-2,2 do piece("Spine",pos+v(0,1,i*0.53),v(0.47,1.2,0.65),if n==11 then red else gold,0,-32,"wedge") end end
	elseif n==2 then
		piece("Carapace",pos+v(0,0.39,0),v(3,1.48,3.4),gold,0,0,"ball")
	elseif n==3 or n==7 or n==10 or n==13 then
		piece("Cowl",head+v(0,0.33,0),v(1.54,1.27,1.66),if n==7 then color else bone,0,-15,"wedge")
		piece("Scarf",v(0,1,0),v(2,0.48,1.65),if n==13 then red else dark,12)
		if n==7 then for i=1,5 do piece("Crust",v(-1.12,i*0.43-1,-0.46),v(0.67,0.59,0.45),bone,21,0,"ball") end end
	end
	if n==4 or n==12 or n==15 or n==18 or n==19 then
		piece("Shaft",v(1.57,0.18,-0.83),v(0.17,5.6,0.17),dark,-9)
		piece("Blade",v(2,3.26,-0.83),v(if n==12 or n==19 then 1.35 else 0.48,1.94,0.44),if n==15 then glow else gold,-18,0,"wedge")
	end
	if n==4 then piece("Crest",v(0,2.44,0),v(0.44,0.87,1.7),red)
	elseif n==5 then
		piece("Shield",v(-1,0,-1.16),v(2.4,4.65,0.43),gold)
		for i=-2,2 do piece("Notch",v(-1+i*0.28,0.7,-1.4),v(0.09,1,0.05),dark,9) end
	elseif n==6 then
		piece("Horn",v(1.3,0,-1.31),v(0.53,0.54,2.34),gold,0,22)
		piece("Bell",v(1.3,0.43,-2.35),v(1.22,1.22,0.48),gold)
	elseif n==9 then
		piece("Plinth",v(0,-1.87,0),v(2.33,2.3,1.94),color)
		piece("Tablet",v(0,-0.66,-0.8),v(0.81,4.49,0.2),gold)
	elseif n==10 then
		piece("Jar",v(0,0,-0.68),v(2.45,2.44,2.38),red,0,0,"ball")
		piece("Crack",v(0,0,-1.84),v(0.1,1.27,0.09),glow,26)
	elseif n==13 then
		for _,s in {-1,1} do piece("Bow",v(1.5,s*1.3,-0.65),v(0.16,2.84,0.22),gold,0,s*23) end
	elseif n==14 then
		for i=1,3 do piece("Prism",v(1.17+i*0.46,1.3,-1),v(0.32,1+i*0.26,0.42),glow,-24,0,"wedge") end
	elseif n==16 then piece("Beak",head+v(0,-0.18,-0.87),v(0.49,0.65,1.2),gold,0,-26,"wedge")
	elseif n==17 then piece("Comet",v(0,-1.62,0),v(0.83,2.7,0.81),glow,170,0,"wedge")
	elseif n==18 then
		piece("Mount",v(0,-0.96,0),v(2.4,1.85,4.5),color)
		piece("Mount",v(0,0.18,-2),v(1.13,2.71,1.12),gold,0,28)
		piece("Mount",v(0,1.14,-2.92),v(1.15,1.31,1.93),color)
		for _,x in {-1,1} do for _,z in {-1,1} do piece("Mount",v(x,-2,z*1.5),v(0.52,2.1,0.57),glow,0,z*14,nil,"Stride"..(if x*z>0 then "L" else "R")) end end
	end
	if table.find({6,9,12,14,15,16,17,18,19},n) then
		for i=-2,2 do
			local a=i*0.64
			piece("Halo",head+v(math.sin(a)*1.21,math.cos(a)*1.21,0.32),v(0.82,if n==9 then 0.48 else 0.13,0.21),gold,-math.deg(a))
		end
	end
	if n==8 then
		-- Scenery stays at the ambush anchor while the creature descends.
		for i=1,2 do
			local rock=Instance.new("Part")
			rock.Name="RavineShelf"
			rock.Size=if i==1 then v(2.5,13,2.5) else v(7,1.4,6)
			rock.CFrame=home*CFrame.new(0,if i==1 then 3.5 else 10,if i==1 then 4 else 2)
			rock.Anchored=true
			rock.CanCollide,rock.CanQuery,rock.CanTouch=false,false,false
			rock.Color=Color3.fromHex("98775A")
			rock.Material=Enum.Material.Sandstone
			rock.Parent=model
		end
	end
	local hum=Instance.new("Humanoid")
	hum.RequiresNeck=false
	hum.BreakJointsOnDeath=false
	hum.MaxHealth=d.health
	hum.Health=d.health
	hum.DisplayName=name
	hum.Parent=model
	return model
end
return Rig
