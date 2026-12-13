# Client and UI

The client presents the game and sends intentions. It never decides outcomes that matter (currency, inventory, damage, rewards).

## Controllers

Client lifecycle modules live in `src/Client/Controllers` and are listed in `ClientMain.client.luau`. They follow the same `Init` / `Start` / `Destroy` contract as server services ([Architecture](architecture.md#lifecycle)).

| Controller | Order | Responsibility |
| --- | --- | --- |
| `DataController` | 5 | Latest copy of the local player's data |
| `UIController` | 10 | Creates the `GameUI` ScreenGui and renders `UI/App.luau` with React |
| `PingController` | 10 | Removable example |

Put input handling, camera logic, effects, and other presentation concerns in their own controllers.

## React UI

`UIController` creates one `ScreenGui` named `GameUI` (`IgnoreGuiInset = true`, `ResetOnSpawn = false`) and mounts a React root rendering `src/Client/UI/App.luau`. Compose screens under `src/Client/UI` and render them from `App`. For example, with a `Hud` component in `src/Client/UI/Screens/Hud.luau`:

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local Hud = require(script.Parent.Screens.Hud)

local function App()
	return React.createElement(Hud)
end

return App
```

The template uses [React Lua](https://jsdotlua.github.io/react-lua/) (`React` and `ReactRoblox` 17), which follows React's function component and hooks API.

## Hooks

`src/Client/UI/Hooks`:

### `usePlayerData()`

Returns the local player's replicated data, or `nil` while the profile loads, and re-renders when the server sends new data.

```luau
local usePlayerData = require(script.Parent.Parent.Hooks.usePlayerData)

local function CoinsLabel()
	local data = usePlayerData()
	return React.createElement("TextLabel", {
		Size = UDim2.fromOffset(200, 50),
		Text = if data then `Coins: {data.Coins}` else "Loading...",
	})
end
```

### `usePreferredInput()`

Returns `UserInputService.PreferredInput` (`Enum.PreferredInput.KeyboardAndMouse`, `Gamepad`, or `Touch`) and updates when the player switches devices. Use it to choose button prompts and layouts.

```luau
local usePreferredInput = require(script.Parent.Parent.Hooks.usePreferredInput)

local function CollectHint()
	local input = usePreferredInput()
	local text = if input == Enum.PreferredInput.Touch
		then "Tap to collect"
		elseif input == Enum.PreferredInput.Gamepad then "Press X to collect"
		else "Press E to collect"
	return React.createElement("TextLabel", { Text = text })
end
```

Do not choose layouts from `TouchEnabled`, `KeyboardEnabled`, or `LastInputType`; they misfire on hybrid devices such as tablets with keyboards.

## Input

For gameplay actions, use the Input Action System: an `InputContext` groups `InputAction`s, each with one `InputBinding` per device (keyboard, gamepad, touch), so one handler works everywhere. Raise a higher-priority context with sinking enabled to block gameplay keys while a menu is open. Avoid `ContextActionService` and raw `UserInputService.InputBegan` for gameplay.

## Talking to the server

Use `NetworkClient.FireServer` for requests and `NetworkClient.On` for messages ([Networking](networking.md#client-api)). Show optimistic feedback if you like, but always reconcile with what the server sends back.

## Testing on devices

Use Studio's Device Emulator for phone, tablet, and console layouts, and test with keyboard, gamepad, and touch input before release.
