--!strict
-- A layered sandstone skyline. Full bleed art is separate from inset-safe interactive controls.
local G = require(script.Parent.Gilt)
local rgb,uv = Color3.fromRGB,UDim2.fromScale
local Art = {}

local function ruin(root: Instance, x:number, y:number, scale:number, angle:number, stone: Color3, broken:boolean)
	local group = G.shape(root,uv(x,y),uv(.042*scale,.32*scale),stone,angle)
	group.BackgroundTransparency = 1
	local lit = stone:Lerp(rgb(252,166,78),.23)
	local shadow = stone:Lerp(G.ink,.45)
	local function slab(u:number,v:number,w:number,h:number,color:Color3,tilt:number?)
		return G.shape(group,uv(u,v),uv(w,h),color,tilt)
	end
	slab(.5,.55,.60,.84,stone)
	slab(.65,.55,.12,.84,lit)
	slab(.26,.55,.09,.84,shadow)
	slab(.49,.88,.81,.09,shadow)
	slab(.5,.98,1.1,.12,stone)
	slab(.5,.18,.74,.09,shadow)
	slab(.5,.1,.94,.08,stone,if broken then -9 else 0)
	if not broken then
		slab(.5,.05,1.14,.05,lit)
		slab(.5,.01,1.25,.06,stone)
	end
end

function Art.horizon(root: Instance)
	root:SetAttribute("ArchiveSky",true)
	local white = Color3.new(1,1,1)
	local sky = G.shape(root,uv(.5,.5),uv(1,1),white)
	G.gradient(sky,rgb(52,40,34),rgb(227,149,79),rgb(80,47,30),82)
	for i=5,1,-1 do
		local sun = G.shape(sky,uv(.796,.488),uv(.093*i,.093*i),rgb(255,218,141))
		local ratio = Instance.new("UIAspectRatioConstraint")
		ratio.DominantAxis,ratio.Parent = Enum.DominantAxis.Height,sun
		G.round(sun,1000)
		sun.BackgroundTransparency = if i==1 then .09 else .91
	end
	local function dune(x:number,y:number,w:number,h:number,angle:number,light:Color3,dark:Color3)
		local sand = G.shape(sky,uv(x,y),uv(w,h),white,angle)
		G.round(sand,1000)
		G.gradient(sand,light,dark,dark)
	end
	local dust = rgb(169,106,61)
	for i=0,17 do
		local x = (i+.5)/18
		ruin(sky,x,.59+.036*math.cos(i),.23+.15*math.abs(math.sin(i*17)),i%7-3,dust,i%3==0)
	end
	dune(.7,.83,1.22,.47,-5,rgb(198,129,72),rgb(105,65,44))
	dune(.05,.92,1.36,.65,8,rgb(147,88,52),rgb(60,39,29))
	for i=1,6 do
		ruin(sky,.77+i*.042,.604-i*.012,.40+i*.075,if i==4 then 9 else -3,rgb(128,79,47),i%2==1)
	end
	dune(.97,.9,.78,.54,-8,rgb(130,75,44),rgb(39,28,24))
	ruin(sky,.165,.54,.78,12,rgb(98,60,38),true)
	ruin(sky,.109,.46,1.15,12,rgb(67,44,32),false)
	ruin(sky,.061,.47,1.15,12,rgb(63,41,30),false)
	ruin(sky,.019,.605,.82,-8,rgb(57,39,30),true)
	G.shape(sky,uv(.103,.273),uv(.121,.046),rgb(82,52,35),7)
	dune(.145,.945,.93,.55,8,rgb(101,61,38),rgb(32,25,22))
	dune(.85,.99,1.16,.53,-6,rgb(81,50,34),rgb(27,23,22))
	dune(.32,1.16,1.76,.65,2,rgb(47,34,26),rgb(19,18,19))
	local veil = G.shape(sky,uv(.5,.5),uv(1,1),G.ink)
	local haze = Instance.new("UIGradient")
	haze.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,.4),NumberSequenceKeypoint.new(.42,1),NumberSequenceKeypoint.new(.67,.85),NumberSequenceKeypoint.new(1,.2)})
	haze.Rotation,haze.Parent = 90,veil
end

function Art.frieze(row: Instance, index:number)
	local scene = G.shape(row,uv(.82,.5),uv(.345,.91),G.ink)
	scene.BackgroundTransparency = 1
	for i=1,4 do
		ruin(scene,.15+i*.18,.62,.55+((i+index)%3)*.36,if i%2==0 then -7 else 4,rgb(41,29,21),i%2==0)
	end
	local hill = G.shape(scene,uv(.5,.83),uv(.94,.19),rgb(39,28,21),-3)
	G.round(hill,12)
end

function Art.mount(janitor:any, screen:ScreenGui, parent:Instance): Frame
	local gui = janitor:Add(Instance.new("ScreenGui"))
	gui.Name,gui.DisplayOrder,gui.ResetOnSpawn = "ArchiveBackdrop",199,false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Art.horizon(gui)
	local curtain = G.shape(gui,uv(.5,.5),uv(1,1),Color3.new(1,1,1))
	G.gradient(curtain,rgb(105,64,32),rgb(41,30,25),rgb(16,17,21),39)
	local function sync() gui.Enabled = screen.Enabled end
	janitor:Add(screen:GetPropertyChangedSignal("Enabled"):Connect(sync))
	sync()
	gui.Parent = parent
	return curtain
end
return Art
