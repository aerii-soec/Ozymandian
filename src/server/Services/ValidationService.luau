--!strict
-- Remote sanitising, rate limiting and movement sanity checks.
local Config = require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Config.CombatConfig)
local Machine = require(game:GetService("ReplicatedStorage").Ozymandian.Shared.Combat.CharacterStateMachine)

export type Record = {
	tokens: number,
	refill: number,
	checkPos: Vector3,
	checkTime: number,
	burstUntil: number,
	strikes: number,
}

local INTENTS: { [string]: boolean } = {
	Light = true, HeavyStart = true, HeavyRelease = true, Dodge = true, Slide = true,
	BlockStart = true, BlockEnd = true, SprintStart = true, SprintEnd = true,
}
-- Releases always pass the rate limit so that nothing can stick "held".
local RELEASES: { [string]: boolean } = { HeavyRelease = true, BlockEnd = true, SprintEnd = true }

local MAX_TOKENS = 30
local REFILL_PER_SECOND = 20

local ValidationService = {}

function ValidationService.newRecord(position: Vector3, now: number): Record
	return { tokens = MAX_TOKENS, refill = now, checkPos = position, checkTime = now, burstUntil = 0, strikes = 0 }
end

function ValidationService.action(record: Record, root: BasePart, intent: unknown, dir: unknown, seq: unknown, now: number): (Machine.Intent?, Vector3, number)
	local fallback = -root.CFrame.LookVector
	if type(intent) ~= "string" or not INTENTS[intent] then
		return nil, fallback, 0
	end
	record.tokens = math.min(MAX_TOKENS, record.tokens + (now - record.refill) * REFILL_PER_SECOND)
	record.refill = now
	if not RELEASES[intent] then
		if record.tokens < 1 then
			return nil, fallback, 0
		end
		record.tokens -= 1
	end

	local direction = fallback
	if typeof(dir) == "Vector3" then
		local flat = Vector3.new(dir.X, 0, dir.Z)
		local magnitude = flat.Magnitude
		if magnitude == magnitude and magnitude > 0.1 and magnitude < 10 then -- x == x rejects NaN
			direction = flat.Unit
		end
	end
	local sequence = 0
	if type(seq) == "number" and seq == seq and seq >= 0 and seq < 2 ^ 31 then
		sequence = math.floor(seq)
	end
	return intent :: any, direction, sequence
end

-- Horizontal speed check; snaps back after two consecutive violations.
function ValidationService.movement(record: Record, character: Model, humanoid: Humanoid, root: BasePart, now: number)
	local dt = now - record.checkTime
	if dt < 0.5 then
		return
	end
	local delta = root.Position - record.checkPos
	local distance = Vector3.new(delta.X, 0, delta.Z).Magnitude
	local top = if now < record.burstUntil then Config.Slide.startSpeed else Config.Move.sprint
	if distance > top * dt * 1.35 + 6 and not humanoid.SeatPart then
		record.strikes += 1
		if record.strikes >= 2 then
			character:PivotTo(root.CFrame.Rotation + record.checkPos)
			record.strikes = 0
			record.checkTime = now
			return
		end
	else
		record.strikes = 0
	end
	record.checkPos = root.Position
	record.checkTime = now
end

return ValidationService
