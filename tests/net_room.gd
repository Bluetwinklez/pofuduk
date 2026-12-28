extends Node

const Net := preload("res://scripts/net/net.gd")
const Codec := preload("res://scripts/net/net_codec.gd")
const Remote := preload("res://scripts/things/remote_player.gd")
const Ghost := preload("res://scripts/things/ghost.gd")
const World := preload("res://scripts/net/room_world.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const Flow := preload("res://scripts/net/room_flow.gd")
const RoomView := preload("res://scripts/ui/room_view.gd")
const Hud := preload("res://scripts/hud.gd")

const CODE := "BCDF"


class Pipe extends Net.Transport:
	var up := false
	var connecting := false
	var reason := -1
	var starts := 0
	var refused := 0
	## Half open: sends seem to work, nothing arrives in either direction.
	var deaf := false
	var texts: Array[String] = []
	var inbox: Array[Dictionary] = []
	var outbox: Array[Dictionary] = []

	func start(_url: String) -> Error:
		starts += 1
		reason = -1
		if refused > 0:
			refused -= 1
			return ERR_CONNECTION_ERROR
		up = not connecting
		return OK

	func status() -> int:
		if up:
			return WebSocketPeer.STATE_OPEN
		return WebSocketPeer.STATE_CONNECTING if connecting else WebSocketPeer.STATE_CLOSED

	func close_code() -> int:
		return reason

	func receive() -> Dictionary:
		return {} if inbox.is_empty() else inbox.pop_front()

	func send(bytes: PackedByteArray, text: bool) -> Error:
		if not up:
			return ERR_CONNECTION_ERROR
		if text:
			texts.append(bytes.get_string_from_ascii())
		if deaf:
			return OK
		outbox.append({"bytes": bytes, "text": text})
		return OK

	func abort() -> void:
		up = false
		connecting = false
		inbox.clear()
		outbox.clear()

	func control(msg: Dictionary) -> void:
		inbox.append({"bytes": Codec.encode_control(msg), "text": true})

	func binary(bytes: PackedByteArray) -> void:
		inbox.append({"bytes": bytes, "text": false})


class StandIn:
	var pipes: Array[Pipe] = [Pipe.new(), Pipe.new()]
	var seated: Array[bool] = [false, false]
	var online: Array[bool] = [false, false]
	var heard: Array[int] = [0, 0]
	var lost: Array[int] = [0, 0]
	var profiles: Array[Array] = [[], []]
	var host := -1
	var place := "hub"
	var pc := 0
	var quiet_until := 0
	var now := 0
	var keepalives := 0
	var reclaimed := 0
	var reject_keys: Array[bool] = [false, false]
	var room_full := false
	var new_joins := 0

	func pump(ms: int) -> void:
		now = ms
		for slot: int in pipes.size():
			var pipe: Pipe = pipes[slot]
			if online[slot] and not pipe.up:
				online[slot] = false
				lost[slot] = now
				_announce()
			while not pipe.outbox.is_empty():
				var frame: Dictionary = pipe.outbox.pop_front()
				heard[slot] = now
				if frame.text:
					var msg: Dictionary = JSON.parse_string(frame.bytes.get_string_from_ascii())
					_control(slot, msg)
				elif online[slot]:
					_binary(slot, frame.bytes)
		if host < 0:
			return
		var disconnected := not online[host] and now - lost[host] >= 3000
		var silent := online[host] and now >= quiet_until and now - heard[host] >= 3000
		if disconnected or silent:
			var other := 1 - host
			if online[other] and (disconnected or now - heard[other] < 3000):
				host = other
				_announce()
				_broadcast({"t": "host", "host": host})

	func _control(slot: int, msg: Dictionary) -> void:
		match msg.t:
			"hello":
				if online[slot]:
					keepalives += 1
				pipes[slot].control({"t": "hello", "ok": true, "proto": msg.proto, "build": msg.build})
			"create", "join":
				if msg.t == "create":
					host = slot
					place = msg.place
				elif msg.has("key"):
					if reject_keys[slot] or msg.key != _key(slot):
						pipes[slot].control({"t": "error", "code": "bad_key", "re": "join", "n": msg.n})
						return
					reclaimed += 1
				else:
					if room_full:
						pipes[slot].control({"t": "error", "code": "room_full", "re": "join", "n": msg.n})
						return
					new_joins += 1
				var wear: Array = msg.wear
				profiles[slot] = [slot, msg.adj, msg.animal, wear[0], wear[1], wear[2], wear[3], msg.trail]
				online[slot] = true
				seated[slot] = true
				quiet_until = maxi(quiet_until, now + 3000)
				var reply := _snapshot()
				reply["you"] = slot
				reply["key"] = _key(slot)
				pipes[slot].control(reply)
				_announce(slot)
			"appearance":
				profiles[slot][2] = msg.animal
				_announce()
			"place":
				if slot == host:
					place = msg.place
					pc = (pc + 1) & 255
					quiet_until = now + 15000
					_broadcast({"t": "place", "place": place, "pc": pc, "from": host})
			"emote":
				_broadcast({"t": "emote", "s": slot, "id": msg.id}, slot)
			"stomp":
				if msg.place == place and msg.pc == pc:
					var event := {"t": "stomp", "s": slot, "id": msg.id, "place": place, "pc": pc}
					if slot == host:
						event["winner"] = msg.winner
						_broadcast(event, slot)
					else:
						pipes[host].control(event)
			"leave":
				seated[slot] = false
				online[slot] = false
				if host == slot:
					host = 1 - slot if online[1 - slot] else -1
				pipes[slot].control({"t": "leave", "ok": true})
				_announce()

	func _binary(slot: int, bytes: PackedByteArray) -> void:
		var peer := 1 - slot
		if not online[peer]:
			return
		if bytes[0] == Codec.PLAYER and bytes[2] == pc:
			var stamped := bytes.duplicate()
			stamped[1] = slot
			pipes[peer].binary(stamped)
		elif bytes[0] == Codec.BEETLES and bytes[1] == pc and slot == host:
			pipes[peer].binary(bytes)

	func _key(slot: int) -> String:
		return str(slot).repeat(16)

	func _snapshot() -> Dictionary:
		var players: Array[Array] = []
		for slot: int in seated.size():
			if seated[slot]:
				var row: Array = profiles[slot].duplicate()
				row.append(int(online[slot]))
				players.append(row)
		return {"t": "room", "code": CODE, "pc": pc, "place": place,
			"host": host if host >= 0 else null, "p": players}

	func _announce(exclude: int = -1) -> void:
		_broadcast(_snapshot(), exclude)

	func _broadcast(msg: Dictionary, exclude: int = -1) -> void:
		for slot: int in pipes.size():
			if slot != exclude and online[slot]:
				pipes[slot].control(msg)


var _relay := StandIn.new()
var _a := Net.new()
var _b := Net.new()
var _ms := 0
var _failed := 0
var _events: Array[Vector3i] = []
var _layout_safe := Rect2()
var _layout_screen := Vector2()


func _ready() -> void:
	_connect_clients()
	_test_playback()
	_test_room_events()
	_test_authority()
	_test_reconnect()
	_test_bunched_and_half_open()
	_test_leave_while_entering()
	_test_unknown_place()
	_test_expiry_and_timeout()
	_test_cold_start()
	_test_bad_key_rejoin()
	_test_lobby_and_leaving_disconnect()
	_test_stomp_while_reconnecting()
	_test_wait_hint()
	_test_remote()
	await _test_room_layout()
	_a.free()
	_b.free()
	print("RESULT net_room ", "PASS" if _failed == 0 else "FAIL")
	get_tree().quit(int(_failed != 0))


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed += 1
		print("FAIL net_room: ", label)


func _step(ms: int = 0, poll_a: bool = true) -> void:
	_ms += ms
	for round_index: int in 4:
		if poll_a:
			_a.tick(_ms)
		_b.tick(_ms)
		_relay.pump(_ms)


func _connect_clients() -> void:
	_a.configure("", Net.BUILD, _relay.pipes[0])
	_check(_a.state == Net.State.OFF and not _a.create_room("hub"), "empty address stays off")
	_step(5000)
	_check(_relay.pipes[0].starts == 0 and _relay.pipes[0].texts.is_empty(), "off means no connection attempt")
	_a.configure("ws://loopback", Net.BUILD, _relay.pipes[0])
	_b.configure("ws://loopback", Net.BUILD, _relay.pipes[1])
	_a.set_profile(19, 5, PackedInt32Array([38, 9, 10, 13]), 6)
	_check(_a.create_room("hub"), "create queued")
	_step()
	_check(_a.is_host() and _a.room.you == 0 and _a.room.code == CODE, "create accepted")
	_check(_b.join_room("bcdf"), "join queued")
	_step()
	var roster := _b.room.roster()
	_check(_b.room.you == 1 and _b.room.host == 0 and _a.room.remote_online(1) and
		roster.get(0) == PackedInt32Array([0, 19, 5, 38, 9, 10, 13, 6, 1]), "both clients see the roster")
	_a.update_appearance(13)
	_step()
	_check(_b.room.roster()[0][2] == 13 and _b.room.pc == 0, "coat change reaches the guest without travel")
	_a.update_appearance(5)
	_step()
	_b.emote_received.connect(func(slot: int, id: int) -> void: _events.append(Vector3i(slot, id, -1)))
	_a.stomp_received.connect(func(slot: int, id: int, pc: int) -> void: _events.append(Vector3i(slot, id, pc)))


func _test_playback() -> void:
	_a.submit_player(0, Vector3.ZERO, 3.0, Ghost.Pose.GROUND)
	_step()
	_ms += 100
	_a.submit_player(0, Vector3.RIGHT, -3.0, Ghost.Pose.GROUND)
	_step()
	_step(100, false)
	var half := _b.room.sample_player(0)
	_check(is_equal_approx((half.get("place", Vector3.ZERO) as Vector3).x, 0.5) and
		absf(absf(half.get("yaw", 0.0)) - PI) < 0.01, "150 ms buffer and shortest yaw")
	# Stop feeding the host transport while the guest lets playback run.
	_step(550, false)
	var held := _b.room.sample_player(0)
	_check(is_equal_approx((held.get("place", Vector3.ZERO) as Vector3).x, 3.5) and
		held.get("opacity", 1.0) < 1.0 and held.get("opacity", 0.0) > 0.0, "250 ms cap and fade")
	_step(400, false)
	_check(_b.room.sample_player(0).get("opacity", 1.0) == 0.0, "silent avatar fades out")
	_a.submit_player(0, Vector3(50, 0, 0), 0.0, Ghost.Pose.AIR, true)
	_step()
	_check(_b.room.sample_player(0).get("place") == Vector3(50, 0, 0), "cut snaps immediately")
	var pipe: Pipe = _relay.pipes[1]
	pipe.binary(Codec.encode_player(0, 0, 0, true, Vector3.ZERO, 0.0, 1))
	pipe.binary(Codec.encode_player(1, 0, 0, true, Vector3.ZERO, 0.0, 10))
	pipe.binary(Codec.encode_player(0, 255, 0, true, Vector3.ZERO, 0.0, 11))
	pipe.binary(PackedByteArray([1, 255, 0]))
	pipe.control({"t": "host", "host": 1})
	pipe.control({"t": "place", "place": "forest", "pc": 1, "from": 1})
	pipe.control({"t": "room", "code": CODE, "place": "hub", "pc": 0, "host": 0,
		"p": [[0, 999, 0, 0, 0, 0, 0, 0, 1]]})
	_step()
	_check(_b.room.sample_player(0).get("place") == Vector3(50, 0, 0) and _b.room.host == 0 and
		_b.room.pc == 0, "invalid and stale packets have no effect")


func _test_room_events() -> void:
	_check(not _b.change_place("forest") and not _a.send_emote(8), "host restriction and event range")
	_a.send_emote(3)
	_b.send_stomp(7, 0)
	var records: Array[Dictionary] = [{"id": 7, "state": 1, "xz": Vector2(1, 2)}]
	_check(not _b.submit_beetles(0, records) and _a.submit_beetles(0, records), "host-only batches")
	_step(250)
	_check(_events.has(Vector3i(0, 3, -1)) and _events.has(Vector3i(1, 7, 0)), "emote and stomp forwarded")
	_check(_b.room.beetles().get(7) == records[0], "guest retains a beetle for takeover")
	_events.clear()
	_a.change_place("hub")
	_step()
	_check(_a.room.pc == 1 and _b.room.pc == 1 and _b.room.sample_player(0).is_empty() and
		_b.room.beetles().is_empty() and not _a.submit_player(0, Vector3.ZERO, 0.0, 0) and
		not _b.send_stomp(7, 0), "same-place reload invalidates old data")
	_relay.pipes[0].control({"t": "stomp", "s": 1, "id": 7, "pc": 0, "place": "hub"})
	_relay.pipes[1].control({"t": "stomp", "s": 0, "id": 7, "pc": 0, "place": "hub", "winner": 1})
	_relay.pipes[1].control({"t": "stomp", "s": 0, "id": 7, "pc": 1, "place": "hub"})
	_b.stomp_received.connect(func(slot: int, id: int, pc: int) -> void: _events.append(Vector3i(slot, id, pc)))
	_step()
	_check(_events.is_empty(), "old counter and unconfirmed guest events ignored")
	_step(750)
	_check(_relay.keepalives >= 2, "room sends while loading and standing")
	# Exercise wrapping counter and sequence without waiting for 65536 player updates.
	_a.room.pc = 255
	_b.room.pc = 255
	_relay.pc = 255
	_a.change_place("meadow")
	_step()
	var pipe: Pipe = _relay.pipes[1]
	pipe.binary(Codec.encode_player(0, 0, 0, true, Vector3.ZERO, 0.0, 65535))
	pipe.binary(Codec.encode_player(0, 0, 0, true, Vector3.ONE, 0.0, 0))
	_step()
	_check(_a.room.pc == 0 and _b.room.pc == 0 and _b.room.sample_player(0).get("place") == Vector3.ONE,
		"wrapping pc and sequence")
	_a.submit_beetles(0, records)
	_step(250)
	# A place change suspends silence elections but not loss-of-connection grace.
	_step(3100, false)
	_check(_b.room.host == 0, "host loading allowance")


func _test_authority() -> void:
	var world := World.new()
	world.client = _a
	world.flow = Flow.new()
	world.flow.loaded_pc = _a.room.pc
	world.flow.scene_place = _a.room.place
	var enemy := Enemy.new()
	add_child(enemy)
	world.beetles[9] = enemy
	_a.stomp_received.connect(world._stomp)
	var pc := _a.room.pc
	for point: Vector3 in [Vector3(50, 0, 0), Vector3.ZERO]:
		var pose := Ghost.Pose.STRIKE if point.x > 0 else Ghost.Pose.GROUND
		_b.submit_player(pc, point, 0, pose)
		_b.send_stomp(9, pc)
		_step()
		_check(not enemy.defeated, "host rejects distant attacks and idle contacts")
	_b.submit_player(pc, Vector3.UP * 1.6, 0, Ghost.Pose.AIR)
	_step(100)
	_b.submit_player(pc, Vector3.UP * 0.8, 0, Ghost.Pose.AIR)
	_step(100)
	var contact := _a.room.contact_sample(1)
	var rising := contact.duplicate()
	rising["rise"] = 4.0
	_check(not World.can_hit(rising, enemy), "an upward jump is not a stomp")
	enemy.spiky = true
	_check(not World.can_hit(contact, enemy), "spikes block a falling stomp")
	enemy.spiky = false
	_check(World.can_hit(contact, enemy), "fresh descending sample reaches the beetle")
	_a.room.advance(_ms + 251)
	_check(_a.room.contact_sample(1).is_empty(), "old pose expires")
	_step(251)
	_events.clear()
	_b.submit_player(pc, Vector3.RIGHT * 1.6, 0, Ghost.Pose.ROLL)
	_b.send_stomp(9, pc)
	_step()
	_check(enemy.defeated and _events.has(Vector3i(1, 9, pc)), "host confirms a nearby roll for the guest")
	world.flow.free()
	world.free()
	enemy.free()


func _test_reconnect() -> void:
	var pipe: Pipe = _relay.pipes[0]
	pipe.abort()
	_step()
	_check(_a.state == Net.State.RETRY_WAIT and _b.room.host == 0 and not _b.room.remote_online(0), "held host grace")
	_step(1000)
	_check(_a.is_host() and _relay.reclaimed == 1, "quick return keeps host")
	_step(3000)
	_step(12000, false)
	_check(_b.is_host() and _a.state == Net.State.IN_ROOM, "silent open host replaced after allowance")
	_step()
	_check(not _a.is_host() and _b.room.beetles().has(7), "takeover preserves beetle records")
	pipe.abort()
	pipe.refused = 3
	_step()
	var starts := pipe.starts
	for delay: int in [1000, 2000, 4000, 8000]:
		_step(delay - 1)
		_check(pipe.starts == starts, "retry waits for its deadline")
		_step(1)
		starts += 1
		_check(pipe.starts == starts, "retry at the expected deadline")
	_check(_relay.reclaimed == 2 and _a.room.you == 0 and _b.is_host(), "return does not reclaim host role")
	_a.leave_room()
	_step()
	_check(_a.state == Net.State.LOBBY and not _b.room.roster().has(0), "explicit leave frees the seat")


func _test_bunched_and_half_open() -> void:
	var client := Net.new()
	var relay := StandIn.new()
	var other := Net.new()
	client.configure("ws://loopback", Net.BUILD, relay.pipes[0])
	other.configure("ws://loopback", Net.BUILD, relay.pipes[1])
	var ms := 0
	var run := func(until: int) -> void:
		for round_index: int in 4:
			client.tick(until)
			other.tick(until)
			relay.pump(until)
	client.create_room("hub")
	run.call(ms)
	other.join_room(CODE)
	run.call(ms)
	var pipe: Pipe = relay.pipes[1]
	# Two states 100 ms apart that a stalled network delivers together.
	pipe.binary(Codec.encode_player(0, 0, 0, false, Vector3.ZERO, 0.0, 1))
	pipe.binary(Codec.encode_player(0, 0, 0, false, Vector3(0.7, 0, 0), 0.0, 2))
	run.call(ms + 1)
	other.tick(ms + 401)
	var view := other.room.sample_player(0)
	var x: float = (view.get("place", Vector3.ZERO) as Vector3).x
	_check(x > 0.7 and x < 2.5 and view.get("speed", 0.0) <= 7.1, "bunched states do not fling the avatar")
	# The player sends ten states a second into a link that is silently gone.
	ms = 500
	run.call(ms)
	relay.pipes[0].deaf = true
	relay.pipes[0].inbox.clear()
	var lost_at := -1
	while ms < 15000 and lost_at < 0:
		ms += 100
		client.submit_player(0, Vector3.ZERO, 0.0, 0)
		client.tick(ms)
		if client.state == Net.State.RETRY_WAIT:
			lost_at = ms
	_check(lost_at >= 8000 and lost_at <= 11000, "a half open link is given up")
	relay.pipes[0].deaf = false
	run.call(ms)
	run.call(ms + 1000)
	_check(client.state == Net.State.IN_ROOM and relay.reclaimed == 1, "and the seat is taken back")
	# A long frame must not look like silence.
	run.call(ms + 60000)
	run.call(ms + 60100)
	_check(client.state == Net.State.IN_ROOM, "a stalled frame keeps the link")
	client.free()
	other.free()


func _test_leave_while_entering() -> void:
	# Still connecting: nothing was asked, so there is nothing to give up.
	var early := Net.new()
	var silent := Pipe.new()
	early.configure("ws://loopback", Net.BUILD, silent)
	early.join_room(CODE)
	early.leave_room()
	_check(early.state == Net.State.IDLE and not silent.up and silent.texts.is_empty(), "leave cancels a connect")
	early.free()
	for seated: bool in [true, false]:
		var client := Net.new()
		var pipe := Pipe.new()
		var errors: Array[String] = []
		client.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors.append(code))
		client.configure("ws://loopback", Net.BUILD, pipe)
		client.join_room(CODE)
		client.tick(0)
		pipe.control({"t": "hello", "ok": true, "proto": Net.PROTOCOL, "build": Net.BUILD})
		client.tick(0)
		_check(client.state == Net.State.ENTERING, "leave setup")
		var join_n := int(JSON.parse_string(pipe.texts[-1]).n)
		client.leave_room()
		var leave: Dictionary = JSON.parse_string(pipe.texts[-1])
		_check(client.state == Net.State.LEAVING and leave.t == "leave", "a cancelled entry asks to leave")
		if seated:
			pipe.control({"t": "room", "code": CODE, "place": "hub", "pc": 0, "host": 0,
				"p": [[0, 0, 0, 0, 0, 0, 0, 0, 1]], "you": 0, "key": "0".repeat(16)})
			pipe.control({"t": "leave", "ok": true})
		else:
			pipe.control({"t": "error", "code": "room_full", "re": "join", "n": join_n})
			pipe.control({"t": "error", "code": "not_in_room", "re": "leave", "n": int(leave.n)})
		client.tick(0)
		_check(client.state == (Net.State.LOBBY if seated else Net.State.IDLE) and client.room.you == -1 and
			errors.is_empty(), "a cancelled entry ends quietly")
		client.free()


func _test_unknown_place() -> void:
	_check(Flow.message_for("unsupported_place", true) == "Bu yer bu oyunda yok.", "unsupported place message")
	for joining: bool in [true, false]:
		var client := Net.new()
		var pipe := Pipe.new()
		var errors: Array[String] = []
		var places: Array[String] = []
		client.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors.append(code))
		client.place_changed.connect(func(place: String, _pc: int, _from: int) -> void: places.append(place))
		client.configure("ws://loopback", Net.BUILD, pipe)
		_check(not client.create_room("unknown"), "unknown local place rejected")
		client.join_room(CODE)
		client.tick(0)
		pipe.control({"t": "hello", "ok": true, "proto": Net.PROTOCOL, "build": Net.BUILD})
		client.tick(0)
		pipe.control({"t": "room", "code": CODE, "place": "unknown" if joining else "hub", "pc": 0,
			"host": 0, "p": [[0, 0, 0, 0, 0, 0, 0, 0, 1]], "you": 0, "key": "0".repeat(16)})
		client.tick(0)
		if not joining:
			_check(not client.change_place("unknown"), "unknown outgoing travel rejected")
			pipe.control({"t": "place", "place": "unknown", "pc": 1, "from": 0})
			client.tick(0)
		_check(client.state == Net.State.LEAVING and errors == ["unsupported_place"] and
			not places.has("unknown") and client.room.pc == (-1 if joining else 0) and
			client.room.place == ("" if joining else "hub"), "unsupported place leaves before changing the room")
		pipe.control({"t": "leave", "ok": true})
		client.tick(0)
		_check(client.state == Net.State.LOBBY and client.room.code.is_empty(), "unsupported seat released")
		client.free()


func _test_expiry_and_timeout() -> void:
	var pipe: Pipe = _relay.pipes[1]
	pipe.control({"t": "error", "code": "room_expired"})
	_step()
	_check(_b.state == Net.State.LOBBY and _b.room.you == -1, "expiry clears the room")
	var a_pipe: Pipe = _relay.pipes[0]
	_a.join_room(CODE)
	_step()
	a_pipe.reason = 4001
	a_pipe.abort()
	_step()
	_check(_a.state == Net.State.IDLE and _a.room.you == -1, "seat takeover stops reconnect")
	_b.join_room(CODE)
	_step()
	pipe.refused = 99
	pipe.abort()
	_step()
	_step(30000)
	_check(_b.state == Net.State.IDLE and _b.room.you == -1, "retry window expires")


func _test_remote() -> void:
	var view := Remote.new()
	add_child(view)
	for animal: int in range(Codec.MAX_APPEARANCE + 1):
		var built := view.set_appearance(animal)
		_check(built and view.mesh.get_surface_count() == 1 and
			view.mesh.get_faces().size() <= Remote.MAX_TRIANGLES * 3, "animal fits a single surface")
		for pose: int in range(Ghost.Pose.GROUND, Ghost.Pose.HURT + 1):
			view.present({"place": Vector3.ZERO, "yaw": 1.0, "pose": pose, "speed": 7.0,
				"rise": 1.0, "opacity": 1.0, "snap_ms": pose}, 0.016, false)
			_check(view.visible and view.global_transform.is_finite(), "visible finite pose")
	for species: int in range(6):
		view.set_appearance(species)
		var natural: ArrayMesh = view.mesh
		view.set_appearance(species + 8)
		var coated: ArrayMesh = view.mesh
		_check(natural != coated and natural.surface_get_arrays(0)[Mesh.ARRAY_COLOR] != \
			coated.surface_get_arrays(0)[Mesh.ARRAY_COLOR], "alternate coat has distinct cached colours")
	view.set_appearance(0)
	var chick: ArrayMesh = view.mesh
	_check(view.set_appearance(99) and view.mesh == chick, "unknown appearance uses the chick")
	for species: int in [6, 7]:
		view.set_appearance(species, {"head": "cap", "back": "cape"})
		_check(view.triangle_cost() in range(1, Remote.MAX_TRIANGLES + 1) and view.mesh.get_surface_count() == 1,
			"dressed guest fits in one draw")
	var outfit := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.UP, Vector3.ONE, Vector3(0, 2, 0)])
	outfit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	view.set_appearance(5)
	var base_faces := view.mesh.get_faces().size()
	_check(view.set_appearance(5, outfit) and view.mesh.get_surface_count() == 1 and
		view.mesh.get_faces().size() == base_faces + 3, "outfit merges into the same surface")
	view.present({}, 0.0, false, false)
	_check(not view.visible and view.get_child_count() == 0 and
		view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "purely visual and budget gated")
	view.free()


class StubHud extends CanvasLayer:
	var root: Control

	func _ready() -> void:
		root = Control.new()
		add_child(root)

	func _build_dialog(_margin := 26.0) -> Array:
		var screen := Control.new()
		root.add_child(screen)
		var panel := PanelContainer.new()
		screen.add_child(panel)
		var col := VBoxContainer.new()
		panel.add_child(col)
		return [screen, panel, col]

	func _column(parent: Node, separation: int) -> VBoxContainer:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", separation)
		parent.add_child(col)
		return col

	func _row(parent: Node, separation: int) -> HBoxContainer:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", separation)
		parent.add_child(row)
		return row

	func _grid(parent: Node, across: int, down: int) -> GridContainer:
		var grid := GridContainer.new()
		grid.add_theme_constant_override("h_separation", across)
		grid.add_theme_constant_override("v_separation", down)
		parent.add_child(grid)
		return grid

	func _card(parent: Node, min_size: Vector2) -> PanelContainer:
		var card := PanelContainer.new()
		card.custom_minimum_size = min_size
		parent.add_child(card)
		return card

	func _label(parent: Node, text: String, _font_size: int, _color := Color.WHITE, _display := false) -> Label:
		var label := Label.new()
		label.text = text
		parent.add_child(label)
		return label

	func _heading(parent: Node, text: String, font_size: int) -> Label:
		return _label(parent, text, font_size)

	func _button(parent: Node, text: String, min_size: Vector2, action: Callable) -> Button:
		var button := Button.new()
		button.text = text
		button.custom_minimum_size = min_size
		button.pressed.connect(action)
		parent.add_child(button)
		return button

	func close_overlay() -> void:
		pass

	func _focus_later(_button: Variant) -> void:
		pass


func _test_cold_start() -> void:
	# 1. Slow socket open up to 73 s, then hello gets its own full HANDSHAKE_MS past 75 s.
	var slow := Net.new()
	var relay := StandIn.new()
	var pipe: Pipe = relay.pipes[0]
	var errors: Array[String] = []
	slow.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors.append(code))
	pipe.connecting = true
	slow.configure("ws://loopback", Net.BUILD, pipe)
	_check(slow.create_room("hub") and slow.state == Net.State.CONNECTING, "slow connect starts")
	slow.tick(73000)
	_check(slow.state == Net.State.CONNECTING and pipe.starts == 1 and errors.is_empty(),
		"holds open during cold start")
	pipe.connecting = false
	pipe.up = true
	slow.tick(73000)
	_check(slow.state == Net.State.HANDSHAKE, "sends hello once socket opens")
	slow.tick(76999)
	_check(slow.state == Net.State.HANDSHAKE and errors.is_empty(),
		"hello gets its full HANDSHAKE_MS even past 75 s")
	for round_index: int in 4:
		relay.pump(76999)
		slow.tick(76999)
	_check(slow.state == Net.State.IN_ROOM and slow.is_host(), "late cold start enters room")
	slow.free()

	# 2. If hello never answers after opening late, it times out after HANDSHAKE_MS without retrying.
	var silent_hello := Net.new()
	var pipe_h := Pipe.new()
	var errors_h: Array[String] = []
	silent_hello.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors_h.append(code))
	pipe_h.connecting = true
	silent_hello.configure("ws://loopback", Net.BUILD, pipe_h)
	silent_hello.create_room("hub")
	silent_hello.tick(73000)
	pipe_h.connecting = false
	pipe_h.up = true
	silent_hello.tick(73000)
	_check(silent_hello.state == Net.State.HANDSHAKE, "hello timeout setup")
	silent_hello.tick(76999)
	_check(silent_hello.state == Net.State.HANDSHAKE, "hello still waiting before HANDSHAKE_MS")
	silent_hello.tick(77000)
	_check(silent_hello.state == Net.State.IDLE and errors_h == ["connection_lost"] and pipe_h.starts == 1,
		"hello timeout ends without retry")
	silent_hello.tick(87000)
	_check(pipe_h.starts == 1, "no retry after hello timeout")
	silent_hello.free()

	# 3. Immediate refusals (502/503) retry every 3 s up to 75 s, and succeed when server wakes.
	var wake := Net.new()
	var relay_w := StandIn.new()
	var pipe_w: Pipe = relay_w.pipes[0]
	var errors_w: Array[String] = []
	wake.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors_w.append(code))
	pipe_w.refused = 3
	wake.configure("ws://loopback", Net.BUILD, pipe_w)
	wake.create_room("hub")
	_check(wake.state == Net.State.RETRY_WAIT and pipe_w.starts == 1, "first refusal enters retry wait")
	var t := 0
	for step_i: int in 3:
		t += 2999
		wake.tick(t)
		_check(pipe_w.starts == step_i + 1, "waits 3 s before retrying first connect")
		t += 1
		wake.tick(t)
		_check(pipe_w.starts == step_i + 2, "retries every 3 s")
	for round_index: int in 4:
		relay_w.pump(t)
		wake.tick(t)
	_check(wake.state == Net.State.IN_ROOM and errors_w.is_empty(), "waking host succeeds on 4th try")
	wake.free()

	# 4. Immediate refusals stop after 75 s.
	var giveup := Net.new()
	var pipe_g := Pipe.new()
	var errors_g: Array[String] = []
	giveup.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors_g.append(code))
	pipe_g.refused = 99
	giveup.configure("ws://loopback", Net.BUILD, pipe_g)
	giveup.create_room("hub")
	for step_i: int in 24:
		giveup.tick((step_i + 1) * 3000)
	_check(giveup.state == Net.State.RETRY_WAIT and pipe_g.starts == 25 and errors_g.is_empty(),
		"retries through 72 s")
	giveup.tick(74999)
	_check(giveup.state == Net.State.RETRY_WAIT and errors_g.is_empty(), "still waiting before 75 s")
	giveup.tick(75000)
	_check(giveup.state == Net.State.IDLE and errors_g == ["connection_lost"] and pipe_g.starts == 25,
		"first connection gives up at 75 s")
	giveup.tick(90000)
	_check(pipe_g.starts == 25, "nothing connects after 75 s timeout")
	giveup.free()

	# 5. Socket closing mid-connect (502/503 after start) retries using settable times.
	var short_c := Net.new()
	var pipe_s := Pipe.new()
	short_c.connect_ms = 5000
	short_c.connect_retry_ms = 1000
	short_c.handshake_ms = 800
	short_c.configure("ws://loopback", Net.BUILD, pipe_s)
	pipe_s.connecting = true
	short_c.create_room("hub")
	pipe_s.connecting = false
	short_c.tick(200)
	_check(short_c.state == Net.State.RETRY_WAIT and pipe_s.starts == 1, "502 close enters retry wait")
	short_c.tick(1199)
	_check(pipe_s.starts == 1, "respects settable retry interval")
	short_c.tick(1200)
	short_c.tick(1200)
	_check(short_c.state == Net.State.HANDSHAKE and pipe_s.starts == 2, "retries and opens with settable times")
	short_c.free()

	# 6. Cancel at any moment (during CONNECTING or RETRY_WAIT) and nothing connects afterwards.
	for in_retry: bool in [false, true]:
		var cancelled := Net.new()
		var pipe_c := Pipe.new()
		var errors_c: Array[String] = []
		cancelled.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors_c.append(code))
		if in_retry:
			pipe_c.refused = 10
		else:
			pipe_c.connecting = true
		cancelled.configure("ws://loopback", Net.BUILD, pipe_c)
		cancelled.create_room("hub")
		cancelled.tick(1000)
		var starts_before := pipe_c.starts
		cancelled.leave_room()
		_check(cancelled.state == Net.State.IDLE and not pipe_c.up and errors_c.is_empty(),
			"cancel stops immediately")
		cancelled.tick(80000)
		_check(cancelled.state == Net.State.IDLE and pipe_c.starts == starts_before and
			pipe_c.texts.is_empty() and errors_c.is_empty(), "nothing connects after cancel")
		cancelled.free()

	# 7. Refused hello and wrong version do not retry.
	var refused_hello := Net.new()
	var pipe_rh := Pipe.new()
	var errors_rh: Array[String] = []
	refused_hello.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors_rh.append(code))
	refused_hello.configure("ws://loopback", Net.BUILD, pipe_rh)
	refused_hello.join_room(CODE)
	refused_hello.tick(0)
	var hello_msg: Dictionary = JSON.parse_string(pipe_rh.texts[-1])
	pipe_rh.control({"t": "error", "code": "bad_message", "re": "hello", "n": int(hello_msg.n)})
	pipe_rh.up = false  # the relay closes, its last message can still be read
	refused_hello.tick(0)
	refused_hello.tick(80000)
	_check(refused_hello.state == Net.State.IDLE and errors_rh == ["bad_message"] and pipe_rh.starts == 1,
		"refused hello does not retry")
	refused_hello.free()

	var wrong_ver := Net.new()
	var pipe_wv := Pipe.new()
	var errors_wv: Array[String] = []
	wrong_ver.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors_wv.append(code))
	wrong_ver.configure("ws://loopback", Net.BUILD, pipe_wv)
	wrong_ver.join_room(CODE)
	wrong_ver.tick(0)
	pipe_wv.control({"t": "hello", "ok": true, "proto": Net.PROTOCOL, "build": Net.BUILD})
	wrong_ver.tick(0)
	var join_msg: Dictionary = JSON.parse_string(pipe_wv.texts[-1])
	pipe_wv.control({"t": "error", "code": "version_mismatch", "re": "join", "n": int(join_msg.n)})
	wrong_ver.tick(0)
	wrong_ver.tick(80000)
	_check(wrong_ver.state == Net.State.LOBBY and errors_wv == ["version_mismatch"] and pipe_wv.starts == 1,
		"wrong version does not retry")
	wrong_ver.free()


func _test_bad_key_rejoin() -> void:
	# 1. Expired seat (bad_key) drops seat key and succeeds with one keyless join, even in a new slot/place.
	var relay := StandIn.new()
	var host := Net.new()
	var guest := Net.new()
	var errors: Array[String] = []
	var places: Array[String] = []
	host.configure("ws://loopback", Net.BUILD, relay.pipes[0])
	guest.configure("ws://loopback", Net.BUILD, relay.pipes[1])
	guest.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors.append(code))
	guest.place_changed.connect(func(place: String, _pc: int, _from: int) -> void: places.append(place))
	var clock: Array[int] = [0]  # a lambda keeps its own copy of a plain number
	var run := func(ms: int) -> void:
		clock[0] += ms
		for round_index: int in 6:
			host.tick(clock[0])
			guest.tick(clock[0])
			relay.pump(clock[0])
	host.create_room("hub")
	run.call(0)
	guest.join_room(CODE)
	run.call(0)
	places.clear()
	relay.pipes[1].abort()
	run.call(0)
	_check(guest.state == Net.State.RETRY_WAIT, "guest enters retry")
	relay.reject_keys[1] = true
	var joins_before := relay.new_joins
	run.call(1000)
	_check(guest.state == Net.State.IN_ROOM and relay.new_joins == joins_before + 1 and
		errors.is_empty() and places.is_empty(),
		"bad_key falls back to one keyless join and rejoins same place cleanly")

	# 2. If place changed while away, fallback join emits place_changed and accepts a new slot/key.
	var pipe := Pipe.new()
	var solo_rejoin := Net.new()
	var r_errors: Array[String] = []
	var r_places: Array[String] = []
	solo_rejoin.configure("ws://loopback", Net.BUILD, pipe)
	solo_rejoin.error_received.connect(func(code: String, _re: String, _n: int) -> void: r_errors.append(code))
	solo_rejoin.place_changed.connect(func(place: String, _pc: int, _from: int) -> void: r_places.append(place))
	solo_rejoin.create_room("hub")
	solo_rejoin.tick(0)
	pipe.control({"t": "hello", "ok": true, "proto": Net.PROTOCOL, "build": Net.BUILD})
	solo_rejoin.tick(0)
	pipe.control({"t": "room", "code": CODE, "place": "hub", "pc": 0, "host": 0,
		"p": [[0, 0, 0, 0, 0, 0, 0, 0, 1]], "you": 0, "key": "0".repeat(16)})
	solo_rejoin.tick(0)
	r_places.clear()
	pipe.abort()
	solo_rejoin.tick(0)
	solo_rejoin.tick(1000)
	pipe.control({"t": "hello", "ok": true, "proto": Net.PROTOCOL, "build": Net.BUILD})
	solo_rejoin.tick(1000)
	var keyed_join: Dictionary = JSON.parse_string(pipe.texts[-1])
	_check(keyed_join.has("key"), "reconnect sends key first")
	pipe.control({"t": "error", "code": "bad_key", "re": "join", "n": int(keyed_join.n)})
	solo_rejoin.tick(1000)
	var keyless_join: Dictionary = JSON.parse_string(pipe.texts[-1])
	_check(keyless_join.t == "join" and keyless_join.code == CODE and not keyless_join.has("key"),
		"drops key and sends keyless join with same code")
	pipe.control({"t": "room", "code": CODE, "place": "forest", "pc": 1, "host": 0,
		"p": [[0, 0, 0, 0, 0, 0, 0, 0, 1], [2, 0, 0, 0, 0, 0, 0, 0, 1]], "you": 2, "key": "2".repeat(16)})
	solo_rejoin.tick(1000)
	_check(solo_rejoin.state == Net.State.IN_ROOM and solo_rejoin.room.you == 2 and
		r_places == ["forest"] and r_errors.is_empty(),
		"fallback join accepts new slot, new key and new place")
	solo_rejoin.free()

	# 3. If the keyless fallback join also fails, behave as today (IDLE + error, no more retries).
	relay.room_full = true
	relay.pipes[1].abort()
	run.call(0)
	run.call(1000)
	_check(guest.state == Net.State.IDLE and guest.room.you == -1 and guest.room.code.is_empty() and
		errors == ["room_full"], "failed fallback join ends room cleanly with error")
	var starts_after := relay.pipes[1].starts
	run.call(35000)
	_check(relay.pipes[1].starts == starts_after, "no further retries after failed fallback join")
	host.free()
	guest.free()


func _test_lobby_and_leaving_disconnect() -> void:
	# 1. Disconnect while in LOBBY goes solo quietly with no error.
	var lobby := Net.new()
	var pipe := Pipe.new()
	var errors: Array[String] = []
	lobby.error_received.connect(func(code: String, _re: String, _n: int) -> void: errors.append(code))
	lobby.configure("ws://loopback", Net.BUILD, pipe)
	lobby.join_room(CODE)
	lobby.tick(0)
	pipe.control({"t": "hello", "ok": true, "proto": Net.PROTOCOL, "build": Net.BUILD})
	lobby.tick(0)
	var join_msg: Dictionary = JSON.parse_string(pipe.texts[-1])
	pipe.control({"t": "error", "code": "room_not_found", "re": "join", "n": int(join_msg.n)})
	lobby.tick(0)
	_check(lobby.state == Net.State.LOBBY and errors == ["room_not_found"], "entered lobby after room_not_found")
	errors.clear()
	pipe.abort()
	lobby.tick(1000)
	_check(lobby.state == Net.State.IDLE and errors.is_empty(), "idle lobby disconnect shows no error")
	lobby.free()

	# 2. Disconnect/timeout while in LEAVING goes solo quietly with no error.
	var leaving := Net.new()
	var relay := StandIn.new()
	var l_pipe: Pipe = relay.pipes[0]
	var l_errors: Array[String] = []
	leaving.error_received.connect(func(code: String, _re: String, _n: int) -> void: l_errors.append(code))
	leaving.configure("ws://loopback", Net.BUILD, l_pipe)
	leaving.create_room("hub")
	for round_index: int in 4:
		leaving.tick(0)
		relay.pump(0)
	_check(leaving.state == Net.State.IN_ROOM, "leaving test setup")
	l_pipe.deaf = true
	leaving.leave_room()
	_check(leaving.state == Net.State.LEAVING, "leave sent on half-open link")
	leaving.tick(leaving.handshake_ms)
	_check(leaving.state == Net.State.IDLE and leaving.room.you == -1 and l_errors.is_empty(),
		"leaving timeout ends quietly with no error")
	leaving.free()


func _test_stomp_while_reconnecting() -> void:
	var relay := StandIn.new()
	var host := Net.new()
	var guest := Net.new()
	host.configure("ws://loopback", Net.BUILD, relay.pipes[0])
	guest.configure("ws://loopback", Net.BUILD, relay.pipes[1])
	host.create_room("hub")
	for round_index: int in 4:
		host.tick(0)
		guest.tick(0)
		relay.pump(0)
	guest.join_room(CODE)
	for round_index: int in 4:
		host.tick(0)
		guest.tick(0)
		relay.pump(0)
	var world := World.new()
	world.client = guest
	world.flow = Flow.new()
	world.flow.loaded_pc = guest.room.pc
	world.flow.scene_place = guest.room.place
	var container := Node3D.new()
	add_child(container)
	var enemy := Enemy.new()
	enemy.name = "Enemy9"
	container.add_child(enemy)
	world.beetles[9] = enemy
	enemy.room_stomp = world._local_stomp.bind(9)
	var prev_active := Game.room_active
	Game.room_active = true
	_check(world._local_stomp(10), "in room local stomp stays networked")
	relay.pipes[1].abort()
	guest.tick(10)
	_check(guest.state == Net.State.RETRY_WAIT and not world._local_stomp(9),
		"reconnecting guest does not hold stomp for host confirmation")
	enemy._defeat()
	_check(enemy.defeated and enemy._prediction_until == 0 and container.get_child_count() > 1,
		"reconnecting stomp defeats beetle locally and drops coin")
	Game.room_active = prev_active
	container.free()
	world.flow.free()
	world.free()
	host.free()
	guest.free()


func _test_wait_hint() -> void:
	_check(str(ProjectSettings.get_setting(Net.RELAY_SETTING, "")) == "", "no relay address in the repository")
	var saved := Game.save.duplicate(true)
	var saved_unsaved := Game._unsaved
	var prev_active := Game.room_active
	var pipe := Pipe.new()
	pipe.connecting = true
	Game.net.configure("ws://loopback", Net.BUILD, pipe)
	Game._enable_room_controls()
	var stub := StubHud.new()
	add_child(stub)
	var rv := RoomView.new()
	stub.add_child(rv)
	rv.build(stub)
	rv._create()
	_check(rv.page == RoomView.Page.WAIT and not rv.wait_hint.visible,
		"extra waiting line is hidden at first")
	var t0: int = rv._wait_started
	rv._state(Net.State.RETRY_WAIT)
	rv._state(Net.State.CONNECTING)
	_check(rv._wait_started == t0 and not rv.wait_hint.visible,
		"retry state changes do not reset wait hint timer")
	rv.update_wait_hint(t0 + rv.wait_hint_ms - 1)
	_check(not rv.wait_hint.visible, "extra waiting line stays hidden before 5 s")
	rv.update_wait_hint(t0 + rv.wait_hint_ms)
	_check(rv.wait_hint.visible, "extra waiting line appears after 5 s")
	rv._cancel()
	_check(Game.net.state == Net.State.IDLE and rv.page == RoomView.Page.START and not rv.wait_hint.visible,
		"cancel hides waiting line and returns cleanly")
	stub.free()
	if Game.room_flow != null:
		Game.room_flow.free()
		Game.room_flow = null
	Game.net.configure("")
	Game.room_active = prev_active
	Game.save = saved
	Game._unsaved = saved_unsaved


func _layout_frames(count := 6) -> void:
	for i: int in count:
		await get_tree().process_frame


func _layout_to(view_size: Vector2i, inset: Vector4) -> void:
	_layout_screen = Vector2(view_size)
	_layout_safe = Rect2(inset.x, inset.y, view_size.x - inset.x - inset.z, view_size.y - inset.y - inset.w)
	get_window().size = view_size
	Native.safe_area_changed.emit()
	await _layout_frames(6)


func _fill_layout_roster(room: RoomView, host: int) -> void:
	Game.net.room.clear()
	var rows: Dictionary[int, PackedInt32Array] = {
		0: PackedInt32Array([0, 19, 7, 0, 0, 0, 0, 0, 1]),
		1: PackedInt32Array([1, 16, 5, 0, 0, 0, 0, 0, 1]),
		2: PackedInt32Array([2, 1, 4, 0, 0, 0, 0, 0, 0]),
		3: PackedInt32Array([3, 18, 2, 0, 0, 0, 0, 0, 1]),
	}
	Game.net.room.accept_roster({"p": rows, "code": CODE, "place": "hub", "pc": 0, "host": host}, 0, true)
	Game.net.state = Net.State.IN_ROOM
	Game.room_active = true
	room._state(Game.net.state)


func _check_room_page(room: RoomView, expected: int, upright: bool, min_heights: Dictionary, context: String) -> void:
	await _layout_frames(5)
	_check(room.screen.visible and room.page == expected, "%s page %d" % [context, expected])
	var view := get_viewport().get_visible_rect().size
	var unit := view / _layout_screen
	var safe := Rect2(_layout_safe.position * unit, _layout_safe.size * unit).grow(1.0)
	_check(safe.encloses(room._panel.get_global_rect()), "%s dialog card inside safe area" % context)
	var items: Array[Control] = []
	for node: Node in room.pages[expected].find_children("*", "Control", true, false):
		if not node.is_visible_in_tree():
			continue
		if node is PanelContainer:
			var card: PanelContainer = node
			_check(safe.encloses(card.get_global_rect()), "%s card inside safe area: %s" % [context, card.name])
		elif node is Button or node is Label:
			var ctrl: Control = node
			items.append(ctrl)
	for i: int in items.size():
		var item: Control = items[i]
		var rect: Rect2 = item.get_global_rect()
		_check(safe.encloses(rect), "%s inside safe area: %s" % [context, item.name])
		if item is Button:
			var button: Button = item
			var id: int = button.get_instance_id()
			if not min_heights.has(id):
				min_heights[id] = button.size.y
			else:
				_check(button.size.y + 0.5 >= float(min_heights[id]),
					"%s button height kept: %s (%.1f < %.1f)" % [context, button.text, button.size.y, float(min_heights[id])])
			_check(button.get_combined_minimum_size().x <= button.size.x + 0.5 and
				button.get_combined_minimum_size().y <= button.size.y + 0.5,
				"%s button fits min size: %s" % [context, button.text])
			if not button.text.is_empty():
				var font: Font = button.get_theme_font("font")
				var font_size: int = button.get_theme_font_size("font_size")
				var text_w: float = font.get_string_size(button.atr(button.text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				_check(text_w <= button.size.x - 10.0,
					"%s button text not cut: %s (%.1f in %.1f)" % [context, button.atr(button.text), text_w, button.size.x])
		elif item is Label:
			var label: Label = item
			var min_sz: Vector2 = label.get_minimum_size()
			if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
				_check(label.get_visible_line_count() >= label.get_line_count(),
					"%s wrapped label shows all lines: %s" % [context, label.text])
				_check(label.size.y + 0.5 >= float(label.get_line_count() * label.get_line_height()),
					"%s wrapped label height fits: %s" % [context, label.text])
			else:
				_check(min_sz.x <= label.size.x + 0.5 and min_sz.y <= label.size.y + 0.5,
					"%s label fits min size: %s" % [context, label.text])
				if label.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and not label.clip_text:
					var l_font: Font = label.get_theme_font("font")
					var l_size: int = label.get_theme_font_size("font_size")
					var l_w: float = l_font.get_string_size(label.atr(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, l_size).x
					_check(l_w <= label.size.x + 0.5,
						"%s label text not cut: %s (%.1f in %.1f)" % [context, label.atr(label.text), l_w, label.size.x])
				elif upright and label in room.seat_labels:
					var s_font: Font = label.get_theme_font("font")
					var s_size: int = label.get_theme_font_size("font_size")
					var s_w: float = s_font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s_size).x
					_check(s_w <= label.size.x + 0.5,
						"%s upright seat label not cut: %s (%.1f in %.1f)" % [context, label.text, s_w, label.size.x])
		for j: int in range(i + 1, items.size()):
			_check(not rect.grow(-1.0).intersects(items[j].get_global_rect().grow(-1.0)),
				"%s no overlap" % context)
	var focus: Array[Button] = room._buttons()
	_check(not focus.is_empty(), "%s has focusable buttons" % context)
	if not focus.is_empty():
		_check(get_viewport().gui_get_focus_owner() in focus, "%s focus stays in current page" % context)


func _test_room_layout() -> void:
	var saved := Game.save.duplicate(true)
	var saved_unsaved := Game._unsaved
	var prev_active := Game.room_active
	var prev_open := Game.everything_open
	var prev_locale := Game.device_locale
	var prev_safe := Native.safe_area_source
	var prev_window := get_window().size
	Game.everything_open = true
	Game.save.reduce_motion = true
	Game.save.room_name = 19
	Game.net.configure("ws://")
	Game._enable_room_controls()
	var flow: Flow = Game.room_flow
	var hud := Hud.new()
	add_child(hud)
	var room: RoomView = hud.room_view
	Native.safe_area_source = func() -> Array: return [_layout_safe, _layout_screen]
	var screens: Array[Array] = [
		[Vector2i(844, 390), Vector4(47, 0, 47, 21)],
		[Vector2i(390, 844), Vector4(0, 47, 0, 34)],
		[Vector2i(360, 800), Vector4(0, 47, 0, 34)],
	]
	var min_heights: Dictionary = {}
	for entry: Array in screens:
		var view_size: Vector2i = entry[0]
		var inset: Vector4 = entry[1]
		var upright: bool = view_size.y > view_size.x
		await _layout_to(view_size, inset)
		for lang: String in ["tr", "en"]:
			Game.save.language = lang
			Game.apply_language()
			var ctx := "%s %s" % [view_size, lang]
			Game.net.state = Net.State.IDLE
			Game.net.room.clear()
			Game.room_active = false
			flow._set_status("")
			room._return_page = RoomView.Page.START
			room.code = ""
			room._update_code()
			hud.title_room_button.pressed.emit()
			await _check_room_page(room, RoomView.Page.START, upright, min_heights, ctx + " start")
			room._buttons()[1].pressed.emit()
			_check(room._pad.columns == (6 if upright else 9), ctx + " keypad columns")
			await _check_room_page(room, RoomView.Page.JOIN, upright, min_heights, ctx + " join empty")
			for i: int in 4:
				room._pad_buttons[i].pressed.emit()
			await _check_room_page(room, RoomView.Page.JOIN, upright, min_heights, ctx + " join full")
			room.code = ""
			room._update_code()
			Game.net.state = Net.State.CONNECTING
			room._state(Game.net.state)
			await _check_room_page(room, RoomView.Page.WAIT, upright, min_heights, ctx + " wait")
			room.update_wait_hint(room._wait_started + room.wait_hint_ms)
			await _check_room_page(room, RoomView.Page.WAIT, upright, min_heights, ctx + " wait hint")
			Game.net.state = Net.State.LOBBY
			flow._error("server_full", "", -1)
			await _check_room_page(room, RoomView.Page.ERROR, upright, min_heights, ctx + " error")
			flow._set_status("")
			_fill_layout_roster(room, 0)
			_check(room._seats.columns == (1 if upright else 2) and room._choices.columns == (3 if upright else 5),
				ctx + " room grid columns")
			await _check_room_page(room, RoomView.Page.ROOM, upright, min_heights, ctx + " room host")
			_fill_layout_roster(room, 1)
			await _check_room_page(room, RoomView.Page.ROOM, upright, min_heights, ctx + " room guest")
			hud.close_overlay()
	# Turning the phone while JOIN or ROOM is open lays it out again and keeps code + focus.
	Game.save.language = "tr"
	Game.apply_language()
	await _layout_to(screens[0][0], screens[0][1])
	Game.net.state = Net.State.IDLE
	Game.net.room.clear()
	Game.room_active = false
	room.code = ""
	room._update_code()
	hud.title_room_button.pressed.emit()
	await _layout_frames(5)
	room._buttons()[1].pressed.emit()
	await _layout_frames(5)
	for i: int in 3:
		room._pad_buttons[i].pressed.emit()
	var kept_key: Button = room._pad_buttons[5]
	kept_key.grab_focus()
	await _layout_frames(2)
	for step_idx: int in [1, 2, 0]:
		var target_size: Vector2i = screens[step_idx][0]
		var target_inset: Vector4 = screens[step_idx][1]
		var is_upright: bool = target_size.y > target_size.x
		await _layout_to(target_size, target_inset)
		_check(room.page == RoomView.Page.JOIN and room.code == Codec.CODE_CHARS.left(3),
			"rotation to %s keeps join page and typed code" % target_size)
		_check(room.code_boxes[0].text == Codec.CODE_CHARS[0] and room.code_boxes[3].text == "·",
			"rotation to %s keeps code boxes" % target_size)
		_check(get_viewport().gui_get_focus_owner() == kept_key,
			"rotation to %s keeps keypad focus" % target_size)
		_check(room._pad.columns == (6 if is_upright else 9),
			"rotation to %s updates keypad columns" % target_size)
		await _check_room_page(room, RoomView.Page.JOIN, is_upright, min_heights, "rotate join %s" % target_size)
	_fill_layout_roster(room, 0)
	await _layout_frames(5)
	var kept_place: Button = room.place_buttons[4]
	kept_place.grab_focus()
	await _layout_frames(2)
	for step_idx: int in [1, 0]:
		var target_size: Vector2i = screens[step_idx][0]
		var target_inset: Vector4 = screens[step_idx][1]
		var is_upright: bool = target_size.y > target_size.x
		await _layout_to(target_size, target_inset)
		_check(room.page == RoomView.Page.ROOM and get_viewport().gui_get_focus_owner() == kept_place,
			"rotation to %s keeps room page and focus" % target_size)
		_check(room._seats.columns == (1 if is_upright else 2) and room._choices.columns == (3 if is_upright else 5),
			"rotation to %s updates room grids" % target_size)
		await _check_room_page(room, RoomView.Page.ROOM, is_upright, min_heights, "rotate room %s" % target_size)
	hud.close_overlay()
	hud.free()
	if Game.room_flow != null:
		Game.room_flow.free()
		Game.room_flow = null
	Native.safe_area_source = prev_safe
	get_window().size = prev_window
	Game.net.configure("")
	Game.room_active = prev_active
	Game.everything_open = prev_open
	Game.device_locale = prev_locale
	Game.save = saved
	Game._unsaved = saved_unsaved
	Game.apply_language()
