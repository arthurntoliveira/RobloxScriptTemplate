--!strict

-- Bounded, ordered record of developer product receipts granted to a profile.
-- Pure functions over a PurchaseIds array so they can be unit tested.

local PurchaseHistory = {}

function PurchaseHistory.Has(purchaseIds: { string }?, purchaseId: string): boolean
	return purchaseIds ~= nil and table.find(purchaseIds, purchaseId) ~= nil
end

-- Appends purchaseId, dropping the oldest entries to stay within limit.
function PurchaseHistory.Record(purchaseIds: { string }, purchaseId: string, limit: number)
	assert(limit >= 1 and limit % 1 == 0, "limit must be a positive integer")
	if table.find(purchaseIds, purchaseId) ~= nil then
		return
	end
	while #purchaseIds >= limit do
		table.remove(purchaseIds, 1)
	end
	table.insert(purchaseIds, purchaseId)
end

return table.freeze(PurchaseHistory)
