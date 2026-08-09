--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Runtime.Bootstrap)
local PingController = require(script.Parent.Controllers.PingController)

local app = Bootstrap.Start({
	PingController,
})

script.Destroying:Connect(function()
	app:Destroy()
end)
