--!strict

-- React hook returning the local player's replicated data, or nil while loading.
-- Re-renders the component whenever the server sends a new snapshot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local DataSchema = require(ReplicatedStorage.Shared.Data.DataSchema)
local DataController = require(script.Parent.Parent.Parent.Controllers.DataController)

local function usePlayerData(): DataSchema.PlayerData?
	local data, setData = React.useState(DataController:Get())

	React.useEffect(function()
		local connection = DataController:Observe(setData)
		return function()
			connection:Disconnect()
		end
	end, {})

	return data
end

return usePlayerData
