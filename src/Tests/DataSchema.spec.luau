--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSchema = require(ReplicatedStorage.Shared.Data.DataSchema)

return function()
	describe("DataSchema", function()
		it("accepts a cloned default profile", function()
			local data = DataSchema.Clone(DataSchema.Template)
			local valid, reason = DataSchema.Validate(data)

			expect(valid).to.equal(true)
			expect(reason).to.equal(nil)
		end)

		it("migrates legacy data without a schema version", function()
			local legacy = {
				Coins = 25,
			}

			DataSchema.Migrate(legacy)

			expect(legacy.SchemaVersion).to.equal(DataSchema.CurrentVersion)
			expect(legacy.Coins).to.equal(25)
			expect(legacy.Inventory).to.be.ok()
			expect(legacy.PurchaseIds).to.be.ok()
		end)

		it("rejects invalid economic values", function()
			local data = DataSchema.Clone(DataSchema.Template)
			data.Coins = -1

			local valid = DataSchema.Validate(data)
			expect(valid).to.equal(false)
		end)

		it("creates independent deep clones", function()
			local first = DataSchema.Clone(DataSchema.Template)
			local second = DataSchema.Clone(DataSchema.Template)
			table.insert(first.Inventory, "example-item")

			expect(#second.Inventory).to.equal(0)
		end)

		it("rejects inventories with gaps", function()
			local data = DataSchema.Clone(DataSchema.Template)
			data.Inventory = { [2] = "example-item" }

			local valid = DataSchema.Validate(data)
			expect(valid).to.equal(false)
		end)

		it("rejects fields outside the persisted schema", function()
			local data = DataSchema.Clone(DataSchema.Template) :: any
			data.Unexpected = data

			local valid = DataSchema.Validate(data)
			expect(valid).to.equal(false)
		end)

		it("rejects fractional currency", function()
			local data = DataSchema.Clone(DataSchema.Template)
			data.Coins = 1.5

			local valid = DataSchema.Validate(data)
			expect(valid).to.equal(false)
		end)

		it("rejects saved data from a newer server", function()
			expect(function()
				DataSchema.Migrate({ SchemaVersion = DataSchema.CurrentVersion + 1 })
			end).to.throw()
		end)

		it("accepts migrated legacy data", function()
			local legacy = { Coins = 5 }

			DataSchema.Migrate(legacy)

			expect((DataSchema.Validate(legacy))).to.equal(true)
		end)
	end)
end
