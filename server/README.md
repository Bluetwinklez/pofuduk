# WebSocket Relay Server

Minimal, zero-dependency Node.js WebSocket relay for 4-player rooms. Uses only built-in `node:http` and `node:crypto` with its own RFC 6455 framing parser and encoder.

See [PROTOCOL.md](PROTOCOL.md) for the complete wire specification, message schemas, limits, and error codes.

## Requirements

- Node.js 18 or newer for the relay, 22 or newer for the tests (no `npm install` needed).

## Usage

```sh
node relay.mjs [--port <0-65535>] [--bind <address>] [--trusted-proxy-header <name>]
  [--max-conn-per-address <n>] [--max-joins-per-minute <n>] [--max-creates-per-minute <n>]
```

| Flag | Default | Description |
| --- | --- | --- |
| `--port <n>` | `$PORT` or `8765` | TCP port to listen on (`0` picks an ephemeral port) |
| `--bind <addr>` / `--host <addr>` | `127.0.0.1` | Local interface address to bind |
| `--trusted-proxy-header <name>` | off | Take the client address from this header set by your reverse proxy |
| `--max-conn-per-address <n>` | `4` | Concurrent connections per address |
| `--max-joins-per-minute <n>` | `5` | Join tries per address |
| `--max-creates-per-minute <n>` | `5` | Rooms created per address |
| `--help` / `-h` | — | Print usage and exit |

Examples:

```sh
# Local development and automated loopback tests
node relay.mjs --port 8765

# Listen on all interfaces behind a TLS reverse proxy
node relay.mjs --bind 0.0.0.0 --port 8765
```

A lightweight liveness check is available at `GET /health`, which returns HTTP `200` with body `ok` and no internal state or address information.

## Limits

- Up to `4` players per room, up to `200` rooms per server.
- Room codes: `4` characters from `BCDFGHJKLMNPRSTVWXZ23456789`.
- Seat hold: `60 s` on unexpected disconnect; empty room TTL: `10 min`; max room lifetime: `3 h`.
- A host that is disconnected or silent for `3 s` is replaced; see PROTOCOL.md.
- Max message size: `256` bytes (single or reassembled fragmented message).
- Max fragments per message: `16`.
- Rate limit: `30` messages/second per connection, bursts up to `60` (closes with `1008`).
- Join limit: `5` join tries/minute per address (returns `join_rate_limit`); reconnects with a valid seat key are not counted.
- Room creation limit: `5`/minute per address (returns `create_rate_limit`).
- Open TCP connections: at most `1000`.
- Connection limit: `4` concurrent WebSocket connections per address (HTTP `429`).
- Keepalive: `15 s` `hello` timeout, `10 s` server ping, `30 s` idle disconnect.
- Protocol validation: client frames must be masked, `RSV` bits `0`, minimal lengths, valid opcodes, strict UTF-8, valid close codes, and no fragmented or oversized control frames.

## Privacy & Deployment Notes

- **No storage**: Everything lives in memory and disappears on restart.
- **No address logging**: Client addresses, room codes, and seat keys are never logged. Startup prints only the listening port; shutdown prints nothing.
- **Memory hygiene**: Per-address connection counters are deleted when they reach `0`, and join and creation timestamps are pruned once older than `60 s`. For the limits an IPv6 address counts by its `/64`, and IPv4-mapped addresses (`::ffff:127.0.0.1`) count as IPv4.
- **No free text**: Only listed control message kinds with strict integer/regex-validated fields and fixed binary records are accepted or forwarded.
- **TLS required for web and iOS**: Run behind a TLS terminator providing `wss://`.
- **Reverse proxy**: Behind a proxy every client has the proxy's address, so the whole server would share 4 connections and 5 joins a minute. Start with `--trusted-proxy-header x-forwarded-for` (or the header your proxy sets). The relay takes the last entry of the header, which must be the one your proxy appends or overwrites; a missing or invalid value falls back to the socket address. Use it only when the relay can be reached solely through that proxy (keep `--bind 127.0.0.1`, or firewall the port), otherwise clients can forge their address. With two chained proxies the last entry is the inner proxy, so use a header that the outer one sets.
- **Shared home or school address**: Players behind one address share the limits. A fifth device gets HTTP `429`; raise the `--max-*` flags if that matters.
- **Graceful shutdown**: Handles `SIGINT` and `SIGTERM`, closing connected clients with code `1001` before exiting.

## Files

- `relay.mjs` — Relay server and RFC 6455 framing implementation.
- `PROTOCOL.md` — Full wire protocol reference.
- `README.md` — Operational overview and usage.
- `relay.test.mjs` — Loopback tests.

## Tests

```sh
node relay.test.mjs
```

Uses only loopback and takes a few seconds. `startRelay(options)` in `relay.mjs` accepts every limit and waiting time (see `DEFAULTS`), which the tests shorten. Not tested: a real TLS proxy, the game client, long-running load.
