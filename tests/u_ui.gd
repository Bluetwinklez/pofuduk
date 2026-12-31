extends Node
## Every screen on two phone sizes: opens, closes, nothing outside or on top of another, no cut or
## tiny text; the settings of round 7 (saved, loaded, applied); the gate card; button animation.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/u_ui.tscn

const HudScript := preload("res://scripts/hud.gd")
const HubScript := preload("res://scripts/levels/level_hub.gd")
const PHONES: Array[Vector2i] = [Vector2i(844, 390), Vector2i(667, 375)]
## Text sizes on the glass of an 844x390 phone are canvas sizes times this.
const POINTS := 390.0 / 720.0

var _fails := 0
var _hud: CanvasLayer
var _file := ""
var _had_file := false


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_had_file = FileAccess.file_exists(Game.SAVE_PATH)
	if _had_file:
		_file = FileAccess.get_file_as_string(Game.SAVE_PATH)
	var saved := Game.save.duplicate(true)
	Game.save.merge({"level": "forest", "character": "chick", "hat": "", "hats": ["cap"], "face": "", "neck": "", "back": "", "accs": [], "bank": 12345, "hub_coins": 0, "level_coins": {}, "goals": {}}, true)
	Game.save.merge(Game.SETTING_DEFAULTS, true)
	Game.save.levels = {
		"meadow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 5},
		"forest": {"best_time": 200.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7, "treasures": 0}}
	for hub: bool in [false, true]:
		Game.in_hub = hub
		Game.reset_run()
		for i in 5:
			Game.register_friend()
		_hud = HudScript.new()
		add_child(_hud)
		for phone in PHONES:
			get_window().size = phone
			await _frames(6)
			print("[%s %s] canvas %s" % ["village" if hub else "level", phone, _hud.root.size])
			if hub:
				await _village_screens()
			else:
				await _level_screens()
		if not hub:
			await _settings()
			await _shop()
			await _stick()
			await _animation()
		get_tree().paused = false
		_hud.free()
	await _near_gates()

	Game.in_hub = false
	Game.reset_run()
	Game.save = saved
	Game.apply_settings()
	if _had_file:
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(_file)
	else:
		Game.erase_save_files()
	print("RESULT u_ui: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


# --- Screens ------------------------------------------------------------------------------------

func _level_screens() -> void:
	Game._set_state(Game.State.TITLE)
	await _look("title", [_hud.title_screen, _hud.wallet])
	Game.set_character("penguin")
	await _look("title with a locked animal", [_hud.title_screen, _hud.wallet])
	Game.cancel_preview()
	await _overlays([_hud.shop_button, _hud.settings_button, _hud.help_button], _hud.title_screen)
	Game.start_level()
	Game.coins = 1234
	Game.coins_changed.emit(1234)
	Game.time = 754.0
	Game.seconds_changed.emit(754)
	Game.toast.emit("Bütün arkadaşlar kurtuldu! ★")
	for left: bool in [false, true]:
		for size in 3:
			Game.save.left_handed = left
			Game.save.button_size = size
			Game.settings_changed.emit()
			await _look("playing, left-handed %s, buttons %d" % [left, size], [_hud.top_bar, _hud.toast_panel, _hud.touch])
	Game.save.left_handed = false
	Game.save.button_size = 1
	Game.settings_changed.emit()
	Game.set_paused(true)
	await _look("pause", [_hud.pause_screen])
	await _overlays([_hud.pause_settings_button, _hud.pause_help_button], _hud.pause_screen)
	Game.set_paused(false)
	_check(not _hud.pause_screen.visible and _hud.top_bar.visible, "pause closes")
	_hud.show_result({"time": 754.0, "coins": 1234, "friends": 5, "friends_total": 5, "medal": 2,
			"best_time": 754.0, "new_best": true, "stars": 7, "stars_best": 7, "new_stars": 7})
	await _ticks(150)
	await _look("result", [_hud.result_screen])
	Game._set_state(Game.State.PLAYING)
	_check(not _hud.result_screen.visible, "result closes")


func _village_screens() -> void:
	Game.start_level()
	for left: bool in [false, true]:
		for size in 3:
			Game.save.left_handed = left
			Game.save.button_size = size
			Game.settings_changed.emit()
			Game.gate_near.emit("forest")
			await _look("gate card, left-handed %s, buttons %d" % [left, size], [_hud.top_bar, _hud.touch, _hud.wallet])
	Game.save.left_handed = false
	Game.save.button_size = 1
	Game.settings_changed.emit()
	_check(_hud.gate_card.is_visible_in_tree() and _hud.gate_name.text == "Mantar Ormanı" and _hud.gate_treasure_label.text == "0/3"
			and _hud.gate_best.text == "En iyi süre: 03:20.0  •  Gümüş", "card: %s, %s" % [_hud.gate_name.text, _hud.gate_best.text])
	Game.gate_near.emit("desert")
	_check(_hud.gate_best.text == "Henüz bitmedi" and not _hud.gate_stars[0].filled, "card of a level not played yet")
	Game.gate_near.emit("")
	_check(not _hud.gate_card.visible, "card goes away")
	for menu: String in ["animals", "shop"]:
		Game.open_hub_menu(menu)
		if menu == "animals":
			Game.set_character("penguin")
		await _look("village " + menu, [_hud.title_screen if menu == "animals" else _hud.shop_screen, _hud.wallet])
		_hud.close_overlay()
		await _frames()
		_check(Game.is_playing() and not _hud.title_screen.visible and not _hud.shop_screen.visible, "%s closes" % menu)
	Game.set_paused(true)
	await _look("village pause", [_hud.pause_screen])
	Game.set_paused(false)


func _overlays(openers: Array, behind: Control) -> void:
	for opener: Button in openers:
		opener.pressed.emit()
		var screens: Array = [_hud.shop_screen, _hud.settings_screen, _hud.help_screen].filter(func(s: Control) -> bool: return s.visible)
		_check(screens.size() == 1 and not behind.visible, "'%s' opens one screen" % opener.text)
		await _look("  " + opener.text, screens + ([_hud.wallet] if _hud.wallet.visible else []))
		_hud.close_overlay()
		await _frames()
		_check(behind.visible and not screens[0].visible, "'%s' closes" % opener.text)


## Checks what is visible under these nodes.
func _look(what: String, tops: Array) -> void:
	await _ticks(30)
	var problems: Array[String] = []
	var view := get_viewport().get_visible_rect()
	var seen: Array[Control] = []
	for top: Control in tops:
		_collect(top, seen)
	if seen.size() < 3:
		problems.append("only %d controls" % seen.size())
	# Rows of the settings that are scrolled away are clipped: they cover nothing.
	var list: ScrollContainer = _hud.settings_view.scroll
	seen = seen.filter(func(control: Control) -> bool:
		return not list.is_ancestor_of(control) or list.get_global_rect().grow(1.0).encloses(control.get_global_rect()))
	for i in seen.size():
		var control := seen[i]
		var rect := control.get_global_rect()
		if _hud.wardrobe.scroll.is_ancestor_of(control):
			continue  # Wardrobe checks the clipped grid by focusing each cell.
		if not view.grow(0.5).encloses(rect):
			problems.append("%s outside %s" % [_name(control), rect])
		elif not control is Label and (rect.position.x < 45.0 or rect.end.x > view.size.x - 45.0):
			problems.append("%s in the notch %s" % [_name(control), rect])
		for k in range(i + 1, seen.size()):
			if _hud.wardrobe.scroll.is_ancestor_of(seen[k]):
				continue
			if rect.grow(-4.0).intersects(seen[k].get_global_rect().grow(-4.0)):
				problems.append("%s on %s" % [_name(control), _name(seen[k])])
	for top: Control in tops:
		for label: Label in top.find_children("*", "Label", true, false):
			if label.is_visible_in_tree():
				_text(label, problems)
		for button: Button in top.find_children("*", "Button", true, false):
			if button.is_visible_in_tree() and button.text != "":
				# A name that may wrap has to fit word by word; its height is in the minimum size.
				var parts := [button.text] if button.autowrap_mode == TextServer.AUTOWRAP_OFF else Array(button.atr(button.text).split(" "))
				var wide := 0.0
				for part: String in parts:
					wide = maxf(wide, button.get_theme_font("font").get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x)
				if wide > button.size.x - 8.0 or button.get_combined_minimum_size().x > maxf(button.custom_minimum_size.x, 1.0) + 0.5:
					problems.append("'%s' too wide: %.0f in %s" % [button.text, wide, button.size])
				if button.get_theme_font_size("font_size") * POINTS < 11.0:
					problems.append("'%s' too small" % button.text)
	_check(problems.is_empty(), "%s: %d controls %s" % [what, seen.size(), problems])


func _text(label: Label, problems: Array[String]) -> void:
	var need := label.get_minimum_size()
	if label.autowrap_mode != TextServer.AUTOWRAP_OFF:
		need = Vector2(0, label.get_line_count() * label.get_line_height())
		if label.get_visible_line_count() < label.get_line_count():
			problems.append("'%s' has hidden lines" % label.text)
	if need.x > label.size.x + 0.5 or need.y > label.size.y + 0.5:
		problems.append("'%s' cut: needs %s, has %s" % [label.text, need, label.size])
	if label.get_theme_font_size("font_size") * POINTS < 11.0:
		problems.append("'%s' too small" % label.text)


## Buttons, texts, drawn icons and touch discs, each without what is inside it.
func _collect(node: Node, out: Array[Control]) -> void:
	var control := node as Control
	if control and not control.is_visible_in_tree():
		return
	if control == _hud.touch.stick_knob:
		return
	if control and control != _hud.shop_screen and (control is BaseButton or control is Label or control.get_script() != null and control != _hud.touch):
		out.append(control)
		return
	for child in node.get_children():
		_collect(child, out)


func _name(control: Control) -> String:
	return "'%s'" % control.text if control is Label or control is Button and control.text != "" else String(control.name)


# --- Settings -----------------------------------------------------------------------------------

func _settings() -> void:
	print("[settings]")
	Game._set_state(Game.State.TITLE)
	_hud.settings_button.pressed.emit()
	await _ticks(20)
	for key: String in ["shake", "cam_assist", "left_handed", "fixed_stick", "invert_x", "invert_y"]:
		await _tap(_hud.settings_view.tabs[_hud.Rows.page_of(key)])
		var normal: bool = Game.SETTING_DEFAULTS[key]
		var button: Button = _hud.toggle_buttons[key]
		_check(Game.setting(key) == normal and button.text == ("Açık" if normal else "Kapalı"), "%s starts %s" % [key, normal])
		await _tap(button)
		_check(Game.save[key] == not normal and _on_disk(key) == not normal and button.text == ("Kapalı" if normal else "Açık"), "%s switched and saved" % key)
		Game.save[key] = normal
		Game._load()
		_check(typeof(Game.save[key]) == TYPE_BOOL and Game.save[key] == not normal, "%s comes back from the file" % key)
	for key: String in ["left_handed", "fixed_stick", "invert_x", "invert_y"]:
		Game.save[key] = false
	Game.settings_changed.emit()
	await _tap(_hud.settings_controls_tab)
	await _frames()
	var touch: Control = _hud.touch
	var discs: Array = touch.buttons.values() + [touch.stick_base]
	var right: Array = discs.map(func(d: Control) -> Vector2: return d.position + d.size * 0.5)
	await _tap(_hud.toggle_buttons.left_handed)
	var mirrored := true
	for i in discs.size():
		var now: Vector2 = discs[i].position + discs[i].size * 0.5
		mirrored = mirrored and now.is_equal_approx(Vector2(touch.size.x - right[i].x, right[i].y))
	_check(mirrored, "left-handed: stick and buttons mirrored")
	await _tap(_hud.toggle_buttons.left_handed)
	var widths: Array[float] = []
	for i in 3:
		await _tap(_hud.size_buttons[i])
		_check(Game.save.button_size == i and int(_on_disk("button_size")) == i and _hud.size_buttons[i].theme_type_variation == &"ChoiceOn", "button size %d chosen and saved" % i)
		widths.append(touch.buttons[&"jump"].size.x)
	_check(widths[0] < widths[1] * 0.9 and widths[2] > widths[1] * 1.1 and absf(widths[1] * get_window().size.x / touch.get_viewport_rect().size.x - 80.0) < 0.5, "jump button sizes %s" % [widths])
	Game.save.button_size = 1
	Game._load()
	_check(typeof(Game.save.button_size) == TYPE_INT and Game.save.button_size == 2, "button size comes back from the file")
	await _tap(_hud.size_buttons[1])
	Game.set_setting("button_size", 9)
	_check(Game.save.button_size == 2, "size is limited")
	Game.set_setting("button_size", 1)
	_hud.close_overlay()


## Both pages of the shop: browse everything, buy, wear, take off, save.
func _shop() -> void:
	print("[shop]")
	Game._set_state(Game.State.TITLE)
	_check(Game.HATS.size() == 42 and Game.ACCS.size() == 43, "%d hats, %d accessories with the empty ones" % [Game.HATS.size(), Game.ACCS.size()])
	for item: Dictionary in Game.HATS.slice(1) + Game.ACCS.slice(1):
		var path := "res://models/%s_%s.glb" % ["acc" if item in Game.ACCS else "hat", item.id]
		if not ResourceLoader.exists(path) or item.price < 40 or item.price > 400:
			_check(false, "%s: model or price %d" % [path, item.price])
	_hud.shop_button.pressed.emit()
	for page: Button in _hud.wardrobe.tabs:
		await _tap(page)
		_check(page.theme_type_variation == &"ChoiceOn", "page '%s'" % page.text)
		for poor: bool in [false, true]:
			Game.save.bank = 0 if poor else 12345
			_hud.wardrobe.refresh()
			await _look("  %s, poor %s" % [page.text, poor], [_hud.shop_screen, _hud.wallet])
	await _tap(_hud.wardrobe.tabs[2])
	Game.save.bank = 100
	await _tap(_hud.wardrobe.cell_for("bowtie"))
	_check(Game.wear_id("neck") == "bowtie" and Game.owns_acc("bowtie") and Game.bank() == 50
			and Game.hat_id() == "", "bought and worn, wallet %d" % Game.bank())
	_check(_on_disk("neck") == "bowtie" and _on_disk("accs") == ["bowtie"], "accessory saved")
	_check(not Game.buy_acc("bowtie") and not Game.buy_acc("cape") and not Game.buy_acc("nothing"), "not twice, not too expensive, not unknown")
	Game.set_acc("cape")
	_check(Game.wear_id("neck") == "bowtie" and Game.wear_id("back") == "", "only what is owned is worn")
	await _tap(_hud.wardrobe.cell_for(""))
	_check(Game.wear_id("neck") == "" and Game.owns_acc("bowtie"), "taken off")
	# A save from before the accessories.
	var before: Dictionary = Game.save.duplicate(true)
	for key: String in ["face", "neck", "back", "accs"]:
		before.erase(key)
	FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(before))
	Game.save.neck = ""
	Game.save.accs = []
	Game._load()
	_check(Game.acc_id() == "" and Game.save.accs.is_empty() and Game.owns_hat("cap"), "old save loads without accessories")
	_check(Game.SAVE_PATH.ends_with("_test.json"), "tests have a save file of their own")
	Game.save.bank = 12345
	_hud.close_overlay()


func _on_disk(key: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH)).get(key)


## The stick appears under the thumb inside its half, stays within its radius and goes home.
func _stick() -> void:
	print("[stick]")
	var touch: Control = _hud.touch
	Game.start_level()
	for left: bool in [false, true]:
		Game.save.left_handed = left
		Game.settings_changed.emit()
		await _frames()
		var home: Vector2 = touch.stick_base.position
		var spot := Vector2(touch.size.x * (0.52 if left else 0.48), touch.size.y * 0.5)
		touch._touch_down(0, spot)
		_check((touch.stick_base.position + touch.stick_base.size * 0.5).is_equal_approx(spot), "stick under the thumb, left-handed %s" % left)
		touch._touch_move(0, spot + Vector2(400, 0))
		var knob: Vector2 = touch.stick_knob.position + touch.stick_knob.size * 0.5
		_check(is_equal_approx(knob.distance_to(touch.stick_base.position + touch.stick_base.size * 0.5), touch.stick_radius())
				and knob.is_equal_approx(spot + Vector2(400, 0)) and Input.is_action_pressed(&"move_right"), "knob under the thumb, base follows within the radius")
		touch._touch_up(0, spot, false)
		_check(touch.stick_base.position.is_equal_approx(home) and not Input.is_action_pressed(&"move_right"), "stick goes home")
		touch._touch_down(0, Vector2(touch.size.x - spot.x, spot.y))
		_check(touch.stick_base.position.is_equal_approx(home), "the other half moves the camera")
		touch.release_all()
	Game.save.left_handed = false
	Game.settings_changed.emit()


func _animation() -> void:
	print("[buttons]")
	Game._set_state(Game.State.TITLE)
	await _ticks(20)
	var button: Button = _hud.shop_button
	var at: Vector2 = get_viewport().get_final_transform() * button.get_global_rect().get_center()
	_touch(at, true)
	await _ticks(10)
	_check(is_equal_approx(button.scale.x, 0.92), "pressed button at %.2f" % button.scale.x)
	_touch(at, false)
	await _ticks(30)
	_check(_hud.shop_screen.visible and is_equal_approx(button.scale.x, 1.0), "released button at %.2f" % button.scale.x)
	_hud.close_overlay()
	await _ticks(20)
	_check(is_equal_approx(button.scale.x, 1.0) and button.has_focus(), "after a touch the focus does not show, %.2f" % button.scale.x)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_LEFT_SHOULDER
	pad.pressed = true
	get_viewport().push_input(pad, true)
	await _ticks(20)
	_check(is_equal_approx(button.scale.x, 1.05) and button.has_focus(), "with a pad the focused button stands out, %.2f" % button.scale.x)


# --- Village ------------------------------------------------------------------------------------

func _near_gates() -> void:
	print("[gates]")
	Game.in_hub = true
	Game.reset_run()
	var told: Array[String] = []
	var listen := func(id: String) -> void: told.append(id)
	Game.gate_near.connect(listen)
	var hub: Node3D = HubScript.new()
	add_child(hub)
	var body := Node3D.new()
	add_child(body)
	body.position = hub.SPAWN
	Game.player = body
	Game.start_level()
	await _frames()
	_check(told.is_empty(), "no card at the start")
	for gate: Node3D in hub.portals:
		body.position = gate.spot.global_position
		await _frames()
	body.position = hub.SPAWN
	await _frames()
	var ids: Array = Game.LEVELS.map(func(entry: Dictionary) -> String: return entry.id)
	_check(told == ids + [""], "gates tell the card: %s" % [told])
	Game.gate_near.disconnect(listen)
	# Sign texts by distance, side and state.
	var eye := Camera3D.new()
	add_child(eye)
	eye.make_current()
	for label: Label3D in hub.signs:
		# The goal board's writing comes close by; from afar only its heading shows.
		if label == hub.goal_board.texts:
			var seen: Array[bool] = []
			for metres: float in [8.0, 4.0]:
				eye.global_position = label.global_transform.orthonormalized() * Vector3(0, 0, metres)
				await _frames()
				seen.append_array([label.visible, hub.goal_board.heading.visible])
			_check(seen == [false, true, true, false], "goal board: heading far, full text near %s" % [seen])
			continue
		var shown: Array[bool] = []
		for offset: Vector3 in [Vector3(0, 0, 8), Vector3(0, 0, 1.2), Vector3(0, 0, -5), Vector3(8, 0, 0.5), Vector3(0, 0, 60)]:
			eye.global_position = label.global_transform.orthonormalized() * offset
			await _frames()
			shown.append(label.visible)
		_check(shown == [true, false, false, false, false], "sign '%s': front, close, behind, side, far %s" % [label.text, shown])
	Game._set_state(Game.State.TITLE)
	await _frames()
	_check(hub.hanging_signs.size() == 2 and hub.hanging_signs.all(func(label: Label3D) -> bool: return not label.visible), "stall and tent signs hidden in menus")
	hub.free()
	body.free()
	eye.free()


# --- Helpers ------------------------------------------------------------------------------------

func _tap(control: Control) -> void:
	var at: Vector2 = get_viewport().get_final_transform() * control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		_touch(at, pressed)
		await _frames()


func _touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _frames(count := 3) -> void:
	for i in count:
		await get_tree().process_frame


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("ok   " if ok else "FAIL ", text)
