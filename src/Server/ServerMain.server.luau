--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bootstrap = require(ReplicatedStorage.Shared.Runtime.Bootstrap)
local DataService = require(script.Parent.Services.DataService)
local NetworkService = require(script.Parent.Services.NetworkService)

local app = Bootstrap.Start({
	NetworkService,
	DataService,
})

game:BindToClose(function()
	app:Destroy()
end)
