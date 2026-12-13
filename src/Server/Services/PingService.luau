--!strict

-- Removable example: answers Ping with Pong to prove both network directions.
-- Delete this file, PingController, and the Ping/Pong definitions when you start a game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Definitions = require(ReplicatedStorage.Shared.Network.Definitions)
local NetworkService = require(script.Parent.NetworkService)

local PingService = {
	Name = "PingService",
	Order = 100,
}

function PingService:Start()
	NetworkService:Bind("Ping", function(player: Player, payload: Definitions.PingRequest)
		local response: Definitions.PongResponse = {
			ClientTimestamp = payload.ClientTimestamp,
			ServerTimestamp = Workspace:GetServerTimeNow(),
		}
		NetworkService:FireClient(player, "Pong", response)
	end)
end

return PingService
