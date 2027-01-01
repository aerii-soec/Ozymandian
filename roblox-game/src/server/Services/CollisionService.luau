--!strict
-- Collision groups. Characters never push each other, enemies or phantoms; all of them still stand on the world.
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage.Ozymandian.Shared.Util.Janitor)

local CollisionService = {}

CollisionService.Players = "OzPlayers"
CollisionService.Enemies = "OzEnemies"
CollisionService.Phantoms = "OzPhantoms" -- spectral / invaded / summoned figures

-- Enemy-enemy and everything-world stay collidable.
local SEPARATE = {
	{ "OzPlayers", "OzPlayers" },
	{ "OzPlayers", "OzEnemies" },
	{ "OzPlayers", "OzPhantoms" },
	{ "OzEnemies", "OzPhantoms" },
	{ "OzPhantoms", "OzPhantoms" },
}

function CollisionService.Init()
	for _, name in { CollisionService.Players, CollisionService.Enemies, CollisionService.Phantoms } do
		PhysicsService:RegisterCollisionGroup(name)
	end
	for _, pair in SEPARATE do
		PhysicsService:CollisionGroupSetCollidable(pair[1], pair[2], false)
	end
end

-- Applies a group to a model, including parts added later (accessories, weapons, streaming).
function CollisionService.assign(model: Model, group: string, janitor: Janitor.Janitor)
	local function apply(instance: Instance)
		if instance:IsA("BasePart") then
			instance.CollisionGroup = group
		end
	end
	janitor:Add(model.DescendantAdded:Connect(apply))
	for _, descendant in model:GetDescendants() do
		apply(descendant)
	end
end

return CollisionService
