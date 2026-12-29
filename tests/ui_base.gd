extends Node
## What the tests of the menus share: fingers, keys, waiting, counting. Not a test itself.

const HudScript := preload("res://scripts/hud.gd")
const Rows := preload("res://scripts/ui/setting_rows.gd")
## Screen in points and the room for notch and home indicator (left, top, right, bottom).
const SCREENS: Array[Array] = [
	[Vector2i(667, 375), Vector4.ZERO], [Vector2i(844, 390), Vector4(47, 0, 47, 21)],
	[Vector2i(932, 430), Vector4(59, 0, 59, 21)], [Vector2i(1024, 768), Vector4(0, 24, 0, 20)],
	[Vector2i(390, 844), Vector4(0, 47, 0, 34)],
]

var _fails := 0
var _hud: CanvasLayer
var _safe: Array = []
var _saved: Dictionary


func _begin() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Game.SAVE_PATH.ends_with("_test.json"):
		print("FAIL not the test save: ", Game.SAVE_PATH)
		get_tree().quit(1)
		return
	Game.device_locale = "tr"
	_saved = Game.save.duplicate(true)
	Game.save.merge(Game.SETTING_DEFAULTS.duplicate(true), true)
	Game.save.muted = false
	Game.apply_settings()
	Game.in_hub = false
	Game.reset_run()
	get_window().size = Vector2i(844, 390)


func _end(title: String) -> void:
	Native.safe_area_source = Callable()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	Game.save = _saved
	Game.apply_settings()
	Game._save()
	print("RESULT %s: %s" % [title, "ok" if _fails == 0 else "%d FAILED" % _fails])
	get_tree().quit(mini(_fails, 1))


func _screen(screen: Array) -> void:
	var view: Vector2i = screen[0]
	var inset: Vector4 = screen[1]
	_safe = [Rect2(inset.x, inset.y, view.x - inset.x - inset.z, view.y - inset.y - inset.w), Vector2(view)]
	Native.safe_area_source = func() -> Array: return _safe
	get_window().size = view
	Native.safe_area_changed.emit()
	await _frames(6)


func _finger(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = get_viewport().get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.position = get_viewport().get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## A tap in the middle of a control, two frames long.
func _tap(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	_finger(at, true)
	await _frames(2)
	_finger(at, false)
	await _frames(2)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames(1)


## Turns to the page of a setting and scrolls to its control.
func _bring(key: String, control: Control) -> void:
	_hud.settings_view.show_row(key)
	await _frames(2)
	_hud.settings_view.scroll.ensure_control_visible(control)
	await _frames(2)


func _on_disk(key: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH)).get(key)


func _frames(count := 2) -> void:
	for i in count:
		await get_tree().process_frame


## The menus move in real time, which has nothing to do with the frames of a run without a window.
func _rest(seconds: float) -> void:
	await _frames(5)  # what was just built may take a long frame
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	var played := 0.0  # a busy computer draws fewer frames: the game needs its time as well
	while Time.get_ticks_msec() < until or played < seconds:
		OS.delay_msec(4)
		await get_tree().process_frame
		played += get_process_delta_time()
	await _frames(2)


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("ok   " if ok else "FAIL ", text)
