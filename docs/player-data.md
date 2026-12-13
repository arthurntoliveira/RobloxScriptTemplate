# Player data

Persistent data is stored with [ProfileStore](https://madstudioroblox.github.io/ProfileStore/), owned by `DataService`, described by `DataSchema`, and replicated to each player by `DataReplicationService`.

## Schema

`src/Shared/Data/DataSchema.luau` defines:

- `PlayerData`, the Luau type shared by server and client;
- `Template`, the default data for new players;
- `validateData`, the `Schema` validator every write must pass;
- `migrations`, which upgrade older saved data step by step;
- `CURRENT_VERSION`, stored in `SchemaVersion`.

The template ships with:

| Field | Type | Notes |
| --- | --- | --- |
| `SchemaVersion` | integer | Managed by `DataSchema.Migrate` |
| `Coins` | integer ≥ 0 | Example currency |
| `Inventory` | array of item IDs | Up to 1,000 entries, IDs up to 64 bytes |
| `PurchaseIds` | array of receipt IDs | Managed by `DataService`; do not edit |

### Adding or changing a field

1. Add the field to `PlayerData`, `Template`, and `validateData`.
2. Increase `CURRENT_VERSION`.
3. Add `migrations[CURRENT_VERSION]`, which receives older data and fills the new field in place.
4. Add a spec in `src/Tests/DataSchema.spec.luau` that migrates old data and validates the result.

```luau
local CURRENT_VERSION = 2

-- PlayerData: Level: number
-- Template:   Level = 1
-- validateData: Level = Schema.integer(1, 100)

local migrations = {
	[1] = function(data) --[[ unchanged ]] end,
	[2] = function(data: any)
		data.Level = 1
	end,
}
```

When a profile loads, `DataService` migrates it, reconciles missing keys from `Template`, and validates it. A profile that fails is not used: the session ends and the player is kicked with a retry message. A profile saved by a newer server version is rejected the same way, so an older server never overwrites newer data.

Never remove a migration or change one that has shipped. Never rename or repurpose a field without a migration.

## DataService

`src/Server/Services/DataService.luau` is the only code that touches profiles.

| Member | Use |
| --- | --- |
| `Loaded` | Signal `(player, snapshot)` after a profile is loaded and validated |
| `Changed` | Signal `(player, snapshot)` after every successful `Update` |
| `Released` | Signal `(player)` after the session ends |
| `ObserveLoaded(callback)` | Calls `callback(player, snapshot)` for players already loaded and every future load; returns a connection |
| `IsLoaded(player)` | Whether the profile is active |
| `WaitForLoadedAsync(player, timeout?)` | Yields until loaded; `false` if the player left, the server is shutting down, or the timeout elapsed |
| `GetSnapshot(player)` | An independent, mutable copy, or `nil` |
| `Update(player, mutate)` | The only way to write data |
| `ProcessPurchaseAsync(player, purchaseId, grant)` | Used by `PurchaseService` ([Monetization](monetization.md)) |

Snapshots passed to signals are deeply frozen because several listeners share them. Use `GetSnapshot` when you need a copy you can modify.

### Writing data

```luau
local ok, reason = DataService:Update(player, function(data)
	if data.Coins < price then
		error("not enough coins")
	end
	data.Coins -= price
	table.insert(data.Inventory, itemId)
end)
```

`Update` clones the current data into a draft, runs `mutate` on it, validates the draft, confirms the session is still active, and only then commits a fresh copy. If anything fails it returns `false` and a reason, and nothing changes. `mutate` must not yield; a yielding callback is cancelled and reported as a failure.

Checks between profiles (trades, gifts) are not atomic across two players. Design those flows explicitly, for example with a server-held escrow and a single `Update` per player.

### Session behavior

- Profiles load when players join and when `DataService` starts for players already in the server.
- A player whose session cannot start is kicked with a retry message.
- If the same player's session is taken by another server, this server releases it and kicks the player.
- When a player leaves or the server shuts down, the session ends and ProfileStore saves the data.

## Replication to the client

`DataReplicationService` sends each player a full copy of their own data, through the `PlayerData` remote, when the profile loads and after changes. Several updates in the same frame produce one message. Other players never receive it.

On the client, `DataController` keeps the latest copy:

```luau
local DataController = require(script.Parent.DataController)

DataController:Get() -- latest snapshot, or nil while loading
DataController:Observe(function(snapshot) -- now (if loaded) and on every change
	print(snapshot.Coins)
end)
```

In React components, use `usePlayerData()` ([Client and UI](client-ui.md)).

The client copy is for display only. To change data, the client sends a request and the server decides.

Because the whole `PlayerData` is sent to its owner, never store secrets, moderation flags, or other players' information in it. To show one player's data to others (level, title), use attributes or a dedicated remote.

## Configuration

`GameConfig.DataStore`:

| Setting | Default | Meaning |
| --- | --- | --- |
| `Name` | `PlayerData` | Base store name |
| `KeyPrefix` | `Player_` | Profile key prefix; the key is `<KeyPrefix><UserId>` |
| `UseMockInStudio` | `true` | Studio uses ProfileStore's in-memory mock store |
| `ProductionPlaceIds` | `{}` | Places that save to `<Name>_Production`; all other live places use `<Name>_Development` |
| `PurchaseHistorySize` | `100` | Receipts remembered per profile |
| `PurchaseLoadTimeout` | `30` | Seconds a purchase waits for a joining player's profile |

To test with real data stores in Studio, set `UseMockInStudio = false` and enable Studio API access in Game Settings. That writes to the `_Development` store unless the place ID is listed as production.

## Right to be forgotten (RTBF)

Roblox can delete a player's data automatically when they file a deletion request, but only for keys that follow a registered pattern. The template keys every profile as `Player_<UserId>` and calls `profile:AddUserId`. Before launch, register the key template `Player_{UserId}` in Creator Hub → Data Stores Manager → RTBF Deletion for both `<Name>_Production` and `<Name>_Development`.
