--!strict

-- Client copy of the local player's saved data, replicated by DataReplicationService.
-- Read-only: request changes from the server through a remote; never trust this copy
-- for decisions the server makes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.Signal)
local DataSchema = require(ReplicatedStorage.Shared.Data.DataSchema)
local Definitions = require(ReplicatedStorage.Shared.Network.Definitions)
local NetworkClient = require(ReplicatedStorage.Shared.Network.Client)

type PlayerData = DataSchema.PlayerData
type Connection = { Disconnect: (self: any) -> () }

local current: PlayerData? = nil
local networkConnection: NetworkClient.Connection? = nil

local DataController = {
	Name = "DataController",
	Order = 5,
	-- (snapshot) every time the server sends new data. The snapshot is read-only.
	Changed = Signal.new() :: Signal.Signal<PlayerData>,
}

local function freezeDeep(value: any): any
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value do
			freezeDeep(child)
		end
		table.freeze(value)
	end
	return value
end

function DataController:Start()
	networkConnection = NetworkClient.On("PlayerData", function(payload: Definitions.PlayerDataPayload)
		local snapshot = freezeDeep(payload.Data)
		current = snapshot
		DataController.Changed:Fire(snapshot)
	end)
end

-- Latest snapshot, or nil until the server finishes loading the profile.
function DataController:Get(): PlayerData?
	return current
end

-- Calls callback with the current snapshot (if any) and every later one.
function DataController:Observe(callback: (snapshot: PlayerData) -> ()): Connection
	local connection = DataController.Changed:Connect(callback)
	if current ~= nil then
		task.spawn(callback, current)
	end
	return connection
end

function DataController:Destroy()
	if networkConnection ~= nil then
		networkConnection:Disconnect()
		networkConnection = nil
	end
	DataController.Changed:Destroy()
	current = nil
end

return DataController
