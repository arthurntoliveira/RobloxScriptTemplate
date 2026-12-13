--!strict

-- React hook returning the player's main input (KeyboardAndMouse, Gamepad, Touch).
-- Use it to pick button prompts and layouts instead of TouchEnabled checks, which
-- misfire on hybrid devices.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local React = require(ReplicatedStorage.Packages.React)

local function usePreferredInput(): Enum.PreferredInput
	local preferredInput, setPreferredInput = React.useState(UserInputService.PreferredInput)

	React.useEffect(function()
		local connection = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
			setPreferredInput(UserInputService.PreferredInput)
		end)
		setPreferredInput(UserInputService.PreferredInput)
		return function()
			connection:Disconnect()
		end
	end, {})

	return preferredInput
end

return usePreferredInput
