--!strict
-- Spatial feasibility. Packet shape and rate are already enforced by NetworkBridge; this checks the world.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Ozymandian.Shared
local Config = require(Shared.Config.CombatConfig)
local EquipLoad = require(Shared.Config.EquipLoadConfig)
local Types = require(Shared.Types.GameTypes)

export type Record = {
	checkPos: Vector3, -- last position that was reachable
	goodTime: number, -- when it was recorded
	checkTime: number, -- last evaluation
	burstUntil: number,
	strikes: number,
}

local GROUND_SLACK = 6 -- studs of leeway for slopes and latency

local ValidationService = {}

function ValidationService.newRecord(position: Vector3, now: number): Record
	return { checkPos = position, goodTime = now, checkTime = now, burstUntil = 0, strikes = 0 }
end

-- Flat unit direction, or nil for "no input".
function ValidationService.direction(dir: Vector3?): Vector3?
	if not dir then
		return nil
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude <= 0.1 then
		return nil
	end
	return flat.Unit
end

function ValidationService.groundBelow(character: Model, humanoid: Humanoid, root: BasePart): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local reach = root.Size.Y / 2 + humanoid.HipHeight + GROUND_SLACK
	return workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params)
end

-- Horizontal speed check against the player's load tier; snaps back after two consecutive violations.
function ValidationService.movement(
	record: Record, character: Model, humanoid: Humanoid, root: BasePart, tier: Types.EquipLoadTier, now: number
)
	if now - record.checkTime < 0.5 then
		return
	end
	record.checkTime = now
	local delta = root.Position - record.checkPos
	local distance = Vector3.new(delta.X, 0, delta.Z).Magnitude
	local top = if now < record.burstUntil then Config.Slide.startSpeed else EquipLoad.Tiers[tier].sprint
	if distance > top * (now - record.goodTime) * 1.35 + 6 and not humanoid.SeatPart then
		-- The baseline does not advance, so an impossible jump never becomes the new "good" position.
		record.strikes += 1
		if record.strikes < 2 then
			return
		end
		character:PivotTo(root.CFrame.Rotation + record.checkPos)
	else
		record.checkPos = root.Position
	end
	record.goodTime = now
	record.strikes = 0
end

return ValidationService
