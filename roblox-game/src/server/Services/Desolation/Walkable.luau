--!strict
-- Stage actors, loot and ground spawns belong on the terrain even inside buildings.
-- The playable roof and the floor beneath it are deliberately different surfaces.
local Dune=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.World.DuneMath)
local terrain=RaycastParams.new()
terrain.FilterType=Enum.RaycastFilterType.Include
terrain.FilterDescendantsInstances={workspace.Terrain}
return function(x:number,z:number,layer:string?):number
	if layer=="Vault" then return -11 end
	local hit=workspace:Raycast(Vector3.new(x,48,z),Vector3.new(0,-72,0),terrain)
	return if hit and hit.Instance==workspace.Terrain then hit.Position.Y else Dune.ground(x,z)
end
