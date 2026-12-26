extends Node3D
## Saves pictures of "Mantar Ormanı" from fixed spots and of the boss in each state. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 6000 res://tests/f_forest_shot.tscn -- C:/some/folder

const LevelScript := preload("res://scripts/levels/level_forest.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Boss := preload("res://scripts/things/boss.gd")
const PodScript := preload("res://scripts/things/boss_pod.gd")
## Player position and the direction the camera looks.
const VIEWS: Array[Array] = [
	[Vector3(0, 0, 8), Vector3(0, 0, -1)], [Vector3(0, 2, -23.5), Vector3(0, 0.05, -1)],
	[Vector3(0, 5.6, -36.6), Vector3(1, 0, -0.1)], [Vector3(14, 6.8, -38), Vector3(1, 0, 0.35)],
	[Vector3(24, 6.8, -38), Vector3(1, -0.05, 0)], [Vector3(48, 6.8, -43), Vector3(0, 0, -1)],
	[Vector3(43, 8, -79.6), Vector3(-1, 0.1, 0)], [Vector3(16, 11.4, -79.6), Vector3(-1, 0, 0)],
	[Vector3(-7, 15.6, -80), Vector3(0, 0, -1)], [Vector3(-7, 15.6, -100), Vector3(0, 0.05, -1)],
	[Vector3(-7, 19, -128), Vector3(0, -0.05, -1)],
]
## Boss state, its age, the player's place seen from the arena centre, picture name.
const BOSS_VIEWS: Array[Array] = [
	[Boss.State.WAIT, 0.5, Vector3(0, 0, 13), "wait"], [Boss.State.CHASE, 0.6, Vector3(1, 0, 6), "chase"],
	[Boss.State.WARN_CHARGE, 0.55, Vector3(1, 0, 6), "warn_charge"], [Boss.State.CHARGE, 0.05, Vector3(2.5, 0, 7), "charge"],
	[Boss.State.DIZZY, 0.8, Vector3(1.5, 0, 6), "dizzy"], [Boss.State.HURT, 0.2, Vector3(2, 0, 6), "hurt"],
	[Boss.State.WARN_SLAM, 0.45, Vector3(1, 0, 6), "warn_slam"], [Boss.State.SLAM, 0.55, Vector3(1, 0, 7), "slam"],
	[Boss.State.WARN_PODS, 0.7, Vector3(1, 0, 7), "pods"], [Boss.State.BEATEN, 0.0, Vector3(1, 0, 7), "beaten"],
]

var _player: CharacterBody3D
var _camera: Camera3D
var _folder := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_folder = OS.get_cmdline_user_args()[0]
	var saved := Game.save.duplicate(true)
	Game.save.level = "forest"
	Game.reset_run()
	var level := LevelScript.new()
	level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(level)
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
		_stand(VIEWS[i][0], VIEWS[i][1])
		await _shoot("shot%d" % i, 12)
	await _boss_views(level)
	Game.save = saved
	Game._save()
	get_tree().quit()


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
	print("%s draw calls %d, triangles %d" % [picture, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])


func _boss_views(level: Node3D) -> void:
	var boss: Node3D = level.boss
	var middle: Vector3 = boss.center
	Game.start_level()
	for view in BOSS_VIEWS:
		_stand(middle + view[2], Vector3(0, 0, -1))
		if view[0] == Boss.State.WAIT:
			await _shoot("boss_wait", 12)
			continue
		if not boss._hearts.visible:
			boss._enter(Boss.State.INTRO)
			await _freeze(boss, 0.8, "boss_intro")
		boss.global_position = middle
		boss.rotation.y = PI
		boss.reset_physics_interpolation()
		if view[0] == Boss.State.BEATEN:
			boss.hits = 2
			boss._enter(Boss.State.DIZZY)
			boss.hit(null, &"attack")
			for step: Array in [[0.5, "beaten1"], [0.75, "beaten2"], [0.35, "beaten3"], [0.4, "beaten4"]]:
				await _wait(step[0])
				await _still("boss_" + step[1])
			_stand(middle + Vector3(0, 0, -9), Vector3(0, 0, -1))
			await _wait(3.0)
			await _still("goal_way")
			_stand(LevelScript.GOAL + Vector3(0, 0, 5.5), Vector3(0, 0, -1))
			await _still("goal")
			continue
		boss._aim = Vector3.BACK
		boss._enter(view[0])
		await _freeze(boss, view[1], "boss_" + view[3])
		if view[0] == Boss.State.SLAM:
			await _wait(0.5)
			await _still("boss_ring")
		if view[0] == Boss.State.WARN_PODS:
			await _wait(0.9)
			await _still("boss_pods_shadow")
			var pods: Array = level.get_children().filter(func(node: Node) -> bool: return node.get_script() == PodScript)
			while is_instance_valid(pods[0]) and pods[0]._age < 1.36:
				await get_tree().physics_frame
			await _still("boss_pods_fall")
			boss._clear_hazards()


func _wait(seconds: float) -> void:
	for k in int(seconds * 60):
		await get_tree().physics_frame


## Lets the boss reach this age of its state, then stops the world for the picture.
func _freeze(boss: Node3D, age: float, picture: String) -> void:
	while boss._age < age - 0.01:
		await get_tree().physics_frame
	await _still(picture)


func _still(picture: String) -> void:
	get_tree().paused = true
	await _shoot(picture, 5)
	get_tree().paused = false


func _print_heavy(level: Node3D) -> void:
	var list: Array = []
	for node: GeometryInstance3D in level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = node.mesh if node is MeshInstance3D else (node.multimesh.mesh if node is MultiMeshInstance3D else null)
		if mesh:
			var copies: int = node.multimesh.instance_count if node is MultiMeshInstance3D else 1
			list.append([mesh.get_faces().size() / 3 * copies, "%s/%s x%d" % [node.get_parent().name, node.name, copies]])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for entry in list.slice(0, 16):
		print("  triangles %d %s" % entry)
