extends Node
## The look (scripts/look.gd) in every place, without a window:
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/k_look.tscn

const Look := preload("res://scripts/look.gd")
const Parts := preload("res://scripts/level_parts.gd")

var _fails := 0


func _check(ok: bool, text: String) -> void:
	print("ok   " if ok else "FAIL ", text)
	if not ok:
		_fails += 1


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var file := FileAccess.get_file_as_string(Game.SAVE_PATH)
	Game.save.quality = 1
	var material := Parts.vertex_material()
	_check(material == Parts.vertex_material(), "one shared material")
	for place: String in Look.PLACES:
		await _place(place, material)
	for entry in Game.LEVELS:
		_check(Look.PLACES.has(entry.id), "a look for level " + entry.id)
	await _main_scene()
	Game.in_hub = false
	Game.save = saved
	# What was on disk goes back exactly as it was.
	if file != "":
		var out := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		out.store_string(file)
		out.close()
	elif FileAccess.file_exists(Game.SAVE_PATH):
		Game.erase_save_files()
	Game.apply_settings()
	print("RESULT k_look: ", "ok" if _fails == 0 else "FAIL")
	get_tree().quit(mini(_fails, 1))


func _build(place: String) -> Node3D:
	Game.in_hub = place == "hub"
	if not Game.in_hub:
		Game.save.level = place
	Game.reset_run()
	var level: Node3D = load(Game.HUB.script if Game.in_hub else Game.level_entry().script).new()
	add_child(level)
	return level


func _place(place: String, material: ShaderMaterial) -> void:
	var counts: Array[int] = []
	for round in 3:
		var level := _build(place)
		var level_sun: DirectionalLight3D = get_tree().get_nodes_in_group("sun")[0]
		var old_turn := level_sun.rotation
		var children := level.get_child_count()
		var look := Look.apply(level)
		if round == 0:
			_check(look.place == place, place + ": the place is known")
			_check(look.environment != null and look.environment.sky.sky_material is ShaderMaterial, place + ": sky restyled")
			_check(look.sun == level_sun and look.sun.light_color == Look.PLACES[place].sun[0] and look.sun.rotation == old_turn and look.sun.shadow_enabled, place + ": sun restyled, angle and shadow kept")
			_check(look.environment.fog_enabled and look.environment.fog_density < 0.01, place + ": thin fog")
			_check(level.get_child_count() == children + 1, place + ": one node added")
			_check(material.shader == Parts.WORLD_SHADER and material.get_shader_parameter("detail") == Look.DETAILS[place], place + ": painted detail set")
			_check(_uses(level, material) > 3, place + ": the scenery uses the shared material")
			var turned: float = look.environment.sky_rotation.y
			for k in 10:
				await get_tree().process_frame
			_check(look.environment.sky_rotation.y != turned, place + ": clouds drift")
			Game.set_setting("quality", 0)
			_check(material.shader == Parts.PLAIN_SHADER and not look.is_processing(), place + ": low quality is plain and still")
			Game.set_setting("quality", 2)
			_check(material.shader == Parts.WORLD_SHADER and look.is_processing(), place + ": high quality is painted again")
		level.free()
		await get_tree().process_frame
		await get_tree().process_frame
		counts.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	_check(counts[2] == counts[1], "%s: no nodes left behind %s" % [place, counts])
	_check(Game.settings_changed.get_connections().filter(func(c: Dictionary) -> bool: return not is_instance_valid(c.callable.get_object())).is_empty(), place + ": no dead signal connection")


## Surfaces in the level with this material.
func _uses(level: Node, material: Material) -> int:
	var found := 0
	for node: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count() if node.mesh else 0:
			if node.mesh.surface_get_material(i) == material:
				found += 1
	return found


## The hook in main.gd.
func _main_scene() -> void:
	Game.in_hub = false
	Game.save.level = "snow"
	# The title has the village behind it, so the level itself is started.
	Game.skip_title = true
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var look := main.get_node_or_null("Level/Look")
	_check(look != null and look.place == "snow", "main.gd applies the look")
	main.free()
	Game.skip_title = false
	await get_tree().process_frame
