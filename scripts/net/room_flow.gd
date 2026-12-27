extends Node
## Keeps room membership and queued travel across scene changes.

const NetClient := preload("res://scripts/net/net.gd")
const Names := preload("res://scripts/net/net_names.gd")
const FOLLOW_MS := 5000

signal follow_changed
signal status_changed
signal room_arrived

var client: NetClient
var loaded_pc := -1
var scene_place := ""
var pending_place := ""
var pending_pc := -1
var follow_until := 0
var status := ""
var _creating := false
var _entered := false
var _open_on_arrival := false
var _entered_brave := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	client.state_changed.connect(_state_changed)
	client.place_changed.connect(_place_changed)
	client.error_received.connect(_error)
	Game.character_changed.connect(_character_changed)


func _appearance() -> int:
	var id: String = Game.character_id()
	return Names.appearance_of(id, Game.has_coat(id))


func _character_changed(_id: String) -> void:
	if Game.room_active or client.state in [NetClient.State.CONNECTING, NetClient.State.HANDSHAKE, NetClient.State.ENTERING]:
		client.update_appearance(_appearance())


func enter(code: String = "") -> bool:
	var animal := _appearance()
	var wear := PackedInt32Array()
	for slot: String in Game.WEAR_SLOTS:
		wear.append(Game.wear_number(slot, Game.wear_id(slot)))
	client.set_profile(Game.room_name_index(), animal, wear, 0)
	_creating = code.is_empty()
	_entered_brave = Game.brave
	_set_status("")
	return client.create_room(current_place()) if _creating else client.join_room(code)


func current_place() -> String:
	return Game.HUB.id if Game.in_hub or Game.state == Game.State.TITLE else Game.level_id()


func choose(place: String) -> bool:
	return client.is_host() and can_choose(place) and client.change_place(place)


func can_choose(place: String) -> bool:
	return valid_place(place) and (place == Game.HUB.id or place == current_place() or Game.level_unlocked(place))


func valid_place(place: String) -> bool:
	return NetClient.Room.supports_place(place)


func leave() -> void:
	_open_on_arrival = false
	_set_status("")
	if client.state != NetClient.State.LEAVING:
		client.leave_room()
	_clear_travel()
	loaded_pc = -1
	Game.room_active = false


func _state_changed(next: int) -> void:
	Game.room_active = not client.room.code.is_empty() and next != NetClient.State.LEAVING
	if next == NetClient.State.IN_ROOM:
		Game.ghost._suspend_run()
		Game.brave = false
		get_tree().paused = false
		_set_status("")
		if pending_pc == client.room.pc and follow_until > 0:
			set_process(true)
	elif Game.room_active:
		_set_status("Yeniden bağlanıyor…")
	else:
		_entered = false
		_open_on_arrival = false
		loaded_pc = -1
		_clear_travel()
		if Game.state == Game.State.PAUSED:
			get_tree().paused = true
	if Game.state == Game.State.PAUSED:
		Sfx.music_player.stream_paused = not Game.room_active
	Game._apply_speed()


func _error(code: String, _request: String, _number: int) -> void:
	var lost := status == "Yeniden bağlanıyor…"
	_set_status(message_for(code, _entered or lost))
	# Outside the room screen nobody sees its error page.
	if code == "unsupported_place" or (lost and not Game.room_active and Game.state == Game.State.PLAYING):
		Game.toast.emit(status)


static func message_for(code: String, was_in_room: bool) -> String:
	match code:
		"unsupported_place": return "Bu yer bu oyunda yok."
		"bad_code", "room_not_found": return "Bu kodla oda bulunamadı."
		"room_full": return "Bu oda dolu."
		"version_mismatch": return "Oyunu güncelle."
		"join_rate_limit", "create_rate_limit": return "Biraz bekleyip tekrar dene."
		"server_full": return "Şu an çok oda var. Sonra tekrar dene."
		"room_expired", "bad_key", "seat_taken": return "Odadan bağlantın koptu."
		"connection_lost":
			return "Odadan bağlantın koptu." if was_in_room else "Odalara ulaşılamıyor."
	return "Bir sorun oldu. Tekrar dene."


func _set_status(value: String) -> void:
	if status != value:
		status = value
		status_changed.emit()


func _place_changed(place: String, pc: int, _from_slot: int) -> void:
	var first := not _entered
	_entered = true
	if first and _creating and not _entered_brave and Game.state != Game.State.TITLE and scene_place == place:
		loaded_pc = pc
		return
	pending_place = place
	pending_pc = pc
	if first and Game.state == Game.State.TITLE:
		_open_on_arrival = true
	if first or client.is_host():
		_go.call_deferred(place, pc, client.room.code)
		return
	follow_until = Time.get_ticks_msec() + FOLLOW_MS
	follow_changed.emit()
	set_process(true)


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() >= follow_until:
		follow_now()
		set_process(false)


func follow_now() -> void:
	if client.state == NetClient.State.IN_ROOM and pending_pc >= 0:
		_go.call_deferred(pending_place, pending_pc, client.room.code)


func _go(place: String, pc: int, code: String) -> void:
	if client.state != NetClient.State.IN_ROOM or client.room.code != code \
			or client.room.pc != pc or client.room.place != place or pending_pc != pc:
		return
	follow_until = 0
	set_process(false)
	follow_changed.emit()
	Game._save_if_changed()
	Game.room_place = place
	Game.in_hub = place == Game.HUB.id
	Game.skip_title = true
	Game.brave = false
	get_tree().paused = false
	if get_tree().reload_current_scene() != OK:
		_clear_travel()


func world_ready(place: String) -> void:
	scene_place = place
	loaded_pc = -1
	if not Game.room_active or place != client.room.place:
		return
	if pending_pc == client.room.pc or (pending_pc < 0 and Game.room_place == place):
		loaded_pc = client.room.pc
		_clear_travel()
		if _open_on_arrival:
			_open_on_arrival = false
			room_arrived.emit()


func _clear_travel() -> void:
	pending_pc = -1
	pending_place = ""
	follow_until = 0
	set_process(false)
	follow_changed.emit()
