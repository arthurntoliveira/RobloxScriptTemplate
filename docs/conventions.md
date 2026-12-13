# Conventions

## Language

Everything in the repository is written in English: code, comments, logs, errors, player-facing text, documentation, commit messages, branch names, and pull requests.

## Luau

- Every `.luau` file starts with `--!strict`.
- Formatting is owned by StyLua (`.stylua.toml`): tabs, 120 columns, double quotes, Unix line endings. Do not format by hand.
- Selene (`selene.toml`, `roblox.yml`) must report no errors or warnings.
- Production code must pass Luau LSP analysis with no errors.
- Use `local Service = game:GetService("Service")` at the top of the file, then requires, then types, then constants, then module state.
- Freeze configuration and catalog tables with `table.freeze`.
- Prefer explicit types on module boundaries (function parameters, returns, exported types).
- Use the `Logger` instead of `print` and `warn`.

## Naming

| Thing | Style | Example |
| --- | --- | --- |
| Modules, services, controllers, components | PascalCase | `InventoryService`, `CoinsLabel` |
| Server lifecycle modules | `<Feature>Service` | `ShopService` |
| Client lifecycle modules | `<Feature>Controller` | `CameraController` |
| React hooks | `use<Thing>` | `usePlayerData` |
| Specs | `<Module>.spec.luau` | `RateLimiter.spec.luau` |
| Remotes | PascalCase verb or noun | `BuyItem`, `PlayerData` |
| Remote payload types | `<Remote>Request` / `<Remote>Response` or `<Remote>Payload` | `BuyItemRequest` |
| Public fields and methods | PascalCase | `DataService:GetSnapshot` |
| Locals and parameters | camelCase | `playerData` |
| Constants | UPPER_SNAKE_CASE | `MAX_INVENTORY_ITEMS` |
| Private fields | leading underscore | `self._buckets` |

## Module structure

- Lifecycle modules have a unique `Name`, an optional `Order`, and only the lifecycle methods they need.
- `Init` never yields. `Destroy` releases everything the module acquired and is safe to call twice.
- Keep game values in `GameConfig`, `DataSchema`, `Definitions`, or `Server/Monetization`, not scattered as literals.
- Examples in the template are small, removable, and documented.

## Git

### Commits

Use [Conventional Commits](https://www.conventionalcommits.org/): `<type>: <summary>` in lowercase, imperative mood, no trailing period.

| Type | Use |
| --- | --- |
| `feat` | New functionality |
| `fix` | Bug fix |
| `docs` | Documentation only |
| `refactor` | Code change that neither fixes a bug nor adds a feature |
| `test` | Adding or changing specs |
| `chore` | Tooling, dependencies, configuration |
| `ci` | CI workflow changes |

Examples: `feat: add daily reward service`, `fix: prevent double grant on rejoin`.

### Branches

- `main` is always releasable and validated by CI.
- `dev` is optional for integrating several features before release.
- Work happens on short-lived branches named `<type>/<short-description>` in kebab-case: `feat/daily-rewards`, `fix/purchase-retry`, `docs/networking-guide`.
- Merge through pull requests with green CI and `scripts/RunTests.ps1` passing locally.

### Never commit

`Packages`, `ServerPackages`, `DevPackages`, `sourcemap.json`, built places at the repository root (`*.rbxl`, `*.rbxm`), secrets, or local tool folders. `.gitignore` covers the generated files and tool folders; keeping secrets out is on you.
