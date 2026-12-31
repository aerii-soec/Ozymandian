--!strict
--[[
	HitDetectionMath.luau
	Pure mathematical melee hit-detection & damage/Fracture formulas (T-03).
	Strictly separated from Roblox engine queries (WorldRoot:Raycast stays outside).
]]

local CombatConfig = require(script.Parent.Parent.Config.CombatConfig)
local CombatTypes = require(script.Parent.CombatTypes)

export type TargetCapsule = CombatTypes.TargetCapsule
export type SweptHitQuery = CombatTypes.SweptHitQuery
export type SweptHitResult = CombatTypes.SweptHitResult
export type WeaponId = CombatTypes.WeaponId

local HitDetectionMath = {}

function HitDetectionMath.isFiniteNumber(n: any): boolean
	return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

function HitDetectionMath.isFiniteVector3(v: any): boolean
	return typeof(v) == "Vector3"
		and HitDetectionMath.isFiniteNumber(v.X)
		and HitDetectionMath.isFiniteNumber(v.Y)
		and HitDetectionMath.isFiniteNumber(v.Z)
end

function HitDetectionMath.safeHorizontalUnit(v: Vector3, fallback: Vector3): Vector3
	local flat = Vector3.new(v.X, 0, v.Z)
	local mag = flat.Magnitude
	if mag > 1e-4 and HitDetectionMath.isFiniteNumber(mag) then
		return flat / mag
	end
	return fallback
end

-- Turns a horizontal direction toward another by at most maxDeg.
-- Rotates by signed angle: lerping two opposite unit vectors and normalising returns the start vector,
-- so a lerp-based turn can never complete an exact 180.
function HitDetectionMath.rotateTowardHorizontal(currentDir: Vector3, targetDir: Vector3, maxDeg: number): Vector3
	local cur = HitDetectionMath.safeHorizontalUnit(currentDir, Vector3.new(0, 0, -1))
	local tgt = HitDetectionMath.safeHorizontalUnit(targetDir, cur)
	local angle = math.atan2(cur.Z * tgt.X - cur.X * tgt.Z, cur:Dot(tgt))
	local maxRad = math.rad(maxDeg)
	if math.abs(angle) <= maxRad then
		return tgt
	end
	local a = math.clamp(angle, -maxRad, maxRad)
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(cur.X * c + cur.Z * s, 0, -cur.X * s + cur.Z * c)
end

-- Attributes and Builds.md: eff(p) = min(p,20) + 0.5*clamp(p-20,0,20) + 0.25*max(p-40,0)
function HitDetectionMath.computeEffectiveAttribute(points: number): number
	local p = math.max(0, math.floor(points))
	return math.min(p, 20) + 0.5 * math.clamp(p - 20, 0, 20) + 0.25 * math.max(p - 40, 0)
end

-- Damage and Weapons.md:
-- Normal:   max(1, floor(base * upgrade * (1 + scaling) * motion * (1 - resist)))
-- Critical: max(1, floor(base * upgrade * (1 + scaling) * 3.0 * (1 + 0.01 * effCRT) * (1 - resist)))
function HitDetectionMath.computeDamage(
	weaponId: WeaponId,
	attackKind: string,
	upgradeLevel: number,
	effStr: number,
	effDex: number,
	effCrt: number,
	resist: number,
	isCritical: boolean
): number
	local weapon = CombatConfig.Weapons[weaponId] or CombatConfig.Weapons.Sword
	local atk = weapon.Attacks[attackKind] or weapon.Attacks.Light1
	local upgrade = 1.0 + 0.08 * math.clamp(upgradeLevel, 0, 5)
	local scaling = effStr * weapon.StrCoeff + effDex * weapon.DexCoeff
	local motion = if isCritical
		then CombatConfig.Fracture.CriticalMotionMultiplier * (1.0 + 0.01 * effCrt)
		else atk.Motion
	local raw = weapon.BaseDamage * upgrade * (1.0 + scaling) * motion * (1.0 - resist)
	return math.max(1, math.floor(raw))
end

function HitDetectionMath.computeFracture(weaponId: WeaponId, attackKind: string): number
	local weapon = CombatConfig.Weapons[weaponId] or CombatConfig.Weapons.Sword
	local atk = weapon.Attacks[attackKind] or weapon.Attacks.Light1
	return atk.Fracture
end

function HitDetectionMath.isBlockedByFacing(
	defenderPos: Vector3,
	defenderFacing: Vector3,
	attackerPos: Vector3,
	blockArcDeg: number
): boolean
	local toAttacker = HitDetectionMath.safeHorizontalUnit(attackerPos - defenderPos, Vector3.new(0, 0, -1))
	local facing = HitDetectionMath.safeHorizontalUnit(defenderFacing, Vector3.new(0, 0, -1))
	local dot = math.clamp(facing:Dot(toAttacker), -1, 1)
	local angleDeg = math.deg(math.acos(dot))
	return angleDeg <= blockArcDeg * 0.5
end

-- Evaluates a single instant sample between attackerPos and a target vertical capsule.
local function testInstantArcAndCapsule(
	attackerPos: Vector3,
	facingDir: Vector3,
	reachStuds: number,
	arcDeg: number,
	targetPos: Vector3,
	capsule: TargetCapsule
): (boolean, Vector3, number, number)
	local centerY = targetPos.Y + capsule.CenterYOffset
	local halfSpan = math.max(0, capsule.Height * 0.5 - capsule.Radius)
	local minY = centerY - halfSpan
	local maxY = centerY + halfSpan

	-- Closest point on the vertical capsule axis segment to attackerPos.Y
	local clampedY = math.clamp(attackerPos.Y, minY, maxY)
	local closestAxisPoint = Vector3.new(targetPos.X, clampedY, targetPos.Z)

	-- Vertical reach check: allow melee height overlap within capsule vertical span + weapon swing vertical envelope (2.5 studs)
	local verticalDelta = math.abs(attackerPos.Y - clampedY)
	if verticalDelta > (capsule.Radius + 2.5) then
		return false, closestAxisPoint, math.huge, 180
	end

	-- Horizontal distance <= reach + target radius
	local deltaXZ = Vector3.new(targetPos.X - attackerPos.X, 0, targetPos.Z - attackerPos.Z)
	local horizDist = deltaXZ.Magnitude
	local effectiveReach = reachStuds + capsule.Radius
	if horizDist > effectiveReach then
		return false, closestAxisPoint, horizDist, 180
	end

	-- If attacker is overlapping target core (dist <= target radius), count as inside arc
	if horizDist <= math.max(0.25, capsule.Radius * 0.65) then
		return true, closestAxisPoint, horizDist, 0
	end

	local dirToTarget = deltaXZ / horizDist
	local normFacing = HitDetectionMath.safeHorizontalUnit(facingDir, Vector3.new(0, 0, -1))
	local dot = math.clamp(normFacing:Dot(dirToTarget), -1, 1)
	local angleDeg = math.deg(math.acos(dot))

	-- Half-arc check, accounting slightly for target angular width at close range?
	-- Spec: "angle within half the authored arc" — keep strict authored arc so wide targets don't expand arc unfairly.
	local hit = angleDeg <= (arcDeg * 0.5)
	return hit, closestAxisPoint, horizDist, angleDeg
end

-- Swept / interpolated test across [0..1] of the fixed simulation interval for moving attackers & targets.
function HitDetectionMath.evaluateSweptArc(query: SweptHitQuery): SweptHitResult
	local substeps = math.max(1, query.Substeps)
	for i = 0, substeps do
		local t = i / substeps
		local aPos = query.AttackerPosStart:Lerp(query.AttackerPosEnd, t)
		local tPos = query.TargetPosStart:Lerp(query.TargetPosEnd, t)
		local hit, closestPt, dist, angleDeg = testInstantArcAndCapsule(
			aPos,
			query.FacingDir,
			query.ReachStuds,
			query.ArcDeg,
			tPos,
			query.TargetCapsule
		)
		if hit then
			return {
				Hit = true,
				BestT = t,
				ClosestPointOnTarget = closestPt,
				DistanceStuds = dist,
				AngleDeg = angleDeg,
			}
		end
	end

	-- Return closest endpoint distance/angle for diagnostics
	local _, closestPt, dist, angleDeg = testInstantArcAndCapsule(
		query.AttackerPosEnd,
		query.FacingDir,
		query.ReachStuds,
		query.ArcDeg,
		query.TargetPosEnd,
		query.TargetCapsule
	)
	return {
		Hit = false,
		BestT = 1,
		ClosestPointOnTarget = closestPt,
		DistanceStuds = dist,
		AngleDeg = angleDeg,
	}
end

return HitDetectionMath
