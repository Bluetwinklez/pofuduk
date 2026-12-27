extends Node3D
## Pictures of all the animals while they really move, dressed and bare: run, jump, roll, a hit and
## standing, from the side, from behind and from the front; faces from close by; friends near and
## far. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --fixed-fps 60 --quit-after 20000 res://tests/n_moves.tscn -- C:/some/folder [moves|faces|friends]

const PlayerScript := preload("res://scripts/player.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const SETS := {
	"bare": ["", ""], "tophat_cape": ["tophat", "cape"], "cap_backpack": ["cap", "backpack"],
	"headphones_scarf": ["headphones", "scarf"], "crown_glasses": ["crown", "glasses"],
}
const GAP := 2.2

var _folder := ""
var _players: Array[CharacterBody3D] = []
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _ids: Array = Game.CHARACTERS.map(func(entry: Dictionary) -> String: return entry.id)


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var part := args[1] if args.size() > 1 else ""
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "muted": true, "hat": "", "face": "", "neck": "", "back": "", "character": "cat"}, true)
	Game.reset_run()
	_build_stage()
	if part in ["", "faces"]:
		await _faces()
	if part in ["", "friends"]:
		await _friends()
	if part in ["", "moves"]:
		await _moves()
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT n_moves: done")
	get_tree().quit()


## Two rows of close faces per look: from the front, from the side a little, from the side.
func _faces() -> void:
	for worn: Array in [["", "bare"], ["glasses", "glasses"]]:
		var all := Node3D.new()
		add_child(all)
		var looks: Array[StringName] = [&"", &"blink", &"happy", &"hurt", &"sleepy"]
		for row in looks.size():
			for i in _ids.size() * 3:
				var model := PlayerModel.build(_ids[i % _ids.size()], "", worn[0])
				model.position = Vector3((i - (_ids.size() * 3 - 1) * 0.5) * 1.12 + (i / _ids.size() - 1) * 0.3, (4 - row) * 1.3 + 100.0, 0)
				model.rotation.y = PI + [0.0, 0.7, PI * 0.5][i / _ids.size()]
				all.add_child(model)
				model.set_process(false)
				for part in ["Body", "Tail", "FootL", "FootR", "ArmL", "ArmR"]:
					model.get_node(part).visible = false
				model._show(looks[row])
		_view.size = Vector2i(_ids.size() * 435, 860)
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = 6.9
		_camera.global_position = Vector3(0, 103.5, 20)
		_camera.global_basis = Basis.IDENTITY
		await _shoot("faces_" + worn[1])
		all.free()


## Friends as in a cage: near mesh, far mesh, and both as small as at the distance they change.
func _friends() -> void:
	var all := Node3D.new()
	add_child(all)
	for row in 4:
		for i in _ids.size():
			var look := MeshInstance3D.new()
			look.mesh = PlayerModel.friend(_ids[i])[row % 2]
			look.position = Vector3((i - (_ids.size() - 1) * 0.5) * 1.3, 100.0 + (3 - row) * 1.45, 0)
			look.rotation.y = PI if row < 2 else PI * 0.75
			all.add_child(look)
	_view.size = Vector2i(_ids.size() * 220, 960)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 5.9
	_camera.global_position = Vector3(0, 102.8, 20)
	_camera.global_basis = Basis.IDENTITY
	await _shoot("friends")
	_view.size = Vector2i(200, 148)
	await _shoot("friends_small")
	all.free()


func _moves() -> void:
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	for i in _ids.size():
		var player: CharacterBody3D = PlayerScript.new()
		player.position = Vector3(0, 0.05, (i - (_ids.size() - 1) * 0.5) * GAP)
		add_child(player)
		_players.append(player)
	Game.kill_y = -50.0
	Game.start_level()
	for title: String in SETS:
		for i in _ids.size():
			Game.save.merge({"character": _ids[i], "hat": SETS[title][0]}, true)
			for slot: String in Game.BODY_WEAR_ORDER:
				Game.save[slot] = SETS[title][1] if Game.wear_slot(SETS[title][1]) == slot else ""
			_players[i]._rebuild_model(_ids[i])
		var tiles: Array[Image] = []
		# From the left side (the animals run to -X), from behind and above, and from the front.
		for from: Vector3 in [Vector3(-2, 4.5, 11), Vector3(9, 4.6, 0), Vector3(-9, 3.0, 0)]:
			var across := absf(from.z) > 5.0
			_line_up(across)
			await _ticks(60)
			await _tile(tiles, from)
			Input.action_press("move_left")
			await _ticks(26)
			await _tile(tiles, from)
			await _ticks(5)
			await _tile(tiles, from)
			Input.action_press("jump")
			await _ticks(6)
			await _tile(tiles, from)
			await _ticks(30)
			await _tile(tiles, from)
			Input.action_release("jump")
			await _ticks(40)
			Input.action_press("roll")
			await _ticks(5)
			await _tile(tiles, from)
			await _ticks(8)
			await _tile(tiles, from)
			Input.action_release("roll")
			Input.action_release("move_left")
			await _ticks(60)
			for player in _players:
				player._invulnerable = 0.0
				player.take_hit(player.global_position + Vector3.LEFT)
			await _ticks(12)
			await _tile(tiles, from)
			Game.hearts = 3
			await _ticks(90)
		var sheet := Image.create(tiles[0].get_width() * 4, tiles[0].get_height() * 6, false, Image.FORMAT_RGB8)
		for i in tiles.size():
			sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, tiles[i].get_size()), Vector2i(i % 4 * tiles[i].get_width(), i / 4 * tiles[i].get_height()))
		sheet.save_png(_folder.path_join("moves_%s.png" % title))
		print("shot moves_", title)
	for player in _players:
		player.free()
	Game.player = null


## Beside each other for a view along the way, behind each other for a view from the side.
func _line_up(across: bool) -> void:
	for i in _ids.size():
		var player := _players[i]
		player.velocity = Vector3.ZERO
		player.global_position = Vector3((i - (_ids.size() - 1) * 0.5) * 1.9 + 20.0, 0.05, 0) if across else Vector3(20.0, 0.05, (i - (_ids.size() - 1) * 0.5) * 1.5)
		player._heading = Vector3.LEFT
		player.rotation.y = PI * 0.5


func _tile(tiles: Array[Image], from: Vector3) -> void:
	var middle := Vector3.ZERO
	for player in _players:
		middle += player.global_position / _players.size()
	_view.size = Vector2i(_players.size() * 127, 300)
	_camera.fov = 27.0 if absf(from.z) > 5.0 else 30.0
	_camera.global_position = middle + from
	_camera.look_at(middle + Vector3(0, 0.65, 0))
	_camera.reset_physics_interpolation()
	await RenderingServer.frame_post_draw
	var shot := _view.get_texture().get_image()
	shot.convert(Image.FORMAT_RGB8)
	tiles.append(shot)


func _shoot(title: String) -> void:
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_folder.path_join(title + ".png"))
	print("shot ", title)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _build_stage() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = Game.WORLD
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(200, 1, 60)
	floor_body.add_child(shape)
	var look := MeshInstance3D.new()
	look.mesh = BoxMesh.new()
	look.mesh.size = shape.shape.size
	look.mesh.material = StandardMaterial3D.new()
	look.mesh.material.albedo_color = Color(0.55, 0.75, 0.45)
	floor_body.add_child(look)
	floor_body.position.y = -0.5
	add_child(floor_body)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.60, 0.80, 0.78)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.95)
	env.environment.ambient_light_energy = 0.5
	add_child(env)
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_view.world_3d = get_viewport().find_world_3d()
	_view.add_child(_camera)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
