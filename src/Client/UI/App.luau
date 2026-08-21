--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)

local function App()
	-- Compose game screens here as the project grows.
	return React.createElement(React.Fragment)
end

return App
