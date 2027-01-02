--!strict
-- Joint-space posing. Combat time comes from the state machine, never a separate tween.
local Motion = {}
local v = Vector3.new
type Pose = {[string]:Vector3}

local function smooth(x:number):number
	x=math.clamp(x,0,1)
	return x*x*(3-2*x)
end

function Motion.damp(rate:number,dt:number):number
	return 1-math.exp(-rate*math.max(0,dt))
end

-- The grip is in the right hand. The left hand draws back, then opens away from the string.
function Motion.ranged(family:string, action:string, t:number, release:number, recovery:number, charging:boolean, raised:number): (Pose, number, number)
	local heavy=action=="Heavy" or action=="ArtGale" or action=="eye"
	local side=if action=="Light2" then -1 else 1
	local finish=action=="Light3" or heavy
	local draw=smooth(raised+(1-raised)*t/math.max(.001,release))
	local after=if charging then 0 else math.max(0,t-release)
	local loose=smooth(after/.105)
	local recoil=math.sin(math.pi*math.min(1,after/.24))
	local settle=1-smooth((after-.085)/math.max(.12,recovery-.085))
	local load=draw*(1-loose)
	local power=if finish then 1.22 else 1
	local weight=draw*settle
	local p:Pose = {
		Root=v(-2-2*loose, -5*side, 2*side),
		RHip=v(-6-5*load,3,3), LHip=v(12+4*loose,-7,-3),
		RKnee=v(-13*load,0,0), LKnee=v(-16-5*loose,0,0),
		LAnkle=v(8,0,0), RAnkle=v(5*load,0,0),
	}
	if family=="Bow" then
		local cant=if action=="flight" then 30 elseif action=="Light2" then -11 elseif heavy then 0 else 5
		p.Root=v(-3*loose,-9,1)
		p.Waist=v(3*load-5*recoil,-21-9*load,2*side)
		p.Neck=v(2,23+8*load,-2*side)
		p.RShoulder=v(90+math.max(0,cant)-5*recoil,31+8*load,cant)
		p.RElbow=v(6+4*recoil,0,0)
		p.RWrist=v(-94,0,-cant*.48)
		p.LShoulder=v(75-49*load-30*loose,35-29*load,-13-39*loose)
		p.LElbow=v(24+91*load+22*loose,0,0)
		p.LWrist=v(-12,6*loose,13*loose)
	else
		local staff=family=="Staff"
		local circle=action=="field" or action=="eclipse" or action=="ember" or action=="phoenix"
		local ward=action=="ward" or action=="verse"
		local height=if circle then 162 elseif finish then 139 elseif staff then 108 else 73
		local sweep=if staff then 23 else 42
		local drive=if charging then 0 else smooth((t-release+.085)/.14)
		local twist=(1-drive)*side*sweep
		p.Waist=v(8*load-13*drive-4*recoil,-twist+6*drive,side*(6*load-5*loose))
		p.Neck=v(-4*load+8*drive,.67*twist,0)
		p.RShoulder=v(height+(if circle then -116 else 89-height)*drive+6*recoil,-twist*.6,side*(15+10*load))
		p.RElbow=v((if staff then 35 else 76)*load+7*recoil,0,0)
		p.RWrist=v(-92+24*load+11*recoil,0,13*side*load)
		p.LShoulder=v(if ward then 98 else 29+49*drive,23+16*load,-25-18*loose)
		p.LElbow=v(70*load+15*drive,0,0)
		p.LWrist=v(-25*drive,12*side,0)
		if not staff then
			p.Root=v(-5*drive,10*side*load,3*side)
			p.LShoulder=v(92-25*loose,30-19*loose,-17-23*loose)
			p.LElbow=v(50*load,0,0)
		end
	end
	for key,a in p do p[key]=a*weight end
	return p,weight,-(.085+.048*load+.09*recoil)*power*weight
end

-- Family-specific contact poses, using the same angles as the live sweep.
function Motion.melee(p:Pose, family:string?, action:string, strike:number, follow:number, yaw:number, pitch:number)
	local back=1-strike
	local thrust=action=="Rebuke" or action=="ArtGale"
	if family=="Spear" and (action~="Light2") or family=="Dagger" and (thrust or action=="Heavy" or action=="Light3") then
		local pole=family=="Spear"
		p.Waist=v(4*back-17*strike,-23*back+10*strike,-4*strike)
		p.RShoulder=v(88-(if pole then 65 else 46)*back,12-30*back,10+8*back)
		p.RElbow=v(98*back,0,0)
		p.RWrist=v(-89+19*back,0,-6)
		p.LShoulder=v(if pole then 65-33*strike else 36-62*strike,18,-28)
		p.LHip=v(14+22*strike,-5,-4)
		p.LKnee=v(-17-21*strike,0,0)
		p.Neck=v(9*strike,14*back-7*strike,0)
	elseif family=="Dagger" then
		p.RShoulder=v(71+pitch,yaw*.84,16+13*back)
		p.RWrist=v(-84-19*follow,0,-17*back)
		p.Waist=v(-12, yaw*.48,9*back-5*strike)
		p.LShoulder=v(14-38*strike,6,-39)
	elseif family=="Mace" or family=="Axe" or family=="Warhammer" or family=="Great" or family=="Spear" then
		local hammer=family=="Warhammer"
		local mace=family=="Mace"
		local overhead=pitch>20 or action=="Heavy" and hammer
		local heave=if hammer then 1.38 elseif family=="Great" then 1.16 elseif mace then .69 else 1
		local hook=if family=="Axe" then 23*back-14*follow else 0
		p.Waist=v((10*back-17*strike-5*follow)*heave,yaw*.52, -yaw*.11)
		p.Neck=v(-pitch*.17+11*strike,-yaw*.3,0)
		p.RShoulder=v(83+pitch*.91+hook-9*follow,yaw*.54,12+12*back)
		p.RElbow=v((if mace then 62 else 35)*back+6*follow,0,0)
		p.RWrist=v(-85-pitch*.24+14*back,0,hook*.7)
		p.LShoulder=if mace then v(35-29*strike,10,-31) else v(p.RShoulder.X-15,yaw*.48-17,-19)
		p.LElbow=v(if mace then 57 else 47*back+14,0,0)
		p.RHip=v(heave*(if overhead then 19 else 7)*back-12*strike,-yaw*.14,3)
		p.RKnee=v(-24*heave*back,0,0)
		p.LKnee=v(-25*heave*strike,0,0)
	end
end

-- Measured stride drives the additive gait layer. Core Animate retains foot travel.
function Motion.move(p:Pose, family:string?, phase:number, time:number, pace:number, run:number, side:number,
	air:number, rising:number, land:number, brake:number, turn:number, body:number)
	local function add(k:string,d:Vector3)
		p[k]=(p[k] or Vector3.zero)+d
	end
	local breath=math.sin(time*1.91)+.24*math.sin(time*3.17+.9)
	local swing=math.sin(phase)*pace
	local follow=math.sin(phase-.48)*pace
	local trail=math.sin(phase-.82)*pace
	local shift=math.cos(phase)*pace
	local idle=(1-pace)*body
	local stride=body*(1-air)
	local lift=land*body
	local drift=math.sin(time*.92)*idle
	add("Root",v(-4*run+brake-7*land,5*swing,-3*shift+drift)*stride)
	add("Waist",v(1.7*breath*idle-9*lift-3*run*body,-8*swing*stride+turn*.32*body+drift*3,3*shift*stride))
	add("Neck",v(-breath*idle+7*lift+run*3*body,turn*.55*body+4*swing*stride,-drift))
	add("RShoulder",v(6*swing*stride+1.6*breath*idle,turn*.2*body,1.4*drift))
	add("LShoulder",v(-8*swing*stride-2*breath*idle,0,-2*drift))
	-- Arm swing travels from the shoulder through the elbow to the wrist.
	add("RElbow",v((6+run*22)*body+4*follow*stride,0,0))
	add("LElbow",v((6+run*25)*body-5*follow*stride,0,0))
	add("RWrist",v((2*breath+turn*.53)*body-3*trail*stride,0,3*shift*stride))
	add("LWrist",v(-1.4*breath*idle+4*trail*stride,0,-2*shift*stride))
	if not family then
		-- Resting or unarmed. Release the weapon-ready shoulder.
		add("RShoulder",v(-2*drift,0,2*idle))
	elseif family=="Bow" then
		add("RShoulder",v(15,0,28)*body)
		add("RWrist",v(-11,0,9)*body)
	elseif family=="Staff" or family=="Spear" then
		add("RShoulder",v(32,0,14)*body)
		add("RElbow",v(30,0,0)*body)
		add("RWrist",v(14,0,0)*body)
	elseif family=="Great" or family=="Warhammer" or family=="Axe" then
		add("RShoulder",v(48,-12,16)*body)
		add("RElbow",v(50,0,0)*body)
		add("Waist",v(-3,-7,3)*body)
	else
		add("RShoulder",v(16,0,14)*body)
	end
	for _,s in {-1,1} do
		local k=if s==1 then "R" else "L"
		local pass=math.max(0,shift*s)^2*stride
		local bend=lift*35+pass*(9+9*run)
		add(k.."Hip",v(bend*.55,side*6*stride,s*(lift*5+side*swing*5*stride)))
		add(k.."Knee",v(-bend,0,0))
		add(k.."Ankle",v(bend*.51+s*swing*5*stride,0,0))
	end
	local leap=air*body
	add("Waist",v(-8*rising,0,0)*leap)
	add("RHip",v(14+26*rising,0,5)*leap)
	add("LHip",v(-11+11*rising,0,-5)*leap)
	add("RKnee",v(-34-16*rising,0,0)*leap)
	add("LKnee",v(-24-20*rising,0,0)*leap)
	add("LShoulder",v(13+18*rising,0,-44+19*rising)*leap)
	add("RShoulder",v(-13,0,28-9*rising)*leap)
	return -.25*lift-.04*swing*swing*stride+.012*breath*idle*(1-air)
end
return Motion
