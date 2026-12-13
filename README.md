# Roblox Game Template

A production-ready starting point for Roblox experiences: a server-authoritative architecture, strict Luau everywhere, safe networking, persistent player data, Robux purchases, and a reproducible toolchain with tests and CI.

Start every new game from this repository so each project shares the same structure, guarantees, and conventions.

## Features

| Area | What you get |
| --- | --- |
| Toolchain | Rojo, Rokit, Wally (locked by `wally.lock`), StyLua, Selene, Luau LSP, and a pinned Roblox API (`roblox.yml`) |
| Lifecycle | Deterministic `Init` / `Start` / `Destroy` bootstrap for server and client; a slow `Start` never blocks other modules |
| Networking | One contract for every remote: direction, schema validation, mandatory rate limits, optional unreliable delivery |
| Validation | `Schema`, a strict validator library for remote payloads and saved data |
| Player data | ProfileStore sessions, versioned schema with migrations, validated writes, Production/Development store isolation, Studio mock store |
| Replication | Each player automatically receives their own data; React hook `usePlayerData` |
| Monetization | Developer products granted exactly once and acknowledged only after saving; game pass ownership cache; `PolicyService` compliance checks |
| Client UI | React Lua root, `usePlayerData` and `usePreferredInput` hooks |
| Quality | TestEZ specs run inside the real Roblox engine, GitHub Actions CI, leveled logging |

## Quick start

Requirements: [Git](https://git-scm.com/), [Rokit](https://github.com/rojo-rbx/rokit), Roblox Studio, and the Rojo Studio plugin.

```bash
rokit install
wally install
rojo sourcemap default.project.json -o sourcemap.json
wally-package-types --sourcemap sourcemap.json Packages/
rojo serve default.project.json
```

Connect the Rojo plugin in Studio and press Play. See [Getting started](docs/getting-started.md) to turn the template into a new game.

## Project layout

```text
src/
├── Client/                 # StarterPlayerScripts.Client
│   ├── Controllers/        # client lifecycle modules (data, UI, presentation)
│   ├── UI/                 # React components and hooks
│   └── ClientMain.client.luau
├── Server/                 # ServerScriptService.Server
│   ├── Data/               # ProfileStore types and purchase history
│   ├── Monetization/       # developer product and game pass catalogs
│   ├── Network/            # server-side protections (rate limiter)
│   ├── Services/           # server lifecycle modules (authoritative game logic)
│   └── ServerMain.server.luau
├── Shared/                 # ReplicatedStorage.Shared
│   ├── Config/             # per-project settings
│   ├── Data/               # player data schema and migrations
│   ├── Network/            # remote contract, definitions, and client API
│   ├── Runtime/            # bootstrap and logger
│   └── Validation/         # Schema validators
└── Tests/                  # TestEZ specs
tests/                      # test runners
scripts/                    # project initializer and test script
map/                        # map and terrain source files kept under version control
types/                      # Roblox type definitions for Luau LSP
```

## Documentation

New to the template? Read in this order:

1. [Getting started](docs/getting-started.md): key concepts, setup, and creating a new game.
2. [Tutorial: your first feature](docs/tutorial.md): build a daily reward end to end.
3. [Architecture](docs/architecture.md): how the pieces fit together.
4. The guides for the areas you are working on.

| Guide | Contents |
| --- | --- |
| [Getting started](docs/getting-started.md) | Key concepts, setup, creating a new game from the template, launch checklist |
| [Tutorial](docs/tutorial.md) | A complete feature through every layer: data, rules, remote, service, UI, test |
| [Architecture](docs/architecture.md) | Lifecycle, included services, design decisions, recommended engine APIs |
| [Networking](docs/networking.md) | Remote definitions, `Schema` reference, server and client APIs |
| [Player data](docs/player-data.md) | Data schema, migrations, `DataService`, replication, RTBF |
| [Monetization](docs/monetization.md) | Developer products, game passes, paid random item compliance |
| [Client and UI](docs/client-ui.md) | Controllers, React root, hooks, input |
| [Testing and CI](docs/testing.md) | Running tests, writing specs, local checks, CI pipeline |
| [Security](docs/security.md) | Checklist for every new client action and purchase |
| [Conventions](docs/conventions.md) | Code style, naming, commits, and branches |

`AGENTS.md` holds the same rules in a compact form for AI coding agents.
