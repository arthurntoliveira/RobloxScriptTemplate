# Repository Guidelines

Read `README.md` and the relevant guide in `docs/` before changing architecture or tooling.

## Language

- Write everything in English: code, comments, logs, errors, player-facing text, documentation, commit messages, branch names, and pull requests.

## Code

- Every `.luau` file must start with `--!strict`.
- Keep game-specific values in `GameConfig`, `DataSchema`, `Definitions`, or `Server/Monetization`.
- The server is authoritative. Validate remote shape with `Schema` in definitions and game context in server handlers.
- Every `ClientToServer` remote needs a `RateLimit`; strings and arrays in payloads need explicit bounds.
- Remote calls use one typed payload object; avoid positional payload lists.
- Read player data through snapshots and mutate it only through `DataService:Update`. Never store secrets in `PlayerData`: it replicates to its owner.
- Changing `PlayerData` requires bumping `CURRENT_VERSION`, adding a migration, and updating the validator and specs. Never edit a shipped migration.
- Only `PurchaseService` assigns `MarketplaceService.ProcessReceipt`; product grants live in `Products.luau` and must not yield.
- Keep production PlaceIds current so development places cannot share the production DataStore.
- Lifecycle modules use deterministic `Init`, `Start`, and `Destroy` methods; `Init` must not yield. `Start` may yield without blocking other modules.
- Clean connections, tasks, instances, and sessions in `Destroy`.
- Prefer the current engine APIs listed in `docs/architecture.md` (Input Action System, `PreferredInput`, Audio API) over legacy ones.
- Put testable logic in pure ModuleScripts with injected dependencies and cover it with specs in `src/Tests`.
- Do not map `DevPackages` into production builds.
- Preserve this repository as a template: examples should be small, removable, and documented.

## Workflow

- Commits follow Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `chore:`, `ci:`), lowercase, imperative.
- Branches are named `<type>/<short-description>` in kebab-case, for example `feat/daily-rewards`.
- Before handing off changes, run StyLua, Selene, Wally install plus a clean lockfile check, sourcemap generation, Luau LSP analysis, both Rojo builds, and `scripts/RunTests.ps1`.
- Update the matching guide in `docs/` whenever behavior or public APIs change.
