# Monetization

All Robux purchases are decided on the server by `PurchaseService`. Clients may open purchase prompts, but they never decide what is granted.

## Developer products

Declare products in `src/Server/Monetization/Products.luau`, keyed by the product ID from Creator Hub:

```luau
local Products: { [number]: Product } = {
	[1234567890] = {
		Name = "Coins100",
		Grant = function(data, player)
			data.Coins += 100
		end,
	},
}
```

`Grant` receives the player's data draft (the same draft as `DataService:Update`) and the player. It must be deterministic and must not yield. Invalid entries (non-integer IDs, missing `Name` or `Grant`) raise an error at require time.

Prompt the purchase from the client:

```luau
MarketplaceService:PromptProductPurchase(Players.LocalPlayer, 1234567890)
```

### How a receipt is processed

`PurchaseService` owns `MarketplaceService.ProcessReceipt`. Roblox allows only one such callback per server, so never assign it anywhere else.

For each receipt:

1. If the buyer is not in this server, return `NotProcessedYet`; Roblox retries later.
2. If the product ID is unknown, log an error and return `NotProcessedYet`, so the purchase is not lost while the catalog is fixed.
3. Wait up to `GameConfig.DataStore.PurchaseLoadTimeout` seconds for the player's profile.
4. If the receipt's `PurchaseId` is not in the profile's history, run `Grant` and record the `PurchaseId` in the same validated `Update`.
5. Save the profile and wait until ProfileStore confirms that the saved data contains the `PurchaseId`.
6. Only then return `PurchaseGranted`.

Result: a receipt is granted exactly once, even if Roblox retries it, the server crashes, or the player disconnects mid-purchase. The history keeps the last `PurchaseHistorySize` receipt IDs (default 100).

## Game passes

Declare passes in `src/Server/Monetization/GamePasses.luau` with a stable name used in code:

```luau
local GamePasses: { [string]: number } = {
	Vip = 1234567890,
}
```

On the server:

```luau
if PurchaseService:OwnsGamePassAsync(player, "Vip") then
	-- grant VIP perks
end

PurchaseService.GamePassPurchased:Connect(function(player, passName)
	-- the player bought a pass during this session
end)
```

`OwnsGamePassAsync` yields on the first check per player and pass, then answers from a cache. Purchases made in this server update the cache immediately. If Roblox cannot be reached it returns `false` without caching it; never take away paid items because of a `false` answer.

Prompt from the client with `MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, passId)`.

## Paid random items

Loot boxes, eggs, crates, spins, and luck boosts bought with Robux, or with currency bought with Robux, are regulated in several countries. If the game sells them:

1. On the server, call `PlayerPolicyService:ArePaidRandomItemsRestrictedAsync(player)` before selling. It returns `true` when the player may not buy them, and also when the policy cannot be loaded.
2. Offer restricted players a compliant alternative: a direct purchase of a chosen item, or a free path.
3. Show the odds of every outcome as percentages (summing to 100%) before every purchase, updated for active luck boosts.
4. Allow trading items bought with Robux only when `PlayerPolicyService:IsPaidItemTradingAllowedAsync(player)` is `true`.
5. Test with Studio's Player Emulator using restricted locales, and declare the feature in the experience's maturity questionnaire.

`PlayerPolicyService:GetPolicyAsync(player)` returns the full cached policy (`ArePaidRandomItemsRestricted`, `IsPaidItemTradingAllowed`, `IsSubjectToChinaPolicies`, `AllowedExternalLinkReferences`) or `nil` when Roblox cannot be reached.

## Testing purchases

In Studio, product and pass prompts complete as test purchases without charging Robux, and the mock data store keeps the result for the session. Test at least: buying a product twice, leaving right after buying, and an unknown product ID (it must log an error and not be granted).
