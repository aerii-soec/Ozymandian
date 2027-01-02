--!strict
local Players=game:GetService("Players")
local player=Players.LocalPlayer
local Janitor=require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Util.Janitor)
local janitor=Janitor.new()
local Scope={}
local function watch(other:Player)
	if other==player then return end
	local bag=Janitor.new()
	janitor:Add(bag,nil,tostring(other.UserId))
	local saved:{[Instance]:any}={}
	local function hidden():boolean
		local encounter=player:GetAttribute("OZ_Encounter")
		return encounter~=other:GetAttribute("OZ_Encounter") or (not encounter and player:GetAttribute("OZ_Cinematic")==true)
	end
	local function conceal(node:Instance)
		if saved[node]~=nil then return end
		if node:IsA("BasePart") or node:IsA("Decal") then
			saved[node]=node.LocalTransparencyModifier
			node.LocalTransparencyModifier=1
		elseif node:IsA("Humanoid") then
			saved[node]=node.DisplayDistanceType
			node.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
		elseif node:IsA("Trail") or node:IsA("Beam") or node:IsA("ParticleEmitter") or node:IsA("BillboardGui") then
			saved[node]=node.Enabled
			node.Enabled=false
		end
	end
	local function restore()
		for node,value in saved do
			if not node.Parent then continue end
			if node:IsA("BasePart") or node:IsA("Decal") then node.LocalTransparencyModifier=value
			elseif node:IsA("Humanoid") then node.DisplayDistanceType=value
			else (node :: any).Enabled=value end
		end
		table.clear(saved)
	end
	local function refresh()
		local model=other.Character
		if model and hidden() then
			for _,node in model:GetDescendants() do conceal(node) end
		else restore() end
	end
	local function attach(model:Model)
		restore()
		bag:Add(model.DescendantAdded:Connect(function(node) if hidden() then conceal(node) end end),nil,"parts")
		refresh()
	end
	bag:Add(restore)
	bag:Add(player:GetAttributeChangedSignal("OZ_Cinematic"):Connect(refresh))
	bag:Add(player:GetAttributeChangedSignal("OZ_Encounter"):Connect(refresh))
	bag:Add(other:GetAttributeChangedSignal("OZ_Encounter"):Connect(refresh))
	bag:Add(other.CharacterAdded:Connect(attach))
	bag:Add(other.CharacterRemoving:Connect(restore))
	if other.Character then attach(other.Character) end
end
function Scope.Init() end
function Scope.Start()
	janitor:Add(Players.PlayerAdded:Connect(watch))
	janitor:Add(Players.PlayerRemoving:Connect(function(p) janitor:Remove(tostring(p.UserId)) end))
	for _,p in Players:GetPlayers() do watch(p) end
end
function Scope.Destroy() janitor:Cleanup() end
return Scope
