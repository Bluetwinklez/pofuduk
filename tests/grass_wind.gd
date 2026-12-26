extends Node
## The ground plants: their vertex alpha, the shader of each quality, and that "Reduce motion"
## stills the wind. With a window it also compares pictures of a tuft over time.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 20000 res://tests/grass_wind.tscn
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --fixed-fps 60 --quit-after 20000 res://tests/grass_wind.tscn

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const LookScript := preload("res://scripts/look.gd")

var _fails := 0


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.set_setting("quality", 1)
	Game.set_setting("reduce_motion", false)
	var material := Parts.vertex_material()
	for model_name: String in ["grass_tuft", "desert_tuft"]:
		_alphas(model_name, Parts.model(model_name), 0.0, 0.49)
	_alphas("forest_fern", ForestParts.model_mesh("forest_fern"), 0.0, 0.49)
	for model_name: String in ["tree_round", "bush", "desert_palm"]:
		_alphas(model_name, Parts.model(model_name), 0.49, 0.98)
	_check("tuft uses the shared material", Parts.model("grass_tuft").surface_get_material(0) == material)
	_check("wind on", material.get_shader_parameter("wind_amount") == 1.0)
	Game.set_setting("reduce_motion", true)
	_check("reduce motion stills the wind", material.get_shader_parameter("wind_amount") == 0.0)
	Game.set_setting("reduce_motion", false)
	_check("wind on again", material.get_shader_parameter("wind_amount") == 1.0)

	var holder := Node3D.new()
	add_child(holder)
	var look := LookScript.apply(holder, "meadow")
	if look.has_node("Petals"):
		# They drift with or without wind and would count as movement.
		look.get_node("Petals").free()
		look.set("_petals", null)
	_check("medium uses the grass shader", material.shader.resource_path == "res://shaders/world_grass.gdshader")
	Game.set_setting("quality", 0)
	_check("low uses the plain shader", material.shader.resource_path == "res://shaders/world_plain.gdshader")
	Game.set_setting("quality", 1)

	if DisplayServer.get_name() != "headless":
		await _pictures(holder)
	holder.free()
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT grass wind: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(text: String, good: bool) -> void:
	if not good:
		_fails += 1
	print("ok   " if good else "FAIL ", text)


## The least alpha of a model lies below its "still" value, and none above the model alpha.
func _alphas(model_name: String, mesh: ArrayMesh, from: float, to: float) -> void:
	var colors: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var low := 1.0
	var high := 0.0
	for color in colors:
		low = minf(low, color.a)
		high = maxf(high, color.a)
	_check("%s alpha %.3f .. %.3f" % [model_name, low, high], low > from and high < to)


func _pictures(holder: Node3D) -> void:
	var tuft := MeshInstance3D.new()
	tuft.mesh = Parts.model("grass_tuft")
	holder.add_child(tuft)
	var camera := Camera3D.new()
	holder.add_child(camera)
	camera.position = Vector3(0, 0.6, 1.4)
	camera.look_at(Vector3(0, 0.25, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	holder.add_child(light)
	for calm: bool in [false, true]:
		Game.set_setting("reduce_motion", calm)
		var first := await _grab(2)
		var most := 0
		for k in 4:
			var next := await _grab(23)
			var changed := _changed(first, next)
			most = maxi(most, changed)
		print("  reduce motion %s: %d pixels change over time" % [calm, most])
		_check("tuft %s" % ("stands still" if calm else "moves"), most == 0 if calm else most > 200)
	Game.set_setting("reduce_motion", false)
	await _copies(holder, tuft)


## A turned copy of a MultiMesh bends like the same tuft standing on its own: the wind is taken
## into the copy's own axes. The shader's clock is stopped so both pictures show one moment.
func _copies(holder: Node3D, tuft: MeshInstance3D) -> void:
	var turned := Transform3D(Basis(Vector3.UP, 2.4).scaled(Vector3.ONE * 1.3), Vector3.ZERO)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = tuft.mesh
	multi.instance_count = 1
	multi.set_instance_transform(0, turned)
	var copies := MultiMeshInstance3D.new()
	copies.multimesh = multi
	holder.add_child(copies)
	Engine.time_scale = 0.0
	tuft.transform = turned
	copies.visible = false
	var alone := await _grab(4)
	tuft.visible = false
	copies.visible = true
	var copy := await _grab(4)
	Game.set_setting("reduce_motion", true)
	var still := await _grab(4)
	Game.set_setting("reduce_motion", false)
	Engine.time_scale = 1.0
	var apart := _changed(alone, copy)
	var bent := _changed(copy, still)
	print("  copy against single tuft: %d pixels differ; bent against still: %d" % [apart, bent])
	_check("a turned copy bends with the wind", apart < 10 and bent > 100)


func _changed(first: Image, next: Image) -> int:
	var changed := 0
	for y in first.get_height():
		for x in first.get_width():
			var a := first.get_pixel(x, y)
			var b := next.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.06:
				changed += 1
	return changed


func _grab(frames: int) -> Image:
	for k in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()
