-- Costume catalogue for the five non-combat witnesses. The quest services
-- retain ownership of placement, dialogue registration and story state.
local Actor=require(script.Parent.R6Actor)
local C,R,v,rgb=CFrame.new,CFrame.Angles,Vector3.new,Color3.fromRGB
local metal,cloth,wood=Enum.Material.Metal,Enum.Material.Fabric,Enum.Material.Wood
local dark=rgb(43,33,34)
local Witness={}

function Witness.make(id,name,ground,coat,accent)
	local scale=if id=="Kaelen" then 1.15 elseif id=="Vael" then .91 else 1
	local a=Actor.new(name,ground,scale,coat,coat:Lerp(dark,.47))
	a:features()
	a:uniform(accent)
	local head,torso=a.head,a.torso
	local function wear(limb,label,frame,size,tone,material)
		return a:wear(limb,label,frame,size,tone,material or cloth)
	end
	-- Keep the pole attached to the hand. Only the torso is a talk target.
	local function pole(side,label,height,color)
		local lift=.36
		a:arm(side,lift,.035)
		local grip=C(0,-.78,-.47)*R(-lift,0,-side*.035)
		local arm=a.arms[side]
		wear(arm,label,grip*C(0,height/2-2.45,0),v(.145,height,.145),color,wood)
		return arm,grip*C(0,height-2.45,0)
	end
	if id=="Mika" then
		wear(head,"Hood",C(0,.52,.11),v(1.45,.83,1.34),coat)
		wear(head,"Blindfold",C(0,.04,-.05),v(1.41,.25,1.28),rgb(27,23,46))
		local arm,tip=pole(1,"Staff",5.4,accent)
		wear(arm,"Star",tip*R(0,0,math.pi/4),v(.43,.43,.25),accent,Enum.Material.Neon)
		for side=-1,1,2 do
			wear(torso,"Stole",C(.68*side,.09,-.55),v(.26,1.81,.1),accent)
		end
	elseif id=="Kaelen" then
		local arm,tip=pole(-1,"Halberd",6.5,dark)
		wear(arm,"Axe",tip*C(-.28,-.52,0)*R(0,0,.28),v(.72,.93,.17),accent,metal)
		wear(arm,"Spear",tip*R(0,0,math.pi/4),v(.44,.44,.15),accent,metal)
		wear(head,"Helm",C(0,.45,0),v(1.49,.55,1.46),dark,metal)
		wear(head,"Visor",C(0,.23,-.11),v(1.54,.15,1.43),accent,metal)
		for side=-1,1,2 do
			wear(a.arms[side],"Pauldron",C(0,.78,0),v(1.19,.61,1.32),accent,metal)
			wear(head,"Cheek guard",C(.65*side,-.11,0),v(.2,.86,1.21),dark,metal)
		end
	elseif id=="Vael" then
		wear(torso,"Pack",C(0,.12,1.02),v(1.94,2.31,1.05),rgb(87,54,33),wood)
		wear(head,"Headwrap",C(0,.41,0),v(1.45,.6,1.37),coat)
		wear(head,"Scarf",C(0,-.34,0),v(1.46,.54,1.37),dark)
		for side=-1,1,2 do
			wear(torso,"Strap",C(.68*side,.15,-.53),v(.17,1.86,.11),dark)
			wear(torso,"Buckle",C(.68*side,.05,-.62),v(.25,.21,.06),accent,metal)
		end
	elseif id=="Maiden" then
		wear(head,"Veil",C(0,-.38,.63),v(1.53,2.17,.2),coat)
		wear(head,"Circlet",C(0,.35,0),v(1.39,.22,1.36),accent,metal)
		for j=1,16 do
			local angle=math.pi*j/8
			wear(head,"Halo",C(0,.23,.89)*R(0,0,angle)*C(0,1.03,0),v(.42,.064,.065),accent,Enum.Material.Neon)
		end
	else
		wear(head,"Hood",C(0,.35,.12),v(1.48,.85,1.51),coat)
		wear(torso,"Scarf",C(0,.88,0),v(2.19,.44,1.24),accent)
		wear(torso,"Satchel",C(.72,-.76,-.7),v(.77,.76,.4),dark)
		wear(torso,"Map case",C(0,0,.81)*R(0,0,.72),v(.42,3,.42),accent,wood)
	end
	a.torso.CanQuery=true
	return a.model,a.torso
end

return Witness
