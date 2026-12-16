--!strict

export type LogLevel = "Debug" | "Info" | "Warn" | "Error"

local GameConfig = {
	ProjectName = "RobloxGameTemplate",
	-- Your studio or team name; scripts/InitializeProject.ps1 sets it. Use it for credits or UI.
	StudioName = "No Brains Productions",
	NetworkFolderName = "Remotes",

	Logging = {
		-- Messages below this level are dropped. Studio always logs Debug messages.
		MinimumLevel = "Info" :: LogLevel,
	},

	DataStore = {
		Name = "PlayerData",
		-- Keep the UserId at the end of the key so Roblox can honour RTBF deletion requests
		-- after you register the template "<KeyPrefix>{UserId}" in Creator Hub.
		KeyPrefix = "Player_",
		UseMockInStudio = true,
		-- Add every production place ID here. Any unlisted place uses the Development store.
		ProductionPlaceIds = {} :: { number },
		-- Developer product receipts remembered per profile to make grants idempotent.
		PurchaseHistorySize = 100,
		-- Seconds ProcessReceipt waits for a joining player's profile before retrying later.
		PurchaseLoadTimeout = 30,
	},
}

table.freeze(GameConfig.Logging)
table.freeze(GameConfig.DataStore.ProductionPlaceIds)
table.freeze(GameConfig.DataStore)
return table.freeze(GameConfig)
