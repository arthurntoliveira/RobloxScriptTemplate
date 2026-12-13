# Testing and CI

## Running the tests

On Windows with Roblox Studio installed:

```powershell
.\scripts\RunTests.ps1
```

The script:

1. runs `wally install` and fails if `wally.lock` changed;
2. builds `test.project.json` into a temporary place;
3. runs every spec in `src/Tests` with TestEZ inside a hidden, separate Roblox Studio instance (your open places are not touched);
4. prints the report, fails on any failing test, and deletes the temporary files.

Options: `-TimeoutSeconds <10-900>` (default 120) and `-SkipDependencyInstall`.

Manual alternative: `rojo serve test.project.json`, connect an empty Studio place, and start a server test. `tests/TestRunner.server.luau` prints the report to the Output.

## Writing specs

Specs are ModuleScripts named `*.spec.luau` in `src/Tests` that return a function using TestEZ's `describe`, `it`, and `expect`:

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Schema = require(ReplicatedStorage.Shared.Validation.Schema)

return function()
	describe("Schema.integer", function()
		it("rejects fractions", function()
			expect((Schema.integer()(1.5))).to.equal(false)
		end)
	end)
end
```

Guidelines:

- Test behavior through public APIs, one behavior per `it`, with names that describe the behavior.
- Write expectations from the intended contract, not from what the code currently returns.
- Keep specs deterministic: inject clocks and data instead of using real time, randomness, data stores, or HTTP. `RateLimiter.new(clock)` and the pure `PurchaseHistory` module are examples.
- Put game logic that deserves tests in pure ModuleScripts; services then become thin wiring around them.
- Specs run on the server in edit mode with no players, and `RunTests.ps1` stops at the first yield, so specs must not yield (no `task.wait`, no yielding APIs).
- Wrap a multi-return call in parentheses when you only assert its first value: `expect((validate(value))).to.equal(true)`.

The test project maps `ReplicatedStorage.Shared` and the server folders `Data`, `Monetization`, `Network`, and `Services`, without running `ServerMain` or `ClientMain`.

Shipped specs cover `Bootstrap`, `DataSchema`, the network contract and definitions, `PurchaseHistory`, `RateLimiter`, and every `Schema` validator.

## Local checks

Run before every commit:

```bash
stylua --check src tests
selene src tests
wally install
git diff --exit-code -- wally.lock
rojo sourcemap default.project.json -o sourcemap.json
wally-package-types --sourcemap sourcemap.json Packages/
find src -type f -name '*.luau' ! -path 'src/Tests/*' -print0 | xargs -0 luau-lsp analyze --platform roblox --definitions=types/roblox.d.luau --sourcemap=sourcemap.json
rojo build default.project.json -o build.rbxl
rojo build test.project.json -o test.rbxl
```

```powershell
.\scripts\RunTests.ps1
```

`stylua src tests` (without `--check`) formats the code. VS Code with the recommended extensions (`.vscode/extensions.json`) formats on save and shows Selene and Luau LSP diagnostics.

## CI

`.github/workflows/ci.yml` runs on pushes to `main` and `dev`, on every pull request, and on manual dispatch. It:

1. installs the toolchain with Rokit and packages with Wally;
2. fails if `wally.lock` is out of date;
3. fails if any `.luau` file in `src` or `tests` does not start with `--!strict`;
4. parses every PowerShell script;
5. checks formatting (StyLua) and lint (Selene);
6. generates the sourcemap and package types, then type-checks all production code with Luau LSP;
7. builds the production and test places, and uploads the test place when a step fails.

TestEZ needs the Roblox engine, so specs run locally through `RunTests.ps1`, not in CI. Run it before opening a pull request.

## Troubleshooting

| Symptom | Cause and fix |
| --- | --- |
| `Roblox Studio did not create the TestEZ output file` | Another headless test run was active at the same time. Run one `RunTests.ps1` at a time. |
| `Roblox Studio did not finish within N seconds` | Studio was slow to start (often right after a Studio update). Run it again, or raise `-TimeoutSeconds`. |
| `wally.lock changed during installation` | `wally.toml` changed without updating the lockfile. Review the diff and commit `wally.lock`. |
| A spec passes alone but its later assertions never run | The spec yields; the command-line runner stops at the first yield. Remove `task.wait` and other yielding calls from specs. |
| `wally-package-types` fails with `os error 4551` | Windows Smart App Control blocked the tool. Only local package types are affected; CI still checks them. |
| Luau LSP reports `Unknown type 'Signal.Signal'` locally | Package types were not generated. Run `wally-package-types --sourcemap sourcemap.json Packages/` after every `wally install`. |

## Updating tools and packages

- Tools: `rokit add <owner/tool>@<version>` or edit `rokit.toml`, then `rokit install`. Add new tools to the `rokit trust` step in CI.
- Packages: edit `wally.toml`, run `wally install`, and commit the updated `wally.lock`.
- Roblox API for Selene: regenerate `roblox.yml` with `selene generate-roblox-std` and commit it.
- Roblox types for Luau LSP: replace `types/roblox.d.luau` with the latest definitions from the luau-lsp project.
