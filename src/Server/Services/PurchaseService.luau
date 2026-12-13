--!strict

-- Handles every Robux purchase on the server:
--   * Developer products through MarketplaceService.ProcessReceipt, granted once
--     and acknowledged only after DataService confirms the save.
--   * Game pass ownership with a per-player cache that updates on purchase.
--
-- Roblox allows a single ProcessReceipt callback per server: never assign it elsewhere.
-- Clients may prompt purchases directly; only this service decides what is granted.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Packages.Signal)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)
local GamePasses = require(script.Parent.Parent.Monetization.GamePasses)
local Products = require(script.Parent.Parent.Monetization.Products)
local DataService = require(script.Parent.DataService)

type Connection = { Disconnect: (self: any) -> () }
type ReceiptInfo = {
	PurchaseId: string,
	PlayerId: number,
	ProductId: number,
	CurrencySpent: number,
}

local log = Logger.new("PurchaseService")
local connections: { Connection } = {}
local passOwnership: { [Player]: { [number]: boolean } } = {}
local passNamesById: { [number]: string } = {}

for name, passId in GamePasses do
	passNamesById[passId] = name
end

local PurchaseService = {
	Name = "PurchaseService",
	Order = 40,
	-- (player, passName) when a player buys a game pass during this session.
	GamePassPurchased = Signal.new() :: Signal.Signal<Player, string>,
}

local function processReceipt(receiptInfo: ReceiptInfo): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if player == nil then
		-- Roblox retries when the player is in a server again.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local product = Products[receiptInfo.ProductId]
	if product == nil then
		log:Error(`Receipt {receiptInfo.PurchaseId} is for unknown product {receiptInfo.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if not DataService:WaitForLoadedAsync(player, GameConfig.DataStore.PurchaseLoadTimeout) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local decision = DataService:ProcessPurchaseAsync(player, receiptInfo.PurchaseId, function(data)
		product.Grant(data, player)
	end)
	if decision == Enum.ProductPurchaseDecision.PurchaseGranted then
		log:Info(`Granted {product.Name} to user {player.UserId} (receipt {receiptInfo.PurchaseId})`)
	end
	return decision
end

local function getPassId(passName: string): number
	local passId = GamePasses[passName]
	assert(passId ~= nil, `Unknown game pass: {passName}`)
	return passId
end

-- Returns whether the player owns the pass. Yields on the first check per player;
-- returns false if Roblox cannot be reached, so never take paid items away on false.
function PurchaseService:OwnsGamePassAsync(player: Player, passName: string): boolean
	local passId = getPassId(passName)
	local cache = passOwnership[player]
	if cache == nil then
		cache = {}
		passOwnership[player] = cache
	end
	if cache[passId] ~= nil then
		return cache[passId]
	end

	local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
	if not ok then
		log:Warn(`Could not check game pass {passName} for user {player.UserId}: {owns}`)
		return false
	end
	-- The player may have left while the request yielded.
	if passOwnership[player] == cache then
		cache[passId] = owns
	end
	return owns
end

function PurchaseService:Start()
	MarketplaceService.ProcessReceipt = processReceipt

	table.insert(
		connections,
		MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
			local passName = passNamesById[passId]
			if not purchased or passName == nil then
				return
			end
			local cache = passOwnership[player]
			if cache == nil then
				cache = {}
				passOwnership[player] = cache
			end
			cache[passId] = true
			PurchaseService.GamePassPurchased:Fire(player, passName)
		end)
	)
	table.insert(
		connections,
		Players.PlayerRemoving:Connect(function(player)
			passOwnership[player] = nil
		end)
	)
end

function PurchaseService:Destroy()
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	table.clear(passOwnership)
	PurchaseService.GamePassPurchased:Destroy()
end

return PurchaseService
