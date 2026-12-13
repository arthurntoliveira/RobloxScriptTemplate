--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Network.Contract)
local Definitions = require(ReplicatedStorage.Shared.Network.Definitions)
local Schema = require(ReplicatedStorage.Shared.Validation.Schema)

local function definition(overrides: { [string]: any }): any
	local result: any = {
		Direction = "ClientToServer",
		Validate = Schema.object({}),
		RateLimit = { Capacity = 1, RefillPerSecond = 1 },
	}
	for key, value in overrides do
		result[key] = value
	end
	return result
end

return function()
	describe("NetworkContract", function()
		it("accepts a complete definition", function()
			expect(function()
				Contract.AssertDefinition("Action", definition({}))
			end).never.to.throw()
		end)

		it("requires a rate limit on client requests", function()
			expect(function()
				Contract.AssertDefinition("Action", definition({ RateLimit = false }))
			end).to.throw()
		end)

		it("rejects a rate limit that never refills", function()
			expect(function()
				Contract.AssertDefinition("Action", definition({ RateLimit = { Capacity = 1, RefillPerSecond = 0 } }))
			end).to.throw()
		end)

		it("rejects unknown directions and reliabilities", function()
			expect(function()
				Contract.AssertDefinition("Action", definition({ Direction = "Both" }))
			end).to.throw()
			expect(function()
				Contract.AssertDefinition("Action", definition({ Reliability = "Sometimes" }))
			end).to.throw()
		end)

		it("rejects names that are not PascalCase", function()
			expect(function()
				Contract.AssertDefinition("doAction", definition({}))
			end).to.throw()
		end)

		it("maps reliability to the remote class", function()
			expect(Contract.ClassName(definition({}))).to.equal("RemoteEvent")
			expect(Contract.ClassName(definition({ Reliability = "Unreliable" }))).to.equal("UnreliableRemoteEvent")
		end)

		it("keeps every shipped definition valid and frozen", function()
			for name, remote in Definitions do
				Contract.AssertDefinition(name, remote)
				expect(table.isfrozen(remote)).to.equal(true)
			end
		end)
	end)
end
