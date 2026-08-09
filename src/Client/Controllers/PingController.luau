--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetworkClient = require(ReplicatedStorage.Shared.Network.Client)
local Definitions = require(ReplicatedStorage.Shared.Network.Definitions)
local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)

local log = Logger.new("PingController")
local pongConnection: RBXScriptConnection? = nil

local PingController = {
	Name = "PingController",
	Order = 10,
}

function PingController:Start()
	pongConnection = NetworkClient.On("Pong", function(payload: Definitions.PongResponse)
		local roundTripMilliseconds = (os.clock() - payload.ClientTimestamp) * 1_000
		log:Info(`Network ready ({math.round(roundTripMilliseconds)} ms round trip)`)
	end)

	local request: Definitions.PingRequest = {
		ClientTimestamp = os.clock(),
	}
	NetworkClient.FireServer("Ping", request)
end

function PingController:Destroy()
	if pongConnection ~= nil then
		pongConnection:Disconnect()
		pongConnection = nil
	end
end

return PingController
