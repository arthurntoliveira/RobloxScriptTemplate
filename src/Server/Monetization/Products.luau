--!strict

-- Developer product catalog, keyed by product ID from Creator Hub.
--
-- Grant mutates an isolated data draft and must not yield. PurchaseService runs it
-- at most once per receipt and acknowledges the receipt only after the result is
-- saved, so a crash or disconnect can never lose or duplicate a purchase.
--
-- Example:
--   [1234567890] = {
--       Name = "Coins100",
--       Grant = function(data)
--           data.Coins += 100
--       end,
--   },

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSchema = require(ReplicatedStorage.Shared.Data.DataSchema)

export type Product = {
	Name: string,
	Grant: (data: DataSchema.PlayerData, player: Player) -> (),
}

local Products: { [number]: Product } = {}

for productId, product in Products do
	assert(productId > 0 and productId % 1 == 0, `Product ID {productId} must be a positive integer`)
	assert(type(product.Name) == "string" and product.Name ~= "", `Product {productId} needs a Name`)
	assert(type(product.Grant) == "function", `Product {product.Name} needs a Grant function`)
	table.freeze(product)
end

return table.freeze(Products)
