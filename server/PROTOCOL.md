# Relay Protocol Specification

This document defines the complete wire protocol for the multiplayer WebSocket relay so a client can be implemented from this file alone.

- Protocol version: `2` (carried in `hello.proto`)
- Transport: WebSocket (RFC 6455, version 13)
- TLS: Production builds (web and iOS) use `wss://`. Local testing uses `ws://127.0.0.1:8765`.
- Extensions: None negotiated (`RSV1`, `RSV2`, `RSV3` must all be `0`).
- Subprotocols: None required.

---

## 1. Transport & Framing Rules

1. The client opens a WebSocket connection using HTTP/1.1 `GET` with valid `Upgrade: websocket`, `Connection: Upgrade`, `Sec-WebSocket-Version: 13`, and a standard 16-byte base64 `Sec-WebSocket-Key`.
2. **Masking**: Every client-to-server frame **must** be masked. Server-to-client frames are never masked.
3. **Opcodes**:
   - `0x0` continuation, `0x1` text (UTF-8 JSON control messages), `0x2` binary (state messages).
   - `0x8` close, `0x9` ping, `0xA` pong.
   - All other opcodes are rejected with close code `1002`.
4. **Payload lengths**:
   - Minimal encoding is enforced (`126` only for `>= 126`; `127` only for `>= 65536` with high bit `0`).
   - Control frames must have `FIN = 1` and payload length `<= 125`.
   - Data messages (single frame or reassembled fragments) must be `<= 256` bytes.
5. **Fragmentation**:
   - Data messages may be split across at most `16` fragments (`0x1`/`0x2` followed by `0x0` continuations ending with `FIN = 1`).
   - Control frames may be interleaved between fragments.
   - Unexpected continuation or a new data frame during an incomplete message is rejected with `1002`.
6. **UTF-8**:
   - Text frames and close reason payloads must be valid UTF-8 (strict, BOM not stripped). Invalid UTF-8 is rejected with `1007`.
7. **Close frames**:
   - Payload length must be `0` or `>= 2` (length `1` is rejected with `1002`).
   - Allowed client close codes: `1000`, `1001`, `1002`, `1003`, `1007`, `1008`, `1009`, `1010`, `1011`, `1012`, `1013`, `1014`, and `3000`–`4999`.
   - Once either side has started closing, the relay reads nothing more from that connection.
   - Disconnecting without first sending `leave` holds the player's seat for `60` seconds.
8. **Keepalive**:
   - The server sends a Ping (`0x9`) after `10` seconds of silence and drops connections silent for `30` seconds. Only complete frames count as activity.
   - Clients must answer Ping with Pong (`0xA`) echoing the same payload.
   - Connections that do not send a valid `hello` within `15` seconds are closed with `1008`.

---

## 2. Limits & Constants

| Limit | Value | Notes |
| --- | --- | --- |
| Players per room | `4` | Slots `0`, `1`, `2`, `3` |
| Max rooms per server | `200` | Returns `server_full` when full |
| Room code alphabet | `BCDFGHJKLMNPRSTVWXZ23456789` | 27 chars, no vowels, no `Q`, no `0`/`1` |
| Room code length | `4` | Case-insensitive input, stored/returned uppercase |
| Seat key | 64-bit random | Encoded as 16 lowercase hex chars `[0-9a-f]{16}` |
| Seat hold duration | `60 s` | After unexpected disconnect (not `leave`) |
| Empty room TTL | `10 min` | After the last connected player leaves or disconnects |
| Room max lifetime | `3 h` | From room creation, regardless of activity |
| Max message size | `256 bytes` | Enforced on every client-to-server message and every server-to-client message |
| Message rate limit | `30 / s`, burst `60` | Token bucket per connection: it holds up to `60` messages and refills `30` per second; includes `ping`/`pong`; a message with an empty bucket closes the socket with `1008` |
| Max fragments per message | `16` | Violation closes socket with `1008` |
| Join tries per address | `5 / min` | Sliding 60-second window per address; returns `join_rate_limit`. Taking back one's own seat with its key is not counted |
| Room creations per address | `5 / min` | Sliding 60-second window; returns `create_rate_limit` |
| Connections per address | `4` | Concurrent upgrades; extra upgrades get HTTP `429` |
| What counts as one address | IPv4 address, or IPv6 `/64` | IPv4-mapped IPv6 counts as the IPv4 address |
| Handshake (`hello`) timeout | `15 s` | Closes socket with `1008` |
| Idle ping / timeout | `10 s` / `30 s` | Server pings at `10 s`, drops at `30 s` |
| Outbound socket buffer cap | `64 KiB` | Slow clients exceeding this are disconnected |
| Recommended send rate (player) | `10 / s` | Binary tag `0x01`, 14 bytes per frame |
| Recommended send rate (beetles) | `4 / s` | Binary tag `0x02`, host only, `2 + 6 * N` bytes |
| Host grace time | `3 s` | A host disconnected or silent this long is replaced (section 3) |
| Host loading allowance | `15 s` | After `place`, the host may be silent this long |

### Field Value Ranges

| Field | Type | Range / Pattern |
| --- | --- | --- |
| `proto` | integer | `1` to `2147483647` |
| `build` | string | `/^[A-Za-z0-9._-]{1,24}$/` |
| `place` | string | `/^[a-z0-9_]{1,16}$/` (e.g., `hub`, `meadow`, `snow`, `forest`, `desert`, `sky`, `lantern`) |
| `code` | string | `/^[BCDFGHJKLMNPRSTVWXZ2-9]{4}$/` |
| `key` | string | `/^[0-9a-f]{16}$/` |
| `slot` / `s` / `you` / `host` | integer | `0` to `3` (`host` may be `null` if no player is connected; it may name a disconnected seat during the grace time) |
| `pc` | integer | `0` to `255`, the place counter (section 3) |
| `n` | integer | `0` to `2147483647`, optional request number |
| `adj` | integer | `0` to `19` (index into fixed 20-adjective list; no free text) |
| `animal` | integer | `0` to `13` (fixed appearance index; see below) |
| `wear` | array of 4 integers | `[head, face, neck, back]`, each `0` to `255` (`0` = none) |
| `trail` | integer | `0` to `63` (`0` = none) |
| `emote.id` | integer | `0` to `7` (8 fixed emotes/dances/faces) |
| `stomp.id` | integer | `0` to `255` (beetle index within the current place) |

No free-text field exists anywhere in the protocol. Client-to-server JSON objects with **any unknown property** are rejected with `bad_message`. Every client-to-server JSON message may carry `n`, a request number chosen by the client; it is only used to label an `error` reply (section 4.10). Successful replies do not repeat it.

---

## 3. Room Lifecycle, Authority & Reconnect

1. **Hello**: After connecting, the client must send `hello` with its `proto` and `build` before `create` or `join`.
2. **Version check**: Each room stores the creator's `proto` and `build`. A joining client must match both identically; otherwise the relay returns `version_mismatch` and the client should display the update prompt (`Oyunu güncelle`).
3. **Host**: The creator (slot `0`) is the first host. The host **stays host** until one of these happens:
   - **It leaves** (`leave`): replaced at once by the lowest connected slot.
   - **Its connection is closed** (for any reason the relay sees): the seat stays `host` for a grace time of `3 s`. If the player returns with its key within that time, it is still host. Otherwise the lowest connected slot becomes host; if nobody is connected, `host` is `null` and the next player to connect (or return) takes it.
   - **Its connection stays open but is silent**: no complete frame (data, ping or pong) for `3 s`. The lowest connected slot that *has* been heard in the last `3 s` becomes host; if there is none, nothing changes. This rule is suspended for `15 s` after a `place` (level loading) and for `3 s` after any player joins or returns.
   - The relay checks every `250 ms`, so a change can come up to that much after the time named.
   - A player who was replaced **does not get the role back** when it returns; it is an ordinary player until the current host is replaced by the same rules.
   - Every change is announced with `room` and then `host`. A client in a room **must send something at least once a second** (the player state at `10 / s` does this), also while it is alone or standing still.
   - **Taking over beetles**: the relay remembers confirmed ids for deduplication. Every client keeps, for each beetle id, the last record received for the current `pc`. A client that becomes host continues simulating from those records (a beetle it has no record of starts from the place's normal start). From then on it sends batches, which the others apply.
   - **Place counter `pc`**: `0` when the room is created, plus `1` for every accepted `place` (also to the same place), wrapping from `255` to `0`. It is in every `room` and `place` message and in both binary messages. A client puts the latest `pc` it received into what it sends, and ignores binary messages whose `pc` differs; the relay drops those without an error. Beetle records are forgotten when `pc` changes.
4. **Authority**:
   - Each player owns their own progress (coins, friends, treasures, stars, medals, bosses) and saves locally.
   - The host simulates beetles and sends `0x02` beetle batches. Non-host clients render puppets.
   - Guests request a stomp from the host. Only the host can confirm the defeat and name the winner.
   - The host changes the room's place with `place`; other players receive it, show a 5-second card, and load the new place. Late joiners read `room.place` and spawn at its first checkpoint.
5. **Seat key & reconnect**:
   - `create` and fresh `join` return a random 64-bit `key` (16 hex chars) in the unicast `room` reply. The relay never sends a player's `key` to any other client.
   - On unexpected drop (no `leave`), the slot remains reserved for `60 s` with `on = 0` in the roster.
   - The client reconnects using backoff `1 s`, `2 s`, `4 s`, `8 s` (up to `30 s`), connects, sends `hello`, then sends `join` with `code` and `key`. It stops retrying on `room_not_found`, `version_mismatch` or close code `4001`. On `bad_key`, it drops the key and tries one fresh `join` with the same `code`.
   - Play continues locally while disconnected and never blocks waiting for the relay.
   - Explicit `leave` frees the seat immediately (no `60 s` hold).
6. **Expiry**:
   - A room dies `10 min` after the last connected player leaves or disconnects (unless someone joins/rejoins first).
   - A room dies `3 h` after creation regardless of activity.
   - On expiry, connected clients receive `{ "t": "error", "code": "room_expired" }` and are detached from the room (the WebSocket connection stays open).

---

## 4. JSON Control Messages (Text Frame `0x1`)

Every JSON message is an object with string discriminator `"t"`.

### 4.1 `hello`

**Client -> Server** (required before `create` or `join`):
```json
{ "t": "hello", "proto": 2, "build": "16.0.0", "adj": 4, "animal": 1, "wear": [3, 0, 12, 0], "trail": 2 }
```
- Required: `t` (`"hello"`), `proto` (int), `build` (string).
Appearance indices 0?7 are chick, cat, rabbit, frog, fox, penguin, raccoon, and crocodile. Indices 8?13 are the alternate coats for indices 0?5 in the same order. The roster name uses the species for either coat.

- Optional: `adj` (int `0..19`, default `0`), `animal` (int `0..13`, default `0`), `wear` (int[4] `0..255`, default `[0,0,0,0]`), `trail` (int `0..63`, default `0`).
- Sending `hello` again replaces the stored `proto` and `build`, and the profile fields it contains (omitted ones keep their last value), for future room creation/joins. It does not change an already-joined room roster.

**Server -> Client**:
```json
{ "t": "hello", "ok": true, "proto": 2, "build": "16.0.0" }
```

### 4.2 `create`

**Client -> Server**:
```json
{ "t": "create", "place": "hub", "adj": 4, "animal": 1, "wear": [3, 0, 12, 0], "trail": 2 }
```
- Required: `t` (`"create"`), `place` (string).
- Optional: `adj`, `animal`, `wear`, `trail` (overrides values from `hello`).
- Preconditions: `hello` completed; not already in a room; server has `< 200` rooms (else `server_full`); the address has created fewer than `5` rooms in the last `60 s` (else `create_rate_limit`).
- Reply: unicast `room` message with `you: 0` and `key`.

### 4.3 `join`

**Client -> Server**:
```json
{ "t": "join", "code": "BCDF", "key": "0123456789abcdef", "adj": 4, "animal": 1, "wear": [3, 0, 12, 0], "trail": 2 }
```
- Required: `t` (`"join"`), `code` (4-char string; lowercase is normalized to uppercase).
- Optional: `key` (16 lowercase hex chars; present only when reclaiming a held seat), `adj`, `animal`, `wear`, `trail`.
- Counts against the `5 joins / min / address` limit whether it succeeds or fails, with one exception: a `join` whose `code` and `key` name a seat that can be taken back (room alive, same `proto` and `build`, seat connected or still held) is never counted or refused by the limit.
- Preconditions: `hello` completed; not already in a room; room exists and matches `proto` and `build`.
- Fresh join (no `key`): assigns lowest empty slot `0..3` (or `room_full`).
- Reconnect (with `key`): takes back the seat that has this key, using constant-time comparison (or `bad_key`). If another connection is still in that seat (typically a dead one that has not timed out), it is removed from the room and closed with `4001`, and the new connection takes the seat.
- On a reconnect, profile fields omitted from `join` keep the seat's values; those sent in `hello` are not applied. Send them in `join` to change them.
- Reply: unicast `room` message (with `you` and `key`) to the joining client; broadcast `room` (without `you`/`key`) to all other connected players; broadcast `host` if the host slot changed.

### 4.4 `room`

**Server -> Client only** (sent on `create`, `join`, reconnect, another player's `leave` or disconnect, and seat-hold expiry):

Unicast (to the creating/joining/rejoining client):
```json
{
  "t": "room",
  "code": "BCDF",
  "place": "lantern",
  "host": 0,
  "pc": 2,
  "you": 1,
  "key": "0123456789abcdef",
  "p": [
    [0, 19, 5, 38, 9, 10, 13, 6, 1],
    [1, 4, 1, 3, 0, 12, 0, 2, 1]
  ]
}
```
Broadcast (to all other connected players, omits `you` and `key`):
```json
{
  "t": "room",
  "code": "BCDF",
  "place": "lantern",
  "host": 0,
  "pc": 2,
  "p": [
    [0, 19, 5, 38, 9, 10, 13, 6, 1],
    [1, 4, 1, 3, 0, 12, 0, 2, 0]
  ]
}
```
Each entry in `p` is a compact 9-element integer array to keep even a full 4-player snapshot with `key` and a 16-char `place` under `256` bytes (always below `256` bytes). A broadcast `room` has no `you`: keep the slot from your own unicast reply.

| Index | Field | Type / Range |
| --- | --- | --- |
| `0` | `slot` | int `0..3` |
| `1` | `adj` | int `0..19` |
| `2` | `animal` | int `0..13` |
| `3` | `head` | int `0..255` (`0` = none) |
| `4` | `face` | int `0..255` (`0` = none) |
| `5` | `neck` | int `0..255` (`0` = none) |
| `6` | `back` | int `0..255` (`0` = none) |
| `7` | `trail` | int `0..63` (`0` = none) |
| `8` | `online` | `1` (connected) or `0` (disconnected, seat held) |

### 4.4a `appearance`

A seated client may send `{"t":"appearance","animal":9}` with an optional request number.
The relay validates the index as for join, updates only that seat and broadcasts a public
room snapshot to everyone on change. The place counter and other profile fields stay intact.

### 4.5 `place`

**Client -> Server** (host only):
```json
{ "t": "place", "place": "forest" }
```
- Required: `t` (`"place"`), `place` (string matching `/^[a-z0-9_]{1,16}$/`).
- Updates `room.place` and increments `pc`, even if the place is the same.

**Server -> Client** (broadcast to **all** connected players in the room, including the host):
```json
{ "t": "place", "place": "forest", "pc": 3, "from": 0 }
```

### 4.6 `leave`

**Client -> Server**:
```json
{ "t": "leave" }
```
- Frees the sender's seat immediately (no `60 s` hold), updates remaining clients with `room` (and `host` if changed).

**Server -> Client** (unicast confirmation):
```json
{ "t": "leave", "ok": true }
```

### 4.7 `emote`

**Client -> Server**:
```json
{ "t": "emote", "id": 3 }
```
- Required: `t` (`"emote"`), `id` (int `0..7`).

**Server -> Client** (broadcast to all **other** connected players in the room):
```json
{ "t": "emote", "s": 1, "id": 3 }
```
- `s` is stamped by the relay from the sender's actual slot.

### 4.8 `stomp`

**Guest -> Server -> Host**:
```json
{ "t": "stomp", "id": 5, "place": "meadow", "pc": 3 }
```
- Required: `t`, `id` (int `0..255`), `place` and `pc`. The relay silently drops stale requests and decisions.
- The relay stamps `s` with the sender's slot. The host checks the guest's recent position and pose before accepting.

**Host -> Server -> Guests** (the relay adds `s`):
```json
{ "t": "stomp", "s": 0, "id": 5, "place": "meadow", "pc": 3, "winner": 2 }
```
- Only the host may send `winner`, the connected slot earning the reward. The relay forwards the first decision per beetle until the next place change, including a restart.

### 4.9 `host`

**Server -> Client only** (broadcast to all connected players whenever the host slot changes, after the `room` message that carries the new `host`):
```json
{ "t": "host", "host": 1 }
```
- `host` is integer `0..3` (or `null` if no players remain connected, though nobody receives it in that case).

### 4.10 `error`

**Server -> Client only**:
```json
{ "t": "error", "code": "room_full", "re": "join", "n": 7 }
```
- `re`: what caused the error: `hello`, `create`, `join`, `place`, `leave`, `emote`, `stomp`, `state` (binary tag `0x01`), `beetles` (binary tag `0x02`), or `unknown` (not a JSON object, no known `t`, unknown binary tag, empty binary message). It is absent only when no request caused the error (`room_expired` at end of life).
- `n`: the request number, present only if the request was a JSON object with a string `t` and a valid `n`. An invalid `n` gives `bad_message` without `n`.
- Sending `room`, `host`, or `error` from a client returns `bad_type` with `re` `unknown`.

---

## 5. Binary State Messages (Binary Frame `0x2`)

All multi-byte integers are **little-endian** (matching Godot's default `PackedByteArray` / `StreamPeerBuffer` byte order).

Byte `0` is a 1-byte type tag so player state (`12` bytes) and two beetle records (`2 * 6 = 12` bytes) are never ambiguous.

### 5.1 Player State — Tag `0x01` (exact length: `14` bytes)

Recommended rate: **10 messages/second** per player.

| Offset | Size | Type | Field | Description |
| --- | --- | --- | --- | --- |
| `0` | `1` | `u8` | `tag` | Always `0x01` |
| `1` | `1` | `u8` | `slot` | Sender slot `0..3` (overwritten by the relay to prevent spoofing) |
| `2` | `1` | `u8` | `pc` | Place counter |
| `3` | `1` | `u8` | `pose_cut` | Bit 7 (`0x80`): `cut` flag (snap, no interpolation). Bits 0–6 (`0x7F`): pose ID `0..127` |
| `4` | `2` | `s16` LE | `x` | World X quantized at `64` units per metre (range about ±512 m) |
| `6` | `2` | `s16` LE | `y` | World Y quantized at `64` units per metre |
| `8` | `2` | `s16` LE | `z` | World Z quantized at `64` units per metre |
| `10` | `2` | `s16` LE | `facing` | Quantized yaw angle (client-defined; e.g. radians × `10430`) |
| `12` | `2` | `u16` LE | `seq` | Wrapping sequence number `0..65535` |

Relay behavior: checks room membership and the exact length `14`, drops the message silently if `pc` is not the room's, overwrites byte `1` with the sender's slot, and forwards it to all **other** connected players in the room.

### 5.2 Beetle Batch — Tag `0x02` (length: `2 + 6 * N` bytes, `1 <= N <= 42`)

Recommended rate: **4 messages/second** from the host only. Maximum `2 + 42 * 6 = 254` bytes (`<= 256`).

| Offset | Size | Type | Field | Description |
| --- | --- | --- | --- | --- |
| `0` | `1` | `u8` | `tag` | Always `0x02` |
| `1` | `1` | `u8` | `pc` | Place counter |
| `2 + 6*i` | `6` | record | `beetle[i]` | `N` consecutive 6-byte beetle records |

Each 6-byte beetle record (forwarded unread by the relay):

| Rel. Offset | Size | Type | Field | Description |
| --- | --- | --- | --- | --- |
| `0` | `1` | `u8` | `id` | Beetle index `0..255` |
| `1` | `1` | `u8` | `state` | Flags / state byte (alive, stomped, noticing, hop) |
| `2` | `2` | `s16` LE | `x` | World X quantized at `64` units per metre |
| `4` | `2` | `s16` LE | `z` | World Z quantized at `64` units per metre |

Relay behavior: checks room membership and `(length - 2) > 0 && (length - 2) % 6 == 0`. If `pc` is not the room's or the sender is not the current `host`, the message is **silently dropped**. Otherwise it is forwarded unchanged to all **other** connected players in the room.

---

## 6. Error Codes (`error.code`)

| Code | Meaning | Suggested Client Action |
| --- | --- | --- |
| `bad_message` | Malformed JSON, non-object, unknown key, invalid field type/range, bad binary tag or length | Log locally (no addresses) and fix client bug |
| `bad_type` | Unknown or server-only `t` value sent by client | Ignore / update client |
| `no_hello` | `create` or `join` sent before a valid `hello` | Send `hello` first |
| `not_in_room` | `place`, `leave`, `emote`, `stomp`, or binary state sent outside a room | Return to lobby UI |
| `already_in_room` | `create` or `join` sent while already in a room | Send `leave` first |
| `not_host` | Non-host sent `place` or a stomp decision | Only allow host travel and decisions |
| `create_rate_limit` | Address exceeded 5 room creations in 60 s | Wait before creating again |
| `bad_code` | Room code missing, wrong length, or invalid alphabet char | Show invalid code hint |
| `room_not_found` | No active room matches `code` (or room already expired) | Show room-not-found hint |
| `version_mismatch` | Client `proto` or `build` does not equal room's `proto` and `build` | Show `"Oyunu güncelle"` |
| `room_full` | All 4 slots are occupied (connected or held) | Show room-full hint |
| `server_full` | Server already hosts 200 active rooms | Retry later |
| `bad_key` | Reconnect `key` invalid, unknown, or seat hold expired | Clear saved key; join fresh or play alone |
| `join_rate_limit` | Address exceeded 5 `join` tries in 60 s | Back off before retrying |
| `room_expired` | Room reached its 3 h max lifetime while you were in it | Clear room state and return to solo play |

---

## 7. WebSocket Close Codes & HTTP Statuses

### WebSocket Close Codes

| Code | Reason |
| --- | --- |
| `1000` | Normal closure echoed |
| `1001` | Server shutting down (Going Away) |
| `1002` | RFC 6455 protocol violation (unmasked frame, reserved bits set, bad opcode, fragmented control frame, control frame > 125 B, non-minimal length, bad continuation sequence, close length 1, invalid close code) |
| `1007` | Invalid UTF-8 in text frame or close reason |
| `1008` | Policy violation (message rate limit, > 16 fragments, or `hello` timeout > 15 s) |
| `4001` | Seat taken over by another connection with the same key. Do not reconnect |
| `1009` | Message too big (frame or reassembled message > 256 bytes) |

### HTTP Upgrade Responses

| Status | Reason |
| --- | --- |
| `101 Switching Protocols` | Upgrade accepted |
| `200 OK` | `GET /health` returns plain text `ok` |
| `400 Bad Request` | Invalid HTTP version, URL, `Connection` header, or `Sec-WebSocket-Key` |
| `404 Not Found` | Non-health HTTP `GET` request |
| `405 Method Not Allowed` | Non-`GET` request |
| `426 Upgrade Required` | Missing `Upgrade: websocket` or `Sec-WebSocket-Version` != `13` |
| `429 Too Many Requests` | Address already has 4 active connections (retry with the same backoff) |

---

## 8. Client Presentation & Scope Notes

- **Interpolation**: Buffer remote player states and render `150 ms` behind. Interpolate between samples; extrapolate at most `250 ms`, then hold and fade. When the `cut` flag (`0x80`) is set, snap immediately.
- **Budget**: Each remote player is one merged mesh (one draw, `<= 700` triangles with outfit) and no world-space name label (names appear in the roster and a toast). Never draw a guest that would exceed a scene's draw or triangle budget.
- **In a room**: World pause is disabled, ghost is off, brave mode is off, and the game speed setting stays local.
- **Bandwidth estimate**: Roughly `0.4 KB/s` up and `1.2 KB/s` down per player in a full 4-player room.
- **Out of scope (v1)**: Shared bosses, shared coins, public room lists, matchmaking, voice/text chat, friend lists, spectators, more than 4 players, cross-version play.
- **Privacy**: The relay stores nothing on disk, keeps no accounts, and logs no client addresses, room codes, or seat keys.

---

## 9. Example Exchange

`A >` is sent by A, `A <` is received by A. Text lines are JSON text frames; hex lines are binary frames. `A2` is A's new connection. Room code and keys are random in real use.

```text
A > {"t":"hello","proto":2,"build":"16.0.0","n":1}
A < {"t":"hello","ok":true,"proto":2,"build":"16.0.0"}
A > {"t":"create","place":"hub","n":2}
A < {"t":"room","code":"G6DD","place":"hub","host":0,"pc":0,"p":[[0,0,0,0,0,0,0,0,1]],"you":0,"key":"83383077d51cbdef"}
B > {"t":"hello","proto":2,"build":"16.0.0","n":1}
B < {"t":"hello","ok":true,"proto":2,"build":"16.0.0"}
B > {"t":"join","code":"G6DD","n":2}
B < {"t":"room","code":"G6DD","place":"hub","host":0,"pc":0,"p":[[0,0,0,0,0,0,0,0,1],[1,0,0,0,0,0,0,0,1]],"you":1,"key":"be65b42f683f7eb8"}
A < {"t":"room","code":"G6DD","place":"hub","host":0,"pc":0,"p":[[0,0,0,0,0,0,0,0,1],[1,0,0,0,0,0,0,0,1]]}
B > {"t":"place","place":"meadow","n":3}
B < {"t":"error","code":"not_host","re":"place","n":3}
A > {"t":"place","place":"meadow","n":3}
A < {"t":"place","place":"meadow","pc":1,"from":0}
B < {"t":"place","place":"meadow","pc":1,"from":0}
A > 0100010180024000c0ff00400100
B < 0100010180024000c0ff00400100
A > 0201070140008000
B < 0201070140008000
B > 0101000180024000c0ff00400100
B < {"t":"room","code":"G6DD","place":"meadow","host":0,"pc":1,"p":[[0,0,0,0,0,0,0,0,0],[1,0,0,0,0,0,0,0,1]]}
B < {"t":"room","code":"G6DD","place":"meadow","host":1,"pc":1,"p":[[0,0,0,0,0,0,0,0,0],[1,0,0,0,0,0,0,0,1]]}
B < {"t":"host","host":1}
A2 > {"t":"hello","proto":1,"build":"16.0.0","n":1}
A2 < {"t":"hello","ok":true,"proto":1,"build":"16.0.0"}
A2 > {"t":"join","code":"G6DD","key":"83383077d51cbdef","n":2}
A2 < {"t":"room","code":"G6DD","place":"meadow","host":1,"pc":1,"p":[[0,0,0,0,0,0,0,0,1],[1,0,0,0,0,0,0,0,1]],"you":0,"key":"83383077d51cbdef"}
B < {"t":"room","code":"G6DD","place":"meadow","host":1,"pc":1,"p":[[0,0,0,0,0,0,0,0,1],[1,0,0,0,0,0,0,0,1]]}
```

In order: A creates, B joins; B may not travel (`not_host`), A does (`pc` becomes `1`); A sends its state (slot 0, pose 1, x 10 m, y 1 m, z -1 m, facing 16384, seq 1) and one beetle (id 7, state 1, x 1 m, z 2 m); B's state with the old `pc` `0` is dropped. A drops: B first sees A offline with `host` still `0`, and after the grace time becomes host. A returns with its key, gets slot `0` back, and is not host.
