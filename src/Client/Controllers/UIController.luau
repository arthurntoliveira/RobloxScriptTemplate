--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local App = require(script.Parent.Parent.UI.App)

type ReactRoot = {
	render: (self: ReactRoot, element: any) -> (),
	unmount: (self: ReactRoot) -> (),
}

local screenGui: ScreenGui? = nil
local root: ReactRoot? = nil

local UIController = {
	Name = "UIController",
	Order = 10,
}

function UIController:Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local nextScreenGui = Instance.new("ScreenGui")
	nextScreenGui.Name = "GameUI"
	nextScreenGui.IgnoreGuiInset = true
	nextScreenGui.ResetOnSpawn = false
	nextScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	nextScreenGui.Parent = playerGui
	screenGui = nextScreenGui

	local nextRoot = ReactRoblox.createRoot(nextScreenGui) :: ReactRoot
	root = nextRoot
	nextRoot:render(React.createElement(App))
end

function UIController:Destroy()
	if root ~= nil then
		root:unmount()
		root = nil
	end
	if screenGui ~= nil then
		screenGui:Destroy()
		screenGui = nil
	end
end

return UIController
