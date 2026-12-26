extends Node
## Pictures of the drawn icons (title, level HUD, action buttons at every size, level end) in both
## languages, and checks of the words under the button glyphs. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/icon_shots.tscn -- [folder]
## Uses the test save, never the player's.

const TouchScale := preload("res://scripts/touch_scale.gd")

var _folder := "res://build/shots/icons"
var _main: Node
var _hud: CanvasLayer
var _failed := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_folder = args[0]
	if not "test" in Game.SAVE_PATH:
		print("FAIL  not the test save")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	for language: String in ["tr", "en"]:
		await _title(language)
		await _level(language)
	Game.erase_save_files()
	print("RESULT icon_shots: %s" % ("ok" if _failed == 0 else "%d FAIL" % _failed))
	get_tree().quit(mini(_failed, 1))


func _start(language: String, playing: bool) -> void:
	if _main:
		_main.free()
		Game.reset_run()
	Game.save.merge({"muted": true, "quality": 1, "bank": 148, "language": language, "level": "meadow",
			"character": "chick", "button_size": 1, "button_opacity": 1, "left_handed": false}, true)
	Game.save.levels = {
		"meadow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 3, "treasures": 5},
	}
	Game.apply_settings()
	Game.in_hub = false
	Game.skip_title = playing
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_hud = _main.get_node("Hud")
	await _wait(1.2)


func _title(language: String) -> void:
	await _start(language, false)
	await _shot(language + "_title")
	Game.set_character("penguin")
	await _wait(0.4)
	await _shot(language + "_title_locked")
	Game.cancel_preview()


func _level(language: String) -> void:
	await _start(language, true)
	_hud._toast_queue.clear()
	Game.add_coins(128)
	await _wait(0.5)
	_hud.hearts_view.set_values(2, 3)
	_hud.treasure_slots[0].set_filled(true)
	for size in 3:
		Game.save.button_size = size
		Game.settings_changed.emit()
		await _wait(0.3)
		_check_buttons("%s size %d" % [language, size])
		await _shot("%s_play_size%d" % [language, size])
	Game.save.button_size = 0
	Game.save.button_opacity = 0
	Game.settings_changed.emit()
	await _wait(0.3)
	await _shot(language + "_play_faint")
	_hud.touch.buttons[&"jump"].set_down(true)
	_hud.touch.buttons[&"roll"].set_down(true)
	await _wait(0.4)
	await _shot(language + "_play_pressed")
	_hud.touch.release_all()
	Game.save.button_size = 1
	Game.save.button_opacity = 1
	Game.settings_changed.emit()
	Game.set_paused(true)
	await _wait(0.4)
	await _shot(language + "_pause")
	Game.set_paused(false)
	Game.time = 62.0
	Game.friends_rescued = Game.friends_total
	Game.complete_level()
	await _wait(2.6)
	await _shot(language + "_result")


func _check_buttons(title: String) -> void:
	var touch: Control = _hud.touch
	var least := ceili(touch.MIN_FONT * minf(TouchScale.units_per_point(get_viewport()), 2.1))
	for button: Control in touch.buttons.values():
		var label: Label = button.label
		var font_size := label.get_theme_font_size("font_size")
		var wide := label.get_theme_font("font").get_string_size(label.tr(label.text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var line := label.get_theme_font("font").get_height(font_size)
		var good: bool = font_size * label.scale.x >= least and label.size.is_equal_approx(button.size - Vector2(0, label.offset_top))
		if button.glyph:
			# The line of text stays below the glyph and inside the round face.
			var top: float = label.position.y + (label.size.y - line) * 0.5
			good = good and top >= button.size.y * (touch.GLYPH_Y + touch.GLYPH_SIDE * 0.5) \
					and wide <= button.size.x * touch.WORD_WIDTH and top + line <= button.size.y * 0.9
		_failed += 0 if good else 1
		print("%s  %s %s: %s, diameter %.0f, word '%s' size %d (least %d), width %.0f" % ["ok  " if good else "FAIL", title,
				button.name, "glyph" if button.glyph else "text only", button.size.x, label.tr(label.text), font_size, least, wide])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(picture: String) -> void:
	for k in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("%s/%s.png" % [_folder, picture])
	get_viewport().get_texture().get_image().save_png(path)
