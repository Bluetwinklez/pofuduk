extends Node
## Pictures of the main screens in both languages and a card with the letters that only Turkish has.
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/i_shots.tscn

const Progress := preload("res://tests/z_hub_progress.gd")
const FOLDER := "res://build/shots/i18n"

var _language := ""
var _main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var saved := Game.save.duplicate(true)
	for language: String in ["tr", "en"]:
		_language = language
		await _level()
		await _village()
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game.apply_settings()
	Game._save()
	await _letters()
	print("RESULT i_shots: ok")
	get_tree().quit()


func _open(hub: bool) -> CanvasLayer:
	Progress.apply_save("mid")
	Game.save.merge({"muted": true, "quality": 1, "bank": 65, "language": _language, "level": "meadow"}, true)
	Game.apply_settings()
	Game.in_hub = hub
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	await _wait(1.2)
	return _main.get_node("Hud")


func _close() -> void:
	_main.free()
	Game.reset_run()


func _level() -> void:
	var hud: CanvasLayer = await _open(false)
	await _picture("title")
	hud._open_overlay("settings")
	await _picture("settings_general")
	hud.settings_view.show_row("button_size")
	await _picture("settings_controls")
	hud.settings_view.show_row("sensitivity")
	await _picture("settings_camera")
	hud.close_overlay()
	hud._open_overlay("shop")
	hud.wardrobe.cell_for("cap").grab_focus()
	await _picture("shop_hats")
	hud.wardrobe.turn_to("back")
	hud.wardrobe.cell_for("backpack").grab_focus()
	await _picture("shop_extras")
	hud.close_overlay()
	hud._open_overlay("help")
	await _picture("help")
	hud.close_overlay()
	Game.start_level()
	await _wait(1.0)
	await _picture("playing")
	Game.falls = Game.SKIP_FALLS
	Game.assist_changed.emit()
	await _picture("offer")
	Game.set_paused(true)
	await _picture("pause")
	Game.set_paused(false)
	Game.time = 95.0
	Game.complete_level()
	await _wait(2.5)
	await _picture("result")
	_close()


func _village() -> void:
	var hud: CanvasLayer = await _open(true)
	var hub: Node3D = _main.get_node("Level")
	await _picture("village")
	Game.gate_near.emit("meadow")
	await _picture("gate_card")
	Game.gate_near.emit("")
	_put(hub.goal_board.to_global(Vector3(0, 0, 3.4)), -hub.goal_board.global_basis.z)
	await _wait(1.3)
	await _picture("goal_board")
	for label: Label3D in hub.find_children("*", "Label3D", true, false):
		if label.text in ["Şapkalar", "Hayvanını seç", "Çayır Adaları"]:
			var ahead := label.global_basis.z
			_put(label.global_position + Vector3(ahead.x, 0, ahead.z) * 4.5, -ahead)
			await _wait(1.3)
			await _picture("sign_" + {"Şapkalar": "hats", "Hayvanını seç": "animals", "Çayır Adaları": "gate"}[label.text])
	_close()


func _letters() -> void:
	var paper := ColorRect.new()
	paper.color = Color("2b4a63")
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	var column := VBoxContainer.new()
	paper.add_child(column)
	for size: int in [22, 28, 40, 64]:
		var label := Label.new()
		label.text = "ğĞ ıI iİ şŞ öÖ üÜ çÇ âÂ • ★ %d" % size
		label.add_theme_font_size_override("font_size", size)
		column.add_child(label)
	var font := ThemeDB.fallback_font
	var missing := ""
	for letter in "ğĞıİşŞöÖüÜçÇâÂ•→":
		if not font.has_char(letter.unicode_at(0)):
			missing += letter
	print("letters missing in the font: '%s'" % missing)
	_language = "font"
	await _picture("letters")


func _put(pos: Vector3, look: Vector3) -> void:
	look.y = 0.0
	Game.respawn_requested.emit(Transform3D(Basis.looking_at(look.normalized()), Vector3(pos.x, 0.05, pos.z)))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _picture(title: String) -> void:
	await _wait(0.5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [FOLDER, title, _language])
