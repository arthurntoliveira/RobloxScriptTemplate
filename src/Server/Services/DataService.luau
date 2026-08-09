--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStoreTypes = require(script.Parent.Parent.Data.ProfileStoreTypes)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore) :: ProfileStoreTypes.Module
local Signal = require(ReplicatedStorage.Packages.Signal)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)
local DataSchema = require(script.Parent.Parent.Data.DataSchema)

type PlayerData = DataSchema.PlayerData
type Profile = ProfileStoreTypes.Profile<PlayerData>
type Store = ProfileStoreTypes.Store<PlayerData>

local log = Logger.new("DataService")
local profiles: { [Player]: Profile } = {}
local connections: { any } = {}
local store: Store? = nil
local destroyed = false

local DataService = {
	Name = "DataService",
	Order = 20,
	Loaded = Signal.new(),
	Released = Signal.new(),
}

local function getStore(): Store
	assert(store ~= nil, "DataService store has not been initialized")
	return store
end

local function getStoreName(): string
	local environment = if table.find(GameConfig.DataStore.ProductionPlaceIds, game.PlaceId) ~= nil
		then "Production"
		else "Development"
	return `{GameConfig.DataStore.Name}_{environment}`
end

local function disconnectAll()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function kickIfPresent(player: Player, reason: string)
	if player:IsDescendantOf(Players) then
		player:Kick(reason)
	end
end

local function loadPlayer(player: Player)
	local profile = getStore():StartSessionAsync(`{GameConfig.DataStore.KeyPrefix}{player.UserId}`, {
		Cancel = function()
			return destroyed or not player:IsDescendantOf(Players)
		end,
	})

	if profile == nil then
		kickIfPresent(player, "Não foi possível carregar seus dados. Tente novamente.")
		return
	end

	profile:AddUserId(player.UserId)

	local migrated, migrationError = xpcall(function()
		DataSchema.Migrate(profile.Data)
		profile:Reconcile()
	end, debug.traceback)
	local valid, validationError = DataSchema.Validate(profile.Data)

	if not migrated or not valid then
		log:Warn(`Rejected data for user {player.UserId}`, migrationError or validationError)
		profile:EndSession()
		kickIfPresent(player, "Seus dados não puderam ser validados. Tente novamente.")
		return
	end

	if destroyed or not player:IsDescendantOf(Players) then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	profile.OnSessionEnd:Connect(function()
		if profiles[player] == profile then
			profiles[player] = nil
			DataService.Released:Fire(player)
		end
		kickIfPresent(player, "Sua sessão de dados foi encerrada. Entre novamente.")
	end)
	DataService.Loaded:Fire(player, DataSchema.Clone(profile.Data))
end

local function removePlayer(player: Player)
	local profile = profiles[player]
	if profile ~= nil then
		profiles[player] = nil
		profile:EndSession()
		DataService.Released:Fire(player)
	end
end

function DataService:Init()
	local liveStore = ProfileStore.New(getStoreName(), DataSchema.Template)
	store = if RunService:IsStudio() and GameConfig.DataStore.UseMockInStudio then liveStore.Mock else liveStore

	table.insert(
		connections,
		ProfileStore.OnError:Connect(function(message: string, storeName: string, profileKey: string)
			log:Warn(`ProfileStore error in {storeName}/{profileKey}: {message}`)
		end)
	)
	table.insert(
		connections,
		ProfileStore.OnCriticalToggle:Connect(function(isCritical: boolean)
			if isCritical then
				log:Warn("ProfileStore entered critical state")
			else
				log:Info("ProfileStore left critical state")
			end
		end)
	)
end

function DataService:Start()
	table.insert(
		connections,
		Players.PlayerAdded:Connect(function(player)
			task.spawn(loadPlayer, player)
		end)
	)
	table.insert(connections, Players.PlayerRemoving:Connect(removePlayer))

	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
end

function DataService:IsLoaded(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and profile:IsActive()
end

function DataService:GetSnapshot(player: Player): PlayerData?
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return DataSchema.Clone(profile.Data)
end

function DataService:Update(player: Player, mutate: (data: PlayerData) -> ()): (boolean, string?)
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return false, "profile is not active"
	end

	local draft = DataSchema.Clone(profile.Data)
	local mutationThread = coroutine.create(function()
		mutate(draft)
	end)
	local ok, mutationError = coroutine.resume(mutationThread)

	if not ok then
		return false, debug.traceback(mutationThread, tostring(mutationError))
	end
	if coroutine.status(mutationThread) ~= "dead" then
		coroutine.close(mutationThread)
		return false, "data mutation callbacks cannot yield"
	end

	local valid, validationError = DataSchema.Validate(draft)
	if not valid then
		return false, validationError
	end
	if not profile:IsActive() then
		return false, "profile is no longer active"
	end

	-- Commit a second clone so the mutation callback cannot retain a live reference.
	profile.Data = DataSchema.Clone(draft)

	return true, nil
end

function DataService:Destroy()
	destroyed = true
	disconnectAll()

	local loadedPlayers: { Player } = {}
	for player in profiles do
		table.insert(loadedPlayers, player)
	end
	for _, player in loadedPlayers do
		removePlayer(player)
	end

	DataService.Loaded:Destroy()
	DataService.Released:Destroy()
end

return DataService
