extends Node
## The parent owns exactly two subprocesses. The child is a headless room participant.

const Net := preload("res://scripts/net/net.gd")
const Codec := preload("res://scripts/net/net_codec.gd")
const TEST_SCENE := "res://tests/net_live.tscn"
const PARENT_HUB := Vector3(2.5, 1.25, -3.75)
const CHILD_HUB := Vector3(-4.0, 0.75, 2.0)
const PARENT_FOREST := Vector3(5.0, 2.0, -7.5)
const CHILD_FOREST := Vector3(-6.0, 2.0, 3.25)
const PORT_TIMEOUT := 4000
const STEP_TIMEOUT := 4500
const JOIN_TIMEOUT := 10000
const TOTAL_TIMEOUT := 60000


class DropLink extends Net.SocketTransport:
	var refused := 0
	var starts := 0

	func start(url: String) -> Error:
		starts += 1
		if refused > 0:
			refused -= 1
			return ERR_CONNECTION_ERROR
		return super.start(url)


var _net: Net
var _link: DropLink
var _relay_pid := -1
var _child_pid := -1
var _port := 0
var _address := ""
var _child_log := ""
var _child := false
var _finished := false
var _failed := 0
var _start_ms := 0
var _child_entered := -1
var _child_reported_hub := false
var _child_reported_place := false
var _child_reported_beetles := false
var _emotes: Array[int] = []
var _stomps: Array[int] = []
var _probe: StreamPeerTCP


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_start_ms = Time.get_ticks_msec()
	_child = OS.get_cmdline_user_args().has("--net-child")
	if _child:
		_start_child()
	else:
		_run_parent.call_deferred()


func _process(_delta: float) -> void:
	if _finished:
		return
	var now := Time.get_ticks_msec()
	if now - _start_ms >= TOTAL_TIMEOUT:
		_check(false, "test deadline")
		_finish()
		return
	if _net == null or _net.state != Net.State.IN_ROOM:
		return
	var forest := _net.room.place == "forest"
	var at := PARENT_FOREST if forest else PARENT_HUB
	if _child:
		if _child_entered < 0:
			_child_entered = now
			# Standard error is flushed even if the parent later stops the process.
			printerr("NET CHILD READY")
		at = CHILD_FOREST if forest else CHILD_HUB
		if not forest:
			var weight := clampf((now - _child_entered) / 1000.0, 0.0, 1.0)
			at = CHILD_HUB.lerp(CHILD_HUB + Vector3.RIGHT, 1.0 - weight)
		if not _child_reported_hub and now - _child_entered >= 3000 and _near(_net, 0, PARENT_HUB):
			_child_reported_hub = _net.send_emote(2)
		if forest and not _child_reported_place and _near(_net, 0, PARENT_FOREST):
			_child_reported_place = _net.send_emote(5)
		if _net.room.beetles().has(7):
			if not _child_reported_beetles:
				_child_reported_beetles = _net.send_emote(6)
			if _net.is_host():
				var taken_over: Dictionary = _net.room.beetles()[7]
				taken_over.state = 2
				_net.submit_beetles(_net.room.pc, [taken_over])
	_net.submit_player(_net.room.pc, at, 0.0, 0)


func _exit_tree() -> void:
	_stop_children()


func _check(ok: bool, label: String) -> bool:
	if not ok:
		_failed += 1
		print("FAIL net_live: ", label)
	return ok


func _arg(prefix: String) -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return ""


func _client(build: String, transport: Net.Transport = null) -> Net:
	var client := Net.new()
	client.configure(_address, build, transport)
	add_child(client)
	return client


func _start_child() -> void:
	_address = Net.relay_address()
	var port_text := _address.trim_prefix("ws://127.0.0.1:")
	var code := _arg("--net-code=")
	if not _check(port_text.is_valid_int() and int(port_text) >= 1 and int(port_text) <= 65535 and
			_address == "ws://127.0.0.1:" + port_text and Codec.valid_code(code), "child arguments"):
		_finish()
		return
	_net = _client(Net.BUILD)
	_net.emote_received.connect(_child_emote)
	_net.stomp_received.connect(_child_stomp)
	_net.join_room(code)


func _child_emote(slot: int, id: int) -> void:
	if slot == 0 and id == 3:
		_net.send_emote(4)


func _child_stomp(slot: int, id: int, pc: int) -> void:
	if slot == 0 and id == 5:
		_net.send_stomp(7, pc)


func _run_parent() -> void:
	if not _start_relay() or not await _wait_for(_relay_ready, PORT_TIMEOUT):
		_check(false, "loopback relay starts")
		_finish()
		return
	_link = DropLink.new()
	_net = _client(Net.BUILD, _link)
	_net.emote_received.connect(_parent_emote)
	_net.stomp_received.connect(_parent_stomp)
	_net.create_room("hub")
	if not _check(await _wait_for(func() -> bool: return _net.is_host()), "create"):
		_finish()
		return
	if not _check(_launch_child(), "spawn second headless peer"):
		_finish()
		return
	if not _check(await _wait_for(func() -> bool: return _net.room.remote_online(1), JOIN_TIMEOUT), "join by code"):
		_finish()
		return
	_check(await _wait_for(func() -> bool: return _emotes.has(2), 4000) and \
		_near(_net, 1, CHILD_HUB), "both positions within 0.3 m after three seconds")
	_net.send_emote(3)
	_net.send_stomp(5, _net.room.pc)
	_check(await _wait_for(func() -> bool: return _emotes.has(4) and _stomps.has(7)), "emote and stomp received by both")
	_net.change_place("forest")
	_check(await _wait_for(func() -> bool: return _net.room.pc == 1 and _emotes.has(5) and \
		_near(_net, 1, CHILD_FOREST)), "host and guest see the new place and positions")
	_net.submit_beetles(_net.room.pc, [{"id": 7, "state": 1, "xz": Vector2(1, 2)}])
	_check(await _wait_for(func() -> bool: return _emotes.has(6)), "guest gets a host beetle batch")
	_link.abort()
	_check(await _wait_for(func() -> bool: return _net.state == Net.State.RETRY_WAIT), "unexpected drop enters retry")
	_check(await _wait_for(func() -> bool: return _net.is_host() and _net.room.you == 0 and \
		_net.room.pc == 1 and _near(_net, 1, CHILD_FOREST)), "seat returns with its key in host grace")
	_link.refused = 2
	_link.abort()
	_check(await _wait_for(_sticky_takeover, JOIN_TIMEOUT), "returning host stays a guest and sees the new host's beetle")
	await _test_version()
	await _test_full_and_flood()
	await _test_cancel_join()
	_finish()


func _parent_emote(slot: int, id: int) -> void:
	if slot == 1:
		_emotes.append(id)


func _parent_stomp(slot: int, id: int, pc: int) -> void:
	if slot == 1 and pc == _net.room.pc:
		_stomps.append(id)


func _near(client: Net, slot: int, expected: Vector3) -> bool:
	var sample := client.room.sample_player(slot)
	if sample.is_empty():
		return false
	var point: Vector3 = sample.place
	return point.distance_to(expected) <= 0.3


func _sticky_takeover() -> bool:
	if _net.state != Net.State.IN_ROOM or _net.room.you != 0 or _net.room.host != 1 or _net.room.pc != 1:
		return false
	var record: Dictionary = _net.room.beetles().get(7, {})
	return record.get("state") == 2


func _start_relay() -> bool:
	var reserve := TCPServer.new()
	if reserve.listen(0, "127.0.0.1") != OK:
		return false
	_port = reserve.get_local_port()
	reserve.stop()
	if _port <= 0:
		return false
	_address = "ws://127.0.0.1:%d" % _port
	var node_path := _arg("--net-node=")
	if node_path.is_empty():
		node_path = "node"
	_relay_pid = OS.create_process(node_path, PackedStringArray([
		ProjectSettings.globalize_path("res://server/relay.mjs"), "--bind", "127.0.0.1", "--port", str(_port),
	]))
	return _relay_pid > 0


func _relay_ready() -> bool:
	if not OS.is_process_running(_relay_pid):
		return false
	if _probe == null or _probe.get_status() == StreamPeerTCP.STATUS_ERROR:
		_probe = StreamPeerTCP.new()
		if _probe.connect_to_host("127.0.0.1", _port) != OK:
			_probe = null
			return false
	_probe.poll()
	if _probe.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	_probe.disconnect_from_host()
	_probe = null
	return true


func _launch_child() -> bool:
	var folder := OS.get_user_data_dir().path_join("net_live_%d_%d" % [OS.get_process_id(), _start_ms])
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	_child_log = folder.path_join("child.log")
	# Each Windows/Linux child has its own data directory before autoloads initialize.
	var variable := "APPDATA" if OS.get_name() == "Windows" else "XDG_DATA_HOME"
	var was_set := OS.has_environment(variable)
	var previous := OS.get_environment(variable)
	OS.set_environment(variable, folder)
	_child_pid = OS.create_process(OS.get_executable_path(), PackedStringArray([
		"--headless", "--max-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "--log-file", _child_log,
		TEST_SCENE, "--", "--net-child", "--save-suffix=2", "--relay=" + _address, "--net-code=" + _net.room.code,
	]))
	if was_set:
		OS.set_environment(variable, previous)
	else:
		OS.unset_environment(variable)
	return _child_pid > 0


func _test_version() -> void:
	var wrong := _client("16.0.1")
	var errors: Array[Array] = []
	wrong.error_received.connect(func(code: String, request: String, n: int) -> void:
		errors.append([code, request, n]))
	wrong.join_room(_net.room.code)
	_check(await _wait_for(func() -> bool: return not errors.is_empty()) and \
		_has_join_error(errors, "version_mismatch"), "wrong build returns correlated join error")
	wrong.free()


func _has_join_error(errors: Array[Array], expected: String) -> bool:
	for error: Array in errors:
		if error[0] == expected and error[1] == "join" and int(error[2]) > 0:
			return true
	return false


## A fresh relay, so that the join limit of the tests before does not count.
func _test_cancel_join() -> void:
	_net.leave_room()
	_stop_children()
	_probe = null
	if not _check(_start_relay() and await _wait_for(_relay_ready, PORT_TIMEOUT), "second relay starts"):
		return
	var host := _client(Net.BUILD)
	host.create_room("hub")
	if not _check(await _wait_for(func() -> bool: return host.is_host()), "create on the second relay"):
		host.free()
		return
	var guest := _client(Net.BUILD)
	guest.state_changed.connect(func(next: Net.State) -> void:
		if next == Net.State.ENTERING:
			guest.leave_room.call_deferred())
	var seated := [false]
	host.roster_changed.connect(func() -> void:
		if host.room.roster().has(1):
			seated[0] = true)
	guest.join_room(host.room.code)
	_check(await _wait_for(func() -> bool: return guest.state == Net.State.LOBBY and seated[0] and \
		not host.room.roster().has(1)), "a join cancelled on the way leaves no held seat")
	guest.free()
	var retry_link := DropLink.new()
	retry_link.refused = 2
	var waking := _client(Net.BUILD, retry_link)
	waking.connect_retry_ms = 150
	waking.connect_ms = 3000
	waking.join_room(host.room.code)
	_check(await _wait_for(func() -> bool: return waking.state == Net.State.IN_ROOM) and \
		retry_link.starts == 3, "first connection retries refused attempts and joins")
	waking.leave_room()
	await _wait_for(func() -> bool: return waking.state == Net.State.LOBBY)
	waking.free()
	host.free()


func _test_full_and_flood() -> void:
	var fill_one := _client(Net.BUILD)
	var fill_two := _client(Net.BUILD)
	var code: String = _net.room.code
	fill_one.join_room(code)
	if not _check(await _wait_for(func() -> bool: return fill_one.state == Net.State.IN_ROOM), "third client joins"):
		fill_one.free()
		fill_two.free()
		return
	fill_two.join_room(code)
	if not _check(await _wait_for(func() -> bool: return fill_one.state == Net.State.IN_ROOM and \
			fill_two.state == Net.State.IN_ROOM and _net.room.roster().size() == 4 and \
			fill_two.room.place == "forest" and fill_two.room.pc == 1), "fill four seats in the current place"):
		fill_one.free()
		fill_two.free()
		return
	var held: int = fill_one.room.you
	fill_one.free()
	if _check(await _wait_for(func() -> bool: return _net.room.roster().has(held) and \
			not _net.room.remote_online(held)), "disconnection holds a seat while freeing a socket"):
		var probe := Net.SocketTransport.new()
		var full := _client(Net.BUILD, probe)
		var errors: Array[Array] = []
		full.error_received.connect(func(err: String, request: String, n: int) -> void:
			errors.append([err, request, n]))
		full.join_room(code)
		if _check(await _wait_for(func() -> bool: return not errors.is_empty()) and \
				_has_join_error(errors, "room_full"), "fifth join gets room_full"):
			full.set_process(false)
			await _flood(probe)
		full.free()
	fill_two.leave_room()
	await _wait_for(func() -> bool: return fill_two.state == Net.State.LOBBY)
	fill_two.free()


func _flood(probe: Net.SocketTransport) -> void:
	var bytes := Codec.encode_control({"t": "hello", "proto": Net.PROTOCOL, "build": Net.BUILD})
	var accepted := 0
	for i: int in 90:
		if probe.send(bytes, true) == OK:
			accepted += 1
	_check(accepted > 60 and await _wait_for(func() -> bool:
		probe.poll()
		for i: int in 128:
			if probe.receive().is_empty():
				break
		return probe.close_code() == 1008), "relay closes a burst above the limit with 1008")
	_check(_net.state == Net.State.IN_ROOM and _net.room.remote_online(1), "only the flooding peer is cut")


func _wait_for(predicate: Callable, timeout: int = STEP_TIMEOUT) -> bool:
	var deadline := Time.get_ticks_msec() + timeout
	while not _finished and Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await get_tree().process_frame
	return false


func _stop_children() -> void:
	_child_pid = _stop_process(_child_pid)
	_relay_pid = _stop_process(_relay_pid)


func _stop_process(pid: int) -> int:
	if pid > 0 and OS.is_process_running(pid) and OS.kill(pid) != OK and OS.is_process_running(pid):
		_check(false, "stop spawned process")
		return pid
	return -1


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_stop_children()
	if not _child:
		if not _child_log.is_empty():
			var child_output := FileAccess.get_file_as_string(_child_log) if FileAccess.file_exists(_child_log) else ""
			_check(child_output.contains("NET CHILD READY") and not child_output.contains("SCRIPT ERROR"),
				"child log confirms readiness without script errors")
		print("RESULT net_live ", "PASS" if _failed == 0 else "FAIL")
	get_tree().quit(int(_failed != 0))
