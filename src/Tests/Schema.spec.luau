--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Schema = require(ReplicatedStorage.Shared.Validation.Schema)

return function()
	describe("Schema.number", function()
		it("accepts finite numbers inside the range", function()
			expect((Schema.number({ Min = 0, Max = 10 })(5))).to.equal(true)
		end)

		it("rejects NaN and infinities", function()
			local validate = Schema.number()
			expect((validate(0 / 0))).to.equal(false)
			expect((validate(math.huge))).to.equal(false)
			expect((validate(-math.huge))).to.equal(false)
		end)

		it("rejects values outside the range", function()
			local validate = Schema.number({ Min = 0, Max = 10 })
			expect((validate(-1))).to.equal(false)
			expect((validate(11))).to.equal(false)
		end)

		it("rejects fractions for integers", function()
			expect((Schema.integer()(1.5))).to.equal(false)
			expect((Schema.integer()(2))).to.equal(true)
		end)

		it("rejects non-numbers", function()
			expect((Schema.number()("5"))).to.equal(false)
		end)
	end)

	describe("Schema.string", function()
		it("enforces the byte limit", function()
			local validate = Schema.string(3)
			expect((validate("abc"))).to.equal(true)
			expect((validate("abcd"))).to.equal(false)
		end)

		it("enforces the minimum length", function()
			expect((Schema.string(10, { MinLength = 1 })(""))).to.equal(false)
		end)

		it("rejects invalid UTF-8", function()
			expect((Schema.string(10)("\255"))).to.equal(false)
		end)

		it("enforces a pattern", function()
			local validate = Schema.string(10, { Pattern = "^%a+$" })
			expect((validate("Sword"))).to.equal(true)
			expect((validate("Sword1"))).to.equal(false)
		end)
	end)

	describe("Schema.literal", function()
		it("accepts only the listed values", function()
			local validate = Schema.literal("Sword", "Bow")
			expect((validate("Bow"))).to.equal(true)
			expect((validate("Axe"))).to.equal(false)
		end)
	end)

	describe("Schema.array", function()
		it("accepts a dense array within the limit", function()
			expect((Schema.array(Schema.integer(), 3)({ 1, 2, 3 }))).to.equal(true)
		end)

		it("rejects arrays over the limit", function()
			expect((Schema.array(Schema.integer(), 2)({ 1, 2, 3 }))).to.equal(false)
		end)

		it("rejects gaps and string keys", function()
			local validate = Schema.array(Schema.integer(), 5)
			expect((validate({ [1] = 1, [3] = 3 }))).to.equal(false)
			local mixed: any = { 1 }
			mixed.Extra = 2
			expect((validate(mixed))).to.equal(false)
		end)

		it("names the failing index", function()
			local valid, reason = Schema.array(Schema.integer(), 5)({ 1, "two" } :: any)
			expect(valid).to.equal(false)
			expect(string.find(reason or "", "[2]", 1, true)).to.be.ok()
		end)
	end)

	describe("Schema.map", function()
		it("validates keys, values, and size", function()
			local validate = Schema.map(Schema.string(8), Schema.integer(0), 2)
			expect((validate({ Wood = 1 }))).to.equal(true)
			expect((validate({ Wood = -1 }))).to.equal(false)
			expect((validate({ A = 1, B = 2, C = 3 }))).to.equal(false)
		end)
	end)

	describe("Schema.object", function()
		local validate = Schema.object({
			Id = Schema.string(16),
			Amount = Schema.integer(1, 99),
			Note = Schema.optional(Schema.string(32)),
		})

		it("accepts a matching object with or without optional fields", function()
			expect((validate({ Id = "apple", Amount = 3 }))).to.equal(true)
			expect((validate({ Id = "apple", Amount = 3, Note = "hi" }))).to.equal(true)
		end)

		it("rejects missing required fields", function()
			expect((validate({ Id = "apple" }))).to.equal(false)
		end)

		it("rejects unknown fields", function()
			expect((validate({ Id = "apple", Amount = 3, Coins = 999 }))).to.equal(false)
		end)

		it("names the failing field", function()
			local valid, reason = validate({ Id = "apple", Amount = 500 })
			expect(valid).to.equal(false)
			expect(string.find(reason or "", "Amount", 1, true)).to.be.ok()
		end)

		it("rejects non-tables", function()
			expect((validate("apple"))).to.equal(false)
		end)
	end)

	describe("Schema.vector3", function()
		it("rejects non-finite components and long vectors", function()
			local validate = Schema.vector3(10)
			expect((validate(Vector3.new(1, 2, 3)))).to.equal(true)
			expect((validate(Vector3.new(0 / 0, 0, 0)))).to.equal(false)
			expect((validate(Vector3.new(100, 0, 0)))).to.equal(false)
		end)
	end)

	describe("Schema.check", function()
		it("turns a throwing validator into a failure", function()
			local valid = Schema.check(function(_value: any): (boolean, string?)
				error("boom")
			end, 1)
			expect(valid).to.equal(false)
		end)

		it("treats non-true results as failures", function()
			local valid = Schema.check(function(_value: any): (boolean, string?)
				return nil :: any, nil
			end, 1)
			expect(valid).to.equal(false)
		end)
	end)
end
