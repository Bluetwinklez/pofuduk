extends Node

const Net := preload("res://scripts/net/net.gd")
const Codec := preload("res://scripts/net/net_codec.gd")
const Remote := preload("res://scripts/things/remote_player.gd")
const Ghost := preload("res://scripts/things/ghost.gd")
const World := preload("res://scripts/net/room_world.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const Flow := preload("res://scripts/net/room_flow.gd")

const CODE := "BCDF"


class Pipe extends Net.Transport:
	var up := false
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
		up = true
		return OK

	func status() -> int:
		return WebSocketPeer.STATE_OPEN if up else WebSocketPeer.STATE_CLOSED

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
					if msg.key != _key(slot):
						pipes[slot].control({"t": "error", "code": "bad_key", "re": "join", "n": msg.n})
						return
					reclaimed += 1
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
	_test_remote()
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
