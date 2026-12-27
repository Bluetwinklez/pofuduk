extends Node
## Contact sheets of the characters: every animal from three sides at the distance of the game camera
## and close up, faces, hats, wearables, enemies, friends and the boss. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/n_sheet.tscn -- C:/some/folder

const PlayerModel := preload("res://scripts/player_model.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const HATS: Array[String] = ["cap", "straw", "party", "beanie", "tophat", "crown", "pirate", "wizard", "chef",
	"flowers", "explorer", "propeller", "cowboy", "bucket", "pompom", "mushroom", "headphones", "knight"]
const WEAR: Array[String] = ["scarf", "cape", "backpack", "bowtie", "bandana", "glasses"]
const STEP := 1.25

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _folder := "res://build/shots/chars"
var _ids: Array[String] = []


func _ready() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	for entry in Game.CHARACTERS:
		_ids.append(entry.id)
	_build_stage()
	# As in the game: a phone screen, one animal 7.5 m away.
	_view.size = Vector2i(844, 390)
	for side: Array in [["front", PI], ["back", 0.0], ["three_quarter", PI * 0.78]]:
		var row := _grid([_ids], "", "", side[1])
		await _shoot("game_" + side[0], Vector3(0, 2.4, 6.3), Vector3(0, 0.6, 0), 45)
		row.free()
	_view.size = Vector2i(1900, 520)
	for side: Array in [["front", PI], ["back", 0.0], ["three_quarter", PI * 0.78], ["side", PI * 0.5]]:
		var row := _grid([_ids], "", "", side[1])
		await _shoot("close_" + side[0], Vector3(0, 1.5, 9.0), Vector3(0, 0.66, 0), 17)
		row.free()
	var faces := _grid([_ids, _ids, _ids], "", "", PI)
	var moods: Array[StringName] = [&"sleepy", &"happy", &"hurt"]
	for i in faces.get_child_count():
		faces.get_child(i).set_mood(moods[i / _ids.size()])
	_view.size = Vector2i(1900, 1200)
	await _shoot("faces", Vector3(0, 2.6, 16.0), Vector3(0, 2.2, 0), 22)
	faces.free()
	await _dressed("hats_a", HATS.slice(0, 6), [])
	await _dressed("hats_b", HATS.slice(6, 12), [])
	await _dressed("hats_c", HATS.slice(12), [])
	await _dressed("wear", [], WEAR)
	await _others()
	get_tree().quit()


## All animals by six things, from the front and from behind.
func _dressed(title: String, hats: Array, wear: Array) -> void:
	_view.size = Vector2i(1700, 1560)
	for turn: Array in [["front", PI * 0.92], ["back", PI * 0.08]]:
		var all := Node3D.new()
		_view.add_child(all)
		for row in 6:
			var line := _grid([_ids], hats[row] if hats else "", wear[row] if wear else "", turn[1])
			line.position.y = (5 - row) * 1.55
			line.reparent(all)
		await _shoot("%s_%s" % [title, turn[0]], Vector3(0, 5.6, 30.0), Vector3(0, 4.7, 0), 18)
		all.free()


func _others() -> void:
	var stand := Node3D.new()
	_view.add_child(stand)
	for spiky: bool in [false, true]:
		for i in 4:
			var look := MeshInstance3D.new()
			look.mesh = Enemy.beetle_mesh(spiky)
			look.position = Vector3((i - 1.5) * 1.7, 0 if spiky else 1.5, 0)
			look.rotation.y = [PI, PI * 0.75, PI * 0.5, 0.0][i]
			stand.add_child(look)
	_view.size = Vector2i(1400, 700)
	await _shoot("enemies", Vector3(0, 2.6, 12.0), Vector3(0, 1.2, 0), 16)
	stand.free()
	stand = Node3D.new()
	_view.add_child(stand)
	for i in _ids.size():
		for k in 3:
			var look := MeshInstance3D.new()
			look.mesh = PlayerModel.friend(_ids[i])[k / 2]
			look.position = Vector3((i - (_ids.size() - 1) * 0.5) * STEP, (2 - k) * 1.55, 0)
			look.rotation.y = [PI, 0.0, PI][k]
			stand.add_child(look)
	_view.size = Vector2i(1700, 850)
	await _shoot("friends", Vector3(0, 2.6, 16.0), Vector3(0, 2.25, 0), 18)
	stand.free()
	stand = Node3D.new()
	_view.add_child(stand)
	var parts: Dictionary = PlayerModel.model_parts("forest_boss")
	for i in 4:
		var boss := Node3D.new()
		boss.position.x = (i - 1.5) * 4.4
		boss.rotation.y = [PI, PI * 0.78, 0.0, PI * 0.9][i]
		stand.add_child(boss)
		for part: String in parts:
			if part == ("EyesOpen" if i == 3 else "EyesDizzy"):
				continue
			var look := MeshInstance3D.new()
			look.mesh = parts[part]
			boss.add_child(look)
	_view.size = Vector2i(1500, 480)
	await _shoot("boss", Vector3(0, 5.0, 26.0), Vector3(0, 1.3, 0), 13)
	stand.free()


## Rows of animals, the first row on top. `turn` PI looks at the camera.
func _grid(rows: Array, hat: String, acc: String, turn: float) -> Node3D:
	var all := Node3D.new()
	_view.add_child(all)
	for r in rows.size():
		for i in rows[r].size():
			var model: Node3D = PlayerModel.build(rows[r][i], hat, acc)
			model.position = Vector3((i - (rows[r].size() - 1) * 0.5) * STEP, (rows.size() - 1 - r) * 1.55, 0)
			model.rotation.y = turn
			all.add_child(model)
	return all


func _build_stage() -> void:
	_view.msaa_3d = Viewport.MSAA_4X
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	_view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.60, 0.80, 0.78)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.95)
	env.environment.ambient_light_energy = 0.5
	_view.add_child(env)
	_view.add_child(_camera)


func _shoot(title: String, from: Vector3, at: Vector3, fov: float) -> void:
	_camera.fov = fov
	_camera.position = from
	_camera.look_at(at)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := _view.get_texture().get_image().save_png(_folder.path_join(title + ".png"))
	print("%s: %s" % [title, "saved" if error == OK else "NOT SAVED"])
