extends Node3D
## Camera tour of "Kum Harabeleri" for looking at the map: evenly spaced spots along the critical
## path with the angle of the real game camera, then the side areas, then three views from above.
## Prints triangles and draw calls of each picture. tests/f_tour.gd does the same for the forest.
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/d_tour.tscn -- C:/some/folder

const PlayerScript := preload("res://scripts/player.gd")
const PITCH := deg_to_rad(-16.0)
const DISTANCE := 6.5
const SPOTS := 18

var level: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _folder := ""


func level_id() -> String:
	return "desert"


## Side areas: name, where the player stands, where he looks.
func side_views() -> Array[Array]:
	return level.get_script().TOUR


## Views from above: name, camera place, point it looks at.
func high_views() -> Array[Array]:
	return [
		["above_a", Vector3(-34, 34, 22), Vector3(12, 0, -38)],
		["above_b", Vector3(84, 46, -40), Vector3(30, 6, -80)],
		["above_c", Vector3(-26, 48, -96), Vector3(16, 14, -148)],
	]


## Opens what the player would have opened, so the way can be seen.
func prepare() -> void:
	for target: Node3D in level.slabs + level.doors:
		target.set_open(true)


func _ready() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var saved := Game.save.duplicate(true)
	Game.save.level = level_id()
	Game.save.levels = {}
	Game.save.quality = 1
	Game.save.hat = ""
	Game.save.character = "chick"
	Game.reset_run()
	level = (load(Game.level_entry().script) as Script).new()
	add_child(level)
	Game.apply_settings()
	_player = PlayerScript.new()
	_player.transform = Game.checkpoint
	add_child(_player)
	_player.set_physics_process(false)
	# As scripts/main.gd does, when the Look part is there.
	if ResourceLoader.exists("res://scripts/look.gd"):
		var look: Script = load("res://scripts/look.gd")
		if look.has_method("apply"):
			look.call("apply", level)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	await _shoot("start_closed", Game.checkpoint.origin, Vector3.FORWARD)
	prepare()
	for k in 70:
		await get_tree().physics_frame
	for i in SPOTS:
		var spot := _along(level.main_path(), (i + 0.5) / SPOTS)
		await _shoot("path%02d" % i, spot[0], spot[1])
	for view in side_views():
		await _shoot("side_" + view[0], view[1], view[2] - view[1])
	for view in high_views():
		_player.global_position = level.SPAWN
		_camera.global_position = view[1]
		_camera.look_at(view[2])
		_camera.reset_physics_interpolation()
		await _save(view[0])
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT tour %s: ok" % level_id())
	get_tree().quit()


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
			if ahead.length() > 6.0:
				return [pos, ahead.normalized()]
		return [pos, Vector3.FORWARD]
	return [path[-1][0], Vector3.FORWARD]


func _shoot(picture: String, pos: Vector3, look: Vector3) -> void:
	look.y = 0.0
	var yaw := atan2(-look.x, -look.z)
	_player.global_position = pos
	_player.rotation.y = yaw
	_player.reset_physics_interpolation()
	var turn := Basis.from_euler(Vector3(PITCH, yaw, 0))
	_camera.global_transform = Transform3D(turn, pos + Vector3.UP * 1.3 + turn.z * DISTANCE)
	_camera.reset_physics_interpolation()
	await _save(picture)


func _save(picture: String) -> void:
	for k in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	print("%s at %s: %d triangles, %d draw calls" % [picture, _player.global_position.snapped(Vector3.ONE * 0.1), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
