extends Node
## Pictures of the touch controls in the real game at four screens (normal, large, mirrored, small
## and faint, thumb on the stick in a jump), the settings page and the pause menu.
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/r_shots.tscn

const FOLDER := "res://build/shots/controls"
const SCREENS: Array[Vector2i] = [Vector2i(844, 390), Vector2i(932, 430), Vector2i(667, 375), Vector2i(1180, 820)]

var _hud: CanvasLayer
var _size := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var saved := Game.save.duplicate(true)
	Game.save.merge({"level": "meadow", "muted": true, "left_handed": false, "button_size": 1, "button_opacity": 1,
			"fixed_stick": false, "language": "tr", "quality": 2}, true)
	Game.in_hub = false
	Game.skip_title = true
	var main: Node = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	_hud = main.get_node("Hud")
	await _wait(60)
	for screen in SCREENS:
		get_window().size = screen
		_size = "%dx%d" % [screen.x, screen.y]
		await _wait(30)
		await _picture("normal", {})
		await _picture("large", {"button_size": 2})
		await _picture("mirrored", {"left_handed": true})
		await _picture("small_faint", {"button_size": 0, "button_opacity": 0})
		await _playing()
		Game.set_paused(true)
		await _wait(30)
		_save("pause")
		_hud._open_overlay("settings")
		_hud.settings_view.show_row("button_size")
		await _wait(30)
		_save("settings")
		_hud.close_overlay()
		Game.set_paused(false)
	Game.save = saved
	Game._save()
	print("RESULT r_shots: ok")
	get_tree().quit()


func _wait(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _picture(what: String, settings: Dictionary) -> void:
	for key: String in settings:
		Game.set_setting(key, settings[key])
	await _wait(8)
	_save(what)
	for key: String in settings:
		Game.set_setting(key, Game.SETTING_DEFAULTS[key])
	await _wait(3)


func _playing() -> void:
	var touch: Control = _hud.touch
	var from := Vector2(touch.size.x * 0.2, touch.size.y * 0.62)
	touch._touch_down(0, touch.get_global_transform() * from)
	touch._touch_move(0, touch.get_global_transform() * (from + Vector2(20, -150)))
	touch._touch_down(1, touch.get_global_transform() * (touch.buttons[&"jump"].position + touch.buttons[&"jump"].size * 0.5))
	for i in 20:
		await get_tree().physics_frame
	await RenderingServer.frame_post_draw
	_save("jumping")
	touch.release_all()
	Game.unstuck()
	await _wait(40)


func _save(what: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [FOLDER, _size, what])
