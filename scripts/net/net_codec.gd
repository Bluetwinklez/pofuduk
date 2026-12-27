extends RefCounted
## Wire validation and little-endian encoding for relay protocol 2.

const Names := preload("res://scripts/net/net_names.gd")
const MAX_BYTES := 256
const MAX_NUMBER := 2147483647
const CODE_CHARS := "BCDFGHJKLMNPRSTVWXZ23456789"
const LOWER := "abcdefghijklmnopqrstuvwxyz"
const DIGITS := "0123456789"
const PLAYER := 1
const BEETLES := 2
const PLAYER_BYTES := 14
const BEETLE_BYTES := 6
const MAX_BEETLES := 42
const UNITS := 64.0
const YAW_UNITS := 32768.0 / PI
const MIN_COORD := -32768.0 / UNITS
const MAX_COORD := 32767.0 / UNITS
const CUT := 128

const REQUESTS := ["hello", "create", "join", "place", "leave", "emote", "stomp", "appearance",
	"state", "beetles", "unknown"]
const ERRORS := ["bad_message", "bad_type", "no_hello", "not_in_room", "already_in_room",
	"not_host", "create_rate_limit", "bad_code", "room_not_found", "version_mismatch",
	"room_full", "server_full", "bad_key", "join_rate_limit", "room_expired"]
const MAX_APPEARANCE := Names.MAX_APPEARANCE
const ROSTER_MAX := [3, 19, MAX_APPEARANCE, 255, 255, 255, 255, 63, 1]


static func integer(value: Variant, low: int, high: int) -> bool:
	if value is int:
		return value >= low and value <= high
	# The JSON parser represents numbers as floats. Check before converting.
	return value is float and is_finite(value) and value >= low and value <= high and floorf(value) == value


static func _token(value: Variant, alphabet: String, shortest: int, longest: int) -> bool:
	if not value is String:
		return false
	var word: String = value
	if word.length() < shortest or word.length() > longest:
		return false
	for letter: String in word:
		if not alphabet.contains(letter):
			return false
	return true


static func valid_build(value: Variant) -> bool:
	return _token(value, LOWER + LOWER.to_upper() + DIGITS + "._-", 1, 24)


static func valid_place(value: Variant) -> bool:
	return _token(value, LOWER + DIGITS + "_", 1, 16)


static func valid_code(value: Variant) -> bool:
	return _token(value, CODE_CHARS, 4, 4)


static func normalize_code(value: String) -> String:
	if not _token(value, CODE_CHARS + CODE_CHARS.to_lower(), 4, 4):
		return ""
	return value.to_upper()


static func valid_profile(adj: int, animal: int, wear: PackedInt32Array, trail: int) -> bool:
	if not integer(adj, 0, 19) or not integer(animal, 0, MAX_APPEARANCE) or not integer(trail, 0, 63) or wear.size() != 4:
		return false
	for item: int in wear:
		if not integer(item, 0, 255):
			return false
	return true


static func encode_control(message: Dictionary) -> PackedByteArray:
	var bytes := JSON.stringify(message).to_utf8_buffer()
	return bytes if bytes.size() <= MAX_BYTES else PackedByteArray()


static func decode_control(bytes: PackedByteArray, allow_future_appearance := false) -> Dictionary:
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return {}
	# All legal field values are ASCII. Reject malformed UTF-8 before asking the engine to decode it.
	for byte: int in bytes:
		if (byte < 32 or byte > 126) and byte != 9 and byte != 10 and byte != 13:
			return {}
	var parser := JSON.new()
	if parser.parse(bytes.get_string_from_ascii()) != OK:
		return {}
	var parsed: Variant = parser.data
	if not parsed is Dictionary:
		return {}
	var msg: Dictionary = parsed
	var kind: Variant = msg.get("t")
	if not kind is String:
		return {}
	match kind:
		"hello":
			if _only(msg, ["t", "ok", "proto", "build"]) and _ok(msg) \
					and integer(msg.get("proto"), 1, MAX_NUMBER) and valid_build(msg.get("build")):
				return {"t": kind, "proto": int(msg.proto), "build": msg.build}
		"room":
			return _decode_room(msg, allow_future_appearance)
		"place":
			if _only(msg, ["t", "place", "pc", "from"]) and valid_place(msg.get("place")) \
					and integer(msg.get("pc"), 0, 255) and integer(msg.get("from"), 0, 3):
				return {"t": kind, "place": msg.place, "pc": int(msg.pc), "from": int(msg["from"])}
		"leave":
			if _only(msg, ["t", "ok"]) and _ok(msg):
				return {"t": kind}
		"host":
			if _only(msg, ["t", "host"]) and msg.has("host") and _valid_host(msg.host):
				return {"t": kind, "host": _host_slot(msg.host)}
		"emote", "stomp":
			return _decode_event(msg, kind == "stomp")
		"error":
			return _decode_error(msg)
	return {}


static func _only(msg: Dictionary, allowed: Array) -> bool:
	for field: Variant in msg:
		if not allowed.has(field):
			return false
	return true


static func _ok(msg: Dictionary) -> bool:
	var value: Variant = msg.get("ok")
	return value is bool and value


static func _valid_host(value: Variant) -> bool:
	return value == null or integer(value, 0, 3)


static func _host_slot(value: Variant) -> int:
	return -1 if value == null else int(value)


static func _decode_room(msg: Dictionary, allow_future_appearance: bool) -> Dictionary:
	if not _only(msg, ["t", "code", "place", "host", "pc", "p", "you", "key"]):
		return {}
	if not valid_code(msg.get("code")) or not valid_place(msg.get("place")) \
			or not msg.has("host") or not _valid_host(msg.host) or not integer(msg.get("pc"), 0, 255):
		return {}
	var rows: Variant = msg.get("p")
	if not rows is Array or rows.is_empty() or rows.size() > 4:
		return {}
	var roster: Dictionary[int, PackedInt32Array] = {}
	for row: Variant in rows:
		if not row is Array or row.size() != ROSTER_MAX.size():
			return {}
		var fields := PackedInt32Array()
		for i: int in ROSTER_MAX.size():
			if i == 2 and allow_future_appearance and integer(row[i], MAX_APPEARANCE + 1, MAX_NUMBER):
				fields.append(Names.known_appearance(int(row[i])))
				continue
			if not integer(row[i], 0, ROSTER_MAX[i]):
				return {}
			fields.append(int(row[i]))
		if roster.has(fields[0]):
			return {}
		roster[fields[0]] = fields
	var host := _host_slot(msg.host)
	if host >= 0 and not roster.has(host):
		return {}
	var result := {"t": "room", "code": msg.code, "place": msg.place,
		"pc": int(msg.pc), "host": host, "p": roster}
	if msg.has("you") or msg.has("key"):
		if not integer(msg.get("you"), 0, 3) or not _token(msg.get("key"), "abcdef" + DIGITS, 16, 16):
			return {}
		var slot := int(msg.you)
		if not roster.has(slot) or roster[slot][8] != 1:
			return {}
		result["you"] = slot
		result["key"] = msg.key
	return result


static func _decode_event(msg: Dictionary, stomp: bool) -> Dictionary:
	var allowed := ["t", "s", "id", "place", "pc", "winner"] if stomp else ["t", "s", "id"]
	if not _only(msg, allowed) or not integer(msg.get("s"), 0, 3) \
			or not integer(msg.get("id"), 0, 255 if stomp else 7):
		return {}
	if stomp and (not valid_place(msg.get("place")) or not integer(msg.get("pc"), 0, 255)):
		return {}
	var result := {"t": msg.t, "s": int(msg.s), "id": int(msg.id)}
	if stomp:
		result["place"] = msg.place
		result["pc"] = int(msg.pc)
		if msg.has("winner"):
			if not integer(msg.winner, 0, 3):
				return {}
			result["winner"] = int(msg.winner)
	return result


static func _decode_error(msg: Dictionary) -> Dictionary:
	if not _only(msg, ["t", "code", "re", "n"]) or not ERRORS.has(msg.get("code")):
		return {}
	var code: String = msg.code
	if code == "room_expired":
		return {"t": "error", "code": code, "re": "", "n": -1} if msg.size() == 2 else {}
	if not REQUESTS.has(msg.get("re")):
		return {}
	if msg.has("n") and not integer(msg.n, 0, MAX_NUMBER):
		return {}
	return {"t": "error", "code": code, "re": msg.re, "n": int(msg.get("n", -1))}


static func valid_position(point: Vector3) -> bool:
	return _valid_coord(point.x) and _valid_coord(point.y) and _valid_coord(point.z)


static func _valid_coord(value: float) -> bool:
	return is_finite(value) and value >= MIN_COORD and value <= MAX_COORD


static func encode_player(slot: int, pc: int, pose: int, cut: bool, point: Vector3,
		yaw: float, seq: int) -> PackedByteArray:
	if not integer(slot, 0, 3) or not integer(pc, 0, 255) or not integer(pose, 0, CUT - 1) \
			or not integer(seq, 0, 65535) or not valid_position(point) or not is_finite(yaw):
		return PackedByteArray()
	var bytes := PackedByteArray()
	bytes.resize(PLAYER_BYTES)
	bytes[0] = PLAYER
	bytes[1] = slot
	bytes[2] = pc
	bytes[3] = pose | (CUT if cut else 0)
	bytes.encode_s16(4, roundi(point.x * UNITS))
	bytes.encode_s16(6, roundi(point.y * UNITS))
	bytes.encode_s16(8, roundi(point.z * UNITS))
	bytes.encode_s16(10, clampi(roundi(wrapf(yaw, -PI, PI) * YAW_UNITS), -32768, 32767))
	bytes.encode_u16(12, seq)
	return bytes


static func decode_player(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() != PLAYER_BYTES or bytes[0] != PLAYER or bytes[1] > 3:
		return {}
	return {"slot": bytes[1], "pc": bytes[2], "pose": bytes[3] & (CUT - 1),
		"cut": (bytes[3] & CUT) != 0, "place": Vector3(bytes.decode_s16(4), bytes.decode_s16(6),
		bytes.decode_s16(8)) / UNITS, "yaw": bytes.decode_s16(10) / YAW_UNITS,
		"seq": bytes.decode_u16(12)}


static func encode_beetles(pc: int, records: Array[Dictionary]) -> PackedByteArray:
	if not integer(pc, 0, 255) or records.is_empty() or records.size() > MAX_BEETLES:
		return PackedByteArray()
	var bytes := PackedByteArray()
	bytes.resize(2 + BEETLE_BYTES * records.size())
	bytes[0] = BEETLES
	bytes[1] = pc
	var seen: Dictionary[int, bool] = {}
	for i: int in records.size():
		var row: Dictionary = records[i]
		var point: Variant = row.get("xz")
		if not integer(row.get("id"), 0, 255) or not integer(row.get("state"), 0, 255) \
				or not point is Vector2 or not _valid_coord(point.x) or not _valid_coord(point.y):
			return PackedByteArray()
		var id := int(row.id)
		if seen.has(id):
			return PackedByteArray()
		seen[id] = true
		var at := 2 + i * BEETLE_BYTES
		bytes[at] = id
		bytes[at + 1] = int(row.state)
		bytes.encode_s16(at + 2, roundi(point.x * UNITS))
		bytes.encode_s16(at + 4, roundi(point.y * UNITS))
	return bytes


static func decode_beetles(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 2 + BEETLE_BYTES or bytes.size() > 2 + MAX_BEETLES * BEETLE_BYTES \
			or (bytes.size() - 2) % BEETLE_BYTES != 0 or bytes[0] != BEETLES:
		return {}
	var records: Dictionary[int, Dictionary] = {}
	for at: int in range(2, bytes.size(), BEETLE_BYTES):
		var id: int = bytes[at]
		if records.has(id):
			return {}
		records[id] = {"id": id, "state": bytes[at + 1],
			"xz": Vector2(bytes.decode_s16(at + 2), bytes.decode_s16(at + 4)) / UNITS}
	return {"pc": bytes[1], "records": records}
