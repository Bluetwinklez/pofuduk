extends Node
## What the phone app needs: everything inside the safe area, game controller, background.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/x_native.tscn

const HudScript := preload("res://scripts/hud.gd")

var hud: CanvasLayer
var fails := 0
var _safe := Rect2()
var _screen := Vector2()


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


func frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	Game.save.levels = {}
	Game.in_hub = false
	Game.reset_run()
	for i in 5:
		Game.register_friend()
	get_window().size = Vector2i(844, 390)
	hud = HudScript.new()
	add_child(hud)
	await frames()
	check(hud.root.position == Vector2.ZERO and hud.root.size == get_viewport().get_visible_rect().size,
			"no safe area given: menus use the whole screen, as on the web")
	Native.safe_area_source = func() -> Array: return [_safe, _screen]
	# Points of the screen, device pixels per point, room at the left, top, right and bottom in points.
	await _device("iPhone 844x390, notch", Vector2i(844, 390), 3.0, Vector4(47, 0, 47, 21))
	await _device("iPhone 874x402, Dynamic Island", Vector2i(874, 402), 3.0, Vector4(62, 0, 62, 21))
	await _device("iPad 1024x768", Vector2i(1024, 768), 2.0, Vector4(0, 24, 0, 20))
	await _device("iPad 1376x1032", Vector2i(1376, 1032), 2.0, Vector4(0, 32, 0, 20))
	await _device("iPhone 667x375, no notch", Vector2i(667, 375), 2.0, Vector4.ZERO)
	Native.safe_area_source = Callable()
	hud._fit_root()
	_background()
	await _pad()
	Game.save = saved
	Game._save()
	print("RESULT x_native: %s" % ("ok" if fails == 0 else "%d FAIL" % fails))
	get_tree().quit(mini(fails, 1))


func _device(title: String, points: Vector2i, density: float, room: Vector4) -> void:
	print("[%s]" % title)
	_screen = Vector2(points) * density
	_safe = Rect2(room.x, room.y, points.x - room.x - room.z, points.y - room.y - room.w)
	_safe = Rect2(_safe.position * density, _safe.size * density)
	get_window().size = points
	hud._fit_root()
	await frames()
	var view := get_viewport().get_visible_rect().size
	var unit := view / _screen
	var safe := Rect2(_safe.position * unit, _safe.size * unit)

	_state(Game.State.TITLE)
	await frames()
	_inside("title", safe, [hud.wallet, hud.total_panel, hud.title_top, hud.level_prev_button, hud.level_next_button,
			hud.prev_button, hud.next_button, hud.shop_button, hud.play_button, hud.settings_button, hud.help_button])
	for overlay: String in ["shop", "settings", "help"]:
		hud._open_overlay(overlay)
		await frames()
		var parts: Array = {"shop": [hud.wallet, hud.wardrobe._frame, hud.wardrobe.scroll, hud.shop_back_button,
				hud.wardrobe.clear_button] + hud.wardrobe.tabs,
				"settings": [hud.settings_panel], "help": [hud.help_panel]}[overlay]
		_inside(overlay, safe, parts)
		if overlay == "settings":
			var dim: Control = hud.settings_screen.get_child(0)
			check(dim.get_global_rect().grow(0.5).encloses(Rect2(Vector2.ZERO, view)), "dimmer covers the whole screen")
		hud.close_overlay()
	_state(Game.State.PLAYING)
	hud.show_gate("snow")
	Game.toast.emit("Bütün arkadaşlar kurtuldu! ★")
	var touch: Control = hud.touch
	for left in [false, true]:
		for size in 3:
			Game.save.left_handed = left
			Game.save.button_size = size
			Game.settings_changed.emit()
			hud._place_gate_card()
			await frames()
			_inside("play, left-handed %s, buttons %d" % [left, size], safe, [hud.hearts_view, hud.coin_label, hud.friends_label,
					hud.time_label, hud.treasure_view, hud.pause_button, hud.toast_panel, hud.gate_card, touch.stick_base,
					touch.buttons[&"jump"], touch.buttons[&"attack"], touch.buttons[&"roll"]])
	Game.save.left_handed = false
	Game.save.button_size = 1
	Game.settings_changed.emit()
	hud.show_gate("")
	_state(Game.State.PAUSED)
	await frames()
	_inside("pause", safe, [hud.pause_panel])
	hud.show_result({"time": 61.0, "coins": 7, "friends": 2, "friends_total": 3, "medal": 3, "best_time": 59.0, "new_best": true})
	await get_tree().create_timer(0.6).timeout
	_inside("result", safe, [hud.result_panel])
	hud._on_state_changed(Game.State.PLAYING)


func _state(state: int) -> void:
	Game.state = state
	Game.state_changed.emit(state)


func _inside(what: String, safe: Rect2, controls: Array) -> void:
	var out: Array = []
	for control: Control in controls:
		var rect := control.get_global_rect()
		if control == hud.title_top:
			# As wide as the screen, with its contents in the middle.
			var spare := (rect.size.x - control.get_combined_minimum_size().x * control.get_global_transform().get_scale().x) * 0.5
			rect = rect.grow_individual(-spare, 0, -spare, 0)
		if not control.is_visible_in_tree():
			out.append("%s hidden" % control)
		elif not safe.grow(0.5).encloses(rect):
			out.append("%s %s" % [control.name, rect])
	check(out.is_empty(), "%s inside %s %s" % [what, safe, out])


func _background() -> void:
	print("[background]")
	Game._unsaved = true
	DirAccess.remove_absolute(Game.SAVE_PATH)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	check(FileAccess.file_exists(Game.SAVE_PATH) and not Game._unsaved, "going to the background saves")
	_state(Game.State.PLAYING)
	Sfx.finish_music()
	Game.set_paused(true)
	check(Sfx.music_player.stream_paused, "the pause stops the music")
	Game.set_paused(false)
	check(not Sfx.music_player.stream_paused, "going on brings the music back")


func _pad() -> void:
	print("[controller]")
	for pair: Array in [["jump", JOY_BUTTON_A], ["attack", JOY_BUTTON_X], ["roll", JOY_BUTTON_B], ["pause", JOY_BUTTON_START]]:
		var press := InputEventJoypadButton.new()
		press.button_index = pair[1]
		press.pressed = true
		check(press.is_action_pressed(pair[0]), "button for " + pair[0])
	_state(Game.State.PLAYING)
	var push := InputEventJoypadMotion.new()
	push.axis = JOY_AXIS_LEFT_X
	push.axis_value = 0.7
	Input.parse_input_event(push)
	Input.flush_buffered_events()
	await frames(1)
	var tilt := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	check(tilt.x > 0.5 and absf(tilt.y) < 0.01, "left stick moves: %s" % tilt)
	push = push.duplicate()
	push.axis_value = 0.0
	Input.parse_input_event(push)
	Input.flush_buffered_events()
