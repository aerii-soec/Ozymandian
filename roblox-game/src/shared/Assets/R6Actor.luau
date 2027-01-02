-- Classic Roblox R6 skeleton. Built locally so cut changes need neither an
-- avatar service request nor an asset download. Origin is the ground underfoot.
local C,R,v=CFrame.new,CFrame.Angles,Vector3.new
local pi=math.pi
local skin=Color3.fromRGB(184,132,93)
local ink=Color3.fromRGB(36,27,29)
local axial=R(-pi/2,0,pi)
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

local function joint(parent,child,name,a,b,basis)
	local motor=Instance.new("Motor6D")
	motor.Name=name
	motor.C0,motor.C1=a*basis,b*basis
	motor.Part0,motor.Part1=parent,child
	child.CFrame=parent.CFrame*a*b:Inverse()
	motor.Parent=parent
	return motor
end

-- Garments and props are rigid attachments. Leave the six body motors free.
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

function Actor.new(name,ground,k,coat,trousers,face)
	local model=Instance.new("Model")
	model.Name=name
	local function body(label,size,tone)
		return piece(model,label,size*k,ground,tone)
	end
	local root=body("HumanoidRootPart",v(2,2,1),coat)
	root.Transparency=1
	root.Anchored=true
	root.Massless=false
	root.CFrame=ground*C(0,3*k,0)
	model.PrimaryPart=root
	local torso=body("Torso",v(2,2,1),coat)
	local head=body("Head",v(2,1,1),face or skin)
	local mesh=Instance.new("SpecialMesh")
	mesh.MeshType=Enum.MeshType.Head
	mesh.Scale=v(1.25,1.25,1.25)
	mesh.Parent=head
	local self=setmetatable({model=model,scale=k,root=root,torso=torso,head=head,
		arms={},legs={},shoulders={},hips={},basis={}},Actor)
	self.spine=joint(root,torso,"RootJoint",C(),C(),axial)
	self.neck=joint(torso,head,"Neck",C(0,k,0),C(0,-.5*k,0),axial)
	for side=-1,1,2 do
		local prefix=if side<0 then "Left " else "Right "
		local arm=body(prefix.."Arm",v(1,2,1),coat)
		local leg=body(prefix.."Leg",v(1,2,1),trousers)
		local basis=R(0,side*pi/2,0)
		self.arms[side],self.legs[side],self.basis[side]=arm,leg,basis
		self.shoulders[side]=joint(torso,arm,prefix.."Shoulder",C(k*side,.5*k,0),C(-.5*k*side,.5*k,0),basis)
		self.hips[side]=joint(torso,leg,prefix.."Hip",C(k*side,-k,0),C(.5*k*side,k,0),basis)
	end
	local humanoid=Instance.new("Humanoid")
	if humanoid.RigType~=Enum.HumanoidRigType.R6 then humanoid.RigType=Enum.HumanoidRigType.R6 end
	humanoid.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType=Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath=false
	humanoid.AutoRotate=false
	humanoid.EvaluateStateMachine=false
	humanoid.Parent=model
	return self
end

function Actor:look(pitch,yaw,roll)
	self.neck.C0=C(0,self.scale,0)*R(pitch,yaw,roll)*axial
end

function Actor:arm(side,lift,spread)
	self.shoulders[side].C0=C(self.scale*side,.5*self.scale,0)*R(lift,0,side*spread)*self.basis[side]
end

-- Pivot the upper body at the waist. Counter-rotate the hips so that
-- worshippers keep their shins on the steps and standing actors stay planted.
function Actor:pose(bow,kneel,stride)
	local k=self.scale
	local hipY=if kneel then .52 else 2
	self.spine.C0=C(0,(hipY-3)*k,0)*R(-bow,0,0)*C(0,k,0)*axial
	for side=-1,1,2 do
		local swing=if kneel then -pi/2 else side*stride
		self.hips[side].C0=C(k*side,-k,0)*R(bow+swing,0,0)*self.basis[side]
	end
end

function Actor:features()
	for side=-1,1,2 do
		self:wear(self.head,"Eye",C(.21*side,.06,-.586),v(.078,.156,.045),ink)
	end
	self:wear(self.head,"Mouth",C(0,-.21,-.607),v(.24,.044,.045),ink)
end

function Actor:uniform(accent)
	self:wear(self.torso,"Sash",C(0,-.61,0),v(2.06,.28,1.07),accent,Enum.Material.Fabric)
	self:wear(self.torso,"Clasp",C(0,-.61,-.57)*R(0,0,pi/4),v(.32,.32,.09),ink,Enum.Material.Metal)
	for side=-1,1,2 do
		local arm=self.arms[side]
		self:wear(arm,"Cuff",C(0,-.48,0),v(1.04,.19,1.04),accent,Enum.Material.Metal)
		self:wear(arm,"Hand",C(0,-.81,0),v(1.01,.39,1.01),self.head.Color)
		self:wear(self.legs[side],"Boot",C(0,-.69,-.035),v(1,.63,1.09),ink,Enum.Material.Fabric)
	end
end

return Actor
