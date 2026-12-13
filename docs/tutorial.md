# Tutorial: your first feature

This tutorial builds a complete feature, a **daily reward**, touching every layer of the template: saved data, shared rules, a remote, a server service, a React button, and a test. Follow it once and you will know where everything goes.

The finished feature: a button at the bottom of the screen gives 100 coins once every 24 hours. The client only asks; the server decides.

```mermaid
sequenceDiagram
    participant Button as DailyRewardButton (client)
    participant Net as NetworkService (server)
    participant Reward as DailyRewardService (server)
    participant Data as DataService (server)
    participant Rep as DataReplicationService (server)
    participant Ctrl as DataController (client)

    Button->>Net: FireServer("ClaimDailyReward", {})
    Net->>Net: rate limit + payload schema
    Net->>Reward: handler(player, payload)
    Reward->>Data: Update(player, mutate)
    Data->>Data: validate draft, commit
    Data-->>Rep: Changed(player, snapshot)
    Rep-->>Ctrl: PlayerData { Data = snapshot }
    Ctrl-->>Button: usePlayerData() re-renders
```

## 1. Save when the player last claimed

Open `src/Shared/Data/DataSchema.luau` and add a field, following the [four steps for data changes](player-data.md#adding-or-changing-a-field).

```luau
export type PlayerData = {
	SchemaVersion: number,
	Coins: number,
	Inventory: { string },
	PurchaseIds: { string },
	-- Unix time of the last daily reward claim; 0 means never.
	LastDailyRewardAt: number,
}

local CURRENT_VERSION = 2 -- was 1

local Template: PlayerData = {
	SchemaVersion = CURRENT_VERSION,
	Coins = 0,
	Inventory = {},
	PurchaseIds = {},
	LastDailyRewardAt = 0,
}
```

Add the validator entry inside `Schema.object({ ... })`:

```luau
	LastDailyRewardAt = Schema.integer(0),
```

And the migration for version 2, below the existing one:

```luau
	[2] = function(data: any)
		data.LastDailyRewardAt = 0
	end,
```

Players who saved with version 1 get the field the next time they join.

## 2. Write the rules once, in Shared

The server needs the rules to enforce them, and the client needs them to show whether the reward is ready. Put them in a pure module that both can require. Create `src/Shared/Rules/DailyReward.luau`:

```luau
--!strict

-- Daily reward rules, shared so the server enforces them and the client displays them.

local DailyReward = {
	Amount = 100,
	CooldownSeconds = 24 * 60 * 60,
}

function DailyReward.CanClaim(lastClaimedAt: number, now: number): boolean
	return now - lastClaimedAt >= DailyReward.CooldownSeconds
end

function DailyReward.SecondsUntilNext(lastClaimedAt: number, now: number): number
	return math.max(0, lastClaimedAt + DailyReward.CooldownSeconds - now)
end

return table.freeze(DailyReward)
```

The module receives `now` as a parameter instead of reading the clock itself. That keeps it pure, which makes it trivial to test (step 6).

## 3. Declare the remote

In `src/Shared/Network/Definitions.luau`, add an entry to the `Definitions` table:

```luau
	ClaimDailyReward = {
		Direction = "ClientToServer",
		RateLimit = { Capacity = 2, RefillPerSecond = 0.2 },
		Validate = Schema.object({}),
	},
```

- The client sends a request, so the direction is `ClientToServer`, and a `RateLimit` is mandatory. Two quick clicks are allowed, then one more every five seconds.
- The request carries no data, so the payload is an empty object. `Schema.object({})` rejects any field an exploiter might add.

## 4. Handle the request on the server

Create `src/Server/Services/DailyRewardService.luau`:

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyReward = require(ReplicatedStorage.Shared.Rules.DailyReward)
local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)
local DataService = require(script.Parent.DataService)
local NetworkService = require(script.Parent.NetworkService)

local log = Logger.new("DailyRewardService")

local DailyRewardService = {
	Name = "DailyRewardService",
	Order = 50,
}

function DailyRewardService:Start()
	NetworkService:Bind("ClaimDailyReward", function(player: Player, _payload: {})
		local now = os.time()

		local ok, reason = DataService:Update(player, function(data)
			if not DailyReward.CanClaim(data.LastDailyRewardAt, now) then
				error("daily reward is not ready yet", 0)
			end
			data.LastDailyRewardAt = now
			data.Coins += DailyReward.Amount
		end)

		if ok then
			log:Info(`User {player.UserId} claimed the daily reward`)
		else
			log:Debug(`User {player.UserId} could not claim the daily reward: {reason}`)
		end
	end)
end

return DailyRewardService
```

What makes this safe:

- `NetworkService` has already enforced the rate limit and the payload schema before the handler runs.
- The check (`CanClaim`) and the change happen inside one `Update`, so nothing can change between them.
- Raising an error inside the callback cancels the update: nothing is saved.
- The server uses its own clock. The client never says when it claimed or how many coins it gets.

Register the service in `src/Server/ServerMain.server.luau`:

```luau
local DailyRewardService = require(script.Parent.Services.DailyRewardService)

local app = Bootstrap.Start({
	NetworkService,
	DataService,
	PlayerPolicyService,
	DataReplicationService,
	PurchaseService,
	DailyRewardService, -- new
	PingService,
})
```

`Order = 50` makes it start after the services it uses. Each `Init` runs before any `Start`, so binding a remote in `Start` is always safe.

## 5. Add the button

Create `src/Client/UI/Components/DailyRewardButton.luau`:

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local React = require(ReplicatedStorage.Packages.React)
local DailyReward = require(ReplicatedStorage.Shared.Rules.DailyReward)
local NetworkClient = require(ReplicatedStorage.Shared.Network.Client)
local usePlayerData = require(script.Parent.Parent.Hooks.usePlayerData)

local function DailyRewardButton()
	local data = usePlayerData()
	if data == nil then
		return nil -- The profile is still loading.
	end

	-- Server time, so a wrong clock on the device does not matter.
	local now = math.floor(Workspace:GetServerTimeNow())
	local ready = DailyReward.CanClaim(data.LastDailyRewardAt, now)

	return React.createElement("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -24),
		Size = UDim2.fromOffset(260, 56),
		Text = if ready then `Claim {DailyReward.Amount} coins ({data.Coins})` else `Come back tomorrow ({data.Coins})`,
		AutoButtonColor = ready,
		[React.Event.Activated] = function()
			if ready then
				NetworkClient.FireServer("ClaimDailyReward", {})
			end
		end,
	})
end

return DailyRewardButton
```

Render it from `src/Client/UI/App.luau`:

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local React = require(ReplicatedStorage.Packages.React)
local DailyRewardButton = require(script.Parent.Components.DailyRewardButton)

local function App()
	return React.createElement(DailyRewardButton)
end

return App
```

You never update the button by hand. When the server commits the claim, `DataReplicationService` sends the new data, and `usePlayerData` re-renders the button with the new coin count and the "Come back tomorrow" text.

The `if ready` check on the client only avoids pointless requests. Security comes from the server's check in step 4.

## 6. Test the rules

Create `src/Tests/DailyReward.spec.luau`:

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DailyReward = require(ReplicatedStorage.Shared.Rules.DailyReward)

return function()
	describe("DailyReward", function()
		it("allows the first claim", function()
			expect(DailyReward.CanClaim(0, 1_000_000)).to.equal(true)
		end)

		it("blocks a second claim within the cooldown", function()
			local claimedAt = 1_000_000
			expect(DailyReward.CanClaim(claimedAt, claimedAt + DailyReward.CooldownSeconds - 1)).to.equal(false)
		end)

		it("allows a claim once the cooldown has passed", function()
			local claimedAt = 1_000_000
			expect(DailyReward.CanClaim(claimedAt, claimedAt + DailyReward.CooldownSeconds)).to.equal(true)
		end)

		it("reports the time left until the next claim", function()
			expect(DailyReward.SecondsUntilNext(1_000_000, 1_000_000 + 60)).to.equal(DailyReward.CooldownSeconds - 60)
		end)
	end)
end
```

Because the rules take `now` as a parameter, the tests control time completely; nobody waits 24 hours.

## 7. Run it

1. Run the checks and the tests ([Testing and CI](testing.md)):

   ```bash
   stylua src tests
   selene src tests
   ```

   ```powershell
   .\scripts\RunTests.ps1
   ```

2. `rojo serve default.project.json`, connect Studio, and press Play.
3. Click the button. The coin count goes up by 100 and the button changes to "Come back tomorrow".
4. Click again: nothing changes. In the Output, the server logs at `Debug` level that the reward is not ready yet.

Studio uses the mock store, so stopping and playing again starts over with fresh data.

## What you used

| Step | Template concept | Guide |
| --- | --- | --- |
| 1 | Versioned data with a migration | [Player data](player-data.md) |
| 2 | Pure shared rules | [Testing and CI](testing.md#writing-specs) |
| 3 | Remote contract with schema and rate limit | [Networking](networking.md) |
| 4 | Lifecycle service, `Bind`, `Update` | [Architecture](architecture.md#lifecycle), [Player data](player-data.md#writing-data) |
| 5 | React component with `usePlayerData` | [Client and UI](client-ui.md) |
| 6 | Deterministic spec | [Testing and CI](testing.md) |

## Exercises

- The button only re-renders when data changes, so it keeps saying "Come back tomorrow" after the cooldown ends until something else updates. Add a `React.useEffect` that schedules a re-render when `SecondsUntilNext` reaches zero, and show a countdown.
- Give a bigger reward for consecutive days: add a `DailyRewardStreak` field (version 3), update the rules and the tests.
