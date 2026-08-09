--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(script.Parent.Parent.Config.GameConfig)
local Definitions = require(script.Parent.Definitions)

assert(RunService:IsClient(), "Shared.Network.Client can only be required by the client")

local function getDefinition(name: string): Definitions.RemoteDefinition
	local definition = Definitions[name]
	assert(definition ~= nil, `Unknown remote: {name}`)
	return definition
end

local function getRemote(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild(GameConfig.NetworkFolderName, 10)
	assert(folder ~= nil, `Network folder {GameConfig.NetworkFolderName} was not created by the server`)

	local remote = folder:WaitForChild(name, 10)
	assert(remote ~= nil and remote:IsA("RemoteEvent"), `RemoteEvent {name} is unavailable`)
	return remote
end

local function validate(definition: Definitions.RemoteDefinition, payload: any)
	local valid, reason = definition.Validate(payload)
	assert(valid, reason or "Invalid remote payload")
end

local Client = {}

function Client.FireServer(name: string, payload: any)
	local definition = getDefinition(name)
	assert(definition.Direction == "ClientToServer", `{name} cannot be sent from the client`)
	validate(definition, payload)
	getRemote(name):FireServer(payload)
end

function Client.On(name: string, handler: (payload: any) -> ()): RBXScriptConnection
	local definition = getDefinition(name)
	assert(definition.Direction == "ServerToClient", `{name} cannot be received by the client`)

	return getRemote(name).OnClientEvent:Connect(function(...)
		local arguments = table.pack(...)
		assert(arguments.n == 1, `{name} must provide exactly one payload object`)
		validate(definition, arguments[1])
		handler(arguments[1])
	end)
end

return table.freeze(Client)
