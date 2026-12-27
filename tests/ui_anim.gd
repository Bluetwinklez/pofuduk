extends "res://tests/ui_base.gd"
## The moving menus: every setting through its control by finger and by key, opening and closing in
## a hurry, presses while something moves, reduced motion, every screen size in both languages, and
## nothing that keeps drawing or stays behind.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/ui_anim.tscn


func _ready() -> void:
	_begin()
	_hud = HudScript.new()
	add_child(_hud)
	await _rest(0.8)
	Game._set_state(Game.State.TITLE)
	await _rest(0.8)
	await _controls()
	await _hurry()
	await _meanwhile()
	await _slow_game()
	await _result()
	await _idle()
	await _reduced()
	await _sizes()
	_hud.free()
	_end("ui_anim")


# --- Every control ------------------------------------------------------------------------------

func _controls() -> void:
	print("[settings by finger and by key]")
	_hud._open_overlay("settings")
	await _frames(3)
	for key: String in Rows.TOGGLES:
		if not Rows.useful(key):  # the rows of the rooms exist only with a relay address
			continue
		var row: Button = _hud.toggle_buttons[key]
		await _bring(key, row)
		var normal := _value(key)
		await _tap(row)
		var by_finger: bool = _value(key) != normal and _on_disk(key) == (not normal) and row.text == ("Kapalı" if normal else "Açık")
		var told: bool = _hud.settings_view.note.text == Rows.NOTES[key]
		row.grab_focus()
		await _key(KEY_ENTER)
		_check(by_finger and told and _value(key) == normal and _on_disk(key) == normal, "%s: finger %s, key %s, explained" % [key, not normal, normal])
	for key: String in Rows.CHOICES:
		if not Rows.useful(key):
			continue
		var buttons: Array[Button] = _hud._choice_buttons(key)
		await _bring(key, buttons[0])
		var normal: int = Game.setting(key)
		var good := true
		for i in buttons.size():
			await _tap(buttons[i])
			good = good and Game.save[key] == i and int(_on_disk(key)) == i and buttons[i].theme_type_variation == &"ChoiceOn"
		var by_finger := good
		buttons[0].grab_focus()
		await _key(KEY_ENTER)
		good = good and Game.save[key] == 0
		if buttons.size() > 1:
			await _key(KEY_RIGHT)
			await _key(KEY_ENTER)
			good = good and Game.save[key] == 1 and buttons[1].has_focus()
		await _rest(0.4)
		var bar: RefCounted = _hud.settings_view.bars[key]
		good = good and bar._plate.is_equal_approx(bar._goal()) and not bar.is_sliding()
		Game.set_setting(key, normal)
		_check(good, "%s: %d values, by finger %s, plate %s at %s, %s" % [key, buttons.size(), by_finger, bar._plate, bar._goal(), get_viewport().gui_get_focus_owner().text])
	for key: String in Rows.STEPS.keys() + Rows.COMFORT_STEPS.keys():
		var info := Rows.step_info(key)
		var extra := Rows.COMFORT_STEPS.has(key)
		var minus: Button = (_hud.comfort_minus if extra else _hud.minus_buttons)[key]
		var plus: Button = (_hud.comfort_plus if extra else _hud.plus_buttons)[key]
		await _bring(key, minus)
		var normal: float = Game.setting(key)
		await _tap(minus)
		var good := is_equal_approx(Game.setting(key), normal - info.step) and is_equal_approx(_on_disk(key), normal - info.step)
		plus.grab_focus()
		await _key(KEY_ENTER)
		good = good and is_equal_approx(Game.setting(key), normal)
		for i in 20:
			_hud._step_setting(key, -1)
		await _frames(1)
		good = good and is_equal_approx(Game.setting(key), info.min) and minus.disabled
		for i in 20:
			_hud._step_setting(key, 1)
		await _frames(1)
		good = good and is_equal_approx(Game.setting(key), info.max) and plus.disabled
		Game.set_setting(key, normal)
		_check(good, "%s: a step of %.2f each way, %.2f to %.2f" % [key, info.step, info.min, info.max])
	_hud.settings_view.show_row("language")
	await _tap(_hud.language_buttons.en)
	var english: bool = Game.save.language == "en" and _on_disk("language") == "en"
	await _tap(_hud.language_buttons.tr)
	_check(english and Game.save.language == "tr", "language")
	for i in _hud.settings_view.tabs.size():
		await _tap(_hud.settings_view.tabs[i])
		_check(_hud.settings_view.page == i and _hud.settings_view.pages[i].is_visible_in_tree(), "tab %d by finger" % (i + 1))
	_hud.close_overlay()
	await _rest(0.4)


func _value(key: String) -> bool:
	return Game.save.muted if key == "muted" else Game.setting(key)


# --- In a hurry ---------------------------------------------------------------------------------

func _hurry() -> void:
	print("[open and close in a hurry]")
	var screens := {"settings": _hud.settings_screen, "help": _hud.help_screen, "shop": _hud.shop_screen}
	for gap: int in [0, 1, 3]:
		for overlay: String in screens:
			for i in 4:
				_hud._open_overlay(overlay)
				await _frames(gap)
				_hud.close_overlay()
				await _frames(gap)
			_hud._open_overlay(overlay)
			await _rest(0.8)
			_check(screens[overlay].is_visible_in_tree() and _unsettled(screens[overlay]).is_empty(), "%s whole after hurry, %d frames apart %s" % [overlay, gap, _unsettled(screens[overlay])])
			_hud.close_overlay()
			await _rest(0.6)
			_check(not screens[overlay].visible and _hud.title_screen.visible and _unsettled(_hud.title_screen).is_empty()
					and _hud.root.find_children("Leaving*", "", false, false).is_empty(), "%s gone, title whole %s" % [overlay, _unsettled(_hud.title_screen)])


## What is still faded or out of its place although nothing moves any more.
func _unsettled(of: Control) -> Array:
	return of.find_children("*", "Control", true, false).filter(func(control: Control) -> bool:
		return control.is_visible_in_tree() and control.name != "Glow" and not control.has_node("Glow") \
				and (control.modulate.a < 0.99 or control.offset_transform_position.length() > 0.1 \
				or absf(control.offset_transform_scale.x - 1.0) > 0.01 or absf(control.scale.x - 1.0) > 0.06))


func _meanwhile() -> void:
	print("[presses while something moves]")
	_hud._open_overlay("settings")
	_hud.settings_view.turn_to(0, false)
	await _frames(1)
	_finger(_hud.toggle_buttons.shake.get_global_rect().get_center(), true)
	_finger(_hud.toggle_buttons.shake.get_global_rect().get_center(), false)
	_check(Game.setting("shake") == false, "a switch in the first frame of the opening")
	Game.set_setting("shake", true)
	await _tap(_hud.settings_view.tabs[1])
	_finger(_hud.toggle_buttons.left_handed.get_global_rect().get_center(), true)
	_finger(_hud.toggle_buttons.left_handed.get_global_rect().get_center(), false)
	_check(Game.setting("left_handed") == true, "a switch while its page slides in")
	_finger(_hud.toggle_buttons.left_handed.get_global_rect().get_center(), true)
	_finger(_hud.toggle_buttons.left_handed.get_global_rect().get_center(), false)
	_check(Game.setting("left_handed") == false, "the same one while its knob slides")
	_finger(_hud.settings_back_button.get_global_rect().get_center(), true)
	_finger(_hud.settings_back_button.get_global_rect().get_center(), false)
	_check(not _hud.settings_screen.visible, "back at once")
	_finger(_hud.settings_button.get_global_rect().get_center(), true)
	_finger(_hud.settings_button.get_global_rect().get_center(), false)
	await _frames(1)
	_check(_hud.settings_screen.visible, "and in again while it leaves")
	_hud.close_overlay()
	await _rest(0.4)


func _slow_game() -> void:
	print("[paused and slow]")
	Game.start_level()
	Engine.time_scale = 0.1
	Game.set_paused(true)
	await _rest(1.2)
	_check(get_tree().paused and _unsettled(_hud.pause_screen).is_empty(), "pause menu stands after a second at a tenth of the speed, which would need three and a half %s" % [_unsettled(_hud.pause_screen)])
	await _tap(_hud.pause_settings_button)
	await _rest(0.5)
	_check(_hud.settings_screen.visible and _unsettled(_hud.settings_screen).is_empty(), "settings too")
	_hud.close_overlay()
	Engine.time_scale = 1.0
	Game.set_paused(false)
	await _rest(0.4)


func _result() -> void:
	print("[result]")
	var stats := {"time": 95.0, "coins": 60, "friends": 5, "friends_total": 5, "medal": 2, "best_time": 95.0,
		"new_best": true, "stars": 7, "stars_best": 7, "new_stars": 7}
	Game._set_state(Game.State.WON)
	_hud.show_result(stats)
	await _frames(4)
	_check(_hud._result_show.is_running(), "stars and numbers under way")
	_finger(_hud.root.size * Vector2(0.03, 0.5), true)
	_finger(_hud.root.size * Vector2(0.03, 0.5), false)
	await _frames(1)
	_check(not _hud._result_show.is_running() and _hud.result_stars.all(func(star: Control) -> bool: return star.filled and star.scale.is_equal_approx(Vector2.ONE)),
			"a tap beside the panel shows the end")
	var texts: String = "|".join(_hud.result_screen.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	_check(texts.contains("01:35") and texts.contains("60"), "last numbers")
	_hud.show_result(stats)
	await _rest(2.6)
	_check(not _hud._result_show.is_running() and _hud.result_stars.all(func(star: Control) -> bool: return star.filled), "and it ends by itself")
	Game._set_state(Game.State.TITLE)
	await _rest(0.4)


# --- Nothing goes on ----------------------------------------------------------------------------

func _idle() -> void:
	print("[idle]")
	var counts := {}
	for control: Control in _hud.root.find_children("*", "Control", true, false):
		control.draw.connect(func() -> void: counts[control] = int(counts.get(control, 0)) + 1)
	var nodes := 0
	for round_ in 3:
		for overlay: String in ["", "settings", "help", "shop"]:
			if overlay != "":
				_hud._open_overlay(overlay)
			await _rest(1.1)
			counts.clear()
			await _rest(1.1)
			# The main button breathes, that is all.
			counts.erase(_hud.play_button)
			counts.erase(_hud.play_button.get_node("Glow").get_child(0))
			if round_ == 0:
				_check(counts.is_empty(), "%s: nothing is drawn again %s" % ["title" if overlay == "" else overlay, counts])
			if overlay != "":
				_hud.close_overlay()
		await _rest(0.6)
		if round_ == 0:
			nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	_check(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == nodes, "no node stays behind: %d" % nodes)
	_hud._open_overlay("help")
	await _rest(1.1)
	_check(get_tree().get_processed_tweens().size() == 0, "no tween runs behind a menu: %d" % get_tree().get_processed_tweens().size())
	_hud.close_overlay()
	await _rest(0.4)


func _reduced() -> void:
	print("[reduced motion]")
	Game.set_setting("reduce_motion", true)
	await _rest(0.6)
	var moved: Array[String] = []
	var watch := func(frames: int, title: String) -> void:
		for i in frames:
			await get_tree().process_frame
			for control: Control in _hud.root.find_children("*", "Control", true, false):
				if control.is_visible_in_tree() and (control.offset_transform_position != Vector2.ZERO
						or not control.offset_transform_scale.is_equal_approx(Vector2.ONE) or not control.scale.is_equal_approx(Vector2.ONE)):
					moved.append("%s: %s" % [title, control])
	for overlay: String in ["settings", "help", "shop"]:
		_hud._open_overlay(overlay)
		await watch.call(12, overlay)
		if overlay == "settings":
			_hud.settings_view.turn_to(1)
			await watch.call(6, "tab")
			_hud.toggle_buttons.left_handed.pressed.emit()
			_check(not _hud.toggle_buttons.left_handed.is_sliding(), "the knob is there at once")
			_hud.size_buttons[2].pressed.emit()
			_check(not _hud.settings_view.bars.button_size.is_sliding(), "the highlight is there at once")
			await watch.call(6, "controls")
		_hud.close_overlay()
		await watch.call(10, "closing " + overlay)
	_hud._step_animal(1)
	await watch.call(6, "animal")
	_check(moved.is_empty(), "nothing moves %s" % [moved.slice(0, 6)])
	Game.save.merge(Game.SETTING_DEFAULTS.duplicate(true), true)
	Game.apply_settings()
	await _rest(0.4)


# --- Every size ---------------------------------------------------------------------------------

func _sizes() -> void:
	print("[sizes]")
	for screen: Array in SCREENS:
		await _screen(screen)
		for language: String in ["tr", "en"]:
			Game.set_setting("language", language)
			await _frames(3)
			var title := "%s %s" % [screen[0], language]
			var problems: Array[String] = []
			_hud._open_overlay("settings")
			await _rest(0.5)
			for i in Rows.PAGES.size():
				_hud.settings_view.turn_to(i, false)
				await _frames(4)
				problems.append_array(_look(_hud.settings_panel, "page %d" % (i + 1)))
			_hud.settings_view.show_row("reset_all")
			for kind: String in ["reset_all", "erase_progress"]:
				_hud.settings_action(kind)
				await _rest(0.5)
				problems.append_array(_look(_hud.confirm_card.panel, kind))
				if kind == "erase_progress":
					_hud.confirm_card.yes_button.pressed.emit()
					await _rest(0.5)
					problems.append_array(_look(_hud.confirm_card.panel, "sure"))
				_hud.close_overlay()
			_hud.settings_action("place_buttons")
			await _frames(4)
			problems.append_array(_look(_hud.place_view, "place"))
			_hud.close_overlay()
			_hud.close_overlay()
			for overlay: String in ["help", "shop"]:
				_hud._open_overlay(overlay)
				await _rest(0.6)
				problems.append_array(_look(_hud.help_screen if overlay == "help" else _hud.shop_screen, overlay))
				_hud.close_overlay()
			Game.start_level()
			Game.set_paused(true)
			await _rest(0.5)
			problems.append_array(_look(_hud.pause_screen, "pause"))
			Game.set_paused(false)
			Game._set_state(Game.State.WON)
			_hud.show_result({"time": 754.0, "coins": 1234, "friends": 5, "friends_total": 5, "medal": 2,
					"best_time": 754.0, "new_best": true, "stars": 7, "stars_best": 7, "new_stars": 7})
			await _rest(1.4)
			problems.append_array(_look(_hud.result_screen, "result"))
			Game._set_state(Game.State.TITLE)
			await _rest(0.8)
			problems.append_array(_look(_hud.title_screen, "title"))
			_check(problems.is_empty(), "%s %s" % [title, problems])


## Outside the safe area, cut, or two buttons on one another.
func _look(of: Control, title: String) -> Array[String]:
	var out: Array[String] = []
	var room: Rect2 = _hud.root.get_global_rect().grow(0.5)
	var scroll: ScrollContainer = _hud.wardrobe.scroll if of == _hud.shop_screen else _hud.settings_view.scroll
	var buttons: Array[Control] = []
	for control: Control in of.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		var words: String = control.tr(control.text).left(24)
		var rect := control.get_global_rect()
		var rolls := scroll.is_ancestor_of(control)
		if rolls:
			rect.position.y = scroll.global_position.y  # it can be scrolled to
			rect.size.y = minf(rect.size.y, scroll.size.y)
		if not room.encloses(rect):
			out.append("%s: '%s' outside %s of %s" % [title, words, rect, room])
		var need := control.get_minimum_size()
		if control is Label and control.autowrap_mode != TextServer.AUTOWRAP_OFF:
			need.x = 0.0
			if control.get_visible_line_count() < control.get_line_count():
				out.append("%s: '%s' lines hidden" % [title, words])
		if need.x > control.size.x + 0.5 or need.y > control.size.y + 0.5:
			out.append("%s: '%s' cut, %s of %s" % [title, words, control.size, need])
		if control is Button and not rolls:
			for other in buttons:
				if other.get_global_rect().grow(-0.5).intersects(control.get_global_rect()):
					out.append("%s: '%s' on '%s'" % [title, words, other.text])
			buttons.append(control)
	return out
