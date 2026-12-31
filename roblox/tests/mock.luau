-- Minimal Roblox mock: just enough to run the shared + server modules in the Luau CLI
local V3 = {}
local function v3(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0,__t="Vector3"},V3) end
V3.__index = function(s,k)
	if k=="Magnitude" then return math.sqrt(s.X*s.X+s.Y*s.Y+s.Z*s.Z)
	elseif k=="Unit" then local m=s.Magnitude; return v3(s.X/m,s.Y/m,s.Z/m)
	elseif k=="Dot" then return function(a,b) return a.X*b.X+a.Y*b.Y+a.Z*b.Z end
	elseif k=="Lerp" then return function(a,b,t) return v3(a.X+(b.X-a.X)*t,a.Y+(b.Y-a.Y)*t,a.Z+(b.Z-a.Z)*t) end end
	return nil
end
V3.__add=function(a,b) return v3(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
V3.__sub=function(a,b) return v3(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
V3.__unm=function(a) return v3(-a.X,-a.Y,-a.Z) end
V3.__mul=function(a,b) if type(a)=="number" then a,b=b,a end; return v3(a.X*b,a.Y*b,a.Z*b) end
V3.__div=function(a,b) return v3(a.X/b,a.Y/b,a.Z/b) end
Vector3={new=v3,zero=v3(0,0,0)}
Vector2={new=function(x,y) return {X=x or 0,Y=y or 0,Magnitude=math.sqrt((x or 0)^2+(y or 0)^2)} end}
Vector2.zero=Vector2.new(0,0)
CFrame={new=function(p) return {Position=p} end, lookAt=function(p) return {Position=p} end}
typeof=function(v) if type(v)=="table" and rawget(v,"__t") then return v.__t end return type(v) end

Mock = { inSim=false, errors={}, sent={}, rays={} }
function Mock.signal() local c={}; return {Connect=function(_,f) table.insert(c,f) end, Fire=function(_,...) for _,f in c do f(...) end end} end
local I={}
I.__index=function(s,k)
	if I[k] then return I[k] end
	if k=="Position" and s.CFrame then return s.CFrame.Position end
	return s.children[k]
end
function Mock.inst(class,name,parent)
	local o=setmetatable({ClassName=class,Name=name,attrs={},children={},order={},__t="Instance"},I)
	if parent then rawset(parent.children,name,o); table.insert(parent.order,o); o.Parent=parent end
	return o
end
function I:IsA(c) return self.ClassName==c or (c=="BasePart" and self.ClassName=="Part") end
function I:FindFirstChild(n) return self.children[n] end
I.WaitForChild=I.FindFirstChild
function I:GetChildren() return table.clone(self.order) end
function I:GetAttribute(n) return self.attrs[n] end
function I:SetAttribute(n,v) self.attrs[n]=v end
function I:FireClient(p,m) if Mock.inSim then table.insert(Mock.errors,"remote fired inside simulation") end; table.insert(Mock.sent,m) end
function I:FireAllClients(m) self:FireClient(nil,m) end

workspace=Mock.inst("Workspace","Workspace")
Mock.playerList={}
local players={GetPlayers=function() return table.clone(Mock.playerList) end,
	GetPlayerByUserId=function(_,id) for _,p in Mock.playerList do if p.UserId==id then return p end end return nil end}
local rs=Mock.inst("ReplicatedStorage","ReplicatedStorage")
local remotes=Mock.inst("Folder","Remotes",rs); Mock.inst("RemoteEvent","CombatFeedbackRemote",remotes)
local PostSim=Mock.signal(); Mock.PostSim=PostSim
local services={Players=players,ReplicatedStorage=rs,RunService={PostSimulation=PostSim,IsServer=function() return true end,IsClient=function() return false end}}
game={GetService=function(_,n) return services[n] end}
RaycastParams={new=function() return {} end}
Enum={RaycastFilterType={Exclude="Exclude",Include="Include"}}
-- A raycast hits a teammate body (CanCollide=true, so CanQuery=false is ignored) unless filtered out
rawset(workspace,"Raycast",function(_,o,d,params)
	local f=params.FilterDescendantsInstances
	for _,p in Mock.playerList do
		if Mock.bodyInWay==p then
			local listed=table.find(f,p.Character)~=nil
			if (params.FilterType=="Exclude" and not listed) or (params.FilterType=="Include" and listed) then return {Position=o} end
		end
	end
	return nil
end)
