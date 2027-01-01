--!strict
-- Who may hurt whom. Pure rules shared by server authority, client lock-on and tests.
export type Role = "Solo" | "Host" | "CoOpPhantom" | "Invader"

export type Side = {
	isPlayer: boolean,
	role: Role?, -- players only
	session: string?, -- players only; nil outside multiplayer
	seeded: boolean?, -- enemies only: allied against invaders as well
}

local Factions = {}

Factions.Capacity = { Host = 1, CoOpPhantom = 2, Invader = 1 }

function Factions.canDamage(attacker: Side, victim: Side): boolean
	if attacker.isPlayer and victim.isPlayer then
		-- PvP only exists inside one session, and only across the invader line.
		if attacker.session == nil or attacker.session ~= victim.session then
			return false
		end
		return (attacker.role == "Invader") ~= (victim.role == "Invader")
	elseif attacker.isPlayer then
		return attacker.role ~= "Invader" or victim.seeded == true
	elseif victim.isPlayer then
		return victim.role ~= "Invader" or attacker.seeded == true
	end
	return false
end

-- Whether a session with these members has room for one more of `role`.
function Factions.hasRoom(roles: { Role }, role: Role): boolean
	local limit = (Factions.Capacity :: any)[role]
	if not limit then
		return false
	end
	local count = 0
	for _, existing in roles do
		if existing == role then
			count += 1
		end
	end
	return count < limit
end

return Factions
