--!strict

local ServerScriptService = game:GetService("ServerScriptService")

local RateLimiter = require(ServerScriptService.Server.Network.RateLimiter)

return function()
	describe("RateLimiter", function()
		it("allows capacity and then blocks", function()
			local now = 0
			local limiter = RateLimiter.new(function()
				return now
			end)
			local player = {} :: any

			expect(limiter:Allow(player, "Action", 2, 1)).to.equal(true)
			expect(limiter:Allow(player, "Action", 2, 1)).to.equal(true)
			expect(limiter:Allow(player, "Action", 2, 1)).to.equal(false)
		end)

		it("refills tokens over time", function()
			local now = 0
			local limiter = RateLimiter.new(function()
				return now
			end)
			local player = {} :: any

			expect(limiter:Allow(player, "Action", 1, 0.5)).to.equal(true)
			now = 1
			expect(limiter:Allow(player, "Action", 1, 0.5)).to.equal(false)
			now = 2
			expect(limiter:Allow(player, "Action", 1, 0.5)).to.equal(true)
		end)

		it("clears state for departing players", function()
			local limiter = RateLimiter.new(function()
				return 0
			end)
			local player = {} :: any

			expect(limiter:Allow(player, "Action", 1, 0)).to.equal(true)
			expect(limiter:Allow(player, "Action", 1, 0)).to.equal(false)
			limiter:RemovePlayer(player)
			expect(limiter:Allow(player, "Action", 1, 0)).to.equal(true)
		end)
	end)
end
