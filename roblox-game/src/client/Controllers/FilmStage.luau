-- Client-only miniatures. Placeholder royal effigy and city, no external IDs.
local Films = require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Data.Films)
local Sound = require(script.Parent.SoundController)
local v, cf, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local gold, stone = rgb(242,181,77),rgb(173,112,71)
local Stage = {}

function Stage.make(folder,id,short,focus,maid)
	local rows = Films[id]
	local origin = if id=="Opening" then v(0,1700,0) else focus
	local function part(name,size,offset,color,lit)
		local b = Instance.new("Part")
		b.Name,b.Size,b.Position,b.Color = name,size,origin+offset,color
		b.Anchored,b.CanCollide,b.CanQuery,b.CanTouch = true,false,false,false
		b.Material = if lit then Enum.Material.Neon else Enum.Material.Sandstone
		b.Parent = folder
		return b
	end
	local grade = maid:Add(Instance.new("ColorCorrectionEffect"))
	grade.Name = "Covenant"
	grade.Parent = workspace.CurrentCamera
	local animation = function(i,t) end
	if id=="Opening" then
		local towers = {}
		part("Plaza",v(130,1,120),v(0,-.5,0),stone)
		for j=-4,4 do
			for k=1,4 do
				if math.abs(j)<2 and k<4 then continue end
				local h = 6+(j*j+k*5)%11
				local pos = v(j*7,h/2,19-k*10)
				local shaft = part("Tomb",v(5,h,6),pos,stone)
				local cornice = part("Sun lintel",v(6,1,7),pos+v(0,h/2,0),gold)
				table.insert(towers,{shaft,cornice,pos,h})
			end
		end
		part("Mantle",v(2.8,4,1.6),v(0,2,0),rgb(83,35,28))
		part("Mask",v(1.5,1.7,1.5),v(0,4.8,0),gold)
		for j=-2,2 do part("Crown",v(.31,1.5-.2*math.abs(j),.32),v(j*.45,6,.3),gold) end
		local arm = part("Decree",v(.7,3,.8),v(0,0,0),gold)
		local seal = part("Covenant",v(3,12,3),v(0,6,-8),rgb(46,43,45))
		local ray = part("Inscription",v(.3,10,.2),v(0,6,-6.45),gold,true)
		local shards = {}
		for j=1,24 do shards[j]=part("Solar fragment",v(1.52,5,.7),v(0,20,-25),gold,true) end
		local sand = part("Burial",v(100,12,90),v(0,-7,0),rgb(204,153,97))
		animation = function(i,t)
			local rise = math.clamp(i-4+t,0,1)
			local crack = math.clamp(i-5+t,0,1)
			grade.Brightness = if i==1 then -1+.15*t elseif i==2 then -.85*(1-t)^3 else -.16*crack
			grade.Saturation = -.62*crack
			arm.CFrame = cf(origin+v(-1.65,3.8,0))*CFrame.Angles(-rise*2.4,0,-.2)*cf(0,-1.3,0)
			ray.Transparency = 1-rise+.7*crack
			seal.CFrame = cf(origin+v(0,6,-8))*CFrame.Angles(0,0,.19*crack)
			for j,s in shards do
				s.CFrame = cf(origin+v(0,22,-25))*CFrame.Angles(0,0,j*math.pi/12)*cf(0,3+(j%4)*crack*1.6,0)*CFrame.Angles(crack*j*.07,0,0)
			end
			for j,p in towers do
				local tilt=math.max(0,crack-j*.013)^2
				local base=cf(origin+p[3]-v(0,tilt*p[4]*.45,0))*CFrame.Angles(0,0,tilt*math.sin(j))
				p[1].CFrame,p[2].CFrame=base,base*cf(0,p[4]/2,0)
			end
			sand.Position = origin+v(0,-7+13*math.clamp(i-6+t,0,1),0)
		end
	end
	local shots = {}
	for i,row in rows do
		if short and i>1 then break end
		local base = if row[8] then focus else origin
		local a,b = base+row[2],base+row[3]
		local arc = v(1,1,0)
		table.insert(shots,{duration=if short then 2.5 else row[1],p0=a,p1=a:Lerp(b,.33)+arc,p2=a:Lerp(b,.67)+arc,p3=b,
			lookFrom=base+row[4],lookTo=base+row[4],fov=52,title=row[7],subtitle=if short then nil else row[5],voice=row[6]})
	end
	return shots,animation,function(shot) if shot.voice then Sound.play(shot.voice) end end
end
return Stage
