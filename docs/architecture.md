# Architecture

## Principles

- **The server is authoritative.** Clients send intentions ("buy this item"); the server checks permissions and state, computes the result, and saves it.
- **One source of truth per concern.** Remotes live in `Definitions.luau`, persisted data in `DataSchema.luau`, purchases in `Server/Monetization`, project settings in `GameConfig.luau`.
- **Fail early and loudly.** Invalid definitions, schemas, catalogs, and lifecycle modules raise errors at require or boot time instead of misbehaving in production.
- **Everything is cleaned up.** Every connection, thread, instance, and session acquired by a module is released in its `Destroy`.
- **Strict Luau everywhere.** Every `.luau` file starts with `--!strict`, and CI type-checks all production code.

## How the pieces fit together

```mermaid
flowchart LR
    subgraph Client
        UI[React UI and hooks] --> NC[NetworkClient]
        DC[DataController] --> UI
    end
    subgraph Shared
        DEF[Definitions + Schema]
        DS[DataSchema]
        RULES[Pure rule modules]
    end
    subgraph Server
        NS[NetworkService] --> SVC[Your services]
        SVC --> DATA[DataService]
        DATA --> PS[(ProfileStore)]
        DATA --> REP[DataReplicationService]
        PUR[PurchaseService] --> DATA
    end
    NC -- request --> NS
    REP -- PlayerData --> DC
    DEF -.validates.-> NC
    DEF -.validates.-> NS
    DS -.validates.-> DATA
    RULES -.used by.-> SVC
    RULES -.used by.-> UI
```

A typical action flows left to right and back:

1. The UI calls `NetworkClient.FireServer` with a typed payload.
2. `NetworkService` checks the rate limit and the payload schema, then calls the handler your service registered with `Bind`.
3. Your service checks game rules and changes data with `DataService:Update`.
4. `DataService` validates and commits the change, then fires `Changed`.
5. `DataReplicationService` sends the new data to that player, `DataController` stores it, and components using `usePlayerData` re-render.

The [tutorial](tutorial.md) walks through this flow with real code.

## DataModel mapping

| Source | DataModel | Realm |
| --- | --- | --- |
| `src/Shared` | `ReplicatedStorage.Shared` | server and client |
| `src/Server` | `ServerScriptService.Server` | server only |
| `src/Client` | `StarterPlayer.StarterPlayerScripts.Client` | client only |
| `Packages` | `ReplicatedStorage.Packages` | shared Wally dependencies |
| `ServerPackages` | `ServerScriptService.ServerPackages` | server-only Wally dependencies |
| `DevPackages` | `ServerScriptService.DevPackages` | test project only |

`default.project.json` is the production graph. `test.project.json` maps `Shared` and the server module folders without the production entrypoints, then adds TestEZ, `src/Tests`, and the test runner.

## Lifecycle

`ServerMain.server.luau` and `ClientMain.client.luau` pass an explicit list of modules to `Bootstrap.Start`. A lifecycle module is a table:

```luau
--!strict

local ExampleService = {
	Name = "ExampleService", -- required, unique
	Order = 100, -- optional, default 100; lower starts first
}

function ExampleService:Init()
	-- Synchronous setup. Yielding here aborts the boot with an error.
end

function ExampleService:Start()
	-- Connect events and begin work. May yield without blocking other modules.
end

function ExampleService:Destroy()
	-- Release everything. May yield. Must be safe to call more than once.
end

return ExampleService
```

Boot sequence:

1. Validate every module (table, non-empty unique `Name`, numeric `Order`, methods are functions).
2. Sort by `Order`, then by `Name`.
3. Run every `Init` in order. If one fails or yields, that module's `Destroy` runs, the modules already initialized are destroyed in reverse order, and the boot raises an error.
4. Run every `Start` in order, each in its own thread. An error raised before the first yield destroys the whole app and raises. An error raised after a yield is logged with the module name, and the other modules keep running.
5. `Bootstrap.Start` returns an `App` whose `Destroy` runs every module's `Destroy` in reverse order, once. The server calls it from `game:BindToClose`; the client calls it when its entry script is destroyed.

Because `Init` runs for every module before any `Start`, a module may call another module's API from its own `Start` (for example `NetworkService:Bind`).

## Included modules

Server (`src/Server/Services`):

| Module | Order | Responsibility |
| --- | --- | --- |
| `NetworkService` | 10 | Creates every remote in `Init`; applies rate limit and schema before handlers; server send API |
| `DataService` | 20 | ProfileStore sessions, migrations, snapshots, validated `Update`, purchase confirmation |
| `PlayerPolicyService` | 20 | Cached `PolicyService` lookups for compliance |
| `DataReplicationService` | 30 | Sends each player their own data after load and after changes |
| `PurchaseService` | 40 | `MarketplaceService.ProcessReceipt` and game pass ownership |
| `PingService` | 100 | Removable example answering `Ping` with `Pong` |

Client (`src/Client/Controllers`):

| Module | Order | Responsibility |
| --- | --- | --- |
| `DataController` | 5 | Holds the latest replicated player data |
| `UIController` | 10 | Creates the `GameUI` ScreenGui and mounts the React root |
| `PingController` | 10 | Removable example measuring one round trip |

Shared runtime (`src/Shared`):

| Module | Responsibility |
| --- | --- |
| `Config/GameConfig` | Project and studio names, network folder name, logging, data store settings |
| `Runtime/Bootstrap` | Lifecycle runner |
| `Runtime/Logger` | Leveled logging with `[Project][Realm][Scope]` prefixes |
| `Validation/Schema` | Runtime validators |
| `Data/DataSchema` | Player data type, template, migrations, validation |
| `Network/Contract` | Remote definition types and load-time rules |
| `Network/Definitions` | Every remote and its payload types |
| `Network/Client` | Client network API |

## Logging

```luau
local Logger = require(ReplicatedStorage.Shared.Runtime.Logger)
local log = Logger.new("InventoryService")

log:Debug("Detailed diagnostics")
log:Info("Normal events")
log:Warn("Something unexpected but handled")
log:Error("Something failed") -- red in the Output, does not stop the caller
```

Studio shows every level. Live servers and clients drop messages below `GameConfig.Logging.MinimumLevel` (default `Info`). Messages that clients can trigger at will, such as rejected payloads, are logged at `Debug` so exploiters cannot flood live logs.

## Design decisions

**Explicit module lists instead of auto-discovery.** Entry scripts list their modules, so the boot graph is visible in one place and removing a feature is a one-line change.

**Concurrent `Start`.** A module that waits for something (a character, a remote, an HTTP call) must not freeze the modules after it. Errors before the first yield still fail the boot deterministically.

**Non-yielding client networking.** The client resolves remotes on demand and queues calls made before replication, in order. There are no fixed timeouts that could break slow devices.

**Snapshots and drafts for data.** Readers get copies; writers mutate an isolated draft that is validated before commit. No code outside `DataService` holds a live reference to saved data.

**Full snapshot replication.** Each change sends the owner a complete copy of their data, coalesced per frame. This is simple and always consistent. If a game's profile becomes large enough to matter for bandwidth, replace it with patches inside `DataReplicationService` without changing the `DataController` API.

**Store isolation.** Studio uses a mock store; live places save to `<Name>_Production` only when their place ID is listed in `GameConfig`, and every other place saves to `<Name>_Development`. Store names stay stable while the schema version evolves inside each profile.

## Recommended engine APIs

When building gameplay on top of the template, prefer Roblox's current systems:

| Area | Use | Instead of |
| --- | --- | --- |
| Input | Input Action System (`InputContext`, `InputAction`, `InputBinding`) | `ContextActionService:BindAction`, `UserInputService.InputBegan` for gameplay |
| Device-specific prompts and layouts | `UserInputService.PreferredInput` (`usePreferredInput`) | `TouchEnabled`, `LastInputType` |
| Audio | `AudioPlayer`, `AudioEmitter`, `AudioListener`, `Wire` | `Sound`, `SoundGroup`, `SoundEffect` |
| Movement and physics anti-cheat | Server Authority (`Workspace.AuthorityMode`) | `SetNetworkOwner` and manual speed checks |
| Character movement | Character Controller Library | `WalkSpeed`/`JumpPower` tweaks, `Humanoid:ChangeState` hacks |
| Animation blending | Animation Graphs | manual `AdjustWeight` blending |
| 2D, isometric, and top-down cameras | Orthographic camera | a tiny `FieldOfView` with a distant camera |
| Leaderboards | Friends/Global leaderboards backed by an `OrderedDataStore` registered in Creator Hub | custom leaderboard backends |
| Live tuning and A/B tests | `ConfigService` | republishing to change values |

## Scope

The template intentionally does not choose gameplay architecture, world-state replication, analytics, matchmaking, or UI design; those depend on each game. Shared infrastructure belongs in the template only when it establishes a safety, compliance, or quality guarantee that every game needs.
