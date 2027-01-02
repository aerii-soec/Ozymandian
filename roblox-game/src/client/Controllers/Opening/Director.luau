-- Private, disposable sets. CinematicController remains the only camera owner.
local Players=game:GetService("Players")
local Lighting=game:GetService("Lighting")
local Set=require(script.Parent.Set)
local Empire=require(script.Parent.Empire)
local Ruin=require(script.Parent.Ruin)
local Awakening=require(script.Parent.Awakening)
local Sound=require(script.Parent.Parent.SoundController)
local Director={}
local v,rgb,uv=Vector3.new,Color3.fromRGB,UDim2.fromScale
local builders={bell=Empire.bell,capital=Empire.capital,balcony=Empire.balcony,oath=Empire.oath,
	fracture=Ruin.fracture,silence=Ruin.silence,tomb=Awakening.tomb,name=Awakening.name,road=Awakening.road}
-- time of day, brightness, fill, tint, contrast, saturation
local palette={
	bell={19,.35,rgb(22,17,17),rgb(255,221,171),.26,-.12},
	capital={16.8,3.3,rgb(110,76,63),rgb(255,224,184),.17,.12},
	balcony={17,2.45,rgb(73,57,58),rgb(255,235,213),.23,.05},
	oath={18.5,.63,rgb(58,39,37),rgb(255,225,183),.21,.07},
	fracture={17.8,1.42,rgb(96,63,55),rgb(255,210,173),.28,-.14},
	silence={16.55,2.54,rgb(132,105,90),rgb(255,225,205),.16,-.36},
	tomb={19.7,.23,rgb(37,26,25),rgb(255,227,198),.22,-.12},
	name={21.2,.19,rgb(12,33,41),rgb(183,244,255),.21,.09},
	road={16.6,3,rgb(112,85,75),rgb(255,233,206),.12,-.09},
}
local function smooth(t)
	t=math.clamp(t,0,1)
	return t*t*(3-2*t)
end

local function captions(maid,player)
	local gui=maid:Add(Instance.new("ScreenGui"))
	gui.Name,gui.DisplayOrder,gui.ResetOnSpawn="OzPrologue",7,false
	gui.IgnoreGuiInset=true
	gui:SetAttribute("OZ_Story",true)
	gui.Parent=player.PlayerGui
	local fade=Instance.new("Frame")
	fade.BorderSizePixel,fade.BackgroundColor3,fade.Size=0,Color3.new(),uv(1,1)
	fade.Parent=gui
	local function lettering(pos,size,limit)
		local text=Instance.new("TextLabel")
		text.BackgroundTransparency=1
		text.AnchorPoint=Vector2.new(.5,.5)
		text.Position,text.Size=pos,size
		text.Text,text.Font,text.TextScaled,text.TextWrapped="",Enum.Font.Antique,true,true
		text.TextColor3=rgb(255,245,221)
		text.TextStrokeColor3=rgb(18,10,8)
		text.TextStrokeTransparency=.24
		text.ZIndex=3
		text.Parent=gui
		local constraint=Instance.new("UITextSizeConstraint")
		constraint.MaxTextSize=limit
		constraint.MinTextSize=9
		constraint.Parent=text
		return text
	end
	local subtitle=lettering(uv(.5,.811),uv(.76,.105),28)
	local title=lettering(uv(.5,.735),uv(.72,.128),94)
	title.Text="OZYMANDIAN"
	title.TextWrapped=false
	title.TextTransparency,title.TextStrokeTransparency=1,1
	local gilding=Instance.new("UIGradient")
	gilding.Rotation=90
	gilding.Color=ColorSequence.new({
		ColorSequenceKeypoint.new(0,rgb(242,165,63)),ColorSequenceKeypoint.new(.38,rgb(255,245,176)),
		ColorSequenceKeypoint.new(.59,rgb(224,149,51)),ColorSequenceKeypoint.new(1,rgb(151,84,36))})
	gilding.Parent=title
	local rules={}
	for _,side in {-1,1} do
		for j=1,2 do
			local rule=Instance.new("Frame")
			rule.AnchorPoint=Vector2.new(.5,.5)
			rule.Size=if j==1 then UDim2.new(.22,0,0,1) else UDim2.fromOffset(6,6)
			rule.Position=uv(.5+side*(if j==1 then .144 else .017),.813)
			rule.Rotation=if j==1 then 0 else 45
			rule.BackgroundColor3,rule.BackgroundTransparency,rule.BorderSizePixel=Set.gold,1,0
			rule.Parent=gui
			table.insert(rules,rule)
		end
	end
	return function(row,t,black)
		fade.BackgroundTransparency=1-black
		local name=row.set=="name"
		subtitle.Position=if name then uv(.5,.248) else uv(.5,.811)
		local copy,alpha="",0
		for i,line in row.lines do
			if t>=line[1] then
				local following=row.lines[i+1]
				local stop=if following then following[1] else row[1]-.12
				copy=line[2]
				alpha=smooth((t-line[1])/.48)*smooth((stop-t)/.48)
			end
		end
		subtitle.Text=copy
		subtitle.TextTransparency=1-alpha
		subtitle.TextStrokeTransparency=1-.82*alpha
		local reveal=if name then smooth((t-2.35)/1.24)*smooth((6.94-t)/.65) else 0
		title.TextTransparency=1-reveal
		title.TextStrokeTransparency=1-.75*reveal
		title.Size=uv(.66+.055*reveal,.12+.008*reveal)
		for _,rule in rules do rule.BackgroundTransparency=1-reveal end
	end
end

function Director.make(folder,rows,focus,maid)
	local player=Players.LocalPlayer
	local origin=v(0,1650,0)
	local draw=captions(maid,player)
	local grade=maid:Add(Instance.new("ColorCorrectionEffect"))
	grade.Name,grade.Parent="The Sundering",workspace.CurrentCamera
	local bloom=maid:Add(Instance.new("BloomEffect"))
	bloom.Size,bloom.Threshold,bloom.Intensity=32,1.25,.32
	bloom.Parent=workspace.CurrentCamera
	local oldLight={ClockTime=Lighting.ClockTime,Brightness=Lighting.Brightness,Ambient=Lighting.Ambient,OutdoorAmbient=Lighting.OutdoorAmbient,
		ExposureCompensation=Lighting.ExposureCompensation}
	local sky=Lighting:FindFirstChildOfClass("Sky")
	local celestial=sky and sky.CelestialBodiesShown
	local air=Lighting:FindFirstChildOfClass("Atmosphere")
	local oldDensity=air and air.Density
	local live=false
	local function restore()
		if live then return end
		live=true
		player:SetAttribute("OZ_MemoryStage",nil)
		for key,value in oldLight do Lighting[key]=value end
		if sky and sky.Parent then sky.CelestialBodiesShown=celestial end
		if air and air.Parent then air.Density=oldDensity end
		grade.Enabled,bloom.Enabled=false,false
		folder:ClearAllChildren()
	end
	maid:Add(restore)
	player:SetAttribute("OZ_MemoryStage",true)
	if sky then sky.CelestialBodiesShown=false end
	if air then air.Density=.14 end
	Lighting.ExposureCompensation=0
	local shots={}
	for _,row in rows do
		local r=row.rail
		table.insert(shots,{duration=row[1],p0=origin+r[1],p1=origin+r[2],p2=origin+r[3],p3=origin+r[4],
			lookFrom=origin+row.aim[1],lookTo=origin+row.aim[2],fov=row.lens})
	end
	-- Remain silent through the final cut back to the playable world.
	Sound.silenceOpening(true)
	player:SetAttribute("OZ_SilentOpening",true)
	maid:Add(function()
		Sound.silenceOpening(false)
		player:SetAttribute("OZ_SilentOpening",nil)
	end)
	local active,motion=0,nil
	local function animate(i,eased,t)
		local row=rows[i]
		if active~=i then
			active=i
			folder:ClearAllChildren()
			local p=palette[row.set]
			Lighting.ClockTime,Lighting.Brightness=p[1],p[2]
			Lighting.Ambient,Lighting.OutdoorAmbient=p[3],p[3]
			grade.TintColor,grade.Contrast,grade.Saturation=p[4],p[5],p[6]
			local set=Set.new(folder,origin,row.set)
			motion=builders[row.set](set)
		end
		local black=1-smooth(t/(if i==1 then 1.35 else .36))*smooth((row[1]-t)/.39)
		if row.set=="road" then
			black=math.max(1-smooth(t/.43),1-smooth(math.abs(t-3.24)/.45))
			if t>=3.24 then
				restore()
				draw(row,t,black)
				local char=player.Character
				local root=char and char:FindFirstChild("HumanoidRootPart")
				local target=if root then root.Position else focus
				local blend=smooth((t-3.24)/1.76)
				return target+v(0,2.65+.85*blend,8+2*blend),target+v(0,1.35,-2+2*blend),55+15*blend
			end
		end
		draw(row,t,black)
		motion(t)
	end
	return shots,animate
end
return Director
