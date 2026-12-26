extends Node
## Pictures of the look in every place: three player views each, and one on the lowest quality.
## Also compares triangles and draw calls with the look off and on. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/k_shots.tscn -- C:/some/folder [before] [place ...]
## "before" takes the pictures without the look, as before_<place>_<n>.png.

const PlayerScript := preload("res://scripts/player.gd")
const LOOK := "res://scripts/look.gd"
const HubScript := preload("res://scripts/levels/level_hub.gd")
## Player position and camera direction.
const VIEWS := {
	"meadow": [[Vector3(0, 0, 5), Vector3(0, 0, -1)], [Vector3(0, 2.4, -58), Vector3(0.2, 0, -1)], [Vector3(27.5, 10, -117), Vector3(1, 0, -0.4)]],
	"snow": [],
	"forest": [[Vector3(0, 0, 8), Vector3(0, 0, -1)], [Vector3(24, 6.8, -38), Vector3(1, -0.05, 0)], [Vector3(-7, 15.6, -80), Vector3(0, 0, -1)]],
	"desert": [],
	"sky": [],
	"hub": [],
}

var _folder := ""
var _camera: Camera3D
var _fails := 0


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	_folder = args.pop_front()
	DirAccess.make_dir_recursive_absolute(_folder)
	var before := "before" in args
	args.erase("before")
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "hat": "", "character": "chick"}, true)
	for place: String in VIEWS:
		if args.is_empty() or place in args:
			await _place(place, before)
	Game.in_hub = false
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT k_shots: ", "ok" if _fails == 0 else "FAIL")
	get_tree().quit(mini(_fails, 1))


func _place(place: String, before: bool) -> void:
	Game.in_hub = place == "hub"
	if not Game.in_hub:
		Game.save.level = place
	Game.reset_run()
	var script: Script = load(Game.HUB.script if Game.in_hub else Game.level_entry().script)
	var level: Node3D = script.new()
	add_child(level)
	Game.save.quality = 1
	Game.apply_settings()
	var player: CharacterBody3D = PlayerScript.new()
	player.transform = Game.checkpoint
	add_child(player)
	player.set_physics_process(false)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	var views: Array = VIEWS[place].duplicate()
	if place == "hub":
		var gate := HubScript.around(HubScript.gate_angle(1, Game.LEVELS.size()), HubScript.GATE_REACH - 6.5)
		var edge := HubScript.around(188.0, 12.0)
		views = [[HubScript.SPAWN, Vector3.FORWARD], [gate, gate], [edge, -edge]]
	elif views.is_empty():
		var path: Array = script.main_path()
		for part: float in [0.02, 0.36, 0.7]:
			var i := int(path.size() * part)
			var ahead := Vector3.ZERO
			for k in range(i + 1, path.size()):
				ahead = ((path[k][0] as Vector3) - (path[i][0] as Vector3)).slide(Vector3.UP)
				if ahead.length() > 5.0:
					break
			views.append([path[i][0], ahead])
	if before:
		for i in views.size():
			await _view(player, views[i], "before_%s_%d" % [place, i])
	else:
		# Compared with everything in the level standing still, so only the look differs.
		await _view(player, views[0], "")
		level.process_mode = Node.PROCESS_MODE_DISABLED
		player.process_mode = Node.PROCESS_MODE_DISABLED  # the player blinks
		# One round unmeasured: triggers still answer to the freeze itself.
		for view: Array in views:
			await _view(player, view, "")
		var plain: Array[Vector2i] = []
		for view: Array in views:
			plain.append(await _view(player, view, ""))
		var look: Node = load(LOOK).apply(level)
		# Drifting petals (meadow, village) are the one thing the look may add: one draw call, two triangles each.
		var petals := look.get_node_or_null("Petals") as CPUParticles3D
		var spare := Vector2i(petals.amount * 2, 1) if petals else Vector2i.ZERO
		for i in views.size():
			var cost := await _view(player, views[i], "")
			print("%s view %d: look off %s, on %s (triangles, draw calls)" % [place, i, plain[i], cost])
			if cost.y > plain[i].y + spare.y or cost.x > plain[i].x + spare.x:
				_fails += 1
				print("FAIL the look costs draw calls or triangles")
		level.process_mode = Node.PROCESS_MODE_INHERIT
		player.process_mode = Node.PROCESS_MODE_INHERIT
		look.set_process(true)
		for i in views.size():
			await _view(player, views[i], "%s_%d" % [place, i])
		Game.save.quality = 0
		Game.apply_settings()
		await _view(player, views[0], "%s_low" % place)
	level.free()
	player.free()
	_camera.free()
	await get_tree().process_frame


func _view(player: Node3D, view: Array, picture: String) -> Vector2i:
	var pos: Vector3 = view[0]
	var look: Vector3 = (view[1] as Vector3).normalized()
	player.global_position = pos
	player.rotation.y = atan2(-look.x, -look.z)
	player.reset_physics_interpolation()
	_camera.global_position = pos + Vector3.UP * 3.2 - look * 6.0
	_camera.look_at(_camera.global_position + look + Vector3.DOWN * 0.3)
	_camera.reset_physics_interpolation()
	for k in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if picture != "":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	return Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
