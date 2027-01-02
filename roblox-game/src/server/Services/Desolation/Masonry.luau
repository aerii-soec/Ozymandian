--!strict
-- Local frames let repeated bays follow the paths. Only the load-bearing shapes obstruct movement.
local Dune=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.World.DuneMath)
local K={}
local v,cf,rot=Vector3.new,CFrame.new,CFrame.Angles
local rgb=Color3.fromRGB
local mat=Enum.Material
K.sun=rgb(214,166,109)
K.stone=rgb(176,121,81)
K.salt=rgb(235,211,170)
K.dusk=rgb(109,69,57)
K.iron=rgb(64,45,45)
K.gold=rgb(207,139,55)
K.cloth=rgb(154,48,32)
K.teal=rgb(46,138,145)
K.light=rgb(125,244,224)
K.fire=rgb(255,183,77)

function K.group(parent:Instance,name:string):Model
	local model=Instance.new("Model")
	model.Name=name
	model.Parent=parent
	return model
end

function K.at(x:number,z:number,angle:number?):CFrame
	return cf(x,Dune.ground(x,z),z)*rot(0,angle or 0,0)
end

function K.part(m:Instance,name:string,c:CFrame,s:Vector3,color:Color3,decor:boolean?,material:Enum.Material?):Part
	local p=Instance.new("Part")
	p.Name=name
	p.Anchored=true
	p.CanTouch=false
	p.CanCollide=not decor
	p.CanQuery=not decor
	p.CastShadow=not decor or s.X*s.Y*s.Z>32
	p.Material=material or (if color==K.gold then mat.Metal elseif color==K.iron then mat.Slate
		elseif color==K.cloth then mat.Fabric elseif color==K.light or color==K.fire then mat.Neon else mat.Sandstone)
	p.Color=color
	p.Size=s
	p.CFrame=c
	p.Parent=m
	return p
end

function K.disc(m:Instance,c:CFrame,r:number,h:number,color:Color3,decor:boolean?):Part
	local p=K.part(m,"Drum",c*rot(0,0,math.pi/2),v(h,2*r,2*r),color,decor)
	p.Shape=Enum.PartType.Cylinder
	return p
end

function K.span(m:Instance,name:string,a:Vector3,b:Vector3,width:number,depth:number,color:Color3,decor:boolean?):Part
	local frame=CFrame.lookAt((a+b)/2,b)
	return K.part(m,name,frame,v(width,depth,(a-b).Magnitude+0.08),color,decor)
end

function K.lamp(m:Instance,c:CFrame,cool:boolean?,radius:number?)
	K.disc(m,c,1.04,0.55,K.iron,true)
	local wick=K.disc(m,c*cf(0,0.52,0),0.65,0.64,if cool then K.light else K.fire,true)
	if radius then
		local l=Instance.new("PointLight")
		l.Color=if cool then K.light else K.fire
		l.Brightness=1.6
		l.Range=radius
		l.Shadows=false
		l.Parent=wick
	end
end

function K.banner(m:Instance,c:CFrame,h:number,color:Color3?)
	K.part(m,"Bronze rod",c,v(4.8,0.26,0.34),K.gold,true)
	K.part(m,"Standard",c*cf(0,-h/2,0),v(3.9,h,0.18),color or K.cloth,true,mat.Fabric)
	K.part(m,"Gilt seam",c*cf(0,-h*0.5,0.11),v(0.23,h*0.87,0.12),K.gold,true)
	K.part(m,"Eye of noon",c*cf(0,-h*0.35,0.15)*rot(0,0,math.pi/4),v(1.62,1.62,0.18),K.sun,true)
	for _,s in {-1,1} do
		K.part(m,"Split hem",c*cf(s*1.14,-h-0.45,0)*rot(0,0,s*0.18),v(1.65,1.46,0.16),color or K.cloth,true,mat.Fabric)
	end
end

function K.column(m:Instance,c:CFrame,h:number,r:number)
	K.part(m,"Foot",c,v(2.6*r,2.4,2.6*r),K.dusk)
	K.disc(m,c*cf(0,h/2,0),r,h,K.sun)
	K.disc(m,c*cf(0,1.55,0),1.14*r,0.7,K.stone,true)
	K.disc(m,c*cf(0,h-1,0),1.09*r,0.56,K.gold,true)
	K.part(m,"Abacus",c*cf(0,h,0),v(2.55*r,1.3,2.55*r),K.stone)
end

-- A segmented arch with a clear rectangular lower opening. Local +Z is the facade.
function K.arch(m:Instance,c:CFrame,w:number,h:number,deep:number)
	local r=w/2
	local t=math.max(2,w*0.16)
	for _,s in {-1,1} do
		local side=c*cf(s*(r+t/2),0,0)
		K.part(m,"Jamb",side*cf(0,h/2-1,0),v(t,h+2,deep),K.stone)
		K.part(m,"Impost",side*cf(0,h,0),v(t+1,1,deep+1),K.sun,true)
		K.part(m,"Bronze line",side*cf(0,h*0.52,0),v(0.28,h*0.78,deep+0.14),K.gold,true)
	end
	for i=-4,4 do
		local a=i*math.pi/9
		K.part(m,"Voussoir",c*cf(0,h,0)*rot(0,0,a)*cf(0,r+t/2,0),
			v((r+t)*0.348,t,deep+if i==0 then 1 else 0),if i==0 then K.gold elseif i%2==0 then K.stone else K.sun)
	end
end

function K.tower(m:Instance,c:CFrame,h:number,w:number)
	K.part(m,"Battered footing",c*cf(0,1,0),v(w+2,6,w+2),K.dusk)
	K.part(m,"Pylon",c*cf(0,h/2,0),v(w,h,w),K.stone)
	for _,y in {4,h-4,h} do
		K.part(m,"Course",c*cf(0,y,0),v(w+1.2,1.35,w+1.2),if y==h-4 then K.dusk else K.sun,true)
	end
	for i=0,3 do
		local side=c*rot(0,i*math.pi/2,0)
		K.part(m,"Arrow slit",side*cf(0,h*0.65,w/2),v(0.94,4,0.3),K.iron,true)
		K.part(m,"Merlon",side*cf(w*0.37,h+1.5,w*0.37),v(w*0.26,3.6,w*0.26),K.sun)
	end
	K.lamp(m,c*cf(0,h+1,0))
end

function K.stair(m:Instance,a:Vector3,b:Vector3,width:number)
	-- Smooth continuous tread collider. The visible nosings do not catch a rolling character.
	local ramp=K.span(m,"Ramp",a,b,width,1,K.stone)
	ramp.CFrame*=cf(0,-0.5,0)
	local n=math.ceil(math.abs(b.Y-a.Y)/0.65)
	local dir=(b-a)*v(1,0,1)
	for i=1,n do
		local p=a:Lerp(b,(i-0.5)/n)
		K.part(m,"Tread",CFrame.lookAt(p,p+dir)*cf(0,-0.32,0),v(width+0.2,0.74,dir.Magnitude/n+0.03),
			if i%4==0 then K.sun else K.stone,true)
	end
end
return K
