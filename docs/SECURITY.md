# Security checklist

Before exposing a new client-to-server action:

1. Declare it in `Shared/Network/Definitions.luau`.
2. Accept the smallest possible payload as one typed object.
3. Validate every value's type, range, length, and finiteness.
4. Configure a rate limit appropriate to normal play.
5. Validate player permission and current game context in the server handler.
6. Calculate rewards, prices, damage, inventory changes, and ownership on the server.
7. Avoid yielding between checking authoritative state and applying a critical mutation.
8. Log rejected requests without including secrets or large user-controlled payloads.
9. Prefer reversible consequences; do not ban based on a single malformed call.
10. Test the action under latency, duplicate requests, reordering, respawn, teleport, and disconnect.

Never store secrets in ReplicatedStorage, client scripts, remotes, attributes, or repository files. Everything replicated to a client must be treated as public.
