extends Node3D
## Close pictures of single things, to check scale and footing:
## res://tests/p_close.tscn -- C:/some/folder

const LevelScript := preload("res://scripts/level.gd")
## Name, point looked at, camera offset from it.
const VIEWS: Array[Array] = [
	["spring_cage", Vector3(3.5, 3.2, -60), Vector3(-3, 3, 6)],
	["spiky", Vector3(36.5, 10.5, -114.5), Vector3(1.5, 1.5, 3.5)],
	["goal", Vector3(36.5, 28.6, -175), Vector3(2, 3, 6.5)],
	["beetle", Vector3(-4, 2.9, -56), Vector3(2.5, 1.2, 2.5)],
	["cage_crate", Vector3(0, 2.2, -17), Vector3(2.5, 1.8, 4)],
	["climb", Vector3(36.5, 18, -175), Vector3(12, 6, 20)],
	["gate_open", Vector3(36.5, 13.6, -154), Vector3(-4, 3, 9)],
]


func _ready() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var saved := Game.save.duplicate(true)
	Game.reset_run()
	var level: Node3D = LevelScript.new()
	add_child(level)
	level.get_node("Checkpoint1")._raise_flag()
	var camera := Camera3D.new()
	camera.fov = 55
	camera.far = 400
	add_child(camera)
	for view in VIEWS:
		if view[0] == "gate_open":
			level.get_node("Gate")._open()
			await get_tree().create_timer(0.55).timeout
		camera.global_position = view[1] + view[2]
		camera.look_at(view[1])
		camera.reset_physics_interpolation()
		for k in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder + "/%s.png" % view[0])
		print("%s draw calls %d" % [view[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	Game.save = saved
	Game._save()
	get_tree().quit()
