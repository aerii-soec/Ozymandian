--!strict
-- The phase state machine. Pure logic: it only moves forward, and picks moves from the live phase.
local Types = require(script.Parent.BossTypes)

local BossPhase = {}

function BossPhase.new(phases: { Types.Phase }): Types.PhaseMachine
	assert(#phases > 0 and phases[1].threshold >= 1, "the first phase must start at full health")
	for i = 2, #phases do
		assert(phases[i].threshold < phases[i - 1].threshold, "phase thresholds must descend")
	end
	return { phases = phases, index = 1 }
end

function BossPhase.current(machine: Types.PhaseMachine): Types.Phase
	return machine.phases[machine.index]
end

-- Health may not fall past this in one blow, so that no phase is ever skipped.
function BossPhase.floor(machine: Types.PhaseMachine): number
	local upcoming = machine.phases[machine.index + 1]
	return if upcoming then upcoming.threshold else 0
end

-- Returns the phase just entered, or nil.
function BossPhase.advance(machine: Types.PhaseMachine, fraction: number): Types.Phase?
	local upcoming = machine.phases[machine.index + 1]
	if upcoming and fraction <= upcoming.threshold + 1e-6 then
		machine.index += 1
		return upcoming
	end
	return nil
end

function BossPhase.reset(machine: Types.PhaseMachine)
	machine.index = 1
end

-- Weighted choice among moves that are off cooldown and in range. `roll` is in [0, 1).
function BossPhase.choose(
	machine: Types.PhaseMachine, distance: number, cooldowns: { [string]: number }, previous: Types.Move?, now: number, roll: number
): Types.Move?
	local options: { Types.Move } = {}
	local weights: { number } = {}
	local total = 0
	for _, move in BossPhase.current(machine).moveset do
		if distance >= move.minRange and distance <= move.maxRange and now >= (cooldowns[move.name] or 0) then
			-- repeating the same move is allowed but unlikely, so patterns stay readable
			local weight = if move == previous then move.weight * 0.35 else move.weight
			table.insert(options, move)
			table.insert(weights, weight)
			total += weight
		end
	end
	local pick = roll * total
	for i, move in options do
		pick -= weights[i]
		if pick < 0 then
			return move
		end
	end
	return options[#options]
end

return BossPhase
