--!strict
-- The little state that the lock-on, movement and input controllers share.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Ozymandian.Shared.Config.WorldConfig)

local LockState = {
	target = nil :: BasePart?,
}

-- Dummies are tagged OZ_Combatant. The Colossus is tagged OZ_Boss instead: the server strips its
-- OZ_Combatant tag because BossAnimator poses it, so both tags have to be searched.
local ENEMY_TAGS = { "OZ_Combatant", "OZ_Boss" }

-- Living non-player combatants: the dummies and the Colossus.
function LockState.enemies(): { Model }
	local list: { Model } = {}
	for _, tag in ENEMY_TAGS do
		for _, instance in CollectionService:GetTagged(tag) do
			if instance:IsA("Model") and instance:IsDescendantOf(workspace) and not Players:GetPlayerFromCharacter(instance)
				and not table.find(list, instance) then
				local humanoid = instance:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 then
					table.insert(list, instance)
				end
			end
		end
	end
	return list
end

function LockState.inCombatZone(position: Vector3): boolean
	local flat = Vector3.new(position.X - Config.Arena.x, 0, position.Z - Config.Arena.z)
	if flat.Magnitude <= Config.Arena.radius + Config.CombatZone.courtMargin then
		return true
	end
	for _, model in LockState.enemies() do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - position).Magnitude <= Config.CombatZone.enemyRange then
			return true
		end
	end
	return false
end

return LockState
