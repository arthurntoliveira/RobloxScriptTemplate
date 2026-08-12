# Repository Guidelines

- Read `README.md` before changing architecture or tooling.
- Every `.luau` file must start with `--!strict`.
- Keep game-specific values in `GameConfig`, `DataSchema`, or network definitions.
- The server is authoritative. Validate remote shape in definitions and game context in server handlers.
- Remote calls use one typed payload object; avoid positional payload lists.
- Read player data through snapshots and mutate it only through `DataService:Update`.
- Keep production PlaceIds current so development places cannot share the production DataStore.
- Lifecycle modules use deterministic `Init`, `Start`, and `Destroy` methods; `Init` must not yield.
- Clean connections, tasks, instances, and sessions in `Destroy`.
- Do not map `DevPackages` into production builds.
- Before handing off changes, run StyLua, Selene, Wally install plus a clean lockfile check, sourcemap generation, and both Rojo builds.
- Preserve this repository as a template: examples should be small, removable, and documented.
- Write code, comments, logs, errors, and player-facing content in English. Reserve Portuguese for developer documentation.
