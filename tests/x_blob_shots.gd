extends Node3D
## Close pictures of enemies and the boss, on low and middle quality, with the look on. Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/x_blob_shots.tscn -- C:/some/folder prefix

const LOOK := "res://scripts/look.gd"
## Level, node, camera offset from it.
const VIEWS: Array[Array] = [
	["meadow", "Enemy0", Vector3(1.5, 2.6, 6.0)], ["snow", "Enemy1", Vector3(1.5, 2.6, 6.0)],
	["desert", "Enemy1", Vector3(1.5, 2.6, 6.0)], ["sky", "Enemy1", Vector3(1.5, 2.6, 6.0)],
	["forest", "Enemy1", Vector3(1.5, 2.6, 6.0)], ["forest", "Boss", Vector3(3.0, 5.0, 12.0)],
]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[0])
	var saved := Game.save.duplicate(true)
	var camera := Camera3D.new()
	camera.fov = 55
	camera.far = 400
	add_child(camera)
	var level: Node3D
	var last := ""
	for view: Array in VIEWS:
		if view[0] != last:
			if level:
				level.free()
			last = view[0]
			Game.save.level = last
			Game.reset_run()
			level = (load(Game.level_entry().script) as Script).new()
			add_child(level)
			load(LOOK).apply(level)
		var enemy: Node3D = level.get_node(view[1])
		for quality in 2:
			Game.save.quality = quality
			Game.apply_settings()
			var middle := enemy.global_position
			camera.global_position = middle + view[2]
			camera.look_at(middle + Vector3.UP * 0.4)
			camera.reset_physics_interpolation()
			for i in 20:
				await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s_q%d.png" % [args[0], args[1], last, view[1], quality])
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT blob shots: ok")
	get_tree().quit()
