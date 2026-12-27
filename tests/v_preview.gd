extends Node
## The menu view of the animal in every place, without and with the preview light, then the light's
## life: there in the menus, gone in play. Needs a window for the pictures:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/v_preview.tscn -- [quality 0|1] [character]

const FOLDER := "res://build/shots/preview"

var _main: Node
var _failed := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	var quality := int(args[0]) if args.size() > 0 else 1
	var animal := args[1] if args.size() > 1 else "chick"
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": quality, "hat": "", "face": "", "neck": "", "back": "", "character": animal, "muted": true}, true)
	for place: String in ["meadow", "snow", "forest", "desert", "sky", "lantern", "cave", "palm", "hub"]:
		if _main:
			_main.free()
		Game.in_hub = place == "hub"
		Game.skip_title = false
		if place != "hub":
			Game.save.level = place
		_main = load("res://main.tscn").instantiate()
		_main.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(_main)
		await _wait(1.0)
		if place == "hub":
			Game.open_hub_menu("animals")
			await _wait(1.3)
		var light := _light()
		_check(light != null, place + ": light in the menu")
		if light:
			light.visible = false
			await _shot("%s_q%d_%s_before" % [place, quality, animal])
			light.visible = true
			await _shot("%s_q%d_%s_after" % [place, quality, animal])
		var hud: CanvasLayer = _main.get_node("Hud")
		if place == "hub":
			hud.close_overlay()
		else:
			Game.start_level()
		await _wait(0.3)
		_check(_light() == null, place + ": no light in play")
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT v_preview: %s" % ("ok" if _failed == 0 else "%d failed" % _failed))
	get_tree().quit()


func _light() -> DirectionalLight3D:
	return get_viewport().get_camera_3d().get_node_or_null("PreviewLight") as DirectionalLight3D


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("  FAIL ", what)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(picture: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for k in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [FOLDER, picture])
