--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Definitions = require(ReplicatedStorage.Shared.Network.Definitions)
local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)
local RateLimiter = require(script.Parent.Parent.Network.RateLimiter)

type Handler = (player: Player, payload: any) -> ()

local log = Logger.new("NetworkService")
local limiter = RateLimiter.new()
local remotes: { [string]: RemoteEvent } = {}
local connections: { [string]: RBXScriptConnection } = {}
local playerRemovingConnection: RBXScriptConnection? = nil

local NetworkService = {
	Name = "NetworkService",
	Order = 10,
}

local function validate(definition: Definitions.RemoteDefinition, payload: any): (boolean, string?)
	local ok, valid, reason = xpcall(definition.Validate, debug.traceback, payload)

	if not ok then
		return false, tostring(valid)
	end
	return valid, reason
end

function NetworkService:Init()
	local existing = ReplicatedStorage:FindFirstChild(GameConfig.NetworkFolderName)
	if existing ~= nil then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = GameConfig.NetworkFolderName
	folder.Parent = ReplicatedStorage

	for name in Definitions do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
end

function NetworkService:Bind(name: string, handler: Handler)
	local definition = Definitions[name]
	assert(definition ~= nil, `Unknown remote: {name}`)
	assert(definition.Direction == "ClientToServer", `{name} cannot be bound as a client request`)
	assert(rawget(connections, name) == nil, `{name} already has a server handler`)

	connections[name] = remotes[name].OnServerEvent:Connect(function(player, ...)
		local rateLimit = definition.RateLimit
		if rateLimit ~= nil and not limiter:Allow(player, name, rateLimit.Capacity, rateLimit.RefillPerSecond) then
			return
		end

		local arguments = table.pack(...)
		if arguments.n ~= 1 then
			return
		end
		local payload = arguments[1]

		local valid, reason = validate(definition, payload)
		if not valid then
			log:Warn(`Invalid payload from user {player.UserId} on {name}: {reason or "unknown reason"}`)
			return
		end

		local handlerResult = table.pack(xpcall(function()
			handler(player, payload)
		end, debug.traceback))
		if not handlerResult[1] then
			log:Warn(`Handler failed for {name}: {handlerResult[2]}`)
		end
	end)
end

function NetworkService:FireClient(player: Player, name: string, payload: any)
	local definition = Definitions[name]
	assert(definition ~= nil, `Unknown remote: {name}`)
	assert(definition.Direction == "ServerToClient", `{name} cannot be sent by the server`)
	local valid, reason = validate(definition, payload)
	assert(valid, reason or "Invalid server payload")
	remotes[name]:FireClient(player, payload)
end

function NetworkService:FireAllClients(name: string, payload: any)
	local definition = Definitions[name]
	assert(definition ~= nil, `Unknown remote: {name}`)
	assert(definition.Direction == "ServerToClient", `{name} cannot be sent by the server`)
	local valid, reason = validate(definition, payload)
	assert(valid, reason or "Invalid server payload")
	remotes[name]:FireAllClients(payload)
end

function NetworkService:Start()
	self:Bind("Ping", function(player, payload: Definitions.PingRequest)
		local response: Definitions.PongResponse = {
			ClientTimestamp = payload.ClientTimestamp,
			ServerTimestamp = Workspace:GetServerTimeNow(),
		}
		self:FireClient(player, "Pong", response)
	end)

	playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
		limiter:RemovePlayer(player)
	end)
end

function NetworkService:Destroy()
	if playerRemovingConnection then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	limiter:Destroy()

	for _, remote in remotes do
		remote:Destroy()
	end
	table.clear(remotes)
end

return NetworkService
