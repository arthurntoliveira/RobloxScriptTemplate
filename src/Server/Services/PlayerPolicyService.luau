--!strict

-- Cached PolicyService lookups for compliance checks. Required before selling paid
-- random items (loot boxes, eggs, spins) or enabling trades of paid items.
-- Failures are treated as the most restrictive answer.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)

export type PolicyInfo = {
	ArePaidRandomItemsRestricted: boolean,
	IsPaidItemTradingAllowed: boolean,
	IsSubjectToChinaPolicies: boolean,
	AllowedExternalLinkReferences: { string },
}

local log = Logger.new("PlayerPolicyService")
local cache: { [Player]: PolicyInfo } = {}
local playerRemovingConnection: RBXScriptConnection? = nil

local PlayerPolicyService = {
	Name = "PlayerPolicyService",
	Order = 20,
}

-- Returns the player's policy, or nil when Roblox cannot be reached.
function PlayerPolicyService:GetPolicyAsync(player: Player): PolicyInfo?
	local cached = cache[player]
	if cached ~= nil then
		return cached
	end

	local ok, result = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	if not ok then
		log:Warn(`Could not load policy for user {player.UserId}: {result}`)
		return nil
	end
	if player:IsDescendantOf(Players) then
		cache[player] = result
	end
	return result
end

-- True when the player may not buy paid random items. Defaults to true on failure.
function PlayerPolicyService:ArePaidRandomItemsRestrictedAsync(player: Player): boolean
	local policy = self:GetPolicyAsync(player)
	return policy == nil or policy.ArePaidRandomItemsRestricted
end

-- True when the player may trade items bought with Robux. Defaults to false on failure.
function PlayerPolicyService:IsPaidItemTradingAllowedAsync(player: Player): boolean
	local policy = self:GetPolicyAsync(player)
	return policy ~= nil and policy.IsPaidItemTradingAllowed
end

function PlayerPolicyService:Start()
	playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
		cache[player] = nil
	end)
end

function PlayerPolicyService:Destroy()
	if playerRemovingConnection ~= nil then
		playerRemovingConnection:Disconnect()
		playerRemovingConnection = nil
	end
	table.clear(cache)
end

return PlayerPolicyService
