extends Node
## Pictures of everything brave mode and the save code put on screen, in Turkish and English, to
## build/shots/brave/ with one sheet of all of them (brave.png).
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/brave_shots.tscn

const Code := preload("res://scripts/save_code.gd")
const Rows := preload("res://scripts/ui/setting_rows.gd")
const FOLDER := "res://build/shots/brave/"
const SIZES: Array[Vector2i] = [Vector2i(844, 390), Vector2i(1024, 768)]
const THUMB := Vector2i(422, 317)
const COLUMNS := 4

var _main: Node
var _hud: CanvasLayer
var _tag := ""
var _files: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	var path := Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_brave_shots.json"
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for size: Vector2i in SIZES:
		for language: String in ["tr", "en"]:
			get_window().size = size
			_tag = "%dx%d_%s_" % [size.x, size.y, language]
			await _tour(language)
	_sheet()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.save = saved
	Game.brave = false
	Game.in_hub = false
	Game.skip_title = false
	Game.apply_settings()
	print("RESULT brave_shots: ok (%d pictures)" % _files.size())
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(name: String) -> void:
	_hud._toast_queue.clear()
	_hud._toast_left = 0.0
	_hud.toast_panel.visible = false
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER + _tag + name + ".png")
	_files.append(_tag + name)


func _save(language: String, brave_done: bool) -> void:
	Game.save = Game._fresh.duplicate(true)
	Game.save.merge({"language": language, "muted": true, "quality": 1, "bank": 240, "level": "meadow"}, true)
	Game.save.levels = {"meadow": {"done": true, "best_time": 98.0, "best_friends": 5, "medal": 3, "stars": 7, "treasures": 3}}
	Game.save.level_coins = {"meadow": [57, 94]}
	if brave_done:
		Game.save.brave = {"meadow": {"done": true, "best_time": 111.0}}
	Game.apply_settings()


func _open(hub: bool, title := false, brave := false) -> void:
	if is_instance_valid(_main):
		_main.free()
	Game.brave = brave
	Game.reset_run()
	Game.in_hub = hub
	Game.skip_title = not title
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_hud = _main.get_node("Hud")
	await _wait(1.6)


func _tour(language: String) -> void:
	for done: bool in [false, true]:
		var word := "done" if done else "new"
		_save(language, done)
		await _open(false, true)
		await _shot("title_" + word)
		await _open(true)
		var gate: Node3D = _main.get_node("Level").portals[0]
		Game.player.global_position = gate.spot.global_position + Vector3(0, 0.2, 2.0)
		await _wait(1.2)
		if not _hud.gate_card.visible:
			_hud.show_gate("meadow")
			await _wait(0.5)
		await _shot("gate_" + word)
	await _open(false, false, true)
	await _wait(2.0)
	await _shot("play")
	var challenges: Node3D = _main.get_node("Level/Challenges")
	Game.player.global_position = challenges.posts[0].global_position + Vector3(0, 0.2, 2.2)
	await _wait(1.5)
	await _shot("post_asleep")
	Game.set_paused(true)
	await _wait(0.8)
	await _shot("pause")
	Game.set_paused(false)
	Game.time = 104.0
	Game.complete_level()
	await _wait(3.0)
	await _shot("result")
	_save(language, true)
	await _open(false, true)
	_hud._open_overlay("settings")
	_hud.settings_view.turn_to(Rows.PAGES.size() - 1, false)
	await _wait(0.8)
	await _shot("data")
	_hud.settings_action("show_code")
	await _wait(0.6)
	await _shot("code_show")
	var view: RefCounted = _hud.save_code_view
	var code: String = view.field.text
	_hud.close_overlay()
	await _wait(0.4)
	_hud.settings_action("undo_code")
	await _wait(0.6)
	await _shot("code_undo_none")
	_hud.close_overlay()
	await _wait(0.4)
	_hud.settings_action("enter_code")
	await _wait(0.6)
	await _shot("code_enter")
	view.field.text = "PF1.broken"
	view.yes_button.pressed.emit()
	await _wait(0.4)
	await _shot("code_bad")
	view.field.text = code
	view.yes_button.pressed.emit()
	await _wait(0.6)
	await _shot("code_preview")
	view.yes_button.pressed.emit()
	await _wait(0.6)
	await _shot("code_confirm")
	_hud.close_overlay()
	await _wait(0.4)
	Game.save.progress_backup = Code.progress(Game.save)
	_hud.settings_action("undo_code")
	await _wait(0.6)
	await _shot("code_undo")
	view.yes_button.pressed.emit()
	await _wait(0.6)
	await _shot("code_undo_confirm")
	_hud.close_overlay()
	_main.free()


func _sheet() -> void:
	var rows := ceili(_files.size() / float(COLUMNS))
	var sheet := Image.create_empty(THUMB.x * COLUMNS, THUMB.y * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color.BLACK)
	for i in _files.size():
		var picture := Image.load_from_file(FOLDER + _files[i] + ".png")
		picture.convert(Image.FORMAT_RGB8)
		var scale := minf((THUMB.x - 6.0) / picture.get_width(), (THUMB.y - 6.0) / picture.get_height())
		picture.resize(int(picture.get_width() * scale), int(picture.get_height() * scale), Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()),
				Vector2i(i % COLUMNS, i / COLUMNS) * THUMB + Vector2i(3, 3))
	sheet.save_png(FOLDER + "brave.png")
