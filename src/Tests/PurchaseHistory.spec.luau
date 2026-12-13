--!strict

local ServerScriptService = game:GetService("ServerScriptService")

local PurchaseHistory = require(ServerScriptService.Server.Data.PurchaseHistory)

return function()
	describe("PurchaseHistory", function()
		it("records a purchase once", function()
			local ids: { string } = {}

			PurchaseHistory.Record(ids, "receipt-1", 5)
			PurchaseHistory.Record(ids, "receipt-1", 5)

			expect(#ids).to.equal(1)
			expect(PurchaseHistory.Has(ids, "receipt-1")).to.equal(true)
		end)

		it("drops the oldest receipts beyond the limit", function()
			local ids: { string } = {}

			for index = 1, 4 do
				PurchaseHistory.Record(ids, `receipt-{index}`, 3)
			end

			expect(#ids).to.equal(3)
			expect(PurchaseHistory.Has(ids, "receipt-1")).to.equal(false)
			expect(ids[3]).to.equal("receipt-4")
		end)

		it("treats a missing history as empty", function()
			expect(PurchaseHistory.Has(nil, "receipt-1")).to.equal(false)
		end)
	end)
end
