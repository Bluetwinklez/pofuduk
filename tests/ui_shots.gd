extends Node
## Pictures of every menu in both languages with the draw calls of the 2D layer, and picture strips
## of the movements. UI_SHOTS=before|after|strips chooses the folder or the strips.
## The strips need "--fixed-fps 60" as well: every picture is then two frames after the one before.
## UI_SHOTS=after bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/ui_shots.tscn

const Progress := preload("res://tests/z_hub_progress.gd")
const FOLDER := "res://build/shots/ui_anim/"

var _set := "after"
var _language := ""
var _main: Node
var _counts: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("UI_SHOTS") != "":
		_set = OS.get_environment("UI_SHOTS")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER + _set))
	var saved := Game.save.duplicate(true)
	if _set == "strips":
		await _strips()
	else:
		for language: String in ["tr", "en"]:
			_language = language
			await _level()
			await _village()
		FileAccess.open(FOLDER + _set + "/draw_calls.json", FileAccess.WRITE).store_string(JSON.stringify(_counts, "  "))
		print(JSON.stringify(_counts))
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game.apply_settings()
	Game._save()
	print("RESULT ui_shots: ok")
	get_tree().quit()


func _open(hub: bool) -> CanvasLayer:
	Progress.apply_save("mid")
	Game.save.merge({"muted": true, "quality": 1, "bank": 65, "language": _language, "level": "meadow"}, true)
	Game.apply_settings()
	Game.in_hub = hub
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	await _wait(1.4)
	return _main.get_node("Hud")


func _close() -> void:
	_main.free()
	Game.reset_run()


func _level() -> void:
	var hud: CanvasLayer = await _open(false)
	await _wait(2.0)  # the first time the icons are still being drawn
	await _picture("title")
	hud._open_overlay("settings")
	if hud.get(&"settings_view") == null:
		await _picture("settings_1")
		hud._show_control_page()
		await _picture("settings_2")
		hud._show_settings_page(true)
		await _picture("settings_3")
	else:
		for i in hud.settings_view.pages.size():
			hud.settings_view.turn_to(i)
			await _picture("settings_%d" % (i + 1))
		hud.settings_action("place_buttons")
		await _picture("place")
		hud.close_overlay()
		hud.settings_action("reset_all")
		await _picture("confirm_1")
		hud.close_overlay()
		hud.settings_action("erase_progress")
		await _picture("confirm_2")
		hud.confirm_card.yes_button.pressed.emit()
		await _picture("confirm_3")
		hud.close_overlay()
	hud.close_overlay()
	hud._open_overlay("shop")
	hud.wardrobe.cell_for("cap").grab_focus()
	await _picture("shop")
	hud.close_overlay()
	hud._open_overlay("help")
	await _picture("help")
	hud.close_overlay()
	Game.start_level()
	await _wait(1.0)
	await _picture("play")
	Game.set_paused(true)
	await _picture("pause")
	Game.set_paused(false)
	Game.time = 95.0
	Game.complete_level()
	await _wait(2.5)
	await _picture("result")
	_close()


func _village() -> void:
	await _open(true)
	Game.gate_near.emit("meadow")
	await _picture("gate_card")
	Game.gate_near.emit("")
	Game.open_hub_menu("animals")
	await _picture("animals")
	_close()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _picture(title: String) -> void:
	await _wait(0.9)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s%s/%s_%s.png" % [FOLDER, _set, title, _language])
	_counts[title + "_" + _language] = RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(),
			RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)


# --- Strips ----------------------------------------------------------------------------------------

func _strips() -> void:
	_language = "tr"
	var hud: CanvasLayer = await _open(false)
	await _wait(2.0)
	await _strip("panel_open", func() -> void: hud._open_overlay("settings"))
	await _strip("tab_slide", func() -> void: hud.settings_view.turn_to(1))
	await _strip("switch", func() -> void: hud.toggle_buttons.left_handed.pressed.emit(), 2, hud.toggle_buttons.left_handed)
	Game.set_setting("left_handed", false)
	await _strip("choice", func() -> void: hud.size_buttons[2].pressed.emit(), 2, hud.size_buttons[0].get_parent().get_parent())
	Game.set_setting("button_size", 1)
	await _strip("panel_close", func() -> void: hud.close_overlay(), 1)
	await _strip("press", func() -> void: _finger(hud.settings_button, true), 1, hud.settings_button)
	await _strip("release", func() -> void: hud.settings_button.button_up.emit(), 2, hud.settings_button)
	_finger(hud.settings_button, false)
	await _wait(0.5)
	hud.close_overlay()
	Game.start_level()
	await _wait(0.8)
	await _strip("touch_press", func() -> void: hud.touch.buttons[&"jump"].set_down(true), 2, hud.touch.buttons[&"jump"])
	Game.damage(1)
	await _strip("heart_lost", func() -> void: Game.damage(1), 2, hud.hearts_view)
	Game.save.levels = {}
	Game.friends_rescued = Game.friends_total
	Game.time = 60.0
	Game.coins = 60
	await _strip("result", func() -> void: Game.complete_level(), 9)
	_close()


func _finger(button: Control, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = get_viewport().get_screen_transform() * button.get_global_rect().get_center()
	event.global_position = event.position
	Input.parse_input_event(event)


## Eight pictures `step` frames apart, of the whole screen or of the surroundings of one control.
func _strip(title: String, start: Callable, step := 2, around: Control = null) -> void:
	await _wait(0.7)
	var part := Rect2i(Vector2i.ZERO, get_window().size)
	if around:
		part = Rect2i(get_viewport().get_screen_transform() * around.get_global_rect().grow(30.0)).intersection(part)
	start.call()
	for tween: Tween in get_tree().get_processed_tweens():
		tween.pause()
	var shots: Array[Image] = []
	for i in 8:
		# The movements run in real time, which a picture would eat up: they are moved on by hand.
		for k in step:
			await get_tree().process_frame
			for tween: Tween in get_tree().get_processed_tweens():
				tween.pause()
				tween.custom_step(1.0 / 60.0)
		await RenderingServer.frame_post_draw
		shots.append(get_viewport().get_texture().get_image().get_region(part))
	for tween: Tween in get_tree().get_processed_tweens():
		tween.play()
	var small := Vector2i(422, 195)
	small.y = roundi(422.0 * part.size.y / part.size.x)
	var sheet := Image.create(small.x * 8, small.y, false, Image.FORMAT_RGB8)
	for i in 8:
		shots[i].convert(Image.FORMAT_RGB8)
		shots[i].resize(small.x, small.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, small), Vector2i(small.x * i, 0))
	sheet.save_png("%sstrips/%s.png" % [FOLDER, title])
