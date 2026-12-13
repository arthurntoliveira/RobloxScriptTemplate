# Networking

Every remote in the game is declared once in `src/Shared/Network/Definitions.luau`. The server creates the remotes from that table, and both sides validate every payload against it.

## Declaring a remote

```luau
-- src/Shared/Network/Definitions.luau

-- Payload type, exported for handlers and callers.
export type BuyItemRequest = {
	ItemId: string,
	Quantity: number,
}

local Definitions: { [string]: RemoteDefinition } = {
	BuyItem = {
		Direction = "ClientToServer",
		RateLimit = { Capacity = 5, RefillPerSecond = 2 },
		Validate = Schema.object({
			ItemId = Schema.string(32, { Pattern = "^[%w_]+$" }),
			Quantity = Schema.integer(1, 99),
		}),
	},
}
```

| Field | Required | Meaning |
| --- | --- | --- |
| `Direction` | yes | `"ClientToServer"` (a request) or `"ServerToClient"` (a message) |
| `Validate` | yes | A `Schema` validator for the payload |
| `RateLimit` | for `ClientToServer` | Token bucket per player and remote: `Capacity` is the burst size (≥ 1), `RefillPerSecond` the sustained rate (> 0) |
| `Reliability` | no | `"Reliable"` (default, `RemoteEvent`) or `"Unreliable"` (`UnreliableRemoteEvent`) |

Rules enforced when `Definitions` is required, on both server and client (`Network/Contract.luau`):

- names are PascalCase and alphanumeric;
- `Direction`, `Validate`, and `Reliability` have valid values;
- every `ClientToServer` remote has a valid `RateLimit`.

Each call carries exactly one payload table. This keeps contracts explicit and easy to evolve; positional argument lists are not supported.

### Unreliable remotes

Use `Reliability = "Unreliable"` only for frequent updates where a newer message replaces an older one: positions, aim direction, cosmetic effects. Messages may be dropped or arrive out of order, and payloads must stay under roughly 900 bytes. Never use them for purchases, inventory, or anything that must arrive.

## Server API

`NetworkService` (`src/Server/Services/NetworkService.luau`):

| Method | Use |
| --- | --- |
| `Bind(name, handler)` | Registers the single handler for a `ClientToServer` remote. Call it from a module's `Start`. |
| `FireClient(player, name, payload)` | Sends to one player |
| `FireClients(players, name, payload)` | Sends to a list of players |
| `FireAllClients(name, payload)` | Sends to everyone |
| `FireAllClientsExcept(player, name, payload)` | Sends to everyone but one player |

For each incoming request, `NetworkService` checks, in order:

1. the rate limit (excess requests are dropped silently);
2. that exactly one argument was sent;
3. the payload schema (failures are logged at `Debug` level);
4. then runs the handler inside `xpcall`, so a failing handler is logged with a traceback and never breaks the remote.

```luau
local NetworkService = require(script.Parent.NetworkService)

function ShopService:Start()
	NetworkService:Bind("BuyItem", function(player: Player, payload: Definitions.BuyItemRequest)
		-- Shape and rate are already validated.
		-- Validate game context here: does the item exist, can the player afford it,
		-- is the shop open, is the player close enough?
	end)
end
```

Server sends are validated too: sending a payload that fails its schema raises an error, so contract mistakes surface during development.

At the end of boot the server logs a warning for every `ClientToServer` remote that has no handler.

## Client API

`NetworkClient` (`src/Shared/Network/Client.luau`, client only):

| Function | Use |
| --- | --- |
| `NetworkClient.FireServer(name, payload)` | Sends a request. Raises an error if the payload fails its schema. |
| `NetworkClient.On(name, handler)` | Listens to a server message. Returns a connection with `Disconnect()` and `Connected`. |

Neither function yields. Calls made before the server's remotes have replicated are queued and run in order once the remote exists. Payloads that fail validation on the client are dropped with a warning.

```luau
local NetworkClient = require(ReplicatedStorage.Shared.Network.Client)

local connection = NetworkClient.On("Pong", function(payload: Definitions.PongResponse)
	print(payload.ServerTimestamp)
end)

NetworkClient.FireServer("Ping", { ClientTimestamp = os.clock() })
```

## Schema reference

`src/Shared/Validation/Schema.luau`. Every validator is a function `(value) -> (boolean, string?)` and returns a reason that names the failing path, for example `Quantity: expected a number <= 99`.

| Validator | Accepts |
| --- | --- |
| `Schema.number(options?)` | Finite numbers. Options: `Min`, `Max`, `Integer`. |
| `Schema.integer(min?, max?)` | Finite integers within the range |
| `Schema.string(maxLength, options?)` | Valid UTF-8 strings up to `maxLength` bytes. Options: `MinLength`, `Pattern`. |
| `Schema.boolean()` | `true` or `false` |
| `Schema.literal(...)` | Exactly one of the listed strings, numbers, or booleans |
| `Schema.enumItem(enum)` | An `EnumItem` of the given `Enum` |
| `Schema.vector3(maxMagnitude?)` | A `Vector3` with finite components |
| `Schema.instance(className)` | An `Instance` where `IsA(className)` is true |
| `Schema.optional(validator)` | `nil` or a value accepted by `validator` |
| `Schema.array(item, maxLength)` | A dense array (no gaps, no extra keys) of at most `maxLength` items |
| `Schema.map(key, value, maxEntries)` | A table of at most `maxEntries` entries with validated keys and values |
| `Schema.object(shape)` | A table with exactly the declared fields; unknown fields are rejected |
| `Schema.check(validator, value)` | Runs a validator and turns a thrown error or non-`true` result into a failure |

Strict by default: numbers reject `NaN` and infinities, strings and arrays always have an upper bound, and objects reject unknown keys. Anything coming from a client is untrusted; bound every value.

`Schema.instance` only checks the class. In the handler, also confirm the instance is where you expect it (`IsDescendantOf`), that the player may use it, and that it is within range.

## Removing the example

`Ping`/`Pong`, `PingService`, and `PingController` exist only to prove both directions work. Delete them when you start a game; keep `PlayerData`, which `DataReplicationService` and `DataController` use.
