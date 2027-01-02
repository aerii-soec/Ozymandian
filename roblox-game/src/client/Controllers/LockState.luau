--!strict
-- The little state that the lock-on, movement and input controllers share.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Release = require(ReplicatedStorage.Ozymandian.Shared.Config.ReleaseContent)
local Config = require(ReplicatedStorage.Ozymandian.Shared.Config.WorldConfig)
local Factions = require(ReplicatedStorage.Ozymandian.Shared.Multiplayer.Factions)

local LockState = {
	target = nil :: BasePart?,
}

-- Dummies are tagged OZ_Combatant. The Colossus is tagged OZ_Boss instead: the server strips its
-- OZ_Combatant tag because BossAnimator poses it, so both tags have to be searched.
local ENEMY_TAGS = { "OZ_Combatant", "OZ_Boss" }

local function side(player: Player): Factions.Side
	local role, session = player:GetAttribute("OZ_Role"), player:GetAttribute("OZ_Session")
	return {
		isPlayer = true,
		role = (if type(role) == "string" then role else "Solo") :: any,
		session = if type(session) == "string" then session else nil,
	}
end

-- Enemies are always lockable; other players only when the rules let you hurt them.
local function lockable(model: Model): boolean
	if model:GetAttribute("OZ_Encounter")~=Players.LocalPlayer:GetAttribute("OZ_Encounter") then return false end
	if model:GetAttribute("OZ_Hostile") then
		local owner=model:GetAttribute("OZ_Owner")
		return not model:GetAttribute("OZ_Concealed") and not Players.LocalPlayer:GetAttribute("OZ_Arena")
			and (not owner or owner==Players.LocalPlayer.UserId)
	end
	local other = Players:GetPlayerFromCharacter(model)
	if not other then
		return true
	end
	local me = Players.LocalPlayer
	return other ~= me and Factions.canDamage(side(me), side(other))
end

-- Living things you may fight: dummies, husks, the Colossus and hostile players.
function LockState.enemies(): { Model }
	local list: { Model } = {}
	for _, tag in ENEMY_TAGS do
		for _, instance in CollectionService:GetTagged(tag) do
			if instance:IsA("Model") and instance:IsDescendantOf(workspace) and lockable(instance)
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

function LockState.inCombatZone(position: Vector3, range: number?): boolean
	-- Private arenas are outside the public coordinates. Keep ranged controls visible while streaming in.
	if Players.LocalPlayer:GetAttribute("OZ_Encounter") then return true end
	local flat = Vector3.new(position.X - Config.Arena.x, 0, position.Z - Config.Arena.z)
	if Release.legacyCourt and flat.Magnitude <= Config.Arena.radius + Config.CombatZone.courtMargin then
		return true
	end
	for _, arena in Config.BossArenas do
		local away = Vector3.new(position.X - arena.x, 0, position.Z - arena.z)
		if away.Magnitude <= arena.radius then
			return true
		end
	end
	for _, model in LockState.enemies() do
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - position).Magnitude <= (range or Config.CombatZone.enemyRange) then
			return true
		end
	end
	return false
end

return LockState
