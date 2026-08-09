# Architecture decisions

## Server authority

The client communicates intent. The server validates payload shape in the shared network definition, applies rate limits in `NetworkService`, validates game-specific permission and context in a service, and calculates the authoritative result.

## Lifecycle

Entrypoints explicitly list lifecycle modules. The bootstrap sorts by `Order` and then `Name`, runs every `Init` before any `Start`, and destroys initialized modules in reverse order. This provides deterministic startup without imposing a service framework.

`Init` is reserved for synchronous setup. `Start` connects events and launches asynchronous work. `Destroy` must be idempotent.

## Persistence

Only `DataService` owns ProfileStore sessions. Reads return snapshots and mutations operate on isolated drafts that are committed only after validation. The persisted table contains a schema version. Every version increment requires a sequential migration and updated validation.

Studio uses `ProfileStore.Mock` by default so local testing cannot overwrite production data accidentally. Outside Studio, configured production PlaceIds use the `Production` store and every unlisted place uses an isolated `Development` store. Store names remain stable while the schema version evolves inside the profile.

## Builds

`default.project.json` is the production graph and excludes development packages and tests. `test.project.json` maps the server modules without the production entrypoints, then adds TestEZ, specifications, and a runner. Generated places and installed Wally packages are disposable outputs.

## Template boundaries

The template intentionally does not choose gameplay architecture, state replication, analytics, monetization, matchmaking, or UI design. Those choices depend on the game. Cross-project infrastructure belongs here only when it establishes a safety or quality invariant.
