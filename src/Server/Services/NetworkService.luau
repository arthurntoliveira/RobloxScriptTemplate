--!strict

-- Server side of the network contract. Creates one remote per definition and
-- enforces, in order: rate limit, single payload argument, payload schema.
-- Handlers only run for requests that passed every check.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Contract = require(ReplicatedStorage.Shared.Network.Contract)
local Definitions = require(ReplicatedStorage.Shared.Network.Definitions)
local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)
local Schema = require(ReplicatedStorage.Shared.Validation.Schema)
local RateLimiter = require(script.Parent.Parent.Network.RateLimiter)

type Handler = (player: Player, payload: any) -> ()

local log = Logger.new("NetworkService")
local limiter = RateLimiter.new()
local remotes: { [string]: any } = {}
local connections: { [string]: RBXScriptConnection } = {}
local playerRemovingConnection: RBXScriptConnection? = nil
local folder: Folder? = nil

local NetworkService = {
	Name = "NetworkService",
	Order = 10,
}

local function getDefinition(name: string): Definitions.RemoteDefinition
	local definition = Definitions[name]
	assert(definition ~= nil, `Unknown remote: {name}`)
	return definition
end

local function getServerToClientRemote(name: string, payload: any): any
	local definition = getDefinition(name)
	assert(definition.Direction == "ServerToClient", `{name} cannot be sent by the server`)
	local valid, reason = Schema.check(definition.Validate, payload)
	assert(valid, `Invalid {name} payload: {reason}`)

	local remote = remotes[name]
	assert(remote ~= nil, "NetworkService has not been initialized")
	return remote
end

function NetworkService:Init()
	local existing = ReplicatedStorage:FindFirstChild(GameConfig.NetworkFolderName)
	if existing ~= nil then
		existing:Destroy()
	end

	local nextFolder = Instance.new("Folder")
	nextFolder.Name = GameConfig.NetworkFolderName

	for name, definition in Definitions do
		local remote = Instance.new(Contract.ClassName(definition))
		remote.Name = name
		remote.Parent = nextFolder
		remotes[name] = remote
	end

	-- Parent last so clients see a complete folder.
	nextFolder.Parent = ReplicatedStorage
	folder = nextFolder
end

-- Registers the single server handler for a ClientToServer remote.
-- The payload has already passed the rate limit and schema; validate game context
-- (ownership, distance, cooldown, state) inside the handler.
function NetworkService:Bind(name: string, handler: Handler)
	local definition = getDefinition(name)
	assert(definition.Direction == "ClientToServer", `{name} cannot be bound as a client request`)
	assert((connections[name] :: RBXScriptConnection?) == nil, `{name} already has a server handler`)
	assert(remotes[name] ~= nil, "NetworkService has not been initialized")

	local rateLimit = definition.RateLimit :: Definitions.RateLimit
	connections[name] = remotes[name].OnServerEvent:Connect(function(player: Player, ...)
		if not limiter:Allow(player, name, rateLimit.Capacity, rateLimit.RefillPerSecond) then
			return
		end

		local arguments = table.pack(...)
		if arguments.n ~= 1 then
			log:Debug(`Dropped {name} from user {player.UserId}: expected one payload, got {arguments.n}`)
			return
		end
		local payload = arguments[1]

		local valid, reason = Schema.check(definition.Validate, payload)
		if not valid then
			log:Debug(`Dropped invalid {name} from user {player.UserId}: {reason}`)
			return
		end

		local ok, message = xpcall(handler :: any, debug.traceback, player, payload)
		if not ok then
			log:Error(`Handler failed for {name} (user {player.UserId}): {message}`)
		end
	end)
end

function NetworkService:FireClient(player: Player, name: string, payload: any)
	getServerToClientRemote(name, payload):FireClient(player, payload)
end

function NetworkService:FireClients(players: { Player }, name: string, payload: any)
	local remote = getServerToClientRemote(name, payload)
	for _, player in players do
		remote:FireClient(player, payload)
	end
end

function NetworkService:FireAllClients(name: string, payload: any)
	getServerToClientRemote(name, payload):FireAllClients(payload)
end

function NetworkService:FireAllClientsExcept(excluded: Player, name: string, payload: any)
	local remote = getServerToClientRemote(name, payload)
	for _, player in Players:GetPlayers() do
		if player ~= excluded then
			remote:FireClient(player, payload)
		end
	end
end

function NetworkService:Start()
	playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
		limiter:RemovePlayer(player)
	end)

	-- Every service binds during its own Start; check once they all ran.
	task.defer(function()
		if folder == nil then
			return -- Destroyed before the check ran.
		end
		for name, definition in Definitions do
			if definition.Direction == "ClientToServer" and (connections[name] :: RBXScriptConnection?) == nil then
				log:Warn(`{name} is a ClientToServer remote without a server handler`)
			end
		end
	end)
end

function NetworkService:Destroy()
	if playerRemovingConnection ~= nil then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	limiter:Destroy()

	table.clear(remotes)
	if folder ~= nil then
		folder:Destroy()
		folder = nil
	end
end

return NetworkService
