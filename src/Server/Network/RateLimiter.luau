--!strict

type Bucket = {
	Tokens: number,
	UpdatedAt: number,
}

export type RateLimiter = {
	_clock: () -> number,
	_buckets: { [Player]: { [string]: Bucket } },
	Allow: (self: RateLimiter, player: Player, key: string, capacity: number, refillPerSecond: number) -> boolean,
	RemovePlayer: (self: RateLimiter, player: Player) -> (),
	Destroy: (self: RateLimiter) -> (),
}

local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(clock: (() -> number)?): RateLimiter
	return setmetatable({
		_clock = clock or os.clock,
		_buckets = {},
	}, RateLimiter) :: any
end

function RateLimiter.Allow(
	self: RateLimiter,
	player: Player,
	key: string,
	capacity: number,
	refillPerSecond: number
): boolean
	assert(capacity > 0, "capacity must be positive")
	assert(refillPerSecond >= 0, "refillPerSecond cannot be negative")

	local now = self._clock()
	local playerBuckets = self._buckets[player]
	if playerBuckets == nil then
		playerBuckets = {}
		self._buckets[player] = playerBuckets
	end

	local bucket = playerBuckets[key]
	if bucket == nil then
		bucket = {
			Tokens = capacity,
			UpdatedAt = now,
		}
		playerBuckets[key] = bucket
	end

	local elapsed = math.max(0, now - bucket.UpdatedAt)
	bucket.Tokens = math.min(capacity, bucket.Tokens + elapsed * refillPerSecond)
	bucket.UpdatedAt = now

	if bucket.Tokens < 1 then
		return false
	end

	bucket.Tokens -= 1
	return true
end

function RateLimiter.RemovePlayer(self: RateLimiter, player: Player)
	self._buckets[player] = nil
end

function RateLimiter.Destroy(self: RateLimiter)
	table.clear(self._buckets)
end

return RateLimiter
