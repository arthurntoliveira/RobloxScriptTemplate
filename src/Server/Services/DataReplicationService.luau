--!strict

-- Sends each player a snapshot of their own saved data when it loads and after
-- changes. Several Updates in the same frame are coalesced into one message.
-- Only the owner receives their data; other players never see it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Definitions = require(ReplicatedStorage.Shared.Network.Definitions)
local DataService = require(script.Parent.DataService)
local NetworkService = require(script.Parent.NetworkService)

type Connection = { Disconnect: (self: any) -> () }

local connections: { Connection } = {}
local dirty: { [Player]: boolean } = {}
local flushScheduled = false

local DataReplicationService = {
	Name = "DataReplicationService",
	Order = 30,
}

local function flush()
	flushScheduled = false
	local players: { Player } = {}
	for player in dirty do
		table.insert(players, player)
	end
	table.clear(dirty)

	for _, player in players do
		local snapshot = DataService:GetSnapshot(player)
		if snapshot ~= nil and player:IsDescendantOf(Players) then
			local payload: Definitions.PlayerDataPayload = {
				Data = snapshot,
			}
			NetworkService:FireClient(player, "PlayerData", payload)
		end
	end
end

local function markDirty(player: Player)
	dirty[player] = true
	if not flushScheduled then
		flushScheduled = true
		task.defer(flush)
	end
end

function DataReplicationService:Start()
	table.insert(connections, DataService:ObserveLoaded(markDirty))
	table.insert(connections, DataService.Changed:Connect(markDirty))
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player)
			dirty[player] = nil
		end)
	)
end

function DataReplicationService:Destroy()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(dirty)
end

return DataReplicationService
