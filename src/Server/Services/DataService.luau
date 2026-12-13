--!strict

-- Owns every ProfileStore session. Other code reads snapshots and writes through
-- Update, which validates a draft before committing it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStoreTypes = require(script.Parent.Parent.Data.ProfileStoreTypes)
local ProfileStore = require(ServerScriptService.ServerPackages.ProfileStore) :: ProfileStoreTypes.Module
local Signal = require(ReplicatedStorage.Packages.Signal)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)
local DataSchema = require(ReplicatedStorage.Shared.Data.DataSchema)
local PurchaseHistory = require(script.Parent.Parent.Data.PurchaseHistory)

type PlayerData = DataSchema.PlayerData
type Profile = ProfileStoreTypes.Profile<PlayerData>
type Store = ProfileStoreTypes.Store<PlayerData>
type Connection = { Disconnect: (self: any) -> () }

-- Seconds between save retries while confirming a developer product purchase.
local PURCHASE_SAVE_RETRY_SECONDS = 10

local log = Logger.new("DataService")
local profiles: { [Player]: Profile } = {}
local loading: { [Player]: boolean } = {}
local connections: { Connection } = {}
local store: Store? = nil
local destroyed = false

local DataService = {
	Name = "DataService",
	Order = 20,
	-- (player, snapshot) after a profile is loaded, migrated, and validated.
	Loaded = Signal.new() :: Signal.Signal<Player, PlayerData>,
	-- (player, snapshot) after every successful Update.
	Changed = Signal.new() :: Signal.Signal<Player, PlayerData>,
	-- (player) after the session ends; the data is no longer writable.
	Released = Signal.new() :: Signal.Signal<Player>,
}

-- Snapshots handed to signal listeners are shared, so make them read-only.
local function freezeDeep(value: any): any
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value do
			freezeDeep(child)
		end
		table.freeze(value)
	end
	return value
end

local function sharedSnapshot(profile: Profile): PlayerData
	return freezeDeep(DataSchema.Clone(profile.Data))
end

local function getStore(): Store
	assert(store ~= nil, "DataService store has not been initialized")
	return store
end

local function isProductionPlace(): boolean
	return table.find(GameConfig.DataStore.ProductionPlaceIds, game.PlaceId) ~= nil
end

local function getStoreName(): string
	local environment = if isProductionPlace() then "Production" else "Development"
	return `{GameConfig.DataStore.Name}_{environment}`
end

local function kickIfPresent(player: Player, reason: string)
	if player:IsDescendantOf(Players) then
		player:Kick(reason)
	end
end

local function getActiveProfile(player: Player): Profile?
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile
end

local function loadPlayer(player: Player)
	if loading[player] or profiles[player] ~= nil then
		return
	end
	loading[player] = true

	local profile = getStore():StartSessionAsync(`{GameConfig.DataStore.KeyPrefix}{player.UserId}`, {
		Cancel = function()
			return destroyed or not player:IsDescendantOf(Players)
		end,
	})
	loading[player] = nil

	if profile == nil then
		kickIfPresent(player, "Your data could not be loaded. Please try again.")
		return
	end

	-- Associates the key with the user for GDPR/RTBF requests.
	profile:AddUserId(player.UserId)

	local migrated, migrationError = xpcall(function()
		DataSchema.Migrate(profile.Data)
		profile:Reconcile()
	end, debug.traceback)
	local valid, validationError = DataSchema.Validate(profile.Data)

	if not migrated or not valid then
		log:Error(`Rejected data for user {player.UserId}: {migrationError or validationError}`)
		profile:EndSession()
		kickIfPresent(player, "Your data could not be validated. Please try again.")
		return
	end

	if destroyed or not player:IsDescendantOf(Players) then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	profile.OnSessionEnd:Connect(function()
		-- removePlayer clears the entry first, so a match here means the session was
		-- ended elsewhere (for example the player joined another server).
		if profiles[player] == profile then
			profiles[player] = nil
			DataService.Released:Fire(player)
			kickIfPresent(player, "Your data session ended. Please rejoin.")
		end
	end)
	DataService.Loaded:Fire(player, sharedSnapshot(profile))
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
	local useMock = RunService:IsStudio() and GameConfig.DataStore.UseMockInStudio
	store = if useMock then liveStore.Mock else liveStore

	if useMock then
		log:Info("Using the in-memory mock store; Studio sessions are not saved")
	elseif not RunService:IsStudio() and #GameConfig.DataStore.ProductionPlaceIds == 0 then
		log:Warn(
			"GameConfig.DataStore.ProductionPlaceIds is empty: this server saves to the Development store."
				.. " Add your live place IDs before launch."
		)
	end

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
	return getActiveProfile(player) ~= nil
end

-- Returns an independent, mutable copy of the player's data, or nil if not loaded.
function DataService:GetSnapshot(player: Player): PlayerData?
	local profile = getActiveProfile(player)
	if profile == nil then
		return nil
	end
	return DataSchema.Clone(profile.Data)
end

-- Calls callback for every player whose data is loaded now and in the future.
-- The snapshot is read-only. Disconnect the returned connection to stop.
function DataService:ObserveLoaded(callback: (player: Player, snapshot: PlayerData) -> ()): Connection
	local connection = DataService.Loaded:Connect(callback)
	for player, profile in profiles do
		if profile:IsActive() then
			task.spawn(callback, player, sharedSnapshot(profile))
		end
	end
	return connection
end

-- Yields until the player's data is loaded. Returns false if the player left,
-- the service shut down, or the timeout elapsed.
function DataService:WaitForLoadedAsync(player: Player, timeoutSeconds: number?): boolean
	local deadline = os.clock() + (timeoutSeconds or math.huge)
	while not destroyed and player:IsDescendantOf(Players) and os.clock() < deadline do
		if self:IsLoaded(player) then
			return true
		end
		task.wait(0.25)
	end
	return self:IsLoaded(player)
end

-- Applies mutate to an isolated draft and commits it only if the result is valid.
-- mutate must not yield. Returns false and a reason when nothing was committed.
function DataService:Update(player: Player, mutate: (data: PlayerData) -> ()): (boolean, string?)
	local profile = getActiveProfile(player)
	if profile == nil then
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
	DataService.Changed:Fire(player, sharedSnapshot(profile))

	return true, nil
end

-- Grants a developer product exactly once and reports PurchaseGranted only after
-- the grant is saved to the DataStore. Call it from MarketplaceService.ProcessReceipt.
-- grant mutates the data draft and must not yield.
function DataService:ProcessPurchaseAsync(
	player: Player,
	purchaseId: string,
	grant: (data: PlayerData) -> ()
): Enum.ProductPurchaseDecision
	local profile = getActiveProfile(player)
	if profile == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if not PurchaseHistory.Has(profile.Data.PurchaseIds, purchaseId) then
		local ok, reason = self:Update(player, function(data)
			grant(data)
			PurchaseHistory.Record(data.PurchaseIds, purchaseId, GameConfig.DataStore.PurchaseHistorySize)
		end)
		if not ok then
			log:Error(`Could not grant purchase {purchaseId} to user {player.UserId}: {reason}`)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
	end

	local function isSaved(): boolean
		return PurchaseHistory.Has(profile.LastSavedData.PurchaseIds, purchaseId)
	end

	-- Roblox retries unacknowledged receipts, so only acknowledge saved grants.
	while profile:IsActive() do
		if isSaved() then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local lastSavedData = profile.LastSavedData
		profile:Save()
		if profile.LastSavedData == lastSavedData then
			profile.OnAfterSave:Wait()
		end
		if isSaved() then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		if profile:IsActive() then
			task.wait(PURCHASE_SAVE_RETRY_SECONDS)
		end
	end

	return Enum.ProductPurchaseDecision.NotProcessedYet
end

function DataService:Destroy()
	destroyed = true
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)

	local loadedPlayers: { Player } = {}
	for player in profiles do
		table.insert(loadedPlayers, player)
	end
	for _, player in loadedPlayers do
		removePlayer(player)
	end

	DataService.Loaded:Destroy()
	DataService.Changed:Destroy()
	DataService.Released:Destroy()
end

return DataService
