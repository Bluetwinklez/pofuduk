extends Node3D
## Saves a picture of every treasure in its hiding place, and one of a ghost. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 3000 res://tests/t_shots.tscn -- C:/some/folder

const PlayerScript := preload("res://scripts/player.gd")
## Level id -> for each treasure: where the player stands, the direction the camera looks.
const VIEWS := {
	"meadow": [[Vector3(-4.6, 0, 6.2), Vector3(-1, -0.1, 0.55)], [Vector3(-11.5, 2.4, -56), Vector3(-1, -0.45, -0.2)],
		[Vector3(9.6, 18.4, -174), Vector3(1, -0.1, -0.1)]],
	"snow": [[Vector3(-24.6, 1.8, -45.4), Vector3(0.35, -0.15, -1)], [Vector3(-41.6, 1.8, -41), Vector3(1, -0.4, 0.2)],
		[Vector3(-47, 10.4, -92.5), Vector3(-0.7, 0.05, -0.7)]],
	"forest": [[Vector3(36.4, 4.9, -38.6), Vector3(0.85, -0.15, -0.7)], [Vector3(63.6, 6.8, -37.4), Vector3(1, -0.2, -0.3)],
		[Vector3(-3.4, 20.4, -188.6), Vector3(-0.65, -0.15, -0.8)]],
}

var _folder := ""
var _camera: Camera3D
var _player: CharacterBody3D


func _ready() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	var saved := Game.save.duplicate(true)
	Game.save.levels = {}
	Game.save.character = "chick"
	for entry in Game.LEVELS:
		var id: String = entry.id
		await _build(id)
		for i in 3:
			await _shot("%s_%d" % [id, i], VIEWS[id][i])
		if id == "meadow":
			Game.save.levels = {id: {"treasures": 7}}
			await _build(id)
			await _shot("meadow_ghost", VIEWS[id][0])
	Game.save = saved
	Game._save()
	get_tree().quit()


func _build(id: String) -> void:
	for node in get_children():
		node.queue_free()
	await get_tree().process_frame
	Game.save.level = id
	Game.reset_run()
	var entry: Dictionary = Game.LEVELS.filter(func(e: Dictionary) -> bool: return e.id == id)[0]
	add_child(load(entry.script).new())
	_player = PlayerScript.new()
	_player.transform = Game.checkpoint
	add_child(_player)
	_player.set_physics_process(false)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	_camera.make_current()


func _shot(title: String, view: Array) -> void:
	var look: Vector3 = view[1].normalized()
	_player.global_position = view[0]
	_player.rotation.y = atan2(-look.x, -look.z)
	_player.reset_physics_interpolation()
	_camera.global_position = view[0] + Vector3.UP * 2.6 - look * 4.0
	_camera.look_at(_camera.global_position + look + Vector3.DOWN * 0.15)
	_camera.reset_physics_interpolation()
	await get_tree().create_timer(1.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, title])
	print("shot ", title)
