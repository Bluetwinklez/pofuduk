extends Node
## Four pictures of every place from behind the route, with the cost of each view.
## bash tools_g.sh --rendering-driver opengl3_angle --quit-after 900000 res://tests/place_shots.tscn -- <folder> [low] [place ...]
const Look := preload("res://scripts/look.gd")
const Hub := preload("res://scripts/levels/level_hub.gd")
const PLACES := ["meadow", "snow", "forest", "desert", "sky", "lantern", "palm", "hub"]
const HUB_VIEWS := [
	[Vector3(0, 3.6, 15), Vector3(0, 1, 0)], [Vector3(-14, 4.5, 6), Vector3(0, 1.5, -6)],
	[Vector3(12, 4.5, -4), Vector3(-6, 1.5, -10)], [Vector3(0, 13, 26), Vector3(0, 0, -4)]
]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var window := get_window()
	window.mode = Window.MODE_WINDOWED
	window.size = Vector2i(1266, 585)
	window.content_scale_size = window.size
	DirAccess.make_dir_recursive_absolute(args[0])
	Game.save.quality = 0 if "low" in args else 2
	var camera := Camera3D.new()
	camera.fov = 55.0
	camera.far = 400.0
	add_child(camera)
	for place: String in PLACES:
		if args.size() > (2 if "low" in args else 1) and place not in args:
			continue
		Game.in_hub = place == "hub"
		if place != "hub":
			Game.save.level = place
		Game.reset_run()
		var level: Node3D = Hub.new() if place == "hub" else load(Game.level_entry().script).new()
		add_child(level)
		Look.apply(level, place)
		Game.apply_settings()
		camera.make_current()
		var views := HUB_VIEWS
		if place != "hub":
			views = []
			var path: Array = level.main_path()
			for share: float in [0.0, 0.3, 0.6, 0.88]:
				var at := int(share * (path.size() - 2))
				var here: Vector3 = path[at][0]
				var way: Vector3 = path[mini(at + 2, path.size() - 1)][0] - here
				way.y = 0.0
				way = way.normalized()
				views.append([here - way * 5.5 + Vector3.UP * 3.4, here + way * 5.0 + Vector3.UP * 0.8])
		for i in views.size():
			camera.global_position = views[i][0]
			camera.look_at(views[i][1])
			camera.reset_physics_interpolation()
			for frame in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			print("%s_%d %d draw calls, %d triangles" % [place, i, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
			get_viewport().get_texture().get_image().save_png(args[0].path_join("%s_%d.png" % [place, i]))
		level.free()
		await get_tree().process_frame
	print("RESULT place_shots: ok")
	get_tree().quit()
