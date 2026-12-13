--!strict

-- Client side of the network contract. Never yields: calls made before the server
-- remotes replicate are queued in order and flushed once the remote exists.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(script.Parent.Parent.Config.GameConfig)
local Contract = require(script.Parent.Contract)
local Definitions = require(script.Parent.Definitions)
local Logger = require(script.Parent.Parent.Runtime.Logger)
local Schema = require(script.Parent.Parent.Validation.Schema)

assert(RunService:IsClient(), "Shared.Network.Client can only be required by the client")

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

local log = Logger.new("NetworkClient")
local resolved: { [string]: any } = {}
local pending: { [string]: { (remote: any) -> () } } = {}

local function getDefinition(name: string): Definitions.RemoteDefinition
	local definition = Definitions[name]
	assert(definition ~= nil, `Unknown remote: {name}`)
	return definition
end

-- Calls callback with the remote now if it is known, otherwise once it replicates.
local function withRemote(name: string, definition: Definitions.RemoteDefinition, callback: (remote: any) -> ())
	local remote = resolved[name]
	if remote ~= nil then
		callback(remote)
		return
	end

	local queue = pending[name]
	if queue ~= nil then
		table.insert(queue, callback)
		return
	end

	queue = { callback }
	pending[name] = queue
	task.spawn(function()
		-- No timeout: Roblox warns about an infinite yield if the server never creates it.
		local folder = ReplicatedStorage:WaitForChild(GameConfig.NetworkFolderName)
		local instance = folder:WaitForChild(name)
		local className = Contract.ClassName(definition)
		if not instance:IsA(className) then
			log:Error(`Remote {name} is a {instance.ClassName}, expected {className}`)
			return
		end

		resolved[name] = instance
		pending[name] = nil
		for _, queued in queue do
			local ok, message = xpcall(queued :: any, debug.traceback, instance)
			if not ok then
				log:Error(`Queued call on {name} failed: {message}`)
			end
		end
	end)
end

local Client = {}

-- Sends a request to the server. The payload is validated locally first so
-- contract mistakes surface during development instead of being dropped silently.
function Client.FireServer(name: string, payload: any)
	local definition = getDefinition(name)
	assert(definition.Direction == "ClientToServer", `{name} cannot be sent from the client`)
	local valid, reason = Schema.check(definition.Validate, payload)
	assert(valid, `Invalid {name} payload: {reason}`)

	withRemote(name, definition, function(remote)
		remote:FireServer(payload)
	end)
end

-- Listens to a server message. The handler receives the validated payload.
function Client.On(name: string, handler: (payload: any) -> ()): Connection
	local definition = getDefinition(name)
	assert(definition.Direction == "ServerToClient", `{name} cannot be received by the client`)

	local rbxConnection: RBXScriptConnection? = nil
	local connection = {
		Connected = true,
	} :: any

	function connection.Disconnect(self: Connection)
		self.Connected = false
		if rbxConnection ~= nil then
			rbxConnection:Disconnect()
			rbxConnection = nil
		end
	end

	withRemote(name, definition, function(remote)
		if not connection.Connected then
			return
		end
		rbxConnection = remote.OnClientEvent:Connect(function(...)
			local arguments = table.pack(...)
			if arguments.n ~= 1 then
				log:Warn(`{name} must provide exactly one payload object`)
				return
			end
			local valid, reason = Schema.check(definition.Validate, arguments[1])
			if not valid then
				log:Warn(`Dropped invalid {name} payload from the server: {reason}`)
				return
			end
			handler(arguments[1])
		end)
	end)

	return connection
end

return table.freeze(Client)
