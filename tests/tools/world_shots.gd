extends Node
## Fixed views for the world comparison, and an isolated view of the land meshes.

const Budget := preload("res://tests/q_budget.gd")
const HubShot := preload("res://tests/h_hub_shot.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Look := preload("res://scripts/look.gd")
const I18n := preload("res://scripts/i18n.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Styles := preload("res://scripts/levels/world_style.gd")
const Parts := preload("res://scripts/level_parts.gd")

const CAMERA_FOV := 55.0
const CAMERA_FAR := 400.0
const EYE_HEIGHT := 3.2
const FOLLOW_DISTANCE := 6.0
const LOOK_DOWN := 0.3
const VIEW_SETTLE_FRAMES := 8

var _fails: int = 0


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	if DisplayServer.get_name() == "headless" or args.size() < 2:
		_fail("use a window and pass -- <output-root> <before|after|kit> [place ...]")
		_finish()
		return
	var output := ProjectSettings.globalize_path(String(args.pop_front()))
	var label: String = args.pop_front()
	var entries: Array[Dictionary] = []
	entries.assign(Game.LEVELS)
	entries.append(Game.HUB)
	if label not in ["before", "after", "kit"]:
		_fail("unknown picture set " + label)
	for id: String in args:
		if not entries.any(func(entry: Dictionary) -> bool: return entry.id == id):
			_fail("unknown place " + id)
	if label == "kit" and not args.is_empty():
		_fail("kit takes an output directory and no place selection")
	if _fails != 0:
		_finish()
		return

	var saved: Dictionary = Game.save.duplicate(true)
	var was_in_hub: bool = Game.in_hub
	var was_brave: bool = Game.brave
	Game.save = Game._fresh.duplicate(true)
	Game.save.merge({"quality": 1, "hat": "", "acc": "", "character": "chick",
		"muted": true, "reduce_motion": true, "shadows": true}, true)
	Game.brave = false
	if label == "kit":
		await _kit(output.path_join("kit"))
	else:
		for entry in entries:
			if args.is_empty() or entry.id in args:
				var id: String = entry.id
				await _place(entry, output.path_join(id).path_join(label))
	Game.save = saved
	Game.in_hub = was_in_hub
	Game.brave = was_brave
	Game._save()
	Game.apply_settings()
	_finish()


func _place(entry: Dictionary, folder: String) -> void:
	var status := DirAccess.make_dir_recursive_absolute(folder)
	if status != OK:
		_fail(folder + ": " + error_string(status))
		return
	var id: String = entry.id
	Game.in_hub = id == Game.HUB.id
	if not Game.in_hub:
		Game.save.level = id
	else:
		Game.save.level = "forest"
		for world: Dictionary in Game.LEVELS:
			Game.save.levels[world.id] = {"best_time": 90.0, "best_friends": 5,
				"medal": 3, "done": true, "stars": 7, "treasures": 7}
	Game.reset_run()
	var script := load(entry.script) as Script
	if script == null or not script.can_instantiate():
		_fail("cannot load " + id)
		return
	var level: Node3D = script.new()
	add_child(level)
	var player: CharacterBody3D = PlayerScript.new()
	player.transform = Game.checkpoint
	add_child(player)
	player.set_physics_process(false)
	Look.apply(level, id)
	I18n.fit_signs(level)
	Game.apply_settings()

	var camera := _camera(level)
	var views: Array[Array] = Budget.FOREST_VIEWS
	if Game.in_hub:
		views = HubShot.views()
	elif id != "forest":
		var budget := Budget.new()
		views = budget._along(script.main_path())
		budget.free()
	_vertices(level, id)
	for i in views.size():
		var spot: Vector3 = views[i][0]
		var ahead: Vector3 = (views[i][1] as Vector3).normalized()
		player.global_position = spot
		player.rotation.y = atan2(-ahead.x, -ahead.z)
		player.reset_physics_interpolation()
		player._update_shadow()
		camera.global_position = spot + Vector3.UP * EYE_HEIGHT - ahead * FOLLOW_DISTANCE
		camera.look_at(camera.global_position + ahead + Vector3.DOWN * LOOK_DOWN)
		await _save_picture(camera, folder.path_join("%s_%02d.png" % [id, i]))
	if "landmark_position" in level:
		var target: Vector3 = level.get("landmark_position")
		player.global_transform = Game.checkpoint
		player.reset_physics_interpolation()
		camera.global_position = Game.checkpoint.origin + Vector3(4, EYE_HEIGHT + 1.0, FOLLOW_DISTANCE)
		camera.look_at(target)
		await _save_picture(camera, folder.path_join(id + "_landmark.png"))
	player.free()
	level.free()
	await get_tree().process_frame


func _vertices(level: Node3D, id: String) -> void:
	var total := 0
	var sections := 0
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var count := 1
		if node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
		elif node is MultiMeshInstance3D:
			var instances := (node as MultiMeshInstance3D).multimesh
			if instances != null:
				mesh = instances.mesh
				count = instances.instance_count
		if mesh == null:
			continue
		var vertices := 0
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			vertices += positions.size()
		total += vertices * count
		if node.name == &"Looks":
			sections += vertices * count
			print("  %s %s vertices: %d" % [id, level.get_path_to(node), vertices * count])
	print("%s vertices: %d whole, %d in sections" % [id, total, sections])


func _kit(folder: String) -> void:
	var status := DirAccess.make_dir_recursive_absolute(folder)
	if status != OK:
		_fail(folder + ": " + error_string(status))
		return
	var level := Node3D.new()
	add_child(level)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_SKY
	world.environment.sky = Sky.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("d8dfef")
	world.environment.ambient_light_energy = 0.72
	level.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -32, 0)
	level.add_child(sun)
	var rim := PackedVector2Array([
		Vector2(-10, -7), Vector2(6, -8), Vector2(10, -3), Vector2(6, 0),
		Vector2(10, 7), Vector2(-2, 8), Vector2(-9, 5),
	])
	var style: Dictionary = Styles.ROWS.meadow
	var route := PackedVector3Array([Vector3(-8, 0, 0), Vector3(7, 0, -3)])
	var bridge := PackedVector3Array([Vector3(0, 0, 7.75), Vector3(0, 0, 15)])
	var skip: Array[PackedVector3Array] = [bridge]
	var terrain := MeshInstance3D.new()
	var pieces: Array[Array] = []
	for mesh: ArrayMesh in [Kit.cliff(rim, 0.0, style), Kit.lip(rim, 0.0, style),
		Kit.kerbs(rim, 0.0, style, skip), Kit.path_stones(route, style),
		Kit.deck(bridge[0], bridge[1], 2.8, 0.6, style), _preview_ground(rim, style.ground)]:
		pieces.append([mesh, &"", Transform3D.IDENTITY])
	terrain.mesh = Parts.merge(pieces)
	level.add_child(terrain)
	var horizon := MeshInstance3D.new()
	horizon.mesh = Kit.far_ring(PackedVector3Array([Vector3(50, -6, -32), Vector3(-48, 0, -96)]), style)
	level.add_child(horizon)
	# The paint of the place, as the game shows it.
	Look.apply(level, "meadow")
	var camera := _camera(level)
	camera.position = Vector3(8, EYE_HEIGHT + 1.2, 17)
	camera.look_at(Vector3(0, 0, 1))
	await _save_picture(camera, folder.path_join("player_height.png"))
	camera.position = Vector3(18, 16, 30)
	camera.look_at(Vector3(0, -2, 0))
	await _save_picture(camera, folder.path_join("three_quarter.png"))
	camera.position = Vector3(16, -11, 23)
	camera.look_at(Vector3(0, -2, 0))
	await _save_picture(camera, folder.path_join("below.png"))
	print("kit triangles: %d land and deck, %d horizon" % [terrain.mesh.get_faces().size() / 3.0, horizon.mesh.get_faces().size() / 3.0])
	level.free()


func _preview_ground(rim: PackedVector2Array, color: Color) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for point in rim:
		points.append(Vector3(point.x, -0.012, point.y))
		normals.append(Vector3.UP)
		colors.append(color)
	return Parts._colored_mesh(points, normals, colors, Geometry2D.triangulate_polygon(rim))


func _camera(parent: Node3D) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = CAMERA_FOV
	camera.far = CAMERA_FAR
	parent.add_child(camera)
	camera.make_current()
	return camera


func _save_picture(camera: Camera3D, path: String) -> void:
	camera.reset_physics_interpolation()
	for frame in VIEW_SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_fail("no image for " + path)
		return
	var status := image.save_png(path)
	if status != OK:
		_fail(path + ": " + error_string(status))


func _fail(message: String) -> void:
	_fails += 1
	print("FAIL ", message)


func _finish() -> void:
	print("RESULT world_shots: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))
