extends Node3D
## Picture strips of the player's motion and of every effect, side view, for judging by eye.
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --fixed-fps 60 --quit-after 20000 res://tests/e_shots.tscn -- C:/some/folder [animal]

const PlayerScript := preload("res://scripts/player.gd")
const RigScript := preload("res://scripts/camera_rig.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const TILE := Vector2i(300, 390)

var _folder := ""
var _p: CharacterBody3D
var _camera: Camera3D
var _tiles: Array[Image] = []


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 2, "hat": "", "muted": true, "character": args[1] if args.size() > 1 else "fox"}, true)
	Game.reset_run()
	_build_world()
	_p = PlayerScript.new()
	add_child(_p)
	_camera = Camera3D.new()
	_camera.fov = 30
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_camera.make_current()
	_look(Vector3(0, 1.5, 0))
	await _ticks(60)
	Game.start_level()
	Engine.max_fps = 60
	await _jump_strip("jump", false)
	await _jump_strip("jump_run", true)
	await _run_strip()
	await _pound_strip()
	await _effects()
	Game.save = saved
	Game._save()
	get_tree().quit()


func _jump_strip(title: String, running: bool) -> void:
	_p.global_position = Vector3(-4 if running else 0, 0, 0)
	_p._heading = Vector3.RIGHT
	await _ticks(40)
	if running:
		Input.action_press("move_right")
		await _ticks(25)
	Input.action_press("jump")
	var at := [0, 1, 2, 3, 5, 8, 14, 24, 36, 46, 48, 49, 50, 51, 52, 54, 56, 59, 63, 68, 74]
	for i in 75:
		await _ticks(1)
		if i in at:
			_look(Vector3(_p.global_position.x, 1.6, 0))
			await _tile()
		if i == 30:
			Input.action_release("jump")
	_release()
	_save(title)
	await _ticks(40)


func _run_strip() -> void:
	_p.global_position = Vector3(-12, 0, 0)
	Input.action_press("move_right")
	await _ticks(40)
	for i in 14:
		await _ticks(1)
		_look(Vector3(_p.global_position.x, 0.8, 0), 6.0)
		await _tile()
	Input.action_release("move_right")
	Input.action_press("move_left")
	for i in 6:
		await _ticks(2)
		_look(Vector3(_p.global_position.x, 0.8, 0), 6.0)
		await _tile()
	_release()
	_save("run_and_turn")
	await _ticks(40)


func _pound_strip() -> void:
	_p.global_position = Vector3.ZERO
	await _ticks(30)
	Input.action_press("jump")
	await _ticks(22)
	Input.action_press("roll")
	for i in 10:
		await _ticks(3)
		_look(Vector3(_p.global_position.x, 1.6, 0))
		await _tile()
	_release()
	await _ticks(30)
	_p._invulnerable = 0.0
	_p.take_hit(_p.global_position + Vector3.RIGHT)
	for i in 5:
		await _ticks(3)
		_look(Vector3(_p.global_position.x, 1.0, 0))
		await _tile()
	_save("pound_and_hurt")
	await _ticks(90)


## Every effect at three moments, seen like in the game (from behind and above).
func _effects() -> void:
	_camera.fov = 55
	_p.global_position = Vector3(-1.2, 0, 0)
	_camera.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-20), 0, 0)), Vector3(0, 3.0, 5.0))
	for call: Callable in [Fx.coin, Fx.crate, Fx.defeat, Fx.checkpoint, Fx.rescue, Fx.treasure, Fx.goal, Fx.bounce, Fx.hurt]:
		await _ticks(100)
		call.call(self, Vector3(0.6, 0.1 if call.get_method() == &"bounce" else 0.8, 0))
		for wait: int in [4, 6, 10]:
			await _ticks(wait)
			await _tile()
	_save("effects")


func _tile() -> void:
	await RenderingServer.frame_post_draw
	var shot := get_viewport().get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	var from := Vector2i((shot.get_width() - TILE.x) / 2, 0)
	_tiles.append(shot.get_region(Rect2i(from, TILE)))


func _save(title: String) -> void:
	var columns := 9 if title == "effects" else 7
	var rows := ceili(_tiles.size() / float(columns))
	var sheet := Image.create(columns * TILE.x, rows * TILE.y, false, Image.FORMAT_RGB8)
	for i in _tiles.size():
		sheet.blit_rect(_tiles[i], Rect2i(Vector2i.ZERO, TILE), Vector2i(i % columns * TILE.x, i / columns * TILE.y))
	sheet.save_png("%s/%s.png" % [_folder, title])
	print("shot ", title)
	_tiles.clear()


func _look(at: Vector3, far := 9.0) -> void:
	_camera.global_position = at + Vector3(0, 0.6, far)
	_camera.look_at(at)


func _release() -> void:
	for action: String in ["move_left", "move_right", "jump", "roll"]:
		Input.action_release(action)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _build_world() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Game.WORLD
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(60, 1, 60)
	node.shape = shape
	body.position.y = -0.5
	body.add_child(node)
	var look := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.72, 0.36)
	mesh.material = mat
	look.mesh = mesh
	body.add_child(look)
	add_child(body)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -40, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.78, 0.95)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.6
	world.environment = env
	add_child(world)
