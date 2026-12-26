extends Node
## Saves pictures of the animals and hats. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 640x360 --quit-after 3000 res://tests/n_shot.tscn -- C:/some/folder

const PlayerModel := preload("res://scripts/player_model.gd")

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _folder := ""


func _ready() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	_build_stage()
	var ids: Array = Game.CHARACTERS.map(func(entry: Dictionary) -> String: return entry.id)
	var row := _line_up(ids, "")
	await _shoot("front", Vector3(0, 1.5, -6.2), Vector3(0, 0.55, 0), 30)
	await _shoot("back34", Vector3(-3.4, 2.6, 5.6), Vector3(0, 0.45, 0), 32)
	await _shoot("side", Vector3(6.4, 1.6, -3.0), Vector3(0, 0.5, 0), 28)
	# The pose of a running player, to see that the parts stay together.
	for model: Node3D in row.get_children():
		model.get_node("Head").rotation.z = 0.12
		model.get_node("Tail").rotation.y = 0.45
		model.get_node("FootL").position += Vector3(0, 0.1, 0.2)
		model.get_node("FootR").position += Vector3(0, 0.0, -0.2)
	await _shoot("pose", Vector3(-3.4, 2.0, 5.6), Vector3(0, 0.45, 0), 32)
	row.free()
	row = _line_up(ids.slice(0, 3), "")
	await _shoot("close_a", Vector3(0.9, 1.2, -4.2), Vector3(0, 0.62, 0), 24)
	row.free()
	row = _line_up(ids.slice(3), "")
	await _shoot("close_b", Vector3(0.9, 1.2, -4.2), Vector3(0, 0.62, 0), 24)
	row.free()
	for hat in Game.HATS:
		if hat.id == "":
			continue
		row = _line_up(ids, hat.id)
		await _shoot("hat_%s_front" % hat.id, Vector3(0, 1.7, -6.2), Vector3(0, 0.68, 0), 30)
		await _shoot("hat_%s_back" % hat.id, Vector3(-3.4, 2.6, 5.6), Vector3(0, 0.6, 0), 32)
		row.free()
	get_tree().quit()


func _build_stage() -> void:
	_view.size = Vector2i(1400, 560)
	_view.msaa_3d = Viewport.MSAA_4X
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 215, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.8
	_view.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.83, 0.96)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.72, 0.80, 0.95)
	env.environment.ambient_light_energy = 0.5
	_view.add_child(env)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.55, 0.75, 0.45)
	plane.material = grass
	ground.mesh = plane
	_view.add_child(ground)
	_view.add_child(_camera)


func _line_up(ids: Array, hat: String) -> Node3D:
	var row := Node3D.new()
	_view.add_child(row)
	for i in ids.size():
		var model: Node3D = PlayerModel.build(ids[i], hat)
		model.position.x = (i - (ids.size() - 1) * 0.5) * 1.12
		row.add_child(model)
	return row


func _shoot(title: String, from: Vector3, at: Vector3, fov: float) -> void:
	_camera.fov = fov
	_camera.position = from
	_camera.look_at(at)
	for k in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_folder + "/" + title + ".png")
	print("%s: draw calls %d" % [title, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
