extends Node3D
## Pictures of the follow-through (every animal at a run, jump apex, landing and sharp turn, from the
## side and from behind; bare and with cap and cape) and of the comfort settings and the offers.
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/y_shots.tscn [-- motion|panels]

const PlayerScript := preload("res://scripts/player.gd")
const FOLDER := "res://build/shots/comfort"
const CELL := Vector2i(210, 210)

var _views: Array[SubViewport] = []
var _player: CharacterBody3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var saved := Game.save.duplicate(true)
	var args := OS.get_cmdline_user_args()
	Game.save.muted = true
	Game.save.quality = 2
	if not "panels" in args:
		await _motion()
	if not "motion" in args:
		await _panels()
	Game.save = saved
	Game._save()
	print("RESULT y_shots: ok")
	get_tree().quit()


func _motion() -> void:
	get_tree().physics_interpolation = false
	Game.save.levels = {}
	for id: String in ["meadow", "snow"]:
		Game.save.levels[id] = {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}
	Game.save.hats = ["cap", "wizard"]
	Game.save.accs = ["cape", "backpack"]
	var ground := StaticBody3D.new()
	ground.collision_layer = Game.WORLD
	var node := CollisionShape3D.new()
	node.shape = BoxShape3D.new()
	node.shape.size = Vector3(400, 1, 400)
	node.position.y = -0.5
	ground.add_child(node)
	add_child(ground)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.55, 0.75, 0.45)
	plane.material = grass
	floor_mesh.mesh = plane
	add_child(floor_mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 60, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.83, 0.96)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	for i in 2:
		var view := SubViewport.new()
		view.size = CELL
		view.msaa_3d = Viewport.MSAA_4X
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(view)
		var camera := Camera3D.new()
		camera.fov = 26
		view.add_child(camera)
		_views.append(view)
	var ids: Array = Game.CHARACTERS.map(func(entry: Dictionary) -> String: return entry.id)
	for worn: Array in [["bare", "", ""], ["cap_cape", "cap", "cape"], ["wizard_backpack", "wizard", "backpack"]]:
		Game.save.hat = worn[1]
		Game.save.back = worn[2]
		var sheet := Image.create(CELL.x * 10, CELL.y * ids.size(), false, Image.FORMAT_RGBA8)
		for row in ids.size():
			await _animal(ids[row], sheet, row)
		sheet.save_png(FOLDER.path_join("motion_%s.png" % worn[0]))
	ground.queue_free()
	for view in _views:
		view.queue_free()
	env.queue_free()
	sun.queue_free()
	floor_mesh.queue_free()
	get_tree().physics_interpolation = true


## Columns: standing, run, apex, landing, sharp turn; for each the side and the back.
func _animal(id: String, sheet: Image, row: int) -> void:
	Game.save.character = id
	Game.reset_run()
	_player = PlayerScript.new()
	_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_player)
	Game.start_level()
	Game.kill_y = -50.0
	await _ticks(20)
	await _take(sheet, row, 0)
	Input.action_press("move_forward")
	await _ticks(50)
	await _take(sheet, row, 1)
	Input.action_press("jump")
	await _ticks(4)
	while _player.velocity.y > 0.5:
		await _ticks(1)
	await _take(sheet, row, 2)
	Input.action_release("jump")
	while not _player.is_on_floor():
		await _ticks(1)
	await _ticks(4)
	await _take(sheet, row, 3)
	await _ticks(40)
	Input.action_release("move_forward")
	Input.action_press("move_right")
	await _ticks(7)
	await _take(sheet, row, 4)
	Input.action_release("move_right")
	_player.free()


func _take(sheet: Image, row: int, column: int) -> void:
	get_tree().paused = true
	var at := _player.global_position + Vector3.UP * 0.62
	var basis := _player.global_basis
	for i in 2:
		var from := basis.x * 4.2 + Vector3.UP * 0.5 if i == 0 else basis.z * 4.2 + Vector3.UP * 0.9
		var camera: Camera3D = _views[i].get_child(0)
		camera.look_at_from_position(at + from, at)
	for k in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	for i in 2:
		var image := _views[i].get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(image, Rect2i(Vector2i.ZERO, CELL), Vector2i((column * 2 + i) * CELL.x, row * CELL.y))
	get_tree().paused = false


func _panels() -> void:
	Game.save.merge({"character": "chick", "hat": "", "face": "", "neck": "", "back": "", "level": "meadow", "quality": 1}, true)
	Game.in_hub = false
	Game.skip_title = true
	var main: Node = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	var hud: CanvasLayer = main.get_node("Hud")
	await _ticks(60)
	for i in 3:
		Game.hearts = 3
		Game.fall_out()
		await _ticks(3)
	await _ticks(100)
	await _screen("offer_shield")
	Game.accept_assist()
	await _ticks(10)
	await _screen("shield_held")
	for i in 3:
		Game.fall_out()
		await _ticks(3)
	await _ticks(20)
	await _screen("offer_skip")
	Game.set_paused(true)
	hud._open_overlay("settings")
	await _ticks(40)
	await _screen("settings_general")
	hud.settings_view.show_row("reduce_motion")
	await _ticks(20)
	await _screen("settings_comfort")
	hud.close_overlay()
	Game.set_paused(false)
	main.queue_free()
	Game.skip_title = false
	Game.reset_run()
	await _ticks(3)


func _screen(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(FOLDER.path_join(title + ".png"))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
