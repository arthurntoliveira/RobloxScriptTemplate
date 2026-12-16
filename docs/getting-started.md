# Getting started

## Key concepts

If you are new to this kind of architecture, these are the ideas the rest of the documentation builds on:

| Concept | Meaning in this template |
| --- | --- |
| Server authority | The server decides every outcome that matters. Clients only ask. |
| Remote | A `RemoteEvent` used to send messages between client and server. All remotes are declared in `Definitions.luau`. |
| Payload | The single table sent through a remote. Its shape is checked by a `Schema` validator. |
| Rate limit | A cap on how often one player can send a request, so spamming a remote does nothing. |
| Lifecycle module | A service (server) or controller (client) with `Init`, `Start`, and `Destroy`, started by `Bootstrap`. |
| Profile | One player's saved data, managed by ProfileStore and owned by `DataService`. |
| Snapshot | A copy of a player's data. Reading a snapshot never changes saved data. |
| Draft | The copy you change inside `DataService:Update`. It is saved only if it passes validation. |
| Migration | A function that upgrades data saved by an older version of the game. |
| Mock store | An in-memory data store used in Studio so tests never touch real data. |

## Requirements

- [Git](https://git-scm.com/)
- [Rokit](https://github.com/rojo-rbx/rokit), which installs every other tool at the version pinned in `rokit.toml`
- Roblox Studio with the [Rojo plugin](https://rojo.space/docs/v7/getting-started/installation/)
- Windows PowerShell for `scripts/*.ps1` (the test runner needs Studio installed locally)

## First setup

```bash
rokit trust rojo-rbx/rojo UpliftGames/wally JohnnyMorganz/wally-package-types Kampfkarren/selene JohnnyMorganz/StyLua JohnnyMorganz/luau-lsp
rokit install
wally install
rojo sourcemap default.project.json -o sourcemap.json
wally-package-types --sourcemap sourcemap.json Packages/
```

`wally install` creates `Packages`, `ServerPackages`, and `DevPackages`. They are generated folders and are not committed.

`wally-package-types` lets Luau LSP see the types exported by packages, such as `Signal.Signal`. On Windows, Smart App Control may block it (`os error 4551`). Everything else still works; only local type checking of package types is affected. CI runs it on Linux.

## Running the game

```bash
rojo serve default.project.json
```

In Studio, open an empty baseplate, connect the Rojo plugin, and press Play. In the Output window you should see:

- `[DataService] Using the in-memory mock store; Studio sessions are not saved`
- `[PingController] Network ready (N ms round trip)`, which proves both network directions work
- no errors or warnings from the template

ProfileStore itself may print `Roblox API services unavailable - data will not be saved` when the place is unpublished or Studio API access is off. That is expected while the mock store is in use.

Studio always uses the ProfileStore mock store by default (`GameConfig.DataStore.UseMockInStudio`), so local tests never touch real player data.

## Creating a new game

1. Create a new repository from this template and clone it.
2. Run the initializer once. Use PascalCase for the project name and your own studio or team name:

   ```powershell
   .\scripts\InitializeProject.ps1 `
     -ProjectName "DungeonHeroes" `
     -StudioName "Dungeon Forge" `
     -ProductionPlaceIds 1234567890, 9876543210
   ```

   | Parameter | Required | Example | Where it goes |
   | --- | --- | --- | --- |
   | `-ProjectName` | Yes | `DungeonHeroes` | Both Rojo projects and `GameConfig.ProjectName` (log prefix) |
   | `-StudioName` | Yes | `Dungeon Forge` | `GameConfig.StudioName`, and the Wally scope `dungeon-forge` |
   | `-ProductionPlaceIds` | Yes | `1234567890, 9876543210` | `GameConfig.DataStore.ProductionPlaceIds` |
   | `-PackageName` | No | `dungeon-forge/dungeon-heroes` | `wally.toml` and `wally.lock`; defaults to `<studio>/<project>` in kebab-case |
   | `-DataStoreName` | No | `PlayerData` (default) | `GameConfig.DataStore.Name` |

   The studio name may contain letters, digits, spaces, dots, and hyphens (up to 50 characters). If the game is not published yet, pass `-ProductionPlaceIds @()` explicitly and add the IDs to `GameConfig.DataStore.ProductionPlaceIds` before launch.

   The script checks every replacement before writing anything, then updates both Rojo projects, `GameConfig`, `wally.toml`, and the root package in `wally.lock`.

3. Remove the Ping example: `src/Server/Services/PingService.luau`, `src/Client/Controllers/PingController.luau`, their entries in `ServerMain` and `ClientMain`, and the `Ping`/`Pong` definitions.
4. Define your persistent data in `src/Shared/Data/DataSchema.luau` ([Player data](player-data.md)).
5. Declare your remotes in `src/Shared/Network/Definitions.luau` ([Networking](networking.md)).
6. Add products and game passes in `src/Server/Monetization` ([Monetization](monetization.md)).
7. Run every check ([Testing and CI](testing.md)) and commit.

## Adding a service or controller

1. Create a module in `src/Server/Services` or `src/Client/Controllers` with a unique `Name`, an optional `Order`, and the lifecycle methods it needs ([Architecture](architecture.md#lifecycle)).
2. Require it and add it to the list in `ServerMain.server.luau` or `ClientMain.client.luau`.
3. Put pure logic in separate modules and cover it with specs in `src/Tests`.

## Launch checklist

- [ ] `GameConfig.DataStore.ProductionPlaceIds` lists every live place. Unlisted places save to the `_Development` store, and a live server with an empty list logs a warning.
- [ ] In Creator Hub → Data Stores Manager → RTBF Deletion, the key template `Player_{UserId}` is registered for `<DataStoreName>_Production` and `<DataStoreName>_Development`.
- [ ] Every product ID in `Products.luau` and pass ID in `GamePasses.luau` matches Creator Hub.
- [ ] Paid random items, if any, follow the [compliance rules](monetization.md#paid-random-items).
- [ ] The Ping example is removed.
- [ ] CI is green on `main`.
- [ ] Tested with Studio's device emulators (phone, tablet, console) and the Player Emulator for policy-dependent features.
