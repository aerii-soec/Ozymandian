-- Run from the Studio server command bar in a fresh local Play session, before opening shortcuts.
-- Checks no-jump navmesh access to interactions. The dash gap and weather cache grants need separate tests.
local paths=game:GetService("PathfindingService")
local filter=RaycastParams.new()
filter.FilterType=Enum.RaycastFilterType.Include
filter.FilterDescendantsInstances={workspace.Terrain}
local function floor(x,z)
	local result=workspace:Raycast(Vector3.new(x,55,z),Vector3.new(0,-90,0),filter)
	return assert(result,"Missing terrain").Position.Y
end
local failures={}
local tested=0
local v=Vector3.new
local function route(id,a,b)
	local path=paths:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=false,WaypointSpacing=6})
	tested+=1
	-- Targets can have solid bases. Try several standing points within use range of the same layer.
	for _,delta in {v(0,0,0),v(4,0,0),v(-4,0,0),v(0,0,4),v(0,0,-4)} do
		local dest=b+delta
		if (a-dest).Magnitude<1 then path:Destroy() return end
		path:ComputeAsync(a,dest)
		if path.Status==Enum.PathStatus.Success then
			local points=path:GetWaypoints()
			local last=points[#points]
			if last and math.abs(last.Position.Y-b.Y)<5 and (last.Position-b).Magnitude<7 then path:Destroy() return end
		end
	end
	table.insert(failures,id)
	path:Destroy()
end
local spawn=v(16,3,16)
for _,o in game:GetService("CollectionService"):GetTagged("OZ_Interact") do
	local id=o:GetAttribute("OZ_Id")
	local pos=o.Position
	local k=o:GetAttribute("OZ_Kind")
	if k=="Loot" or k=="Door" or k=="Monolith" or k=="Inscription" or k=="Fog" then
		if id=="Loot:Route:16" then continue end
		local x,z=pos.X,pos.Z
		if k=="Monolith" then z+=6 elseif id=="Door:SunkenGate" then x+=5
		elseif k=="Door" then z+=if z<0 then -3 else 3
		elseif k=="Fog" then x+=if x>0 then -8 else 8 end
		local y=if id=="Loot:Route:1" then 16 else floor(x,z)
		route(id,spawn,v(x,y+3,z))
	end
end
for _,pos in require(game.ReplicatedStorage.Ozymandian.Shared.Config.Districts).Camps do route("camp "..tostring(pos),spawn,pos+v(4,3,4)) end
for _,m in workspace.Monuments:GetChildren() do route(m.Name,spawn,m.PromptPoint.Position) end
for _,m in workspace.OzNPCs:GetChildren() do route(m.Name,spawn,m:GetPivot().Position+v(0,1,0)) end
route("Fortress north",v(218,3,0),v(218,3,115))
route("Fortress west",v(163,3,62),v(243,19,25))
route("Vault",v(-92,3,235),v(-92,3,421))
route("Roof",v(-27,3,330),v(-92,7.5,330))
return tested.." paths, "..#failures.." failures: "..table.concat(failures,", ")
