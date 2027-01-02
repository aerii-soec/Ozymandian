-- All scenery belongs to the current cut. Coordinates are local to the stage.
local Assets=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Config.AssetIds)
local v,C,R=Vector3.new,CFrame.new,CFrame.Angles
local rgb,pi=Color3.fromRGB,math.pi
local Set={}
Set.__index=Set
Set.sand=rgb(186,130,79)
Set.salt=rgb(240,203,150)
Set.rock=rgb(100,63,46)
Set.gold=rgb(222,158,61)
Set.bronze=rgb(137,81,32)
Set.ink=rgb(29,24,29)
Set.fire=rgb(255,183,83)
Set.cold=rgb(72,234,224)
Set.red=rgb(105,18,24)
Set.metal=Enum.Material.Metal
Set.glow=Enum.Material.Neon
Set.cloth=Enum.Material.Fabric

function Set.new(parent,origin,name)
	local folder=Instance.new("Folder")
	folder.Name=name
	folder.Parent=parent
	return setmetatable({folder=folder,base=C(origin),rng=Random.new(1977),lite=game:GetService("UserInputService").TouchEnabled},Set)
end

function Set:part(name,frame,size,color,material,shape)
	local b=Instance.new("Part")
	b.Name=name
	b.Anchored,b.CanCollide,b.CanQuery,b.CanTouch=true,false,false,false
	b.Size,b.Color,b.Material=size,color,material or Enum.Material.Sandstone
	if shape==Enum.PartType.Ball then
		-- Nonuniform proportions are important for faces, dunes and the solar disc.
		local mesh=Instance.new("SpecialMesh")
		mesh.MeshType=Enum.MeshType.Sphere
		mesh.Parent=b
	elseif shape then
		b.Shape=shape
	end
	b.CastShadow=material~=self.glow and size.Magnitude>1 and name~="Horizon"
	b.CFrame=self.base*frame
	b.Parent=self.folder
	return b
end

function Set:round(name,frame,size,color,material)
	return self:part(name,frame,size,color,material,Enum.PartType.Ball)
end

function Set:disc(name,frame,r,h,color,material)
	return self:part(name,frame*R(0,0,pi/2),v(h,r*2,r*2),color,material,Enum.PartType.Cylinder)
end

function Set:span(name,a,b,width,color,material)
	return self:part(name,CFrame.lookAt((a+b)/2,b),v(width,width,(a-b).Magnitude+.015),color,material)
end

function Set:light(pos,color,power,radius)
	local pin=self:part("Light",C(pos),v(.1,.1,.1),color)
	pin.Transparency=1
	local light=Instance.new("PointLight")
	light.Brightness,light.Range,light.Color=power,radius,color
	light.Parent=pin
	return light
end

function Set:motes(pos,size,color,smoke,rate,scale,velocity)
	local pin=self:part("Air",C(pos),size,color)
	pin.Transparency=1
	local e=Instance.new("ParticleEmitter")
	e.Texture=if smoke then Assets.Textures.Smoke else Assets.Textures.Spark
	e.Color=ColorSequence.new(color)
	e.LightEmission=if smoke then .09 else .84
	e.LightInfluence=if smoke then .45 else 0
	e.Lifetime=NumberRange.new(2.2,4.2)
	e.Rotation=NumberRange.new(-160,160)
	e.RotSpeed=NumberRange.new(-22,22)
	e.SpreadAngle=Vector2.new(32,32)
	e.Speed=NumberRange.new(velocity*.2,velocity)
	e.Acceleration=v(if smoke then 1.7 else .32,.19,0)
	e.Size=NumberSequence.new(scale,scale*(if smoke then 1.9 else .55))
	e.Transparency=NumberSequence.new({
		NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(.21,if smoke then .78 else .14),
		NumberSequenceKeypoint.new(.67,if smoke then .87 else .22),NumberSequenceKeypoint.new(1,1)})
	e.Rate=rate*(self.lite and .48 or 1)
	e.Parent=pin
	e:Emit(math.ceil(e.Rate))
	return e
end

-- Curved ribbons and shafts with a soft falloff across their length.
function Set:ribbon(a,b,color,width,tip,opacity,bend)
	local pin=self:part("Source",C(a),v(.1,.1,.1),color)
	pin.Transparency=1
	local start,stop=Instance.new("Attachment"),Instance.new("Attachment")
	start.Parent,stop.Parent=pin,pin
	stop.Position=b-a
	local beam=Instance.new("Beam")
	beam.Attachment0,beam.Attachment1=start,stop
	beam.FaceCamera=true
	beam.Segments=14
	beam.Width0,beam.Width1=width,tip
	beam.CurveSize0,beam.CurveSize1=bend or 0,bend or 0
	beam.Color=ColorSequence.new(color)
	beam.LightEmission=.95
	beam.Transparency=NumberSequence.new(opacity,math.min(1,opacity+.17))
	beam.Parent=pin
	return beam
end

function Set:glyphs(part,color,lines,alpha)
	-- Engraved register on the camera-facing (+Z) side.
	local panel=Instance.new("SurfaceGui")
	panel.Face=Enum.NormalId.Back
	panel.CanvasSize=Vector2.new(160,lines*54)
	panel.LightInfluence=.23
	panel.Parent=part
	local text=Instance.new("TextLabel")
	text.Size=UDim2.fromScale(1,1)
	text.TextColor3,text.BackgroundTransparency=color,1
	text.TextTransparency=alpha or .12
	text.Font=Enum.Font.Antique
	text.TextSize=42
	local runes={"III  ◇","∆  •  I","I  V  I","◈   II","X  /  V","II  +  I","•  ◇  •"}
	local words={}
	for j=1,lines do words[j]=runes[self.rng:NextInteger(1,#runes)] end
	text.Text=table.concat(words,"\n")
	text.Parent=panel
	return text
end

function Set:pillar(at,h,r)
	self:disc("Shaft",at*C(0,h/2,0),r,h,self.rock)
	for _,y in {0.5,h-.65} do
		self:disc("Lotus collar",at*C(0,y,0),r*1.28,1,self.sand)
		self:disc("Fillet",at*C(0,y+.51,0),r*1.3,.12,self.gold,self.metal)
	end
	self:part("Abacus",at*C(0,h+.1,0),v(r*3,.6,r*3),self.sand)
end

function Set:arch(at,r,height,color)
	for _,s in {-1,1} do
		self:part("Pier",at*C(s*r,height/2,0),v(r*.36,height,r*.7),color)
	end
	for j=0,8 do
		local a=(j+.5)*pi/9
		self:part("Voussoir",at*C(0,height,0)*R(0,0,a)*C(r,0,0),v(r*.36,r*.36,r*.72),color)
	end
end

function Set:sky(sun,radius)
	-- A painted light gradient behind physically separate skyline layers.
	local sky=self:part("Horizon",C(0,32,-215),v(790,408,1),self.rock)
	local surface=Instance.new("SurfaceGui")
	surface.Face=Enum.NormalId.Back
	surface.CanvasSize=Vector2.new(1024,512)
	surface.LightInfluence=0
	surface.Parent=sky
	local wall=Instance.new("Frame")
	wall.BackgroundColor3=Color3.new(1,1,1)
	wall.Size=UDim2.fromScale(1,1)
	wall.BorderSizePixel=0
	wall.Parent=surface
	local gradient=Instance.new("UIGradient")
	gradient.Rotation=90
	gradient.Color=ColorSequence.new({
		ColorSequenceKeypoint.new(0,rgb(37,29,45)),ColorSequenceKeypoint.new(.22,rgb(105,61,57)),
		ColorSequenceKeypoint.new(.46,rgb(247,141,75)),ColorSequenceKeypoint.new(.57,rgb(255,213,143)),
		ColorSequenceKeypoint.new(.8,rgb(107,58,45)),ColorSequenceKeypoint.new(1,rgb(57,44,45))})
	gradient.Parent=wall
	if sun then
		self:round("Evening sun",C(sun),v(radius*2,radius*2,1),rgb(255,235,168),self.glow)
		for i=1,4 do
			local w=radius*(2+i*.85)
			self:round("Solar haze",C(sun-v(0,0,i)),v(w,w,.3),self.fire,self.glow).Transparency=.85+i*.029
		end
	end
	self:motes(v(0,35,-109),v(200,42,14),self.salt,true,9,19,1.3)
end

return Set
