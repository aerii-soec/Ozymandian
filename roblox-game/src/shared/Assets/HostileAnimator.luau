--!strict
-- Cosmetic joints only. The server's query root never follows the attack animation.
local Animator={}
local cache:{[Model]:any}={}
function Animator.forget(model:Instance)
	if model:IsA("Model") then cache[model]=nil end
end
function Animator.clear() table.clear(cache) end
function Animator.pose(model:Model,now:number)
	local root=model.PrimaryPart
	local camera=workspace.CurrentCamera
	if not root or not camera then return end
	local distance=(camera.CFrame.Position-root.Position).Magnitude
	if distance>180 then return end
	local data=cache[model]
	if not data then
		data={joints={},last=0,pos=root.Position}
		for _,motor in model:GetDescendants() do
			if motor:IsA("Motor6D") then table.insert(data.joints,motor) end
		end
		cache[model]=data
	end
	if now-data.last<(if distance>75 then 0.1 else 1/30) then return end
	local moving=(root.Position-data.pos).Magnitude>0.025
	data.last,data.pos=now,root.Position
	local kind=model:GetAttribute("OZ_Hostile")
	local state=model:GetAttribute("OZ_AI")
	local elapsed=math.max(0,workspace:GetServerTimeNow()-(model:GetAttribute("OZ_AIAt") or 0))
	local wind=state=="Tell"
	local active=state=="Active"
	local prone=state=="Stagger" or state=="Dead"
	local step=math.sin(now*11)*(if moving then 0.51 else 0.05)
	local draw=if wind then math.min(1,elapsed*3) elseif active then -0.8 else 0
	for _,joint in data.joints do
		if not joint.Parent then continue end
		local name=joint.Name
		local sign=if name:sub(-1)=="L" then -1 else 1
		if name=="OzRecoil" then
			local dip=if kind=="sand_husk" and model:GetAttribute("OZ_Concealed") then -5
				elseif state=="Reveal" and kind=="sand_husk" then -5*math.max(0,1-elapsed*1.5)
				elseif prone then -1.45 elseif state=="Recovery" then -0.45 else 0.065*math.sin(now*4)
			local tilt=if prone then -0.86 elseif kind=="brass_scarab" and state=="Recovery" then math.pi
				elseif wind and kind=="sunscorched_cavalier" then 0.58 elseif kind=="dune_stalker" and model:GetAttribute("OZ_Concealed") then math.pi else 0
			if not wind and not prone and state~="Recovery" and not active and model:GetAttribute("OZ_Concealed") and kind=="false_idol" then dip=0 end
			if not wind or kind=="sunscorched_cavalier" then
				joint.Transform=CFrame.new(0,dip,0)*CFrame.Angles(tilt+(if active then -0.33 else 0),if active then -0.5 else 0,0)
			end
		elseif name:sub(1,4)=="Wing" then
			local flap=if state=="Recovery" or prone then -0.55 else math.sin(now*9)*0.52
			joint.Transform=CFrame.Angles(0,0,sign*flap)
		elseif name:sub(1,3)=="Arm" then
			joint.Transform=CFrame.Angles(1.37*draw-sign*step,sign*draw*0.28,sign*math.abs(draw)*0.56)
		else joint.Transform=CFrame.Angles(sign*step,0,0) end
	end
end
return Animator
