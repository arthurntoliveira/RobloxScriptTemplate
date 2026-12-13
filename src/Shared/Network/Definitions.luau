--!strict

-- Single source of truth for every remote in the game.
--
-- Each remote carries exactly one payload object. Declare:
--   Direction    who sends it: "ClientToServer" or "ServerToClient".
--   Validate     a Schema validator for the payload. Clients are untrusted: bound
--                every number, string, and array.
--   RateLimit    required for ClientToServer: token bucket per player and remote.
--   Reliability  optional, "Reliable" by default. "Unreliable" uses an
--                UnreliableRemoteEvent: may drop or reorder, payload under ~900 bytes.
--                Use it only for frequent, replaceable updates (positions, aim).

local Contract = require(script.Parent.Contract)
local DataSchema = require(script.Parent.Parent.Data.DataSchema)
local Schema = require(script.Parent.Parent.Validation.Schema)

export type RemoteDefinition = Contract.RemoteDefinition
export type RateLimit = Contract.RateLimit

-- Payload types. Keep them next to their definitions.
export type PingRequest = {
	ClientTimestamp: number,
}

export type PongResponse = {
	ClientTimestamp: number,
	ServerTimestamp: number,
}

export type PlayerDataPayload = {
	Data: DataSchema.PlayerData,
}

local Definitions: { [string]: RemoteDefinition } = {
	-- Replicates the owner's saved data. Used by DataReplicationService and DataController.
	PlayerData = {
		Direction = "ServerToClient",
		Validate = Schema.object({
			Data = DataSchema.Validate,
		}),
	},

	-- Removable example proving both network directions.
	Ping = {
		Direction = "ClientToServer",
		RateLimit = {
			Capacity = 3,
			RefillPerSecond = 0.5,
		},
		Validate = Schema.object({
			ClientTimestamp = Schema.number(),
		}),
	},
	Pong = {
		Direction = "ServerToClient",
		Validate = Schema.object({
			ClientTimestamp = Schema.number(),
			ServerTimestamp = Schema.number(),
		}),
	},
}

-- Fails at require time, on both server and client, if a definition is incomplete.
return Contract.Finalize(Definitions)
