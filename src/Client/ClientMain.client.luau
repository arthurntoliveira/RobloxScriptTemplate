--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Runtime.Bootstrap)
local PingController = require(script.Parent.Controllers.PingController)
local UIController = require(script.Parent.Controllers.UIController)

local app = Bootstrap.Start({
	UIController,
	PingController,
})

script.Destroying:Connect(function()
	app:Destroy()
end)
