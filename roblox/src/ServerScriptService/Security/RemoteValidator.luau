--!strict
--[[
	RemoteValidator.luau
	Server-side RemoteEvent security, payload schema validation, NaN/infinity/zero-vector rejection,
	bounded O(1) rate limiting (1,000 req/s fuzz test resilient), and anti-exploit guards.
	See Networking and Security.md.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CombatConfig = require(ReplicatedStorage.Shared.Config.CombatConfig)
local HitDetectionMath = require(ReplicatedStorage.Shared.Combat.HitDetectionMath)
local AimSource = require(ReplicatedStorage.Shared.Input.AimSource)
local M0Diagnostics = require(script.Parent.Parent.Diagnostics.M0Diagnostics)

local RemoteValidator = {}

type RateBucket = {
	WindowStart: number,
	Count: number,
	LastWarnAt: number,
}

local bucketsByKey: { [string]: RateBucket } = {}
local lastAimSeqByPlayer: { [number]: number } = {}
local latestFallbackAimByPlayer: { [number]: { Dir: Vector3, Seq: number, ReceivedAt: number } } = {}

local function checkRate(player: Player, channel: string, maxPerSec: number): boolean
	local key = tostring(player.UserId) .. ":" .. channel
	local now = os.clock()
	local b = bucketsByKey[key]
	if not b then
		b = { WindowStart = now, Count = 1, LastWarnAt = 0 }
		bucketsByKey[key] = b
		return true
	end
	if now - b.WindowStart >= 1.0 then
		b.WindowStart = now
		b.Count = 1
		return true
	end
	b.Count += 1
	if b.Count > maxPerSec then
		if now - b.LastWarnAt >= 2.0 then
			b.LastWarnAt = now
			warn(string.format("[Security] Rate limit exceeded by %s on %s (%d/s)", player.Name, channel, b.Count))
		end
		return false
	end
	return true
end

local function isSafeTable(tbl: any, maxKeys: number): boolean
	if type(tbl) ~= "table" then
		return false
	end
	local count = 0
	for k, v in tbl do
		count += 1
		if count > maxKeys then
			return false
		end
		if type(k) ~= "string" or #k > CombatConfig.Security.MaxStringLen then
			return false
		end
		if type(v) == "string" and #v > CombatConfig.Security.MaxStringLen then
			return false
		elseif type(v) == "table" then
			-- Reject nested tables to prevent oversized deep payloads
			return false
		elseif type(v) == "number" and not HitDetectionMath.isFiniteNumber(v) then
			return false
		elseif typeof(v) == "Vector3" and not HitDetectionMath.isFiniteVector3(v) then
			return false
		end
	end
	return true
end

-- Raw latest validated sample; AimSource applies the freshness window
function RemoteValidator.getRemoteSample(userId: number): { Dir: Vector3, Seq: number, ReceivedAt: number }?
	return latestFallbackAimByPlayer[userId]
end

function RemoteValidator.getLatestFallbackAim(userId: number): Vector3?
	local entry = latestFallbackAimByPlayer[userId]
	if not entry then
		return nil
	end
	if os.clock() - entry.ReceivedAt > CombatConfig.Movement.AimSampleMaxAgeSec then
		return nil
	end
	return entry.Dir
end

function RemoteValidator.clearPlayer(player: Player)
	local uid = player.UserId
	lastAimSeqByPlayer[uid] = nil
	latestFallbackAimByPlayer[uid] = nil
	for key in bucketsByKey do
		if string.sub(key, 1, #tostring(uid) + 1) == (tostring(uid) .. ":") then
			bucketsByKey[key] = nil
		end
	end
end

function RemoteValidator.Initialize(onTestAction: (player: Player, actionName: string, payload: any) -> ())
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local aimRemote = remotes:WaitForChild("AimInputRemote") :: RemoteEvent
	local secTestRemote = remotes:WaitForChild("SecurityTestRemote") :: RemoteEvent
	local diagRemote = remotes:WaitForChild("M0DiagRemote") :: RemoteEvent
	local testActionRemote = remotes:WaitForChild("ClientTestActionRemote") :: RemoteEvent

	-- 1. Optional Fallback Aim Input Transport (never accepts targetId or hit claims)
	aimRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		-- Unversioned samples from the older sender are ignored. They get their own rate bucket
		-- so they cannot use up the budget of the current sender or collide with its sequence.
		if type(payload) == "table" and payload.V == nil then
			if not checkRate(player, "AimLegacy", CombatConfig.Movement.AimRateLimitPerSec) then
				M0Diagnostics.inc("SecurityRejects", 1)
			end
			return
		end
		if not checkRate(player, "Aim", CombatConfig.Movement.AimRateLimitPerSec) then
			M0Diagnostics.inc("SecurityRejects", 1)
			return
		end
		if not isSafeTable(payload, 4) then
			M0Diagnostics.inc("SecurityRejects", 1)
			return
		end
		local dir, seqOrReason = AimSource.validate(payload, lastAimSeqByPlayer[player.UserId] or -1)
		if not dir then
			M0Diagnostics.inc("SecurityRejects", 1)
			return
		end
		lastAimSeqByPlayer[player.UserId] = seqOrReason
		latestFallbackAimByPlayer[player.UserId] = {
			Dir = dir,
			Seq = seqOrReason,
			ReceivedAt = os.clock(),
		}
	end)

	-- 2. Security Fuzz / Forged Claim Rejection Endpoint (always rejects & grants zero gameplay advantage)
	secTestRemote.OnServerEvent:Connect(function(player: Player, payload: any)
		M0Diagnostics.inc("FuzzRequestsHandled", 1)
		M0Diagnostics.inc("SecurityRejects", 1)
		-- Deliberately do zero expensive work or allocations; validate only to report rejection reason on non-flood checks
		if not checkRate(player, "SecFuzz", 200) then
			return
		end
		-- Never trust forged damage, target, renown, state, or oversized payloads
		local reason = "Rejected forged/untrusted client claim"
		if type(payload) ~= "table" then
			reason = "Rejected wrong payload type: " .. typeof(payload)
		elseif not isSafeTable(payload, CombatConfig.Security.MaxPayloadKeys) then
			reason = "Rejected oversized/nested/NaN/Inf payload"
		elseif payload.Damage ~= nil or payload.Renown ~= nil or payload.TargetId ~= nil then
			reason = "Rejected forged damage/reward/target claim"
		end
		-- Only reply when rate-limited cleanly so 1,000 req/s spam never floods outbound bandwidth
		if (bucketsByKey[tostring(player.UserId) .. ":SecFuzz"].Count % 25) == 1 then
			secTestRemote:FireClient(player, { Accepted = false, Reason = reason })
		end
	end)

	-- 3. Diagnostic Snapshot Request
	diagRemote.OnServerEvent:Connect(function(player: Player)
		if not checkRate(player, "Diag", CombatConfig.Security.DiagRateLimitPerSec) then
			return
		end
		diagRemote:FireClient(player, M0Diagnostics.getSnapshot())
	end)

	-- 4. Studio-only M0 Fixture Controls (Switch Sword/Maul, Run Unit Tests, Reset Sweeper)
	testActionRemote.OnServerEvent:Connect(function(player: Player, actionName: any, payload: any)
		if not RunService:IsStudio() then
			M0Diagnostics.inc("SecurityRejects", 1)
			return
		end
		if not checkRate(player, "TestAction", CombatConfig.Security.TestRemoteRateLimitPerSec) then
			M0Diagnostics.inc("SecurityRejects", 1)
			return
		end
		if type(actionName) ~= "string" or #actionName > 32 then
			M0Diagnostics.inc("SecurityRejects", 1)
			return
		end
		if payload ~= nil and not isSafeTable(payload, 4) then
			M0Diagnostics.inc("SecurityRejects", 1)
			return
		end
		onTestAction(player, actionName, payload)
	end)
end

return RemoteValidator
