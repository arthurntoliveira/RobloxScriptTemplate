# Repository Guidelines

- Read `README.md` before changing architecture or tooling.
- Every `.luau` file must start with `--!strict`.
- Keep game-specific values in `GameConfig`, `DataSchema`, network definitions, or `Server/Monetization`.
- The server is authoritative. Validate remote shape with `Schema` in definitions and game context in server handlers.
- Every `ClientToServer` remote needs a `RateLimit`; strings and arrays in payloads need explicit bounds.
- Remote calls use one typed payload object; avoid positional payload lists.
- Read player data through snapshots and mutate it only through `DataService:Update`. Never store secrets in `PlayerData`: it replicates to its owner.
- Only `PurchaseService` assigns `MarketplaceService.ProcessReceipt`; product grants live in `Products.luau` and must not yield.
- Keep production PlaceIds current so development places cannot share the production DataStore.
- Lifecycle modules use deterministic `Init`, `Start`, and `Destroy` methods; `Init` must not yield. `Start` may yield without blocking other modules.
- Prefer current engine APIs listed in `docs/ARCHITECTURE.md` (Input Action System, `PreferredInput`, Audio API) over legacy ones.
- Put testable logic in pure ModuleScripts with injected dependencies and cover it with specs in `src/Tests`.
- Clean connections, tasks, instances, and sessions in `Destroy`.
- Do not map `DevPackages` into production builds.
- Before handing off changes, run StyLua, Selene, Wally install plus a clean lockfile check, sourcemap generation, Luau LSP analysis, both Rojo builds, and `scripts/RunTests.ps1`.
- Preserve this repository as a template: examples should be small, removable, and documented.
- Write code, comments, logs, errors, and player-facing content in English. Reserve Portuguese for developer documentation.
