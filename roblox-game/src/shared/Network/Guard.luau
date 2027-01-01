--!strict
-- Runtime payload validators. Everything arriving from a client is `unknown` until one of these passes.

export type Check = (value: unknown) -> boolean

local Guard = {}

local function finite(n: number): boolean
	return n == n and n > -math.huge and n < math.huge
end

function Guard.number(min: number, max: number): Check
	return function(value)
		return type(value) == "number" and finite(value) and value >= min and value <= max
	end
end

function Guard.integer(min: number, max: number): Check
	local base = Guard.number(min, max)
	return function(value)
		return base(value) and (value :: number) % 1 == 0
	end
end

function Guard.string(maxLength: number): Check
	return function(value)
		return type(value) == "string" and #value > 0 and #value <= maxLength
	end
end

function Guard.literal(allowed: { string }): Check
	local set: { [string]: boolean } = {}
	for _, item in allowed do
		set[item] = true
	end
	return function(value)
		return type(value) == "string" and set[value] == true
	end
end

-- Finite components and a bounded length.
function Guard.vector3(maxMagnitude: number): Check
	return function(value)
		if typeof(value) ~= "Vector3" then
			return false
		end
		local v = value :: Vector3
		return finite(v.X) and finite(v.Y) and finite(v.Z) and v.Magnitude <= maxMagnitude
	end
end

function Guard.optional(check: Check): Check
	return function(value)
		return value == nil or check(value)
	end
end

-- Exactly these keys: unknown fields are rejected, so nothing can be smuggled alongside.
function Guard.shape(fields: { [string]: Check }): Check
	return function(value)
		if type(value) ~= "table" then
			return false
		end
		local record = value :: { [unknown]: unknown }
		if getmetatable(record :: any) ~= nil then
			return false
		end
		local seen = 0
		for key in record do
			seen += 1
			if type(key) ~= "string" or not fields[key] or seen > 16 then
				return false
			end
		end
		for name, check in fields do
			if not check(record[name]) then
				return false
			end
		end
		return true
	end
end

return Guard
