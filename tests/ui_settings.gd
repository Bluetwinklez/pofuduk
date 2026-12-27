extends "res://tests/ui_base.gd"
## The detailed settings: what each new one really does, old and broken save files, the resets,
## deleting the progress (cancel, back, confirm) and moving the touch buttons on every screen.
## Works on the test save only.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/ui_settings.tscn

const Places := preload("res://scripts/ui/touch_places.gd")
const Haptics := preload("res://scripts/haptics.gd")
const Motion := preload("res://scripts/motion.gd")
const Perf := preload("res://scripts/perf.gd")

const NEW: Array[String] = ["landing_ring", "show_clock", "stick_size", "haptic_strength", "pad_rest", "sensitivity_y",
	"cam_distance", "auto_quality", "fps_limit", "shadows", "particles", "show_fps", "master", "ui_sound", "button_places"]
const PROGRESS := {"bank": 777, "hats": ["cap"], "hat": "cap", "accs": ["cape"], "level_coins": {"meadow": [9, 60]},
	"levels": {"meadow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 5}}}

var _main: Node


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_begin()
	# Deleting the progress builds the current scene again: that must be the game, not this test.
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	await _build()
	_defaults()
	await _files()
	await _effects()
	await _resets()
	await _erase()
	await _placing()
	tree.current_scene.free()
	_end("ui_settings")


func _build() -> void:
	get_tree().change_scene_to_file("res://main.tscn")
	await _built()


func _built() -> void:
	await _rest(0.6)
	_main = get_tree().current_scene
	_hud = _main.get_node("Hud")


# --- Values -------------------------------------------------------------------------------------

func _defaults() -> void:
	print("[as before]")
	var touch: Control = _hud.touch
	_check(Engine.max_fps == 0 and Sfx.music_volume == 1.0 and Sfx.sound_volume == 1.0 and Sfx.ui_volume == 1.0
			and Motion.count(30) == 30 and is_equal_approx(_main.get_node("CameraRig")._reach(), 6.5)
			and touch.places.is_empty() and touch._spots == touch._usual_spots(), "the new settings change nothing by themselves")
	var on_pages: Array = []
	for page: Dictionary in Rows.PAGES:
		on_pages.append_array(page.rows)
	var missing: Array = Game.SETTING_DEFAULTS.keys().filter(func(key: String) -> bool: return key != "button_places" and key not in on_pages)
	_check(missing.is_empty(), "every setting has a row %s" % [missing])
	_check(on_pages.all(func(key: String) -> bool: return Rows.NOTES.has(key) and (Rows.ICONS.has(key) or Rows.ACTIONS.has(key))), "every row has an icon and an explanation")


func _files() -> void:
	print("[files]")
	# A file from before these settings.
	var old := Game.save.duplicate(true)
	for key in NEW:
		old.erase(key)
	old.merge({"sensitivity": 1.6, "quality": 2, "left_handed": true, "bank": 321, "music": 0.4}, true)
	_load(old)
	_check(Game.save.sensitivity == 1.6 and Game.save.quality == 2 and Game.save.left_handed and Game.save.bank == 321
			and is_equal_approx(Game.save.music, 0.4), "an old file keeps what it had")
	_check(NEW.all(func(key: String) -> bool: return Game.save[key] == Game.SETTING_DEFAULTS[key]), "and gets the defaults for the rest")
	# Rubbish of every kind.
	var rubbish: Array = [
		{"stick_size": 99, "pad_rest": -4.0, "fps_limit": -7, "particles": 5, "cam_distance": 12, "sensitivity_y": 100.0, "master": 9.0, "ui_sound": -1.0},
		{"stick_size": "x", "pad_rest": [], "fps_limit": {}, "particles": null, "shadows": "no", "show_fps": 3, "button_places": "here"},
		{"button_places": {"jump": [1], "roll": ["a", 2], "stick": 4, "attack": [1e300, -1e300], "other": [1, 1]}},
		{"button_places": [1, 2]},
	]
	for bad: Dictionary in rubbish:
		var file := old.duplicate(true)
		file.merge(bad, true)
		_load(file)
		Game.apply_settings()
		await _frames(2)
		var good := true
		for key in NEW:
			good = good and typeof(Game.save[key]) == typeof(Game.SETTING_DEFAULTS[key]) and Game.save[key] == Game._clean_setting(key, Game.save[key])
		var touch: Control = _hud.touch
		good = good and _apart(touch) == "" and Engine.max_fps in Game.FPS_LIMITS
		_check(good, "%s" % [bad])
	Game.set_setting("button_places", {"jump": [-40.0, -30.0]})
	_check(_on_disk("button_places") == {"jump": [-40.0, -30.0]}, "places are in the file")
	_fresh_settings()


func _load(data: Dictionary) -> void:
	FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(data))
	Game.save.merge(Game.SETTING_DEFAULTS.duplicate(true), true)
	Game._load()


func _fresh_settings() -> void:
	Game.save.merge(Game.SETTING_DEFAULTS.duplicate(true), true)
	Game.apply_settings()


# --- What they do -------------------------------------------------------------------------------

func _effects() -> void:
	print("[effects]")
	Game.start_level()
	await _rest(0.4)
	var rig: Node3D = _main.get_node("CameraRig")
	var touch: Control = _hud.touch

	_check(_hud.time_label.is_visible_in_tree() and not _hud.fps_label.is_visible_in_tree(), "clock shown, frame counter not")
	Game.set_setting("show_clock", false)
	Game.set_setting("show_fps", true)
	await _rest(0.8)
	_check(not _hud.time_label.is_visible_in_tree() and _hud.fps_label.is_visible_in_tree() and _hud.fps_label.text.get_slice("\n", 0).ends_with(" FPS"), "and the other way round: %s" % _hud.fps_label.text)
	_check(not _hud.fps_label.get_global_rect().intersects(_hud.pause_button.get_global_rect()), "beside the pause button")
	Game.set_setting("show_fps", false)
	_check(_hud._fps_timer.is_stopped(), "no counting while it is hidden")
	Game.set_setting("show_clock", true)

	var limits: Array[int] = []
	for i in 3:
		Game.set_setting("fps_limit", i)
		limits.append(Engine.max_fps)
	_check(limits == [30, 60, 0], "frame limits %s" % [limits])

	var sun: DirectionalLight3D = get_tree().get_first_node_in_group("sun")
	Game.set_setting("shadows", false)
	var off := not sun.shadow_enabled
	Game.set_setting("shadows", true)
	_check(off and sun.shadow_enabled, "shadows of the sun")
	Game.set_setting("particles", 0)
	_check(Motion.count(30) == 15, "half the particles")
	Game.set_setting("particles", 1)

	Game.set_setting("master", 0.5)
	Game.set_setting("music", 0.6)
	Game.set_setting("sound", 0.8)
	Game.set_setting("ui_sound", 0.5)
	_check(is_equal_approx(Sfx.music_volume, 0.3) and is_equal_approx(Sfx.sound_volume, 0.4) and is_equal_approx(Sfx.ui_volume, 0.5), "volumes %.2f %.2f %.2f" % [Sfx.music_volume, Sfx.sound_volume, Sfx.ui_volume])
	_fresh_settings()
	Game.set_muted(false)
	_hud._open_overlay("settings")
	_hud.settings_view.show_row("muted")
	await _frames(3)
	_hud.toggle_buttons.muted.pressed.emit()
	_check(Sfx.muted and _on_disk("muted") == true and _hud.toggle_buttons.muted.text == "Açık", "everything muted")
	_hud.toggle_buttons.muted.pressed.emit()
	_check(not Sfx.muted and _hud.toggle_buttons.muted.text == "Kapalı", "and back")
	_hud.close_overlay()

	var arms: Array[float] = []
	for i in 3:
		Game.set_setting("cam_distance", i)
		await _frames(150)
		arms.append(rig.camera.global_position.distance_to(Game.player.global_position))
	_check(arms[0] < arms[1] - 0.35 and arms[1] < arms[2] - 0.5, "camera distance %s" % [arms])
	_fresh_settings()

	var turns: Array[float] = []
	for factor: float in [1.0, 0.5]:
		Game.set_setting("sensitivity_y", factor)
		rig.pitch = -0.4
		var yaw: float = rig.yaw
		Game.look_input.emit(Vector2(20, 20))
		turns.append(rig.pitch + 0.4)
		turns.append(rig.yaw - yaw)
	_check(is_equal_approx(turns[2], turns[0] * 0.5) and absf(turns[3] - turns[1]) < 0.0001, "vertical speed alone %s" % [turns])

	var sticks: Array[float] = []
	for i in 3:
		Game.set_setting("stick_size", i)
		sticks.append(touch.stick_base.size.x)
	_check(is_equal_approx(sticks[0], sticks[1] * 0.82) and is_equal_approx(sticks[2], sticks[1] * 1.2), "stick size %s" % [sticks])

	var shakes: Array = []
	var backend := Haptics.backend
	Haptics.backend = func(msec: int, power: float) -> void: shakes.append([msec, power])
	for i in 3:
		Game.set_setting("haptic_strength", i)
		Haptics._last = -1000
		Haptics.tap(&"goal")
	Haptics.backend = backend
	_check(shakes.size() == 3 and shakes[1] == [40, 0.8] and shakes[0][0] < 40 and shakes[0][1] < 0.8 and shakes[2][0] > 40 and shakes[2][1] > 0.8, "vibration %s" % [shakes])

	await _auto()
	await _ring()
	_fresh_settings()


func _auto() -> void:
	var perf: Node = _main.get_node("Perf")
	var lowered: Array[int] = []
	for auto: bool in [true, false]:
		Game.set_setting("auto_quality", auto)
		Game.set_setting("quality", 2)
		await _frames(2)
		perf.manual = false
		perf._pause_left = 0.0
		perf._clear_window()
		for i in 900:
			perf.feed(0.05)
		lowered.append(int(Game.setting("quality")))
	_check(lowered[0] < 2 and lowered[1] == 2, "a slow game lowers the quality only when it may: %s" % [lowered])
	Game.set_setting("auto_quality", true)
	_check(not perf.manual, "turned on again it works again")


func _ring() -> void:
	var ring: Node3D = Game.player.find_children("*", "Node3D", true, false).filter(func(node: Node) -> bool:
		return node.get_script() and node.get_script().resource_path.ends_with("landing_ring.gd"))[0]
	var seen: Array[bool] = []
	for on: bool in [true, false]:
		Game.set_setting("landing_ring", on)
		Game.player.global_position = Game.checkpoint.origin + Vector3.UP * 5.0
		var any := false
		for i in 20:
			await get_tree().physics_frame
			any = any or ring.visible
		seen.append(any)
	_check(seen == [true, false], "landing ring %s" % [seen])


# --- Back to the start --------------------------------------------------------------------------

func _resets() -> void:
	print("[resets]")
	Game._set_state(Game.State.TITLE)
	_hud._open_overlay("settings")
	for i in Rows.PAGES.size() - 1:
		_all_different()
		_hud.settings_view.turn_to(i, false)
		await _frames(3)
		await _tap(_hud.settings_view.reset_button)
		var keys: Array = _hud.settings_view._page_settings()
		var wrong: Array = []
		for key: String in Game.SETTING_DEFAULTS:
			if key != "language" and (Game.save[key] == Game.SETTING_DEFAULTS[key]) != (key in keys):
				wrong.append(key)
		_check(wrong.is_empty() and Game.save.muted == (i != 4), "page %d resets its own settings only %s" % [i + 1, wrong])
	_hud.settings_view.turn_to(5, false)
	_check(_hud.settings_view.reset_button.disabled, "nothing to reset on the last page")
	_all_different()
	await _frames(3)
	Game.save.bank = 777
	await _tap(_hud.settings_view.actions.reset_all)
	await _rest(0.4)
	_check(_hud.confirm_card.screen.visible and _hud.confirm_card.no_button.has_focus(), "asked, the focus is on cancel")
	await _key(KEY_ENTER)
	await _frames(5)
	_check(_hud.settings_screen.visible and not _hud.confirm_card.screen.visible and Game.save.quality == 0 and _hud.settings_view.page == 5, "cancel changes nothing and leads back")
	_check(_hud.settings_view.actions.reset_all.has_focus(), "the focus is on the row again: %s" % get_viewport().gui_get_focus_owner().text)
	await _tap(_hud.settings_view.actions.reset_all)
	await _tap(_hud.confirm_card.yes_button)
	_check(Game.SETTING_DEFAULTS.keys().all(func(key: String) -> bool: return Game.save[key] == Game.SETTING_DEFAULTS[key]) and not Game.save.muted and Game.save.bank == 777,
			"all settings as they came, the coins stay")
	_hud.close_overlay()


func _all_different() -> void:
	for key: String in Game.SETTING_DEFAULTS:
		var value: Variant = Game.SETTING_DEFAULTS[key]
		match typeof(value):
			TYPE_BOOL: value = not value
			TYPE_INT: value = 0 if value > 0 else 1
			TYPE_FLOAT: value = 0.3 if key == "pad_rest" else 0.6
			TYPE_DICTIONARY: value = {"jump": [-40.0, -30.0]}
			_: value = "tr"
		Game.save[key] = value
	Game.set_muted(true)
	Game.apply_settings()


func _erase() -> void:
	print("[deleting the progress]")
	Game.save.merge(PROGRESS.duplicate(true), true)
	Game.save.merge({"sensitivity": 1.6, "left_handed": true, "button_places": {"jump": [-40.0, -30.0]}}, true)
	Game._save()
	Game._save()  # the backup has it as well
	var before := Game.save.duplicate(true)
	_hud._open_overlay("settings")
	_hud.settings_view.show_row("erase_progress")
	await _frames(3)
	var card: RefCounted = _hud.confirm_card
	await _tap(_hud.settings_view.actions.erase_progress)
	await _rest(0.4)
	_check(card.no_button.has_focus() and card.screen.visible, "first question, focus on cancel")
	var place: Vector2 = card.yes_button.get_global_rect().get_center()
	await _tap(card.no_button)
	_check(Game.save == before and _hud.settings_screen.visible, "cancelled at the first")
	await _tap(_hud.settings_view.actions.erase_progress)
	await _tap(card.yes_button)
	await _frames(3)
	_check(Game.save == before and card.screen.visible and card.no_button.has_focus() and not card.yes_button.get_global_rect().has_point(place),
			"second question, the button has moved away from the finger")
	_finger(place, true)
	_finger(place, false)
	await _frames(3)
	_check(Game.save == before and not card.screen.visible, "so a double tap deletes nothing")
	await _tap(_hud.settings_view.actions.erase_progress)
	await _tap(card.yes_button)
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check(Game.save == before and _hud.settings_screen.visible, "back key at the second")
	var old_main := _main.get_instance_id()
	await _tap(_hud.settings_view.actions.erase_progress)
	await _tap(card.yes_button)
	await _frames(3)
	await _tap(card.yes_button)
	await _built()
	_check(not is_instance_id_valid(old_main) and _hud.title_screen.visible, "the world is new, the title shows")
	_check(Game.save.bank == 0 and Game.save.levels.is_empty() and Game.save.hats.is_empty() and Game.save.hat == "" and Game.save.level == Game._fresh.level
			and Game.save.character == Game._fresh.character, "nothing is left of the progress")
	_check(Game.save.sensitivity == 1.6 and Game.save.left_handed and Game.save.button_places == {"jump": [-40.0, -30.0]}, "the settings are still there")
	var found: Array = []
	for suffix: String in ["", ".bak", ".tmp", ".broken"]:
		if FileAccess.file_exists(Game.SAVE_PATH + suffix) and FileAccess.get_file_as_string(Game.SAVE_PATH + suffix).contains("777"):
			found.append(suffix)
	_check(found.is_empty(), "nor in the files %s" % [found])
	_fresh_settings()


# --- Moving the buttons -------------------------------------------------------------------------

func _placing() -> void:
	print("[moving the buttons]")
	var touch: Control = _hud.touch
	var view: Control = _hud.place_view
	_hud._open_overlay("settings")
	_hud.settings_view.show_row("place_buttons")
	await _frames(3)
	await _tap(_hud.settings_view.actions.place_buttons)
	await _frames(3)
	_check(view.visible and touch.is_visible_in_tree() and touch.arranging and not Input.is_action_pressed(&"jump"), "the real buttons are shown")
	var usual: Vector2 = touch.spot("jump")
	await _move(usual, usual + Vector2(-360, -130))
	_check(touch.spot("jump").distance_to(usual + Vector2(-360, -130)) < 30.0 and Game.save.button_places.is_empty(), "dragged %s, not saved yet" % (touch.spot("jump") - usual))
	_check(not Input.is_action_pressed(&"jump"), "and it did not jump")
	await _tap(view.undo_button)
	_check(touch.spot("jump").is_equal_approx(usual) and view.undo_button.disabled, "undo")
	await _move(usual, usual + Vector2(-360, -130))
	await _tap(view.back_button)
	_check(not view.visible and _hud.settings_screen.visible and touch.spot("jump").is_equal_approx(usual) and Game.save.button_places.is_empty(), "back forgets it")
	_hud.settings_action("place_buttons")
	await _frames(3)
	await _move(usual, usual + Vector2(-360, -130))
	var put: Vector2 = touch.spot("jump")
	await _tap(view.save_button)
	_check(_on_disk("button_places").has("jump") and touch.spot("jump").distance_to(put) < 1.0 and not touch.arranging, "saved")
	_hud.close_overlay()
	Game.start_level()
	await _frames(3)
	_finger(put, true)
	await _frames(1)
	_check(Input.is_action_pressed(&"jump"), "it jumps at the new place")
	_finger(put, false)
	Game._set_state(Game.State.TITLE)
	_hud._open_overlay("settings")
	_hud.settings_action("place_buttons")
	await _frames(3)
	await _tap(view.default_button)
	await _tap(view.save_button)
	_check(Game.save.button_places.is_empty() and touch.spot("jump").is_equal_approx(usual), "default")
	_hud.close_overlay()

	var random := RandomNumberGenerator.new()
	random.seed = 4
	for screen: Array in SCREENS:
		await _screen(screen)
		var worst := ""
		var moves := 0
		for left: bool in [false, true]:
			for size in 3:
				for stick in 3:
					Game.save.merge({"left_handed": left, "button_size": size, "stick_size": stick, "button_places": {}}, true)
					Game.apply_settings()
					touch.arrange(true)
					for i in 40:
						var key: String = Places.KEYS[random.randi() % 4]
						var to := Vector2(random.randf_range(-100, touch.size.x + 100), random.randf_range(-100, touch.size.y + 100))
						moves += int(touch.move_spot(key, to))
						if worst == "":
							worst = _apart(touch)
					# The same numbers with the other hand, size and stick.
					Game.save.button_places = touch.places.duplicate(true)
					touch.arrange(false)
					for other in 3:
						Game.save.merge({"left_handed": not left, "button_size": other, "stick_size": 2 - other}, true)
						Game.apply_settings()
						if worst == "":
							worst = _apart(touch)
		_check(worst == "" and moves > 200, "%s: %d moves, all inside and apart %s" % [screen[0], moves, worst])
	# From one screen to another, and mirrored.
	await _screen(SCREENS[2])
	_fresh_settings()
	touch.arrange(true)
	touch.move_spot("jump", touch.spot("jump") + Vector2(-20, -30))
	Game.set_setting("button_places", touch.places)
	touch.arrange(false)
	var corner: Vector2 = touch.size - touch.spot("jump")
	Game.set_setting("left_handed", true)
	_check(is_equal_approx(touch.spot("jump").x, corner.x), "mirrored for the left hand")
	Game.set_setting("left_handed", false)
	for screen: Array in SCREENS:
		await _screen(screen)
		_check(_apart(touch) == "" and touch.places == Game.save.button_places, "%s: placed %s from the corner %s" % [screen[0], touch.size - touch.spot("jump"), _apart(touch)])


func _move(from: Vector2, to: Vector2) -> void:
	_finger(from, true)
	for i in 5:
		await _frames(1)
		_drag(from.lerp(to, (i + 1) / 5.0))
	await _frames(1)
	_finger(to, false)
	await _frames(2)


## "" when the touch controls stand inside the safe area, apart and clear of the pause button.
func _apart(touch: Control) -> String:
	var spots: Dictionary = touch._spots
	var radii: Dictionary = touch._radii()
	var pause: Rect2 = _hud.pause_button.get_rect()
	for key: String in spots:
		var at: Vector2 = touch.spot(key)
		if at.x < radii[key] or at.y < radii[key] or at.x > touch.size.x - radii[key] or at.y > touch.size.y - radii[key]:
			return "%s outside: %s of %s" % [key, at, touch.size]
		if at.distance_to(at.clamp(pause.position, pause.end)) < radii[key]:
			return "%s on the pause button" % key
		for other: String in spots:
			if other != key and at.distance_to(touch.spot(other)) < radii[key] + radii[other] - 0.1:
				return "%s on %s" % [key, other]
	return ""
