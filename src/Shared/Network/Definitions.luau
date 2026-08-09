--!strict

export type Direction = "ClientToServer" | "ServerToClient"
export type RateLimit = {
	Capacity: number,
	RefillPerSecond: number,
}
export type RemoteDefinition = {
	Direction: Direction,
	Validate: (payload: any) -> (boolean, string?),
	RateLimit: RateLimit?,
}

export type PingRequest = {
	ClientTimestamp: number,
}

export type PongResponse = {
	ClientTimestamp: number,
	ServerTimestamp: number,
}

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function hasOnlyKeys(value: { [any]: any }, allowed: { [string]: boolean }): boolean
	for key in value do
		if type(key) ~= "string" or not allowed[key] then
			return false
		end
	end
	return true
end

local PING_KEYS = table.freeze({ ClientTimestamp = true })
local PONG_KEYS = table.freeze({ ClientTimestamp = true, ServerTimestamp = true })

local Definitions: { [string]: RemoteDefinition } = {
	-- Removable example proving both network directions.
	Ping = {
		Direction = "ClientToServer",
		RateLimit = {
			Capacity = 3,
			RefillPerSecond = 0.5,
		},
		Validate = function(payload: any): (boolean, string?)
			if type(payload) ~= "table" or not hasOnlyKeys(payload, PING_KEYS) then
				return false, "payload must contain only ClientTimestamp"
			end
			if not isFiniteNumber(payload.ClientTimestamp) then
				return false, "ClientTimestamp must be a finite number"
			end
			return true, nil
		end,
	},
	Pong = {
		Direction = "ServerToClient",
		Validate = function(payload: any): (boolean, string?)
			if type(payload) ~= "table" or not hasOnlyKeys(payload, PONG_KEYS) then
				return false, "payload must contain only ClientTimestamp and ServerTimestamp"
			end
			if not isFiniteNumber(payload.ClientTimestamp) or not isFiniteNumber(payload.ServerTimestamp) then
				return false, "timestamps must be finite numbers"
			end
			return true, nil
		end,
	},
}

for _, definition in Definitions do
	if definition.RateLimit ~= nil then
		table.freeze(definition.RateLimit)
	end
	table.freeze(definition)
end
return table.freeze(Definitions)
