extends Node
## One optional room client. Its only side effects are transport I/O and signals.

const Codec := preload("res://scripts/net/net_codec.gd")
const Room := preload("res://scripts/net/net_room.gd")
const Names := preload("res://scripts/net/net_names.gd")
const Ghost := preload("res://scripts/things/ghost.gd")

## Project setting with the relay's wss:// address. Empty in the repository, so rooms stay hidden;
## the release build fills it in from the secret RELAY_ADDRESS.
const RELAY_SETTING := "pofuduk/relay_address"
const PROTOCOL := 2
const BUILD := "16.0.0"
const PLAYER_MS := 100
const BEETLES_MS := 250
const KEEPALIVE_MS := 750
## A half open link never closes by itself. Ask after PROBE_MS of silence, give up SILENT_MS later.
const PROBE_MS := 2000
const SILENT_MS := 8000
const HANDSHAKE_MS := 4000
const CONNECT_MS := 75000
const CONNECT_RETRY_MS := 3000
const RETRY_WINDOW_MS := 30000
const RETRY_FIRST_MS := 1000
const RETRY_MAX_MS := 8000
const MAX_PACKETS_PER_POLL := 64
const STOP_RETRY := ["bad_key", "room_not_found", "version_mismatch"]

enum State { OFF, IDLE, CONNECTING, HANDSHAKE, LOBBY, ENTERING, IN_ROOM, LEAVING, RETRY_WAIT }

signal state_changed(next: State)
signal roster_changed
signal host_changed(slot: int)
signal place_changed(place: String, pc: int, from_slot: int)
signal emote_received(slot: int, id: int)
signal stomp_received(slot: int, id: int, pc: int)
signal error_received(code: String, request: String, number: int)


class Transport extends RefCounted:
	## start() begins a new connection. State values are those of WebSocketPeer.
	func start(_url: String) -> Error:
		return ERR_UNAVAILABLE

	func poll() -> void:
		pass

	func status() -> int:
		return WebSocketPeer.STATE_CLOSED

	func close_code() -> int:
		return -1

	## Returns an empty dictionary when its receive queue is empty.
	func receive() -> Dictionary:
		return {}

	func send(_bytes: PackedByteArray, _text: bool) -> Error:
		return ERR_UNAVAILABLE

	func abort() -> void:
		pass


class SocketTransport extends Transport:
	var _peer: WebSocketPeer

	func start(url: String) -> Error:
		abort()
		_peer = WebSocketPeer.new()
		_peer.inbound_buffer_size = 32768
		_peer.outbound_buffer_size = 8192
		_peer.max_queued_packets = 512
		return _peer.connect_to_url(url)

	func poll() -> void:
		if _peer != null:
			_peer.poll()

	func status() -> int:
		return _peer.get_ready_state() if _peer != null else WebSocketPeer.STATE_CLOSED

	func close_code() -> int:
		return _peer.get_close_code() if _peer != null else -1

	func receive() -> Dictionary:
		if _peer == null or _peer.get_available_packet_count() == 0:
			return {}
		var bytes := _peer.get_packet()
		return {"bytes": bytes, "text": _peer.was_string_packet()}

	func send(bytes: PackedByteArray, text: bool) -> Error:
		if status() != WebSocketPeer.STATE_OPEN:
			return ERR_CONNECTION_ERROR
		return _peer.send(bytes, WebSocketPeer.WRITE_MODE_TEXT if text else WebSocketPeer.WRITE_MODE_BINARY)

	func abort() -> void:
		if _peer != null:
			_peer.close(-1)
			_peer = null


var state: State = State.OFF
var room := Room.new()
var handshake_ms := HANDSHAKE_MS
var connect_ms := CONNECT_MS
var connect_retry_ms := CONNECT_RETRY_MS
var retry_window_ms := RETRY_WINDOW_MS
var retry_first_ms := RETRY_FIRST_MS
var retry_max_ms := RETRY_MAX_MS
var _transport: Transport
var _address := ""
var _build := BUILD
var _proto := PROTOCOL
var _profile: Dictionary = {}
var _profile_override := false
var _sent_appearance := -1
var _seat_key := ""
var _pending: Dictionary = {}
var _pending_n := -1
var _request_n := 0
var _deadline := 0
var _closing_since := -1
var _connect_until := 0
var _retry_until := 0
var _retry_at := 0
var _retry_delay := RETRY_FIRST_MS
var _rejoining := false
var _hello_n := -1
var _last_send := 0
var _heard_ms := 0
var _probe_ms := -1
var _next_player := 0
var _next_beetles := 0
var _seq := 0
var _local: Dictionary = {}
var _cut := true
var _local_beetles := PackedByteArray()


static func relay_address() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--relay="):
			return arg.substr(8)
	for arg: String in OS.get_cmdline_args():
		if arg.begins_with("--relay="):
			return arg.substr(8)
	return str(ProjectSettings.get_setting(RELAY_SETTING, ""))


static func pose_of(player: Node3D) -> int:
	if not is_instance_valid(player) or not player.is_inside_tree() or not player.has_method("is_airborne"):
		return Ghost.Pose.GROUND
	return Ghost._pose_of(player)


func configure(address: String, build: String = BUILD, transport: Transport = null, proto: int = PROTOCOL) -> void:
	if _transport != null:
		_transport.abort()
	_forget()
	_transport = transport if transport != null else SocketTransport.new()
	_address = address
	_build = build
	_proto = proto
	var usable := (address.begins_with("ws://") or address.begins_with("wss://")) \
		and Codec.valid_build(build) and Codec.integer(proto, 1, Codec.MAX_NUMBER)
	if usable and _profile.is_empty():
		var pick := Names.roll()
		_profile = {"adj": pick.x, "animal": pick.y, "wear": [0, 0, 0, 0], "trail": 0}
	_set_state(State.IDLE if usable else State.OFF)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	room.advance(Time.get_ticks_msec())
	if _transport == null:
		configure(relay_address())
	set_process(state != State.OFF and state != State.IDLE)


func _process(_delta: float) -> void:
	tick(Time.get_ticks_msec())


func _exit_tree() -> void:
	if _transport != null:
		_transport.abort()
	_forget()
	state = State.IDLE if state != State.OFF else State.OFF


func set_profile(adj: int, animal: int, wear: PackedInt32Array, trail: int) -> bool:
	if not Codec.valid_profile(adj, animal, wear, trail):
		return false
	_profile = {"adj": adj, "animal": animal, "wear": Array(wear), "trail": trail}
	_profile_override = true
	return true


func update_appearance(animal: int) -> void:
	if Codec.integer(animal, 0, Codec.MAX_APPEARANCE):
		_profile.animal = animal


func create_room(place: String) -> bool:
	return Room.supports_place(place) and _enter({"t": "create", "place": place})


func join_room(input_code: String) -> bool:
	var code := Codec.normalize_code(input_code)
	return not code.is_empty() and _enter({"t": "join", "code": code})


func is_host() -> bool:
	return state == State.IN_ROOM and room.you == room.host


func change_place(place: String) -> bool:
	return is_host() and Room.supports_place(place) and _control({"t": "place", "place": place}) >= 0


func send_emote(id: int) -> bool:
	return state == State.IN_ROOM and Codec.integer(id, 0, 7) and _control({"t": "emote", "id": id}) >= 0


func send_stomp(id: int, loaded_pc: int, winner := -1) -> bool:
	if state != State.IN_ROOM or loaded_pc != room.pc or not Codec.integer(id, 0, 255):
		return false
	var msg := {"t": "stomp", "id": id, "place": room.place, "pc": loaded_pc}
	if is_host():
		if winner != -1 and not room.remote_online(winner):
			return false
		msg["winner"] = room.you if winner == -1 else winner
	elif winner != -1:
		return false
	elif not _local.is_empty():
		# Send the contact pose first, even between periodic player updates.
		_send_player()
	return _control(msg) >= 0


func leave_room() -> void:
	# While entering, the relay may have seated us already: a plain disconnect would hold the seat.
	if state == State.IN_ROOM or state == State.ENTERING:
		if _control({"t": "leave"}) >= 0:
			_pending_n = _request_n
			_deadline = room.clock_ms + handshake_ms
			_set_state(State.LEAVING)
			return
	if state != State.OFF and state != State.IDLE and state != State.LOBBY:
		_go_solo()


## Supply only samples from the local, fully loaded place. A pending cut survives unsent frames.
func submit_player(loaded_pc: int, point: Vector3, yaw: float, pose: int, cut: bool = false) -> bool:
	if state != State.IN_ROOM or loaded_pc != room.pc or not Codec.valid_position(point) \
			or not is_finite(yaw) or not Codec.integer(pose, Ghost.Pose.GROUND, Ghost.Pose.HURT):
		return false
	_local = {"place": point, "yaw": yaw, "pose": pose}
	_cut = _cut or cut
	return true


func submit_beetles(loaded_pc: int, records: Array[Dictionary]) -> bool:
	if not is_host() or loaded_pc != room.pc:
		return false
	_local_beetles = Codec.encode_beetles(loaded_pc, records)
	return records.is_empty() or not _local_beetles.is_empty()


func _enter(request: Dictionary) -> bool:
	if state != State.IDLE and state != State.LOBBY:
		return false
	if is_inside_tree():
		room.advance(Time.get_ticks_msec())
	if not _profile_override:
		var id: String = Game.character_id()
		_profile.animal = Names.appearance_of(id, Game.has_coat(id))
		var outfit: Array[int] = []
		for slot: String in Game.WEAR_SLOTS:
			outfit.append(Game.wear_number(slot, Game.wear_id(slot)))
		_profile.wear = outfit
	_pending = request
	_rejoining = false
	if state == State.IDLE:
		_connect_until = room.clock_ms + connect_ms
		_connect()
	else:
		_send_entry()
	return true


func _connect() -> void:
	_deadline = _connect_until if _seat_key.is_empty() else room.clock_ms + handshake_ms
	_closing_since = -1
	if _transport.start(_address) != OK:
		_disconnected(-1)
		return
	_set_state(State.CONNECTING)


func _hello() -> int:
	var msg := {"t": "hello", "proto": _proto, "build": _build}
	msg.merge(_profile)
	return _control(msg)


func _send_entry() -> void:
	if _pending.is_empty():
		_set_state(State.LOBBY)
		return
	var msg := _pending.duplicate()
	msg.merge(_profile)
	_sent_appearance = _profile.animal
	_pending_n = _control(msg)
	if _pending_n < 0:
		if state == State.LOBBY and _seat_key.is_empty():
			_connect_until = room.clock_ms + connect_ms
			_connect()
		else:
			_disconnected(-1)
		return
	_deadline = room.clock_ms + handshake_ms
	_set_state(State.ENTERING)


func _control(msg: Dictionary) -> int:
	_request_n = (_request_n + 1) & Codec.MAX_NUMBER
	msg["n"] = _request_n
	return _request_n if _send(Codec.encode_control(msg), true) else -1


func _send(bytes: PackedByteArray, text: bool) -> bool:
	if bytes.is_empty() or _transport.send(bytes, text) != OK:
		return false
	_last_send = room.clock_ms
	return true


func tick(now_ms: int) -> void:
	room.advance(now_ms)
	if state == State.OFF or state == State.IDLE:
		return
	if state == State.RETRY_WAIT:
		var limit := _connect_until if _seat_key.is_empty() else _retry_until
		if room.clock_ms >= limit:
			_end_with_error("connection_lost", "", -1)
		elif room.clock_ms >= _retry_at:
			_connect()
		return
	if _retry_until > 0 and room.clock_ms >= _retry_until:
		_end_with_error("connection_lost", "", -1)
		return
	_transport.poll()
	var link_state := _transport.status()
	if state == State.CONNECTING and link_state == WebSocketPeer.STATE_OPEN:
		_hello_n = _hello()
		if _hello_n < 0:
			_disconnected(-1)
			return
		_deadline = room.clock_ms + handshake_ms
		_set_state(State.HANDSHAKE)
	for i: int in MAX_PACKETS_PER_POLL:
		if state == State.IDLE or state == State.OFF or state == State.RETRY_WAIT:
			return
		var packet := _transport.receive()
		if packet.is_empty():
			break
		_heard_ms = room.clock_ms
		_probe_ms = -1
		var bytes: PackedByteArray = packet.bytes
		if bytes.size() > Codec.MAX_BYTES:
			continue
		if packet.text:
			var msg := Codec.decode_control(bytes, true)
			if not msg.is_empty():
				_receive_control(msg)
		elif state == State.IN_ROOM:
			room.accept_binary(bytes)
	if state == State.IDLE or state == State.OFF or state == State.RETRY_WAIT:
		return
	link_state = _transport.status()
	if link_state == WebSocketPeer.STATE_CLOSED:
		_disconnected(_transport.close_code())
	elif link_state == WebSocketPeer.STATE_CLOSING:
		if _closing_since < 0:
			_closing_since = room.clock_ms
		if room.clock_ms - _closing_since >= handshake_ms:
			_disconnected(_transport.close_code())
	elif state == State.IN_ROOM:
		_send_room_updates()
	elif state != State.LOBBY and room.clock_ms >= _deadline:
		if state == State.HANDSHAKE and _seat_key.is_empty():
			_end_with_error("connection_lost", "", -1)
		else:
			_disconnected(_transport.close_code())


func _send_room_updates() -> void:
	var now := room.clock_ms
	if _probe_ms >= 0 and now - _probe_ms >= SILENT_MS:
		_disconnected(-1)
		return
	# Player states get no reply, so a lone sender would never hear that the link is gone.
	if _probe_ms < 0 and now - _heard_ms >= PROBE_MS:
		_probe_ms = now
		_hello()
	if _profile.animal != _sent_appearance:
		if _control({"t": "appearance", "animal": _profile.animal}) < 0:
			_disconnected(-1)
			return
		_sent_appearance = _profile.animal
	if not _local.is_empty() and now >= _next_player:
		_send_player()
	if is_host() and now >= _next_beetles and not _local_beetles.is_empty():
		_next_beetles = now + BEETLES_MS
		_send(_local_beetles, false)
	if now - _last_send >= KEEPALIVE_MS:
		# A repeated hello is permitted in a room and leaves the current roster alone.
		_hello()


func _send_player() -> void:
	_next_player = room.clock_ms + PLAYER_MS
	var bytes := Codec.encode_player(room.you, room.pc, _local.pose, _cut, _local.place, _local.yaw, _seq)
	if _send(bytes, false):
		_seq = (_seq + 1) & 65535
		_cut = false


func _receive_control(msg: Dictionary) -> void:
	match msg.t:
		"hello":
			if state == State.HANDSHAKE and msg.proto == _proto and msg.build == _build:
				_connect_until = 0
				_send_entry()
		"room":
			_receive_room(msg)
		"host":
			# The preceding room snapshot already applied this announcement atomically.
			pass
		"place":
			if state == State.IN_ROOM and room.next_place(msg) and not Room.supports_place(msg.place):
				_unsupported_place()
				return
			if state == State.IN_ROOM and room.accept_place(msg):
				_clear_local()
				place_changed.emit(room.place, room.pc, msg["from"])
		"emote":
			if state == State.IN_ROOM and room.remote_online(msg.s):
				emote_received.emit(msg.s, msg.id)
		"stomp":
			if state != State.IN_ROOM or msg.place != room.place or msg.pc != room.pc or not room.remote_online(msg.s):
				return
			if is_host() and not msg.has("winner"):
				stomp_received.emit(msg.s, msg.id, msg.pc)
			elif msg.s == room.host and msg.has("winner"):
				stomp_received.emit(msg.winner, msg.id, msg.pc)
		"leave":
			if state == State.LEAVING:
				_forget()
				_set_state(State.LOBBY)
				roster_changed.emit()
		"error":
			_receive_error(msg)


func _unsupported_place() -> void:
	leave_room()
	error_received.emit("unsupported_place", "", -1)


func _receive_room(msg: Dictionary) -> void:
	var private_reply := msg.has("you")
	var first_seat := _seat_key.is_empty()
	var fresh_room := room.code.is_empty()
	var old_host := room.host
	var old_place := room.place
	var old_pc := room.pc
	if private_reply:
		if state != State.ENTERING:
			return
		if _pending.t == "join" and msg.code != _pending.code:
			return
		if _pending.t == "create" and (msg.you != 0 or msg.host != 0 or msg.pc != 0 or msg.place != _pending.place):
			return
		if not first_seat and (msg.you != room.you or msg.key != _seat_key):
			return
		if not Room.supports_place(msg.place):
			_unsupported_place()
			return
		if not room.accept_roster(msg, msg.you, true):
			return
		_seat_key = msg.key
		_pending.clear()
		_pending_n = -1
		_connect_until = 0
		_retry_until = 0
		_rejoining = false
		_clear_local()
		_cut = true
		_set_state(State.IN_ROOM)
	elif state != State.IN_ROOM or not room.accept_roster(msg, room.you, false):
		return
	if state != State.IN_ROOM:
		return
	if old_host != room.host:
		_local_beetles = PackedByteArray()
	roster_changed.emit()
	if state == State.IN_ROOM and old_host != room.host:
		host_changed.emit(room.host)
	if state == State.IN_ROOM and (fresh_room or old_pc != room.pc or old_place != room.place):
		place_changed.emit(room.place, room.pc, room.host)


func _receive_error(msg: Dictionary) -> void:
	var code: String = msg.code
	if code == "room_expired" and (state == State.IN_ROOM or state == State.LEAVING):
		_forget()
		_set_state(State.LOBBY)
		roster_changed.emit()
	elif state == State.HANDSHAKE and msg.re == "hello" and msg.n == _hello_n:
		_end_with_error(code, msg.re, msg.n)
		return
	elif state == State.ENTERING and msg.re == _pending.t and msg.n == _pending_n:
		if not _seat_key.is_empty():
			if code == "bad_key" and _pending.has("key"):
				_seat_key = ""
				_retry_until = 0
				_rejoining = true
				_pending = {"t": "join", "code": room.code}
				_send_entry()
				return
			if STOP_RETRY.has(code):
				_end_with_error(code, msg.re, msg.n)
			else:
				_disconnected(-1)
			return
		if _rejoining:
			_end_with_error(code, msg.re, msg.n)
			return
		_pending.clear()
		_pending_n = -1
		_set_state(State.LOBBY)
	elif state == State.LEAVING and msg.re == "leave" and msg.n == _pending_n:
		_go_solo()
		if code == "not_in_room":
			return  # a cancelled entry that had failed: there was nothing to leave
	elif state == State.LEAVING and (msg.re == "create" or msg.re == "join"):
		return
	error_received.emit(code, msg.re, msg.n)


func _disconnected(code: int) -> void:
	if state == State.LOBBY or state == State.LEAVING:
		_go_solo()
		return
	if _seat_key.is_empty():
		var can_retry := _connect_until > 0 and room.clock_ms < _connect_until \
			and code != 4001 and not _rejoining \
			and state in [State.IDLE, State.CONNECTING, State.HANDSHAKE, State.RETRY_WAIT]
		if can_retry:
			_transport.abort()
			_retry_at = room.clock_ms + connect_retry_ms
			_set_state(State.RETRY_WAIT)
			return
		var reason := "seat_taken" if code == 4001 else "connection_lost"
		_end_with_error(reason, "", -1)
		return
	if code == 4001:
		_end_with_error("seat_taken", "", -1)
		return
	_transport.abort()
	room.clear_players()
	_clear_local()
	if _retry_until == 0:
		_retry_until = room.clock_ms + retry_window_ms
		_retry_delay = retry_first_ms
	_pending = {"t": "join", "code": room.code, "key": _seat_key}
	_pending_n = -1
	_retry_at = room.clock_ms + _retry_delay
	_retry_delay = mini(_retry_delay * 2, retry_max_ms)
	_set_state(State.RETRY_WAIT)


func _clear_local() -> void:
	_local.clear()
	_local_beetles = PackedByteArray()
	_next_player = room.clock_ms
	_next_beetles = room.clock_ms
	_cut = true


func _forget() -> void:
	_pending.clear()
	_pending_n = -1
	_seat_key = ""
	_connect_until = 0
	_retry_until = 0
	_retry_at = 0
	_rejoining = false
	_seq = 0
	_clear_local()
	room.clear()


func _go_solo() -> void:
	_transport.abort()
	_forget()
	_set_state(State.IDLE)
	roster_changed.emit()


func _end_with_error(code: String, request: String, number: int) -> void:
	_go_solo()
	error_received.emit(code, request, number)


func _set_state(next: State) -> void:
	if state != next:
		state = next
		set_process(state != State.OFF and state != State.IDLE)
		state_changed.emit(state)
