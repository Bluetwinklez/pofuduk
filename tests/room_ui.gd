extends Node
## Exercises the room menus with a synthetic roster, including their focus and safe area.

const Net := preload("res://scripts/net/net.gd")
const Codec := preload("res://scripts/net/net_codec.gd")
const Hud := preload("res://scripts/hud.gd")
const Room := preload("res://scripts/ui/room_view.gd")
const Flow := preload("res://scripts/net/room_flow.gd")
const SIZES: Array[Vector2i] = [Vector2i(844, 390), Vector2i(667, 375), Vector2i(1024, 768)]
const ERRORS: Array[String] = ["room_not_found", "room_full", "version_mismatch",
	"join_rate_limit", "connection_lost", "server_full"]

var _fails := 0
var _safe := Rect2()
var _screen := Vector2()
var _hud: Hud
var _room: Room
var _net: Net
var _flow: Flow


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.reduce_motion = true
	Game.save.room_name = 19
	_net = Game.net
	_net.configure("ws://")
	_flow = Game.room_flow
	if _flow == null:
		Game._enable_room_controls()
		_flow = Game.room_flow
	_hud = Hud.new()
	add_child(_hud)
	_room = _hud.room_view
	Native.safe_area_source = func() -> Array: return [_safe, _screen]
	for size: Vector2i in SIZES:
		_screen = Vector2(size)
		_safe = Rect2(37, 8, size.x - 74, size.y - 24)
		get_window().size = size
		await _frames()
		_hud._fit_root()
		for lang: String in ["tr", "en"]:
			Game.save.language = lang
			Game.apply_language()
			await _pages("%s %s" % [size, lang])
	Native.safe_area_source = Callable()
	_freed_button()
	await _frames()
	Game.room_active = false
	Game.save = saved
	Game.apply_language()
	print("RESULT room_ui: %s" % ("ok" if _fails == 0 else "%d errors" % _fails))
	get_tree().quit(int(_fails > 0))


func _pages(context: String) -> void:
	_net.state = Net.State.IDLE
	_net.room.clear()
	Game.room_active = false
	_flow._set_status("")
	_room._return_page = Room.Page.START
	_hud.title_room_button.pressed.emit()
	await _page(Room.Page.START, context)
	_check(_room._buttons().size() == 3, context + " start actions")
	_room._buttons()[1].pressed.emit()
	await _page(Room.Page.JOIN, context)
	var pad: Array[Button] = _room._buttons()
	_check(pad.size() == Codec.CODE_CHARS.length() + 1, context + " pad and back")
	var alphabet := ""
	for i: int in Codec.CODE_CHARS.length():
		alphabet += pad[i].text
	_check(alphabet == Codec.CODE_CHARS and _room.join_button.disabled, context + " allowed keys only")
	for i: int in 4:
		pad[i].pressed.emit()
	_check(_room.code == Codec.CODE_CHARS.left(4) and not _room.join_button.disabled, context + " one tap per code box")
	_room.delete_button.pressed.emit()
	_check(_room.code.length() == 3 and _room.join_button.disabled, context + " delete immediately disables join")
	_room.code = ""
	_room._update_code()
	_net.state = Net.State.CONNECTING
	_room._state(_net.state)
	await _page(Room.Page.WAIT, context)
	_net.state = Net.State.LOBBY
	for error: String in ERRORS:
		_flow._error(error, "", -1)
		await _page(Room.Page.ERROR, context + " " + error)
		_check(not _room.notice.text.is_empty(), context + " friendly error text")
		_room._buttons()[0].pressed.emit()
		_check(_room.page == Room.Page.START, context + " error back button")
	_flow._set_status("")
	_roster(0)
	await _page(Room.Page.ROOM, context + " host")
	_check(_room.seat_pictures[0].host and _room.place_buttons.size() == Game.LEVELS.size() + 1 \
		and _room.place_chooser.visible, context + " host crown and place chooser")
	_check(_room.seat_labels[2].text.contains(_room.tr("Bağlanıyor…")), context + " held seat status")
	_roster(1)
	for appearance: int in range(6, Codec.MAX_APPEARANCE + 1):
		_net.room._roster[1][2] = appearance
		_room.refresh()
		await get_tree().process_frame
		_check(_room.seat_pictures[1].animal == appearance and not _room.seat_labels[1].text.is_empty(),
			context + " seat appearance %d" % appearance)
	await _page(Room.Page.ROOM, context + " guest")
	_check(not _room.place_chooser.visible and _room.invite.text == Codec.CODE_CHARS.left(4), context + " guest sees code")
	_hud.close_overlay()
	_hud._open_overlay("settings")
	await _frames()
	_check(_hud.settings_view._room_name.is_visible_in_tree() and _hud.toggle_buttons.has("room_players") \
		and _hud.toggle_buttons.has("room_emotes") and _hud.toggle_buttons.has("reduce_motion"), context + " shared settings")
	_hud.close_overlay()


func _roster(host: int) -> void:
	_net.room.clear()
	var rows: Dictionary[int, PackedInt32Array] = {
		0: PackedInt32Array([0, 19, 5, 0, 0, 0, 0, 0, 1]),
		1: PackedInt32Array([1, 11, 0, 0, 0, 0, 0, 0, 1]),
		2: PackedInt32Array([2, 1, 4, 0, 0, 0, 0, 0, 0]),
		3: PackedInt32Array([3, 18, 2, 0, 0, 0, 0, 0, 1]),
	}
	_net.room.accept_roster({"p": rows, "code": Codec.CODE_CHARS.left(4), "place": "hub", "pc": 0, "host": host}, 0, true)
	_net.state = Net.State.IN_ROOM
	Game.room_active = true
	_room._state(_net.state)


func _page(expected: int, context: String) -> void:
	await _frames()
	_check(_room.screen.visible and _room.page == expected, context + " page %d" % expected)
	var unit := get_viewport().get_visible_rect().size / _screen
	var safe := Rect2(_safe.position * unit, _safe.size * unit).grow(1.0)
	var visible: Array[Control] = []
	for node: Node in _room.pages[expected].find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and (node is Button or node is Label):
			visible.append(node)
	for i: int in visible.size():
		var item := visible[i]
		var rect := item.get_global_rect()
		_check(safe.encloses(rect), "%s stays inside safe area: %s" % [context, item.text])
		if item is Button:
			_check(item.get_combined_minimum_size().x <= item.size.x + 0.5, context + " button fits")
		for j: int in range(i + 1, visible.size()):
			_check(not rect.grow(-1).intersects(visible[j].get_global_rect().grow(-1)), context + " controls do not overlap")
	var focus := _room._buttons()
	if not _check(not focus.is_empty(), context + " page has focusable buttons"):
		return
	_check(get_viewport().gui_get_focus_owner() in focus, context + " focus starts in current page")
	for i: int in focus.size():
		var button := focus[i]
		_check(button.get_node_or_null(button.focus_next) == focus[(i + 1) % focus.size()] \
			and button.get_node_or_null(button.focus_previous) == focus[posmod(i - 1, focus.size())],
			context + " focus order")


func _freed_button() -> void:
	var button: Variant = Button.new()
	_hud.root.add_child(button)
	_hud._focus_later.call_deferred(button)
	button.free()
	_hud._focus_later(button)
	_check(not is_instance_valid(button), "freed button leaves deferred focus safe")


func _frames() -> void:
	for i: int in 5:
		await get_tree().process_frame


func _check(ok: bool, label: String) -> bool:
	if not ok:
		_fails += 1
		print("FAIL room_ui: ", label)
	return ok
