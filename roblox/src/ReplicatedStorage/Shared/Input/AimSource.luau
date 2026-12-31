--!strict
--[[
	AimSource.luau
	Picks which aim intent drives the simulation. Dependency-free so the offline suite can run it.

	InputAction3D mode: client and server both use the CameraAim InputAction.
	Action+Remote mode: the client predicts from its local CameraAim action; the server uses ONLY a
	fresh, validated AimInputRemote sample. A missing or stale sample yields nil (no fallback to the
	action), so the two paths can never be silently identical.
	The caller still applies the existing server turn clamp. No damage or target data passes through here.
]]

local AimSource = {}

AimSource.MODE_ACTION = "AimViaRemote"
AimSource.PAYLOAD_VERSION = 2
AimSource.ALLOW_ATTRIBUTE = "OzAllowUnverifiedRemoteAim"

local remoteProvider: ((userId: number) -> any)? = nil

-- Server only: supplies { Dir, Seq, ReceivedAt } for a player
function AimSource.setRemoteProvider(provider: (userId: number) -> any)
	remoteProvider = provider
end

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

-- Returns the unit direction and sequence, or nil and a rejection reason
function AimSource.validate(payload: any, prevSeq: number): (any, any)
	if type(payload) ~= "table" or payload.V ~= AimSource.PAYLOAD_VERSION then
		return nil, "version"
	end
	local dir = payload.Dir
	if typeof(dir) ~= "Vector3" or not (isFinite(dir.X) and isFinite(dir.Y) and isFinite(dir.Z)) then
		return nil, "direction"
	end
	local mag = dir.Magnitude
	if mag < 0.5 or mag > 1.5 then
		return nil, "magnitude"
	end
	if math.sqrt(dir.X * dir.X + dir.Z * dir.Z) < 0.1 then
		return nil, "vertical"
	end
	local seq = payload.Seq
	if not isFinite(seq) or seq ~= math.floor(seq) or seq < 0 or seq <= prevSeq then
		return nil, "sequence"
	end
	return dir.Unit, seq
end

-- Returns (aim or nil, source tag)
function AimSource.select(remoteMode: boolean, actionAim: any, sample: any, isServer: boolean, now: number, maxAge: number): (any, string)
	if not remoteMode then
		return actionAim, "action"
	end
	if not isServer then
		return actionAim, "predicted"
	end
	if not sample then
		return nil, "missing"
	end
	local age = now - sample.ReceivedAt
	if age < 0 or age > maxAge then
		return nil, "stale"
	end
	return sample.Dir, "remote"
end

function AimSource.resolve(remoteMode: boolean, actionAim: any, userId: number, isServer: boolean, now: number, maxAge: number): (any, string)
	local sample = nil
	if isServer and remoteMode and remoteProvider then
		sample = remoteProvider(userId)
	end
	return AimSource.select(remoteMode, actionAim, sample, isServer, now, maxAge)
end

return AimSource
