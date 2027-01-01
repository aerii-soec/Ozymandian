--!strict
-- The arithmetic behind the server's anti-cheat. Pure, so every threshold is unit tested.
local Config = require(script.Parent.Parent.Config.CombatConfig)
local SM = require(script.Parent.Parent.Combat.CharacterStateMachine)

local IntegrityRules = {}

IntegrityRules.SpeedTolerance = 1.35
IntegrityRules.SpeedSlack = 6 -- studs of latency jitter per window
IntegrityRules.TeleportDistance = 60 -- one window; nothing legitimate moves this far
IntegrityRules.FlySeconds = 3 -- airborne without falling
IntegrityRules.AttackBurst = 14 -- attack packets allowed inside AttackWindow
IntegrityRules.AttackWindow = 2
IntegrityRules.KickScore = 30
IntegrityRules.RecoveryBuffer = 0.12 -- how early a locked action may be queued (jitter allowance)
IntegrityRules.ScoreDecay = 0.5 -- points per second

local RELEASE: { [string]: boolean } = { HeavyRelease = true, BlockEnd = true, SprintEnd = true, SprintStart = true }
local ATTACKS: { [string]: boolean } = { Light = true, HeavyStart = true, Art = true }

function IntegrityRules.isAttack(intent: string): boolean
	return ATTACKS[intent] == true
end

-- A reason to refuse the packet outright, or nil. Stun, stagger and early recovery accept nothing;
-- queueing only opens shortly before an action becomes legal. The client applies the same rule, so
-- a legitimate player never predicts something the server will refuse.
function IntegrityRules.rejectReason(m: SM.Machine, intent: string, now: number): string?
	if RELEASE[intent] then
		return nil
	end
	if m.state == "Dead" then
		return "Dead"
	end
	local elapsed = now - m.enteredAt
	if m.state == "Staggered" and m.duration - elapsed > IntegrityRules.RecoveryBuffer then
		return "Stagger"
	end
	if m.state == "Blocking" and m.action == "Stun" and intent ~= "Dodge" and m.duration - elapsed > IntegrityRules.RecoveryBuffer then
		return "Stun"
	end
	if SM.isAttacking(m) and m.action and not SM.canStart(m, intent :: SM.Intent, now) then
		local attack = Config.Attacks[m.action]
		local chainAt = m.startup + (attack.active + attack.recovery * Config.Combo.cancelPoint) / m.speed
		local recoveryAt = m.startup + attack.active / m.speed
		if elapsed > recoveryAt and elapsed < chainAt - IntegrityRules.RecoveryBuffer then
			return "Recovery"
		end
	end
	return nil
end

-- Furthest a character may legitimately travel horizontally in `seconds`.
function IntegrityRules.maxDistance(topSpeed: number, seconds: number): number
	return topSpeed * seconds * IntegrityRules.SpeedTolerance + IntegrityRules.SpeedSlack
end

-- Records an attack packet; true when the rate is impossible for a human using the real client.
function IntegrityRules.attackFlood(times: { number }, now: number): boolean
	table.insert(times, now)
	while times[1] and times[1] < now - IntegrityRules.AttackWindow do
		table.remove(times, 1)
	end
	return #times > IntegrityRules.AttackBurst
end

function IntegrityRules.addScore(score: number, since: number, points: number): number
	return math.max(0, score - since * IntegrityRules.ScoreDecay) + points
end

return IntegrityRules
