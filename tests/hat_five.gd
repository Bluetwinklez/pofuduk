extends Node
## Five wearables on all the animals from the front, the side and the back, one picture per thing:
## rows are the views, columns the animals. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/hat_five.tscn -- C:/some/folder

const PlayerModel := preload("res://scripts/player_model.gd")
const THINGS: Array = [["wizard", ""], ["flowers", ""], ["propeller", ""], ["", "backpack"], ["", "bowtie"]]
const CELL := Vector2(1.3, 1.85)
const CELL_PIXELS := 260

var _view := SubViewport.new()
var _camera := Camera3D.new()


func _ready() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(folder)
	_build_stage()
	if OS.get_cmdline_user_args().size() > 1:
		await _ears(folder)
		return
	var animals: Array = Game.CHARACTERS.map(func(entry: Dictionary) -> String: return entry.id)
	var views: Array[float] = [PI * 0.93, PI * 0.5, PI * 0.07]
	_view.size = Vector2i(animals.size() * CELL_PIXELS, int(3 * CELL_PIXELS * CELL.y / CELL.x))
	_camera.size = 3 * CELL.y
	var middle := Vector3(0, 3 * CELL.y * 0.5 - 0.1, 0)
	_camera.position = middle + Vector3(0, sin(0.2), cos(0.2)) * 20.0
	_camera.look_at(middle)
	for thing: Array in THINGS:
		var title: String = "hat_" + thing[0] if thing[0] != "" else "acc_" + thing[1]
		var all := Node3D.new()
		_view.add_child(all)
		for row in 3:
			for i in animals.size():
				var model: Node3D = PlayerModel.build(animals[i], thing[0], thing[1])
				model.position = Vector3((i - (animals.size() - 1) * 0.5) * CELL.x, (2 - row) * CELL.y, 0)
				model.rotation.y = views[row]
				all.add_child(model)
				model.set_process(false)
		for k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var error := _view.get_texture().get_image().save_png(folder.path_join(title + ".png"))
		var mesh: Mesh = PlayerModel.model(title)
		print("%s: %s, %d triangles" % [title, "saved" if error == OK else "NOT SAVED",
			mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3])
		all.free()
	print("RESULT hat_five: done")
	get_tree().quit()


## "-- folder ears": the bent wizard tip between the ears, close, from all round.
func _ears(folder: String) -> void:
	var animals: Array[String] = ["cat", "rabbit", "fox"]
	var turns: Array[float] = [PI, PI * 0.75, PI * 1.25, 0.0, PI * 0.25, PI * 1.75]
	_view.size = Vector2i(1800, 1800)
	_camera.size = 3 * 1.6
	_camera.position = Vector3(0, 0, 20)
	for r in 3:
		for i in 6:
			var model: Node3D = PlayerModel.build(animals[r], "wizard")
			model.position = Vector3((i - 2.5) * 0.8, (2 - r) * 1.6 - 2.4, 0)
			model.rotation.y = turns[i]
			_view.add_child(model)
			model.set_process(false)
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(folder.path_join("wizard_ears.png"))
	print("RESULT hat_five: done")
	get_tree().quit()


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
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
