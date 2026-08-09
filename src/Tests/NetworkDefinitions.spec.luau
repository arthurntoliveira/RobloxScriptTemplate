--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Definitions = require(ReplicatedStorage.Shared.Network.Definitions)

return function()
	describe("NetworkDefinitions", function()
		it("accepts a valid typed ping payload", function()
			local payload: Definitions.PingRequest = {
				ClientTimestamp = 10,
			}

			local valid = Definitions.Ping.Validate(payload)
			expect(valid).to.equal(true)
		end)

		it("rejects unexpected payload fields", function()
			local valid = Definitions.Ping.Validate({
				ClientTimestamp = 10,
				Coins = 999,
			})

			expect(valid).to.equal(false)
		end)

		it("rejects non-finite timestamps", function()
			local valid = Definitions.Pong.Validate({
				ClientTimestamp = math.huge,
				ServerTimestamp = 10,
			})

			expect(valid).to.equal(false)
		end)
	end)
end
