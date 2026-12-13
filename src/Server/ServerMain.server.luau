--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Runtime.Bootstrap)
local DataReplicationService = require(script.Parent.Services.DataReplicationService)
local DataService = require(script.Parent.Services.DataService)
local NetworkService = require(script.Parent.Services.NetworkService)
local PingService = require(script.Parent.Services.PingService)
local PlayerPolicyService = require(script.Parent.Services.PlayerPolicyService)
local PurchaseService = require(script.Parent.Services.PurchaseService)

local app = Bootstrap.Start({
	NetworkService,
	DataService,
	PlayerPolicyService,
	DataReplicationService,
	PurchaseService,
	-- Removable example.
	PingService,
})

game:BindToClose(function()
	app:Destroy()
end)
