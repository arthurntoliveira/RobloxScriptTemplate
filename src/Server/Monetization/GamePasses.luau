--!strict

-- Game pass catalog: a stable name used in code mapped to the ID from Creator Hub.
-- Check ownership on the server with PurchaseService:OwnsGamePassAsync(player, "Vip").
--
-- Example:
--   Vip = 1234567890,

local GamePasses: { [string]: number } = {}

for name, passId in GamePasses do
	assert(passId > 0 and passId % 1 == 0, `Game pass {name} needs a positive integer ID`)
end

return table.freeze(GamePasses)
