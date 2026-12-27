extends Node
## Rendering cost of the levels and the village: triangles of the whole level, and triangles and draw calls
## of single views along the path (both include the shadow pass). Fails when a view is over its
## budget. The views need a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 12000 res://tests/q_budget.tscn
## With "-- <folder>" the views are also saved as <folder>/<level>_<n>.png.

const PlayerScript := preload("res://scripts/player.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const HubShot := preload("res://tests/h_hub_shot.gd")
const FireworksScript := preload("res://scripts/things/hub_fireworks.gd")
## Per level: most triangles in the whole level, in one view, most draw calls in one view. About 5 %
## above what was measured; no view may go past 110000 triangles.
const BUDGETS := {
	"meadow": [135000, 110000, 72],
	"snow": [96500, 78500, 83],
	"forest": [150500, 102500, 97],
	"desert": [102000, 56000, 76],
	"sky": [100000, 60000, 80],
	"lantern": [100000, 60000, 80],
	"cave": [100000, 60000, 80],
	"palm": [100000, 60000, 80],
	"hub": [90000, 80000, 80],
}
const SPOTS := 10
## Player position and camera direction. The other levels use evenly spaced spots of their path.
const FOREST_VIEWS: Array[Array] = [
	[Vector3(0, 0, 8), Vector3(0, 0, -1)], [Vector3(0, 2, -23.5), Vector3(0, 0.05, -1)],
	[Vector3(0, 5.6, -36.6), Vector3(1, 0, -0.1)], [Vector3(24, 6.8, -38), Vector3(1, -0.05, 0)],
	[Vector3(48, 6.8, -43), Vector3(0, 0, -1)], [Vector3(43, 8, -79.6), Vector3(-1, 0.1, 0)],
	[Vector3(16, 11.4, -79.6), Vector3(-1, 0, 0)], [Vector3(-7, 15.6, -80), Vector3(0, 0, -1)],
	[Vector3(-7, 19, -128), Vector3(0, -0.05, -1)], [Vector3(-7, 19.4, -140.5), Vector3(0, 0, -1)],
]

var _fails := 0
var _folder := ""
var _camera: Camera3D
var _heaviest: Dictionary = {}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0] if args.size() > 0 else ""
	if _folder != "":
		DirAccess.make_dir_recursive_absolute(_folder)
	var windowed := DisplayServer.get_name() != "headless"
	var saved := Game.save.duplicate(true)
	Game.save.quality = 1
	Game.save.hat = ""
	Game.save.face = ""
	Game.save.neck = ""
	Game.save.back = ""
	Game.save.character = "chick"
	if windowed:
		_heaviest = _heaviest_outfit()
		print("Packed outfit: ", _heaviest)
	for entry in Game.LEVELS:
		# Levels without a budget here belong to other tests.
		if BUDGETS.has(entry.id):
			await _level(entry, windowed)
	# The village, with as many friends in it as there can be.
	Game.in_hub = true
	Game.save.level = "forest"
	Game.save.hub_coins = 0
	for entry in Game.LEVELS:
		Game.save.levels[entry.id] = {"best_time": 90.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7}
	await _level(Game.HUB, windowed)
	Game.in_hub = false
	Game.save = saved
	Game._save()
	Game.apply_settings()
	if not windowed:
		print("RESULT budget: views NOT measured (needs a window)")
		get_tree().quit(2)
		return
	print("RESULT budget: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _level(entry: Dictionary, windowed: bool) -> void:
	var id: String = entry.id
	if not Game.in_hub:
		Game.save.level = id
	Game.reset_run()
	var script: Script = load(entry.script)
	var level: Node3D = script.new()
	add_child(level)
	Game.apply_settings()
	var total := _count(level)
	var budget: Array = BUDGETS[id]
	print("== %s: whole level %d triangles (budget %d)" % [id, total, budget[0]])
	_check(total <= budget[0], "%s whole level" % id)
	if windowed:
		_set_outfit({})
		var player: CharacterBody3D = PlayerScript.new()
		player.transform = Game.checkpoint
		add_child(player)
		player.set_physics_process(false)
		_camera = Camera3D.new()
		_camera.fov = 55
		_camera.far = 400
		add_child(_camera)
		var views := FOREST_VIEWS
		if Game.in_hub:
			views = HubShot.views()
		elif id == "palm":
			views = _along(script.main_path())
			views.append_array([[script.SPAWN, Vector3.FORWARD], [script.SPRING, Vector3.FORWARD],
				[Vector3(-16, 4, -129), Vector3.RIGHT], [script.GATE + Vector3.BACK * 5, Vector3.FORWARD]])
		elif id == "cave":
			views = _along(script.main_path())
			views.append_array([[script.OVERLOOK, Vector3(0.4, 0, -1)], [script.HIDDEN_ROOM, Vector3.RIGHT],
				[Vector3(80, 2, -93), Vector3.FORWARD], [Vector3(80, 6, -98), Vector3.FORWARD],
				[script.GOAL + Vector3.BACK * 4, Vector3.FORWARD]])
			Game.start_level()
			for resonator: Node3D in level.resonators:
				resonator.hit(null, &"attack")
				resonator.set_physics_process(false)
		elif id != "forest":
			views = _along(script.main_path())
		var worst := Vector2i.ZERO
		for i in views.size():
			var found := await _view(player, views[i], "%s_%d" % [id, i])
			worst = Vector2i(maxi(worst.x, found.x), maxi(worst.y, found.y))
		if Game.in_hub:
			# The feast of a finished village, seen from the arrival: three bursts in the air.
			var show: Node3D = FireworksScript.new()
			level.add_child(show)
			await get_tree().create_timer(1.7).timeout
			var found := await _view(player, views[0], "%s_fireworks" % id)
			worst = Vector2i(maxi(worst.x, found.x), maxi(worst.y, found.y))
			_check(show.shots >= 3, "fireworks were running")
			show.free()
		print("%s worst view: %d triangles (budget %d), %d draw calls (budget %d)" % [id, worst.x, budget[1], worst.y, budget[2]])
		_check(worst.x <= budget[1], "%s view triangles" % id)
		_check(worst.y <= budget[2], "%s view draw calls" % id)
		var dressed_worst := Vector2i.ZERO
		for head_id: String in [_heaviest.get("head", ""), "propeller"]:
			_set_outfit(_heaviest.merged({"head": head_id}, true))
			Game.hat_changed.emit(Game.wear_id("head"))
			for i: int in views.size():
				var found: Vector2i = await _view(player, views[i], "%s_%s_%d" % [id, head_id, i])
				dressed_worst = Vector2i(maxi(dressed_worst.x, found.x), maxi(dressed_worst.y, found.y))
		print("%s dressed view: %d triangles (budget %d), %d draw calls (budget %d)" % [
			id, dressed_worst.x, budget[1], dressed_worst.y, budget[2]])
		_check(dressed_worst.x <= budget[1], "%s dressed view triangles" % id)
		_check(dressed_worst.y <= budget[2], "%s dressed view draw calls" % id)
		_camera.free()
		player.free()
	level.free()
	await get_tree().process_frame


func _heaviest_outfit() -> Dictionary:
	var outfit: Dictionary = {}
	for slot: String in Game.WEAR_SLOTS:
		var largest: int = 0
		for entry: Dictionary in Game.wear_list(slot):
			var id: String = entry.id
			if id.is_empty() or id in PlayerModel.HIDES.face:
				continue
			var prefix: String = "hat_" if slot == "head" else "acc_"
			var mesh: Mesh = PlayerModel.model(prefix + id)
			if mesh and mesh.get_faces().size() > largest:
				largest = mesh.get_faces().size()
				outfit[slot] = id
		_check(outfit.has(slot), "packed outfit includes " + slot)
	return outfit


func _set_outfit(outfit: Dictionary) -> void:
	for slot: String in Game.WEAR_SLOTS:
		Game.save[Game.WEAR_KEYS[slot]] = outfit.get(slot, "")


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL ", text)


## Spots evenly spaced along the path, looking the way the path goes.
func _along(path: Array) -> Array[Array]:
	var length := 0.0
	for i in range(1, path.size()):
		length += (path[i][0] as Vector3).distance_to(path[i - 1][0])
	var views: Array[Array] = []
	var done := 0.0
	var leg := 1
	for k in SPOTS:
		var want := length * k / float(SPOTS)
		while leg < path.size() - 1 and done + (path[leg][0] as Vector3).distance_to(path[leg - 1][0]) < want:
			done += (path[leg][0] as Vector3).distance_to(path[leg - 1][0])
			leg += 1
		var from: Vector3 = path[leg - 1][0]
		var to: Vector3 = path[leg][0]
		var pos := from.lerp(to, clampf((want - done) / maxf(from.distance_to(to), 0.01), 0.0, 1.0))
		var ahead := Vector3.ZERO
		for i in range(leg, path.size()):
			ahead = (path[i][0] as Vector3) - pos
			ahead.y = 0.0
			if ahead.length() > 5.0:
				break
		views.append([pos, ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD])
	return views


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
	var found := Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if _folder != "":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	print("  %s at %s: %d triangles, %d draw calls" % [picture, pos.snapped(Vector3.ONE * 0.1), found.x, found.y])
	return found


## Triangles of every mesh in the level, and the heaviest nodes (sections and MultiMeshes).
func _count(level: Node3D) -> int:
	var total := 0
	var groups := {}
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var copies := 1
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D:
			mesh = node.multimesh.mesh
			copies = node.multimesh.instance_count
		if mesh == null:
			continue
		var triangles := mesh.get_faces().size() / 3 * copies
		total += triangles
		var top: Node = node
		while top.get_parent() != level:
			top = top.get_parent()
		var key := String(top.name).rstrip("0123456789")
		if node is MultiMeshInstance3D and node == top:
			key += " x%d" % copies
		groups[key] = groups.get(key, 0) + triangles
	var keys := groups.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return groups[a] > groups[b])
	for key: String in keys.slice(0, 16):
		print("    %7d %s" % [groups[key], key])
	return total
