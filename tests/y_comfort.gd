extends Node
## Comfort settings and the help after falls, in the real game: speed only during play, offers at
## 3 and 5 falls, the shield, the skip, no gold after it, the second settings page.

const Fx := preload("res://scripts/fx.gd")

var _fails := 0
var _main: Node
var _hud: CanvasLayer
var _assist: Control
var _stats := {}
var _look := Vector2.ZERO


func _ready() -> void:
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	Game.level_completed.connect(func(stats: Dictionary) -> void: _stats = stats)
	Game.look_input.connect(func(delta: Vector2) -> void: _look += delta)
	for key: String in ["haptics", "game_speed", "pad_sensitivity", "fall_assist"]:
		Game.save[key] = Game.SETTING_DEFAULTS[key]
	Game.save.level = "meadow"
	Game.save.levels = {}
	Game.in_hub = false
	await _start(false)
	await _test_panel()
	await _test_speed()
	await _test_pad()
	await _test_offers()
	await _test_medals()
	await _test_all_levels()
	_main.queue_free()
	Game.skip_title = false
	Game.reset_run()
	_check(Engine.time_scale == 1.0, "time runs normally at the end")
	Game.save = saved
	Game._save()
	Game.apply_settings()
	await _ticks(3)
	print("RESULT y_comfort: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _start(playing: bool, level := "meadow") -> void:
	if _main:
		_main.queue_free()
		await _ticks(3)
	Game.save.level = level
	Game.skip_title = playing
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_hud = _main.get_node("Hud")
	_assist = _hud.root.get_node("Assist")
	await _ticks(20)


## The first finger, as on a phone: a touch and the mouse press made from it.
func _press(control: Control) -> void:
	await _touch(control.get_global_rect().get_center(), 0)
	await get_tree().process_frame


func _touch(at: Vector2, index := 3, slide := Vector2.ZERO) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = index
		event.pressed = pressed
		event.position = get_viewport().get_final_transform() * (at if pressed else at + slide)
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for i in 3:
			await get_tree().process_frame


# --- Settings page ---

func _test_panel() -> void:
	print("[page]")
	_hud.settings_button.pressed.emit()
	await _ticks(20)
	_check(_hud.settings_grid.visible and not _hud.control_grid.visible, "opens on the first page")
	var before: Rect2 = _hud.settings_panel.get_global_rect()
	await _press(_hud.settings_controls_tab)
	await _ticks(5)
	_check(_hud.control_grid.is_visible_in_tree() and not _hud.settings_grid.visible, "second page")
	var after: Rect2 = _hud.settings_panel.get_global_rect()
	_check(before.is_equal_approx(after), "the panel keeps its size: %s, %s" % [before, after])
	var view := get_viewport().get_visible_rect()
	_check(view.encloses(after), "inside the view %s" % view.size)
	for node: Control in _hud.settings_panel.find_children("*", "Control", true, false):
		if node.is_visible_in_tree() and not after.grow(0.5).encloses(node.get_global_rect()):
			_check(false, "%s sticks out: %s" % [node, node.get_global_rect()])
	for key: String in ["haptics", "fall_assist"]:
		_hud.settings_view.show_row(key)
		await _ticks(2)
		var button: Button = _hud.toggle_buttons[key]
		_check(button.text == "Açık", key + " starts on")
		await _press(button)
		_check(Game.setting(key) == false and button.text == "Kapalı", key + " off")
		await _press(button)
		_check(Game.setting(key) == true, key + " on")
	for i in [1, 2]:
		await _press(_hud.speed_buttons[i])
		Game.save.game_speed = 0
		Game._load()
		_check(Game.save.game_speed == i and _hud.speed_buttons[i].theme_type_variation == &"ChoiceOn", "speed %d chosen and saved" % i)
	_hud.settings_view.show_row("pad_sensitivity")
	await _ticks(2)
	await _press(_hud.comfort_plus.pad_sensitivity)
	_check(is_equal_approx(Game.setting("pad_sensitivity"), 1.2) and _hud.value_labels.pad_sensitivity.text == "1.2"
			and is_equal_approx(Game.setting("sensitivity"), float(Game.save.sensitivity)), "pad camera %.1f" % Game.setting("pad_sensitivity"))
	Game.set_setting("pad_sensitivity", 1.0)
	_hud.close_overlay()
	_hud._open_overlay("settings")
	_check(_hud.settings_grid.visible, "opens on the first page again")
	_hud.close_overlay()


# --- Speed ---

func _test_speed() -> void:
	print("[speed]")
	_check(Game.save.game_speed == 2 and Engine.time_scale == 1.0, "70 % chosen: the title runs at full speed")
	Game.start_level()
	_check(is_equal_approx(Engine.time_scale, 0.7), "play at %.2f" % Engine.time_scale)
	var music := AudioServer.playback_speed_scale
	var pitches := Sfx.find_children("*", "AudioStreamPlayer", true, false).filter(func(p: AudioStreamPlayer) -> bool:
			return p.bus == &"Music" and not is_equal_approx(p.pitch_scale, 1.0))
	_check(music == 1.0 and pitches.is_empty(), "the music keeps its pitch")
	var clock: float = Game.time
	for i in 100:
		await get_tree().process_frame
	_check(absf(Game.time - clock - 0.7 * 100.0 / 60.0) < 0.03, "100 frames are %.2f s on the level clock" % (Game.time - clock))
	Game.set_paused(true)
	_check(Engine.time_scale == 1.0, "pause: full speed")
	Game.set_setting("game_speed", 1)
	_check(Engine.time_scale == 1.0, "changed in the pause menu: still full speed")
	Game.set_paused(false)
	_check(is_equal_approx(Engine.time_scale, 0.85), "back in play: %.2f" % Engine.time_scale)
	# A hit-stop on top, once finished and once broken by the pause.
	await _ticks(20)
	Fx.hit_stop(_main, 0.05)
	var slow := Engine.time_scale
	for i in 12:
		await get_tree().process_frame
	_check(slow < 0.05 and is_equal_approx(Engine.time_scale, 0.85), "a hit-stop goes back to it: %.3f, %.2f" % [slow, Engine.time_scale])
	await _ticks(20)
	Fx.hit_stop(_main, 0.05)
	Game.set_paused(true)
	for i in 12:
		await get_tree().process_frame
	_check(Engine.time_scale == 1.0, "a pause in the middle of a stop")
	Game.set_paused(false)
	_check(is_equal_approx(Engine.time_scale, 0.85), "and play again")
	Game.set_setting("game_speed", 0)
	_check(Engine.time_scale == 1.0, "100 % during play")
	Engine.time_scale = 3.0
	Game.apply_settings()
	_check(Engine.time_scale == 3.0, "at 100 % a time scale set by others stays")
	Engine.time_scale = 1.0


func _test_pad() -> void:
	print("[controller]")
	var results: Array[float] = []
	for setup: Array in [[1.0, 1.0, 0], [2.0, 1.0, 0], [1.0, 2.0, 0], [1.0, 1.0, 2]]:
		Game.set_setting("pad_sensitivity", setup[0])
		Game.set_setting("sensitivity", setup[1])
		Game.set_setting("game_speed", setup[2])
		_look = Vector2.ZERO
		# What Native does in one frame of 1/60 s for a stick pushed fully to the right.
		results.append(Native.STICK_LOOK * Native.stick_pace(Engine.time_scale / 60.0) * float(Game.setting("sensitivity")))
	_check(is_equal_approx(results[1], results[0] * 2.0), "twice as fast at 2.0")
	_check(is_equal_approx(results[2], results[0]), "the touch setting does not change it")
	_check(is_equal_approx(results[3], results[0]), "nor does the game speed")
	for key: String in ["pad_sensitivity", "sensitivity", "game_speed"]:
		Game.set_setting(key, Game.SETTING_DEFAULTS[key])


# --- Help after falls ---

func _fall() -> void:
	Game.hearts = Game.max_hearts
	Game.fall_out()
	await _ticks(2)


func _test_offers() -> void:
	print("[offers]")
	await _start(true)
	var seen: Array[String] = []
	for i in 5:
		await _fall()
		seen.append(Game.assist_offer() if _assist.offer_box.visible else "-")
	_check(seen == ["-", "-", "shield", "shield", "skip"], "after 1 to 5 falls: %s" % [seen])
	var flags := get_tree().get_nodes_in_group("checkpoints")
	flags.sort_custom(func(a: Node, b: Node) -> bool: return a.order < b.order)
	_check(_assist.button.text.begins_with("Sonraki") and not Game.assisted, "the button: %s, %s" % [_assist.button.text, _assist.note.text])
	# A slide over the button turns nothing on; a tap with a second finger does.
	var middle: Vector2 = _assist.button.get_global_rect().get_center()
	await _touch(middle, 3, Vector2(120, 60))
	_check(not flags[0].used, "a slide is no tap")
	await _touch(middle)
	await _ticks(3)
	_check(flags[0].used and not flags[1].used and Game.assisted, "skipped to the first checkpoint")
	_check(Game.player.global_position.distance_to(flags[0].global_position) < 0.6, "the player stands there: %s" % Game.player.global_position)
	_check(Game.falls == 0 and not _assist.offer_box.visible, "the count starts again")
	await _ticks(30)
	_check(Game.player.is_on_floor(), "on the ground")
	# Losing the last heart counts like a fall.
	for i in 3:
		Game.hearts = 1
		Game.damage(1)
	await _ticks(2)
	_check(Game.falls == 3 and Game.assist_offer() == "shield" and _assist.offer_box.visible, "three lost lives: shield")
	await _touch(middle)
	_check(Game.shield and _assist.shield_view.visible and not _assist.offer_box.visible, "the shield is held")
	Game.hearts = 2
	_check(Game.damage(1) and Game.hearts == 2 and not Game.shield, "it takes one hit")
	_check(Game.damage(1) and Game.hearts == 1, "the next one costs a heart")
	await _ticks(2)
	_check(not _assist.shield_view.visible, "the blue heart is gone")
	await _fall()
	_check(Game.falls == 4 and Game.assist_offer() == "", "only once between two checkpoints")
	flags[1].body_entered.emit(Game.player)
	_check(Game.falls == 0, "a new checkpoint clears the count")
	Game.set_setting("fall_assist", false)
	for i in 6:
		await _fall()
	_check(Game.assist_offer() == "" and not _assist.offer_box.visible, "off in the settings: no offer")
	Game.set_setting("fall_assist", true)
	await _fall()
	_check(_assist.offer_box.visible, "and on again")
	Game.set_paused(true)
	_check(not _assist.offer_box.visible, "hidden in the pause menu")
	Game.set_paused(false)
	for flag in flags:
		flag.used = true
	_check(Game.next_checkpoint() == null and Game.assist_offer() == "shield", "after the last checkpoint only the shield")
	await _ticks(int(60 * 13))
	_check(not _assist.offer_box.visible, "the offer leaves after 12 s")


func _test_medals() -> void:
	print("[medals]")
	for skip: bool in [false, true]:
		await _start(true)
		if skip:
			for i in 5:
				await _fall()
			Game.accept_assist()
		Game.time = 1.0
		Game.friends_rescued = Game.friends_total
		Game.complete_level()
		_check(_stats.medal == (2 if skip else 3) and _stats.stars == 7, "%s: medal %d, stars %d" % ["skipped" if skip else "honest", _stats.medal, _stats.stars])
		_check(Game.level_record().medal == 3, "the record keeps its gold")
	await _start(true)
	_check(not Game.assisted and Game.falls == 0 and not Game.shield, "a new run starts clean")


## Every checkpoint of every level can be skipped to: the player ends on the ground beside it.
func _test_all_levels() -> void:
	print("[every checkpoint]")
	for entry in Game.LEVELS:
		await _start(true, entry.id)
		var count := get_tree().get_nodes_in_group("checkpoints").size()
		var good := 0
		for i in count:
			var goal := Game.next_checkpoint()
			Game.falls = Game.SKIP_FALLS
			Game.accept_assist()
			await _ticks(40)
			var off: Vector3 = Game.player.global_position - goal.global_position
			if goal.used and Game.player.is_on_floor() and off.length() < 1.5:
				good += 1
			else:
				print("      %s %d: off by %s" % [entry.id, i, off])
		_check(count >= 4 and good == count, "%s: %d of %d" % [entry.id, good, count])
