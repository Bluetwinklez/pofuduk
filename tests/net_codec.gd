extends Node

const Codec := preload("res://scripts/net/net_codec.gd")
const Names := preload("res://scripts/net/net_names.gd")

var _failed := 0


func _ready() -> void:
	_test_player()
	_test_beetles()
	_test_control()
	_test_names()
	print("RESULT net_codec ", "PASS" if _failed == 0 else "FAIL")
	get_tree().quit(int(_failed != 0))


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed += 1
		print("FAIL net_codec: ", label)


func _test_player() -> void:
	var sample := Codec.encode_player(0, 1, 1, false, Vector3(10, 1, -1), PI / 2.0, 1)
	_check(sample.hex_encode() == "0100010180024000c0ff00400100", "protocol example bytes")
	var at := Vector3(Codec.MIN_COORD, Codec.MAX_COORD, -0.125)
	var bytes := Codec.encode_player(3, 255, 127, true, at, -PI, 65535)
	var decoded := Codec.decode_player(bytes)
	_check(decoded == {"slot": 3, "pc": 255, "pose": 127, "cut": true, "place": at,
		"yaw": -32768.0 / Codec.YAW_UNITS, "seq": 65535}, "state extrema and cut")
	_check(Codec.decode_player(bytes.slice(0, 12)).is_empty(), "old state length rejected")
	bytes[1] = 4
	_check(Codec.decode_player(bytes).is_empty(), "invalid slot rejected")
	_check(Codec.encode_player(0, 0, 0, false, Vector3.INF, 0.0, 0).is_empty(), "infinite position rejected")
	_check(Codec.encode_player(0, 0, 0, false, Vector3.ZERO, NAN, 0).is_empty(), "nonfinite yaw rejected")
	_check(Codec.encode_player(0, 0, 0, false, Vector3(512, 0, 0), 0.0, 0).is_empty(), "no s16 wrap")


func _test_beetles() -> void:
	var records: Array[Dictionary] = [{"id": 7, "state": 1, "xz": Vector2(1, 2)}]
	var example := Codec.encode_beetles(1, records)
	_check(example.hex_encode() == "0201070140008000", "protocol batch example")
	for id: int in range(8, 49):
		records.append({"id": id, "state": 255, "xz": Vector2(Codec.MIN_COORD, Codec.MAX_COORD)})
	var maximum := Codec.encode_beetles(255, records)
	var decoded := Codec.decode_beetles(maximum)
	_check(maximum.size() == 254 and decoded.get("pc", -1) == 255 and
		(decoded.get("records", {}) as Dictionary).size() == 42, "42 records fit")
	records.append({"id": 49, "state": 0, "xz": Vector2.ZERO})
	_check(Codec.encode_beetles(0, records).is_empty(), "43 records rejected")
	maximum[8] = maximum[2]
	_check(Codec.decode_beetles(maximum).is_empty(), "duplicate record id rejected")
	_check(Codec.decode_beetles(example.slice(0, -1)).is_empty(), "partial record rejected")
	_check(Codec.decode_beetles(PackedByteArray([2, 0])).is_empty(), "empty batch rejected")


func _decode(msg: Dictionary) -> Dictionary:
	return Codec.decode_control(Codec.encode_control(msg))


func _test_control() -> void:
	var hit := {"t": "stomp", "s": 1, "id": 5, "place": "meadow", "pc": 255}
	_check(_decode(hit) == hit, "request preserves pc")
	hit["winner"] = 2
	_check(_decode(hit) == hit, "decision preserves winner")
	hit.winner = 4
	_check(_decode(hit).is_empty(), "invalid winner rejected")
	hit.erase("winner")
	for invalid: Variant in [-1, 256, 0.5, true, "1"]:
		hit.pc = invalid
		_check(_decode(hit).is_empty(), "invalid stomp counter rejected")
	hit.erase("pc")
	_check(_decode(hit).is_empty(), "missing stomp counter rejected")
	var row := [0, 19, 5, 255, 255, 255, 255, 63, 1]
	var roster := {"t": "room", "code": "BCDF", "place": "0123456789abcdef", "host": 0,
		"pc": 255, "p": [row, [1, 19, 5, 255, 255, 255, 255, 63, 1],
		[2, 19, 5, 255, 255, 255, 255, 63, 1], [3, 19, 5, 255, 255, 255, 255, 63, 1]],
		"you": 0, "key": "0".repeat(16)}
	var full := _decode(roster)
	_check(not full.is_empty() and full.get("pc") == 255 and full.get("you") == 0, "full private roster fits")
	roster.erase("key")
	_check(_decode(roster).is_empty(), "partial credentials rejected")
	roster.erase("you")
	_check(not _decode(roster).has("you"), "broadcast has no local slot")
	roster.p = [row, row]
	_check(_decode(roster).is_empty(), "duplicate seats rejected")
	roster.p = [row]
	row[2] = Codec.MAX_APPEARANCE
	_check(not _decode(roster).is_empty(), "last alternate colour is accepted in the roster")
	row[2] += 1
	_check(_decode(roster).is_empty(), "an unknown appearance is rejected")
	var compatible := Codec.decode_control(Codec.encode_control(roster), true)
	_check(not compatible.is_empty() and compatible.p[0][2] == 0, "live roster uses a known animal for future appearances")
	row[2] = 5
	for wrong: Variant in ["19", true, -1, 20, 0.5, null]:
		row[1] = wrong
		_check(_decode(roster).is_empty(), "invalid adjective rejected")
	_check(Codec.normalize_code("bcd2") == "BCD2" and Codec.normalize_code("ABCD").is_empty(),
		"ASCII code normalization")
	var err := {"t": "error", "code": "room_full", "re": "join", "n": 7}
	_check(_decode(err) == err, "error request correlation")
	_check(_decode({"t": "error", "code": "room_expired"}).get("n") == -1, "unsolicited expiry")
	_check(_decode({"t": "error", "code": "custom", "re": "join"}).is_empty(), "unknown error rejected")
	_check(_decode({"t": "error", "code": "bad_message", "re": "hello", "n": 2147483648}).is_empty(),
		"request number rejected")
	for bad: String in ["[]", "null", "{", "{\"t\":\"place\",\"pc\":1e999}", "x".repeat(257)]:
		_check(Codec.decode_control(bad.to_utf8_buffer()).is_empty(), "invalid control rejected")
	_check(Codec.decode_control(PackedByteArray([123, 255, 125])).is_empty(), "invalid UTF-8 rejected")
	_check(_decode({"t": "emote", "s": 0, "id": 0, "text": ""}).is_empty(), "extra fields rejected")


func _test_names() -> void:
	var seen: Dictionary[String, bool] = {}
	for adj: int in Names.ADJECTIVES.size():
		for animal: int in Names.ANIMALS.size():
			seen[Names.display(adj, animal)] = true
	_check(seen.size() == Names.ADJECTIVES.size() * Names.ANIMALS.size() and not seen.has("") and Names.display(20, 0).is_empty(), "fixed names")
	for i: int in 20:
		var pick := Names.roll()
		_check(not Names.display(pick.x, pick.y).is_empty(), "reroll stays in range")
