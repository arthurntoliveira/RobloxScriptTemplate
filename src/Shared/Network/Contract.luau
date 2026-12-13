--!strict

-- Types and load-time rules shared by every remote definition.

local Schema = require(script.Parent.Parent.Validation.Schema)

export type Direction = "ClientToServer" | "ServerToClient"
export type Reliability = "Reliable" | "Unreliable"
export type RateLimit = {
	-- Burst size: requests allowed back to back.
	Capacity: number,
	-- Sustained rate: tokens restored per second.
	RefillPerSecond: number,
}
export type RemoteDefinition = {
	Direction: Direction,
	Validate: Schema.Validator,
	RateLimit: RateLimit?,
	Reliability: Reliability?,
}

local Contract = {}

-- Raises a descriptive error when a definition is incomplete or unsafe.
function Contract.AssertDefinition(name: string, definition: any)
	assert(string.match(name, "^%u%w*$") ~= nil, `Remote name {name} must be PascalCase alphanumeric`)
	assert(type(definition) == "table", `{name} must be a table`)
	assert(
		definition.Direction == "ClientToServer" or definition.Direction == "ServerToClient",
		`{name}.Direction must be "ClientToServer" or "ServerToClient"`
	)
	assert(type(definition.Validate) == "function", `{name}.Validate must be a function`)
	assert(
		definition.Reliability == nil or definition.Reliability == "Reliable" or definition.Reliability == "Unreliable",
		`{name}.Reliability must be "Reliable" or "Unreliable"`
	)

	local rateLimit = definition.RateLimit
	if definition.Direction == "ClientToServer" then
		assert(rateLimit ~= nil, `{name} is ClientToServer and needs a RateLimit`)
	end
	if rateLimit ~= nil then
		assert(
			type(rateLimit.Capacity) == "number" and rateLimit.Capacity >= 1,
			`{name}.RateLimit.Capacity must be >= 1`
		)
		assert(
			type(rateLimit.RefillPerSecond) == "number" and rateLimit.RefillPerSecond > 0,
			`{name}.RateLimit.RefillPerSecond must be > 0`
		)
	end
end

-- Validates, freezes, and returns the whole definitions table.
function Contract.Finalize(definitions: { [string]: RemoteDefinition }): { [string]: RemoteDefinition }
	for name, definition in definitions do
		Contract.AssertDefinition(name, definition)
		if definition.RateLimit ~= nil then
			table.freeze(definition.RateLimit)
		end
		table.freeze(definition)
	end
	return table.freeze(definitions)
end

function Contract.ClassName(definition: RemoteDefinition): string
	return if definition.Reliability == "Unreliable" then "UnreliableRemoteEvent" else "RemoteEvent"
end

return table.freeze(Contract)
