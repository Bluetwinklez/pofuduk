extends "res://tests/ui_base.gd"

const ToyBox := preload("res://scripts/ui/toy_box.gd")

class ProbeHud extends "res://scripts/hud.gd":
	var picked := ""
	var starts := false
	var village := false

	func _go_to_village() -> void:
		village = true

	func _change_level(id: String, start: bool) -> void:
		picked = id
		starts = start


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved: Dictionary = Game.save.duplicate(true)
	var source: Callable = Native.safe_area_source
	var everything_open: bool = Game.everything_open
	Game.everything_open = true
	Game.in_hub = false
	Game.state = Game.State.TITLE
	Game.save.level = Game.LEVELS[0].id
	Game.save.reduce_motion = true
	var probe := ProbeHud.new()
	_hud = probe
	add_child(probe)
	await _frames()
	_contrast()
	await _title_inputs(probe)
	await _map_inputs(probe)
	await _sizes()
	await _result_sequence()
	probe.free()
	Game.save = saved
	Game.everything_open = everything_open
	Game.apply_language()
	Native.safe_area_source = source
	get_tree().paused = false
	print("RESULT ui_round16: %s" % ["ok" if _fails == 0 else "%d errors" % _fails])
	get_tree().quit(mini(_fails, 1))


func _title_inputs(probe: ProbeHud) -> void:
	await _screen(SCREENS[1])
	var buttons: Array[Button] = []
	for button: Button in probe.title_screen.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.disabled:
			buttons.append(button)
	var current: Button = probe.play_button
	for i in buttons.size():
		_check(current in buttons, "title focus reaches each action exactly once")
		buttons.erase(current)
		current = current.get_node_or_null(current.focus_next) as Button
		if not current:
			_check(false, "title focus link is missing")
			break
	_check(current == probe.play_button and buttons.is_empty(), "title focus wraps")
	probe.title_map_button.grab_focus()
	await _pad(JOY_BUTTON_A)
	_check(probe.world_map.screen.visible, "gamepad opens the map from the title")
	await _key(KEY_ESCAPE)
	_check(probe.title_map_button.has_focus(), "title restores gamepad focus")


func _map_inputs(probe: ProbeHud) -> void:
	await _screen(SCREENS[1])
	await _tap(probe.title_map_button)
	var map = probe.world_map
	_check(map.screen.visible and not probe.title_screen.visible, "map opens by touch")
	_check(map.cards.size() == Game.LEVELS.size(), "each level has a card")
	for i in Game.LEVELS.size():
		_check(map.cards[i].get_meta(&"level_id") == Game.LEVELS[i].id, "the places stand in play order")
	await _tap(map.cards[1])
	_check(map.card.visible and map.shown == 1 and probe.picked == "", "a tap opens the card of the place without starting it")
	await _tap(map.close_button)
	_check(not map.card.visible and map.screen.visible, "the card closes and the map stays")
	var first: Button = map.first_button()
	_check(first.has_focus(), "the selected level receives focus")
	await _key(KEY_RIGHT)
	var focused := get_viewport().gui_get_focus_owner() as Button
	_check(focused != first and focused in map.cards, "keyboard moves between islands")
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	var selected := get_viewport().gui_get_focus_owner() as Button
	_check(selected != focused and selected in map.cards, "D-pad moves between islands")
	var index: int = map.cards.find(selected)
	if index >= 0:
		var entry: Dictionary = Game.LEVELS[index]
		await _pad(JOY_BUTTON_A)
		await _frames(2)
		_check(map.card.visible and map.shown == index and map.play_button.has_focus(), "gamepad opens the card of the place on Play")
		await _pad(JOY_BUTTON_A)
		_check(probe.picked == entry.id and probe.starts, "gamepad starts the chosen level")
	await _key(KEY_ESCAPE)
	_check(map.screen.visible and not map.card.visible, "back closes the open card first")
	await _key(KEY_ESCAPE)
	_check(not map.screen.visible and probe.title_map_button.has_focus(), "back returns focus to title")
	await _tap(probe.title_map_button)
	await _tap(map.village_button)
	await _tap(map.play_button)
	_check(probe.village, "Play on the village card leads to the village")
	await _tap(map.close_button)
	await _key(KEY_ESCAPE)


func _pad(code: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		get_viewport().push_input(event, true)
		await _frames(1)


func _sizes() -> void:
	for i: int in [0, 1, 2, 3, 4]:
		await _screen(SCREENS[i])
		for lang: String in ["tr", "en"]:
			Game.save.language = lang
			Game.apply_language()
			await _frames(3)
			_check_layout(_hud.title_screen, "title " + lang)
			_hud._open_overlay("map")
			await _frames(4)
			_check(_hud.atr("Dünya haritası") == ("Dünya haritası" if lang == "tr" else "World map"), "map translation " + lang)
			_check_layout(_hud.world_map.panel, "map " + lang)
			# The longest names, and the card of the village.
			for place: int in [Game.LEVELS.size() - 1, Game.LEVELS.size()]:
				_hud.world_map.show_card(place)
				await _rest(0.3)
				_check_layout(_hud.world_map.panel, "map card %d %s" % [place, lang])
				_check(_hud.world_map.panel.get_global_rect().grow(0.5).encloses(_hud.world_map.card.get_global_rect()),
						"card %d inside the map %s" % [place, lang])
				_hud.world_map.hide_card()
			_hud.close_overlay()
			Game._set_state(Game.State.WON)
			_hud.show_result(_stats())
			await _frames(4)
			_check_layout(_hud.result_panel, "result " + lang)
			_check(_hud.reward_chest.opened and not _hud.reward_chest.is_opening(), "reduced motion opens the chest immediately")
			_hud.result_map_button.pressed.emit()
			await _frames(2)
			_check(_hud.world_map.screen.visible and not _hud.result_screen.visible, "map covers result controls")
			_hud.close_overlay()
			await _frames(2)
			_check(_hud.result_screen.visible and _hud.result_map_button.has_focus(), "map returns to the same result")
			Game._set_state(Game.State.TITLE)


func _check_layout(panel: Control, name: String) -> void:
	var view := get_viewport().get_visible_rect().size
	var insets: Vector4 = Native.safe_insets(view)
	var safe := Rect2(insets.x, insets.y, view.x - insets.x - insets.z, view.y - insets.y - insets.w)
	var transform := get_viewport().get_final_transform()
	var sections := [panel]
	if panel == _hud.title_screen:
		sections = [_hud.title_top, _hud.title_controls, _hud.title_picker, _hud.total_panel, _hud.wallet]
	for section: Control in sections:
		_check(safe.grow(0.5).encloses(section.get_global_rect()), "%s inside safe area" % name)
	for button: Button in panel.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			_check(safe.grow(0.5).encloses(button.get_global_rect()), "%s safe target %s" % [name, button.text])
			if button.has_meta("touch_area"):
				_check(button.size.x * button.size.y + 0.5 >= float(button.get_meta("touch_area")), "title tap area " + button.text)
			var pixels := transform * button.get_global_rect()
			_check(minf(pixels.size.x, pixels.size.y) >= 44.0, "%s target %s" % [name, button.text])


func _stats() -> Dictionary:
	return {"time": 75.0, "coins": 19, "friends": 3, "friends_total": 3, "stars": 7,
		"stars_best": 7, "new_stars": 6, "medal": 2, "best_time": 75.0, "new_best": true}


func _result_sequence() -> void:
	Game.save.reduce_motion = false
	Game._set_state(Game.State.WON)
	var before: Dictionary = Game.save.duplicate(true)
	_hud.show_result(_stats())
	_check(not _hud.reward_chest.opened and _hud.result_stars.all(func(star: Control) -> bool: return star.waiting),
			"run stars and chest start unrevealed")
	await get_tree().create_timer(0.53).timeout
	_check(not _hud.result_stars[0].waiting and _hud.result_stars[1].waiting and not _hud.reward_chest.opened,
			"the first star reveals before the second and the chest")
	_hud._result_show.finish()
	_check(_hud.reward_chest.opened and not _hud._result_show.is_running(), "skip finishes the chest and counters")
	_check(Game.save == before, "reveal does not grant rewards again")
	_hud.show_result({"brave": true, "coins": 0})
	await get_tree().create_timer(1.3).timeout
	_check(_hud.reward_chest.opened and _hud.reward_chest._empty.visible, "a run without new rewards is shown honestly")


func _contrast() -> void:
	var theme: Theme = _hud.root.theme
	for kind: String in ["Button", "Primary", "Continue", "Danger", "Choice", "ChoiceOn"]:
		for pair: Array in [["normal", "font_color"], ["hover", "font_hover_color"], ["pressed", "font_pressed_color"]]:
			var style: StyleBox = theme.get_stylebox(pair[0], kind)
			var text: Color = theme.get_color(pair[1], kind)
			var surface: Color = style.face
			for i in 3:
				surface = surface.blend(Color(1, 1, 1, style.shine * 0.4))
			_check(_ratio(text, surface) >= 4.5 and _ratio(text, style.face) >= 4.5, "%s %s contrast" % [kind, pair[0]])
	_check(_ratio(ToyBox.PAPER_INK, ToyBox.PAPER) >= 4.5, "cream card text contrast")
	for button: Button in [_hud.shop_button, _hud.settings_button, _hud.help_button, _hud.album_button,
			_hud.title_map_button, _hud.brave_view.title_button]:
		for state: String in ["normal", "hover", "pressed", "disabled"]:
			var style: StyleBox = button.get_theme_stylebox(state)
			var ink: Color = button.get_theme_color("font_color" if state == "normal" else "font_" + state + "_color")
			_check(_ratio(ink, style.bg_color) >= 4.5, "title contrast " + state)
	var disabled: StyleBox = theme.get_stylebox("disabled", "Button")
	var disabled_color: Color = disabled.face
	for i in 3:
		disabled_color = disabled_color.blend(Color(1, 1, 1, disabled.shine * 0.4))
	_check(_ratio(theme.get_color("font_disabled_color", "Button"), disabled_color) >= 4.5, "disabled button contrast")


func _ratio(a: Color, b: Color) -> float:
	var light := a.srgb_to_linear().get_luminance()
	var dark := b.srgb_to_linear().get_luminance()
	return (maxf(light, dark) + 0.05) / (minf(light, dark) + 0.05)
