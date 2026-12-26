extends Node3D
## Pictures of "Kum Harabeleri" from fixed spots with triangles and draw calls of each view, counted
## like tests/q_budget.gd (shadow pass included, no HUD), plus evenly spaced spots of the path.
## Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 6000 res://tests/d_desert_shot.tscn -- C:/some/folder

const LevelScript := preload("res://scripts/levels/level_desert.gd")
const PlayerScript := preload("res://scripts/player.gd")
const MAX_TRIANGLES := 110000
const MAX_DRAW_CALLS := 120
const SPOTS := 16
## Player position, direction the camera looks, sun stone that is pressed for the picture (-1 none).
const VIEWS: Array[Array] = [
	[Vector3(0, 0, 8), Vector3(0, 0, -1), -1], [Vector3(3.2, 0, 0.5), Vector3(-0.3, 0, -1), 0],
	[Vector3(0, 1, -16), Vector3(0, 0, -1), -1], [Vector3(3.0, 1, -23.6), Vector3(-0.35, 0, -1), 1],
	[Vector3(1.6, 1, -44), Vector3(1, 0.1, 0), -1], [Vector3(14, 3, -41.65), Vector3(1, 0.1, 0), -1],
	[Vector3(29.5, 6, -46.6), Vector3(1, 0, 0.35), -1], [Vector3(37, 6, -51), Vector3(0, 0, -1), -1],
	[Vector3(34.2, 7, -64.6), Vector3(0.1, 0, -1), 2], [Vector3(36.6, 8, -87), Vector3(0.1, 0, -1), -1],
	[Vector3(33, 8, -92.6), Vector3(-1, 0, 0), -1], [Vector3(17, 9, -90.6), Vector3(-0.2, 0.05, -1), 3],
	[Vector3(12.05, 9.4, -114), Vector3(0, 0.1, -1), -1], [Vector3(10.4, 14, -139.2), Vector3(0.3, 0.1, -1), 4],
	[Vector3(14.4, 15.2, -150.4), Vector3(0, 0.1, -1), 4], [Vector3(14.4, 18.6, -164), Vector3(0, 0, -1), -1],
	[Vector3(18.4, 18.6, -176), Vector3(-0.4, -0.25, -1), -1], [Vector3(35.4, 6, -36.8), Vector3(-1, 0, -0.1), -1],
	[Vector3(-1, 1, -41), Vector3(-0.6, 0.15, -1), -1],
]

var _player: CharacterBody3D
var _camera: Camera3D
var _folder := ""
var _worst := Vector2i.ZERO


func _ready() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var saved := Game.save.duplicate(true)
	Game.save.level = "desert"
	Game.save.quality = 1
	Game.save.hat = ""
	Game.save.character = "chick"
	Game.reset_run()
	var level := LevelScript.new()
	add_child(level)
	Game.apply_settings()
	_print_heavy(level)
	_player = PlayerScript.new()
	_player.transform = Game.checkpoint
	add_child(_player)
	_player.set_physics_process(false)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	for i in VIEWS.size():
		if VIEWS[i][2] >= 0:
			var stone: Node3D = level.switches[VIEWS[i][2]]
			if not stone.open:
				stone._open()
			stone.time_left = stone.seconds * 0.7
			_stand(VIEWS[i][0], VIEWS[i][1])
			for k in 50:
				await get_tree().physics_frame
		_stand(VIEWS[i][0], VIEWS[i][1])
		await _shoot("shot%02d" % i, 12)
	for target: Node3D in level.slabs + level.doors:
		target.set_open(true)
	for k in 60:
		await get_tree().physics_frame
	for i in SPOTS:
		var spot := _along(LevelScript.main_path(), i / float(SPOTS))
		_stand(spot[0], spot[1])
		await _shoot("path%02d" % i, 8)
	print("worst view: %d triangles (budget %d), %d draw calls (budget %d)" % [_worst.x, MAX_TRIANGLES, _worst.y, MAX_DRAW_CALLS])
	var ok := _worst.x <= MAX_TRIANGLES and _worst.y <= MAX_DRAW_CALLS
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT desert views: ", "ok" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


## Spot at this share of the path, and the way the path goes there.
func _along(path: Array, share: float) -> Array[Vector3]:
	var length := 0.0
	for i in range(1, path.size()):
		length += (path[i][0] as Vector3).distance_to(path[i - 1][0])
	var want := length * share
	for i in range(1, path.size()):
		var from: Vector3 = path[i - 1][0]
		var to: Vector3 = path[i][0]
		var leg := from.distance_to(to)
		if want > leg:
			want -= leg
			continue
		var pos := from.lerp(to, want / leg)
		for k in range(i, path.size()):
			var ahead: Vector3 = path[k][0] - pos
			ahead.y = 0.0
			if ahead.length() > 5.0:
				return [pos, ahead.normalized()]
		return [pos, Vector3.FORWARD]
	return [path[-1][0], Vector3.FORWARD]


func _stand(pos: Vector3, look: Vector3) -> void:
	look = look.normalized()
	_player.global_position = pos
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.reset_physics_interpolation()
	_camera.global_position = pos + Vector3.UP * 3.2 - look * 6.0
	_camera.look_at(_camera.global_position + look + Vector3.DOWN * 0.3)
	_camera.reset_physics_interpolation()


func _shoot(picture: String, frames: int) -> void:
	for k in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var triangles := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	_worst = Vector2i(maxi(_worst.x, triangles), maxi(_worst.y, calls))
	print("%s at %s: %d triangles, %d draw calls" % [picture, _player.global_position.snapped(Vector3.ONE * 0.1), triangles, calls])


func _print_heavy(level: Node3D) -> void:
	var list: Array = []
	var total := 0
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = node.mesh if node is MeshInstance3D else (node.multimesh.mesh if node is MultiMeshInstance3D else null)
		if mesh:
			var copies: int = node.multimesh.instance_count if node is MultiMeshInstance3D else 1
			total += mesh.get_faces().size() / 3 * copies
			list.append([mesh.get_faces().size() / 3 * copies, "%s/%s x%d" % [node.get_parent().name, node.name, copies]])
	print("whole level %d triangles" % total)
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for entry in list.slice(0, 14):
		print("  triangles %d %s" % entry)
