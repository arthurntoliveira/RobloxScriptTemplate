--!strict

local GameConfig = {
	ProjectName = "RobloxGameTemplate",
	NetworkFolderName = "Remotes",

	DataStore = {
		Name = "PlayerData",
		KeyPrefix = "Player_",
		UseMockInStudio = true,
		-- Add every production place ID here. Any unlisted place uses the Development store.
		ProductionPlaceIds = {} :: { number },
	},
}

table.freeze(GameConfig.DataStore.ProductionPlaceIds)
table.freeze(GameConfig.DataStore)
return table.freeze(GameConfig)
