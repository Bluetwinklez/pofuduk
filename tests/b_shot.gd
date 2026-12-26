extends Node3D
## Saves pictures of the level from fixed spots. Needs a window (not --headless):
## godot --path . --rendering-driver opengl3_angle res://tests/b_shot.tscn -- C:/some/folder

const LevelScript := preload("res://scripts/level.gd")
## Player position and the direction the camera looks.
const VIEWS: Array[Array] = [
	[Vector3(0, 0, 10), Vector3(0, 0, -1)], [Vector3(0, 2.4, -39), Vector3(0, 0, -1)],
	[Vector3(0, 2.4, -83), Vector3(0, 0, -1)], [Vector3(-7, 8.4, -106.5), Vector3(1, 0, 0)],
	[Vector3(36.5, 12.6, -146), Vector3(0, 0, -1)], [Vector3(37, 13.4, -166), Vector3(0, 0.35, -1)],
]


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	Game.reset_run()
	add_child(LevelScript.new())
	var camera := Camera3D.new()
	camera.fov = 55
	camera.far = 400
	add_child(camera)
	for i in VIEWS.size():
		var look: Vector3 = VIEWS[i][1].normalized()
		camera.global_position = VIEWS[i][0] + Vector3.UP * 3.2 - look * 6.0
		camera.look_at(camera.global_position + look + Vector3.DOWN * 0.3)
		camera.reset_physics_interpolation()
		for k in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder + "/shot%d.png" % i)
		print("shot %d draw calls %d" % [i, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()
