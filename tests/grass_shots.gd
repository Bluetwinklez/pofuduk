extends Node
## Pictures of the ground plants from fixed spots, and how bright their pixels are. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --fixed-fps 60 --quit-after 20000 res://tests/grass_shots.tscn -- before

const PlayerScript := preload("res://scripts/player.gd")
const LookScript := preload("res://scripts/look.gd")
const FOLDER := "res://build/shots/grass"

var _camera: Camera3D
var _level: Node3D
var _prefix := "now"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "hat": "", "face": "", "neck": "", "back": "", "character": "chick", "reduce_motion": false}, true)
	for entry in Game.LEVELS:
		if entry.id in ["meadow", "forest", "desert", "lantern"]:
			await _shoot(entry)
	Game.save = saved
	Game._save()
	Game.apply_settings()
	get_tree().quit(0)


func _shoot(entry: Dictionary) -> void:
	var id: String = entry.id
	Game.save.level = id
	Game.reset_run()
	var script: Script = load(entry.script)
	_level = script.new()
	add_child(_level)
	var look: Node = LookScript.apply(_level, id)
	Game.apply_settings()
	var player: CharacterBody3D = PlayerScript.new()
	player.transform = Game.checkpoint
	add_child(player)
	player.set_physics_process(false)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	var petals := look.get_node_or_null("Petals") as Node3D
	if petals:
		petals.free()
		look.set("_petals", null)
	var spots := _clusters(3)
	# The way the game looks at it: behind and above the player.
	var path: Array = script.main_path()
	var start: Vector3 = path[0][0]
	await _view(player, start, start + Vector3(0, 3.2, 6.0), start + Vector3(0, 2.6, 0), "%s_start" % id)
	for i in spots.size():
		var spot: Vector3 = spots[i]
		var stand := spot + Vector3(0.9, 0.05, -0.6)
		await _view(player, stand, spot + Vector3(0, 3.0, 5.6), spot + Vector3(0, 0.5, 0), "%s_play%d" % [id, i])
		await _view(player, stand, spot + Vector3(0.3, 1.25, 2.7), spot + Vector3(0, 0.25, 0), "%s_near%d" % [id, i])
	_camera.free()
	player.free()
	_level.free()
	await get_tree().process_frame


## Where the ground plants stand closest together, a few places far from each other.
func _clusters(wanted: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for node: MultiMeshInstance3D in _level.find_children("*", "MultiMeshInstance3D", true, false):
		if String(node.name).begins_with("Grass") or String(node.name).begins_with("Tufts"):
			for i in node.multimesh.instance_count:
				points.append(node.global_transform * node.multimesh.get_instance_transform(i).origin)
	for node: MeshInstance3D in _level.find_children("Plants*", "MeshInstance3D", true, false):
		var arrays := node.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in range(0, verts.size(), 40):
			if colors[i].a < 0.975:
				points.append(node.global_transform * verts[i])
	var scores: Array[int] = []
	for a in points:
		var n := 0
		for b in points:
			if a.distance_squared_to(b) < 6.0:
				n += 1
		scores.append(n)
	var out: Array[Vector3] = []
	while out.size() < wanted:
		var best := -1
		for i in points.size():
			if (best < 0 or scores[i] > scores[best]) and out.all(func(p: Vector3) -> bool: return p.distance_to(points[i]) > 14.0):
				best = i
		if best < 0:
			break
		out.append(points[best])
	return out


func _view(player: Node3D, stand: Vector3, eye: Vector3, target: Vector3, picture: String) -> void:
	player.global_position = stand
	player.reset_physics_interpolation()
	_camera.global_position = eye
	_camera.look_at(target)
	_camera.reset_physics_interpolation()
	_level.process_mode = Node.PROCESS_MODE_DISABLED
	var shown := await _grab()
	shown.save_png("%s/%s_%s.png" % [FOLDER, _prefix, picture])
	var plants: Array[Node] = []
	for pattern: String in ["Grass*", "Tufts*", "Plants*"]:
		plants.append_array(_level.find_children(pattern, "GeometryInstance3D", true, false))
	for node: GeometryInstance3D in plants:
		node.visible = false
	var hidden := await _grab()
	for node: GeometryInstance3D in plants:
		node.visible = true
	_level.process_mode = Node.PROCESS_MODE_INHERIT
	var luma := 0.0
	var under := 0.0
	var count := 0
	for y in shown.get_height():
		for x in shown.get_width():
			var a := shown.get_pixel(x, y)
			var b := hidden.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.06:
				luma += a.get_luminance()
				under += b.get_luminance()
				count += 1
	print("LUMA %s %s: plants %.4f ground behind %.4f pixels %d" % [_prefix, picture, luma / maxi(count, 1), under / maxi(count, 1), count])


func _grab() -> Image:
	for k in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()
