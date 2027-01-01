--!strict
-- Token buckets keyed by (owner, channel), plus a sliding violation count. Time is passed in.

export type Rule = { rate: number, burst: number }

type Bucket = { tokens: number, at: number }
type Owner = { buckets: { [string]: Bucket }, violations: number, windowStart: number }

export type RateLimiter = {
	allow: (self: RateLimiter, owner: any, channel: string, rule: Rule, now: number) -> boolean,
	violate: (self: RateLimiter, owner: any, now: number) -> number,
	forget: (self: RateLimiter, owner: any) -> (),
}

local WINDOW = 10

local RateLimiter = {}

function RateLimiter.new(): RateLimiter
	local owners: { [any]: Owner } = {}

	local function get(owner: any, now: number): Owner
		local record = owners[owner]
		if not record then
			record = { buckets = {}, violations = 0, windowStart = now }
			owners[owner] = record
		end
		return record :: Owner
	end

	local self = {}

	function self.allow(_: any, owner: any, channel: string, rule: Rule, now: number): boolean
		local record = get(owner, now)
		local bucket = record.buckets[channel]
		if not bucket then
			bucket = { tokens = rule.burst, at = now }
			record.buckets[channel] = bucket
		end
		local b = bucket :: Bucket
		b.tokens = math.min(rule.burst, b.tokens + math.max(0, now - b.at) * rule.rate)
		b.at = now
		if b.tokens < 1 then
			return false
		end
		b.tokens -= 1
		return true
	end

	-- Records one bad or throttled packet and returns the total inside the current window.
	function self.violate(_: any, owner: any, now: number): number
		local record = get(owner, now)
		if now - record.windowStart > WINDOW then
			record.windowStart = now
			record.violations = 0
		end
		record.violations += 1
		return record.violations
	end

	function self.forget(_: any, owner: any)
		owners[owner] = nil
	end

	return (self :: any) :: RateLimiter
end

return RateLimiter
