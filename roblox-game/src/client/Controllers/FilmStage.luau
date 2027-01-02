-- Client-only miniatures. Placeholder royal effigy and city, no external IDs.
local Films = require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Data.Films)
local Sound = require(script.Parent.SoundController)
local v, cf, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local gold, stone = rgb(242,181,77),rgb(173,112,71)
local Stage = {}

function Stage.make(folder,id,short,focus,maid)
	local rows = Films[id]
	local lite=game:GetService("UserInputService").TouchEnabled
	local origin = if id=="Opening" then v(0,1700,0) else focus
	local hero=game:GetService("Players").LocalPlayer.Character
	local toward=hero and (hero:GetPivot().Position-focus)*v(1,0,1) or v(0,0,1)
	local facing=if toward.Magnitude>1 then toward.Unit else v(0,0,1)
	local function rotate(offset)
		if not id:find("_") then return offset end
		return v(facing.Z,0,-facing.X)*offset.X+v(0,offset.Y,0)+facing*offset.Z
	end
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
	if id:find("khem_ra") then
		local intro=id=="khem_raIntro"
		local phase=id=="khem_raPhase"
		local pieces={}
		for j=1,(lite and 7 or 14) do
			pieces[j]=part("Bronze scale",v(.4,1.4,.25),v(0,0,0),if phase then rgb(123,222,205) else stone,phase)
		end
		local doors={}
		if intro then
			for _,side in {-1,1} do
				doors[side]=part("Gate leaf",v(11,19,1),v(0,9,0),rgb(82,54,37))
			end
		end
		animation=function(i,t)
			local u=if short then t else (i-1+t)/#rows
			for side,b in doors do
				local p=origin+rotate(v(side*(5.5+11*math.max(0,1-5*u)),9,49))
				b.CFrame=CFrame.lookAt(p,p+facing)
			end
			for j,b in pieces do
				local a=j*2.4
				local f=(u*2+j*.31)%1
				local r=if phase then 6+12*f else 8
				b.CFrame=cf(origin+v(math.cos(a)*r,if phase then 6+16*f else 16*(1-f),math.sin(a)*r))*CFrame.Angles(f*5,a,0)
				b.Transparency=math.abs(f*2-1)
			end
		end
	end
	if id:find("ankh_vor") then
		local chains,dust={},{}
		local defeat=id=="ankh_vorDefeat"
		local intro=id=="ankh_vorIntro"
		for j=1,(lite and 8 or 16) do
			chains[j]=part("Wind fetter",v(1.8,.75,1),v(0,0,0),gold)
			dust[j]=part("Sand streamer",v(.35,.18,6),v(0,0,0),stone)
		end
		animation=function(i,t)
			local u=if short then t else (i-1+t)/#rows
			local release=if intro then 0 else math.clamp((u-.28)*2.4,0,1)
			grade.Saturation=if defeat then -.65*(1-u) else -.32*u
			for j,link in chains do
				local a=j*math.pi*2/#chains
				local r=6+release*14
				link.CFrame=cf(origin+v(r*math.sin(a),if intro then 1 else 7-6*release^2,r*math.cos(a)))*CFrame.Angles(release*j,a,0)
				link.Transparency=release
				local d=if intro then 35-28*u else 10+18*u
				dust[j].CFrame=cf(origin)*CFrame.Angles(0,a+5*u,0)*cf(d,1+(j%5)*u,0)
				dust[j].Transparency=if defeat then u else .32
			end
		end
	end
	if id=="Canal" then
		local npcFolder=workspace:FindFirstChild("OzNPCs")
		local speaker=npcFolder and npcFolder:FindFirstChild("Maiden_3")
		if speaker and speaker.PrimaryPart then
			local echo=speaker:Clone()
			for _,b in echo:GetDescendants() do
				if b:IsA("BasePart") then b.CanCollide=false b.CanQuery=false b.LocalTransparencyModifier=.16
				elseif b:IsA("BillboardGui") then b:Destroy() end
			end
			echo:PivotTo(cf(origin)*CFrame.Angles(0,math.pi,0))
			echo.Parent=folder
		else
			part("Maiden • placeholder veil",v(1.8,4,1.5),v(0,0,0),rgb(214,202,160))
		end
		focus=v(0,1600,0)
		local delta=focus-origin
		local pool=part("Reflection",v(90,1,100),delta,rgb(47,120,112))
		pool.Material=Enum.Material.Glass
		for j=-4,4 do
			local p=delta+v(j*6,0,-j*j)
			part("Sunken terrace",v(5,5,7),p,stone)
			part("Trunk",v(.9,10,.9),p+v(0,4,0),stone)
			for k=1,5 do
				local leaf=part("Fan palm",v(1,.4,7),p,rgb(58,116+5*j,74))
				leaf.CFrame=cf(origin+p+v(0,9,0))*CFrame.Angles(.18,k*1.256,0)*cf(0,0,3)
			end
		end
		animation=function(i,t)
			pool.Position=focus+v(0,.3*math.sin(t*math.pi),0)
			grade.TintColor=if i>=4 then rgb(188,246,237) else rgb(255,231,198)
		end
	end
	if id=="Opening" and hero then
		-- A personal shroud parts around the live, equipped player.
		local wraps={}
		for _,s in {-1,1} do
			wraps[s]=part("Funeral linen",v(4,7,.13),focus-origin,rgb(166,126,84))
		end
		local city=animation
		animation=function(i,t)
			if i<=6 then city(i,t) return end
			local open=math.min(1,i-7+t)
			grade.Brightness=-.68*(1-open)
			grade.Saturation=-.6*(1-open)
			for side,b in wraps do
				b.CFrame=cf(focus+v(side*(2+5*open),-open*2,-2))*CFrame.Angles(0,side*open*.58,side*open*.25)
				b.Transparency=.15+.85*open
			end
		end
	end
	local shots = {}
	for i,row in rows do
		if short and i>1 then break end
		local base = if row[8] then focus else origin
		local a,b = base+rotate(row[2]),base+rotate(row[3])
		local arc = v(1,1,0)
		table.insert(shots,{duration=if short then 2.5 else row[1],p0=a,p1=a:Lerp(b,.33)+arc,p2=a:Lerp(b,.67)+arc,p3=b,
			lookFrom=base+rotate(row[4]),lookTo=base+rotate(row[4]),fov=52,title=row[7],subtitle=if short then nil else row[5],voice=row[6]})
	end
	return shots,animation,function(shot) if shot.voice then Sound.play(shot.voice) end end
end
return Stage
