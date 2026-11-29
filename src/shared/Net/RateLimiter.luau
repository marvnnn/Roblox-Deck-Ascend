--!strict
-- Balde de fichas por jogador: impede spam de RemoteEvents.

local RateLimiter = {}
RateLimiter.__index = RateLimiter

type Bucket = { tokens: number, at: number }

export type RateLimiter = typeof(setmetatable(
	{} :: { capacity: number, refill: number, buckets: { [number]: Bucket } },
	RateLimiter
))

function RateLimiter.new(capacity: number, refillPerSecond: number): RateLimiter
	return setmetatable({ capacity = capacity, refill = refillPerSecond, buckets = {} }, RateLimiter)
end

function RateLimiter.allow(self: RateLimiter, key: number, now: number): boolean
	local b = self.buckets[key]
	if not b then
		b = { tokens = self.capacity, at = now }
		self.buckets[key] = b
	end
	b.tokens = math.min(self.capacity, b.tokens + (now - b.at) * self.refill)
	b.at = now
	if b.tokens >= 1 then
		b.tokens -= 1
		return true
	end
	return false
end

function RateLimiter.forget(self: RateLimiter, key: number): ()
	self.buckets[key] = nil
end

return RateLimiter
