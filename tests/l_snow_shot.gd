extends Node3D
## Saves pictures of "Kar Tepeleri" from fixed spots. Needs a window (not --headless):
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 3000 res://tests/l_snow_shot.tscn -- C:/some/folder

const LevelScript := preload("res://scripts/levels/level_snow.gd")
const PlayerScript := preload("res://scripts/player.gd")
## Player position and the direction the camera looks.
const VIEWS: Array[Array] = [
	[Vector3(0, 0, 8), Vector3(0, 0, -1)], [Vector3(0, 1, -25.5), Vector3(-0.35, 0, -1)],
	[Vector3(-26, 1.8, -43), Vector3(-1, 0, 0)], [Vector3(-48, 1.8, -46), Vector3(0, 0, -1)],
	[Vector3(-47, 4.2, -73), Vector3(0, 0.15, -1)], [Vector3(-42, 10.4, -91), Vector3(1, 0, -0.25)],
	[Vector3(-14, 17, -91), Vector3(1, 0, 0)], [Vector3(21, 17, -93), Vector3(0, 0.1, -1)],
	[Vector3(21, 22.6, -111), Vector3(0, 0.1, -1)], [Vector3(21, 23.4, -132), Vector3(-0.1, 0.3, -1)],
	[Vector3(21, 30.9, -152.5), Vector3(0.9, 0.1, 0.5)], [Vector3(24, 37, -147), Vector3(-0.5, -0.1, 1)],
	[Vector3(-47, 1.8, -44), Vector3(-1, 0.1, 0.5)],
	[Vector3(-19.5, 1.8, -42), Vector3(-0.3, 0, -1)],
]


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var saved := Game.save.duplicate(true)
	Game.save.level = "snow"
	Game.reset_run()
	add_child(LevelScript.new())
	var player: CharacterBody3D = PlayerScript.new()
	player.transform = Game.checkpoint
	add_child(player)
	player.set_physics_process(false)
	var camera := Camera3D.new()
	camera.fov = 55
	camera.far = 400
	add_child(camera)
	for i in VIEWS.size():
		var look: Vector3 = VIEWS[i][1].normalized()
		player.global_position = VIEWS[i][0]
		player.rotation.y = atan2(-look.x, -look.z)
		player.reset_physics_interpolation()
		camera.global_position = VIEWS[i][0] + Vector3.UP * 3.2 - look * 6.0
		camera.look_at(camera.global_position + look + Vector3.DOWN * 0.3)
		camera.reset_physics_interpolation()
		for k in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder + "/shot%d.png" % i)
		print("shot %d draw calls %d" % [i, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	Game.save = saved
	Game._save()
	get_tree().quit()
