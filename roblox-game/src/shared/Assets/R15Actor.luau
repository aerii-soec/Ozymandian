-- Articulated Roblox R15 skeleton. Built locally so cut changes need neither an
-- avatar service request nor an asset download. Origin is the ground underfoot.
local C,R,v=CFrame.new,CFrame.Angles,Vector3.new
local pi=math.pi
local skin=Color3.fromRGB(184,132,93)
local ink=Color3.fromRGB(36,27,29)
local sin,cos=math.sin,math.cos
local Actor={}
Actor.__index=Actor

local function piece(model,name,size,frame,tone,material)
	local p=Instance.new("Part")
	p.Name=name
	p.Size=size
	p.CFrame=frame
	p.Color=tone
	p.Material=material or Enum.Material.SmoothPlastic
	p.TopSurface,p.BottomSurface=Enum.SurfaceType.Smooth,Enum.SurfaceType.Smooth
	p.CanCollide=false
	p.CanTouch,p.CanQuery=false,false
	p.Massless=true
	p.Parent=model
	return p
end

-- Garments and props are rigid attachments. Leave the body motors free.
function Actor:wear(limb,name,offset,size,color,material)
	local localFrame=C(offset.Position*self.scale)*offset.Rotation
	local p=piece(self.model,name,size*self.scale,limb.CFrame*localFrame,color,material)
	local weld=Instance.new("Weld")
	weld.Name=name.."Mount"
	weld.C0=localFrame
	weld.Part0,weld.Part1=limb,p
	weld.Parent=p
	return p
end

-- Motor pivots come from paired rig attachments. Coordinates below are in
-- unscaled actor space and describe the neutral pose, feet on the ground.
function Actor.new(name,ground,k,coat,trousers,face)
	local model=Instance.new("Model")
	model.Name=name
	local self=setmetatable({model=model,scale=k,rest={},
		arms={},forearms={},hands={},legs={},shins={},feet={},
		shoulders={},elbows={},wrists={},hips={},knees={},ankles={}},Actor)
	local function body(label,size,x,y,z,tone)
		return piece(model,label,size*k,ground*C(x*k,y*k,z*k),tone)
	end
	local function joint(name,parent,child,x,y,z)
		local pivot=ground*C(x*k,y*k,z*k)
		local function mount(part)
			local a=Instance.new("Attachment")
			a.Name=name.."RigAttachment"
			a.CFrame=part.CFrame:ToObjectSpace(pivot)
			a.Parent=part
			return a.CFrame
		end
		local motor=Instance.new("Motor6D")
		motor.Name=name
		motor.C0,motor.C1=mount(parent),mount(child)
		motor.Part0,motor.Part1=parent,child
		motor.Parent=child
		self.rest[motor]=motor.C0
		return motor
	end
	local root=body("HumanoidRootPart",v(2,2,1),0,3,0,coat)
	root.Transparency=1
	root.Anchored=true
	root.Massless=false
	model.PrimaryPart=root
	self.root=root
	self.pelvis=body("LowerTorso",v(1.77,.68,.93),0,2.34,0,trousers)
	self.torso=body("UpperTorso",v(1.96,1.32,1),0,3.34,0,coat)
	self.head=body("Head",v(2,1,1),0,4.5,0,face or skin)
	local mesh=Instance.new("SpecialMesh")
	mesh.MeshType=Enum.MeshType.Head
	mesh.Scale=v(1.25,1.25,1.25)
	mesh.Parent=self.head
	self.spine=joint("Root",root,self.pelvis,0,2,0)
	self.waist=joint("Waist",self.pelvis,self.torso,0,2.68,0)
	self.neck=joint("Neck",self.torso,self.head,0,4,0)
	for side=-1,1,2 do
		local prefix=if side<0 then "Left" else "Right"
		local x,h=side*1.41,side*.47
		local arm=body(prefix.."UpperArm",v(.86,.86,.9),x,3.57,0,coat)
		local forearm=body(prefix.."LowerArm",v(.79,.78,.83),x,2.75,0,coat)
		local palm=body(prefix.."Hand",v(.76,.36,.78),x,2.18,0,face or skin)
		local leg=body(prefix.."UpperLeg",v(.93,.84,.95),h,1.58,0,trousers)
		local shin=body(prefix.."LowerLeg",v(.84,.84,.85),h,.74,0,trousers)
		local foot=body(prefix.."Foot",v(.86,.32,1.14),h,.16,-.14,ink)
		self.arms[side],self.forearms[side],self.hands[side]=arm,forearm,palm
		self.legs[side],self.shins[side],self.feet[side]=leg,shin,foot
		self.shoulders[side]=joint(prefix.."Shoulder",self.torso,arm,x,3.8,0)
		self.elbows[side]=joint(prefix.."Elbow",arm,forearm,x,3.14,0)
		self.wrists[side]=joint(prefix.."Wrist",forearm,palm,x,2.36,0)
		self.hips[side]=joint(prefix.."Hip",self.pelvis,leg,h,2,0)
		self.knees[side]=joint(prefix.."Knee",leg,shin,h,1.16,0)
		self.ankles[side]=joint(prefix.."Ankle",shin,foot,h,.32,0)
		local grip=Instance.new("Attachment")
		grip.Name=prefix.."GripAttachment"
		grip.CFrame=C(0,0,-.21*k)
		grip.Parent=palm
	end
	local humanoid=Instance.new("Humanoid")
	humanoid.RigType=Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled=false
	humanoid.HipHeight=2*k
	humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType=Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath=false
	humanoid.AutoRotate=false
	humanoid.EvaluateStateMachine=false
	humanoid.Parent=model
	return self
end

function Actor:rotate(motor,pitch,yaw,roll)
	motor.C0=self.rest[motor]*R(pitch,yaw,roll)
end

function Actor:look(pitch,yaw,roll)
	self:rotate(self.neck,pitch,yaw,roll)
end

function Actor:arm(side,lift,spread,bend,wrist)
	self:rotate(self.shoulders[side],lift,0,side*spread)
	self:rotate(self.elbows[side],bend or .16,0,0)
	self:rotate(self.wrists[side],wrist or -.07,0,0)
end

function Actor:grip(side)
	-- Counter the elbow bend so the shaft stays upright in the hand.
	self:arm(side,.08,0,.64,-.37)
	return self.hands[side],C(0,0,-.19)*R(-.35,0,0)
end

function Actor:pose(bow,kneel)
	-- Knees and shins settle on the steps. The waist can still bow freely.
	self.spine.C0=self.rest[self.spine]*C(0,if kneel then -.72*self.scale else 0,0)
	self:rotate(self.waist,-bow,0,0)
	for side=-1,1,2 do
		self:rotate(self.knees[side],if kneel then -pi/2 else 0,0,0)
		self:rotate(self.ankles[side],if kneel then .12 else 0,0,0)
	end
end

-- Plant each foot for half the stride. The ankle travels backward relative
-- to the moving pelvis at the actor's world speed during the stance half.
function Actor:walk(distance,phase)
	local step=.89
	local cycle=distance/(2*step)+phase
	local bob=.025*cos(cycle*4*pi)
	self.spine.C0=self.rest[self.spine]*C(.038*sin(cycle*2*pi)*self.scale,(-.105+bob)*self.scale,0)
	self:rotate(self.waist,-.055,.085*sin(cycle*2*pi),.026*cos(cycle*2*pi))
	self:look(.03,-.05*sin(cycle*2*pi),0)
	for side=-1,1,2 do
		local u=(cycle+(if side==1 then .5 else 0))%1
		local swing=math.max(0,(u-.5)*2)
		local forward=step*(.5-2*u+2*swing*swing*(3-2*swing))
		local lift=.22*sin(pi*swing)^2
		local down=1.68-.105+bob-lift
		local bend=math.acos(math.clamp(math.sqrt(down^2+forward^2)/1.68,0,1))
		local hip=math.atan2(forward,down)+bend
		self:rotate(self.hips[side],hip,0,0)
		self:rotate(self.knees[side],-2*bend,0,0)
		self:rotate(self.ankles[side],2*bend-hip-.18*sin(2*pi*swing),0,0)
		self:arm(side,-.29*cos(2*pi*u),.055,.24-.11*cos(2*pi*u-.42),-.09)
	end
end

function Actor:features()
	for side=-1,1,2 do
		self:wear(self.head,"Eye",C(.21*side,.06,-.586),v(.078,.156,.045),ink)
	end
	self:wear(self.head,"Mouth",C(0,-.21,-.607),v(.24,.044,.045),ink)
end

function Actor:uniform(accent)
	self:wear(self.pelvis,"Sash",C(0,.07,0),v(1.86,.28,1.01),accent,Enum.Material.Fabric)
	self:wear(self.pelvis,"Clasp",C(0,.07,-.54)*R(0,0,pi/4),v(.32,.32,.09),ink,Enum.Material.Metal)
	for side=-1,1,2 do
		self:wear(self.forearms[side],"Cuff",C(0,-.22,0),v(.83,.19,.88),accent,Enum.Material.Metal)
		self:wear(self.shins[side],"Boot",C(0,-.09,0),v(.88,.61,.91),ink,Enum.Material.Fabric)
	end
end

return Actor
