--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Runtime.Bootstrap)
local DataController = require(script.Parent.Controllers.DataController)
local PingController = require(script.Parent.Controllers.PingController)
local UIController = require(script.Parent.Controllers.UIController)

local app = Bootstrap.Start({
	DataController,
	UIController,
	-- Removable example.
	PingController,
})

script.Destroying:Connect(function()
	app:Destroy()
end)
