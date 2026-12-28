extends Node
## bash tools_g.sh res://tests/pilot_cave_shots.tscn -- build/redesign18/P1 [light] [low]
const Cave := preload("res://scripts/levels/level_cave.gd")
const Look := preload("res://scripts/look.gd")
const VIEWS := [
	["spawn", Vector3(0, 3.2, 15), Vector3(0, 0, 2)],
	["first_lamp_gate", Vector3(1, 3.4, 4), Vector3(-3, 1, -9)],
	["crystal_pool", Vector3(2, 3.5, -29), Vector3(-8, 1, -47)],
	["mid_cavern", Vector3(-1, 4.2, -65), Vector3(4, 2, -83)],
	["minecart_rails", Vector3(23, 4.7, -80), Vector3(38, 2, -70)],
	["geode_finale", Vector3(20, 5.8, -121), Vector3(10, 7, -144)]
]


func _ready() -> void:
	var window := get_window()
	window.mode = Window.MODE_WINDOWED
	window.size = Vector2i(1266, 585)
	window.content_scale_size = window.size
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DirAccess.make_dir_recursive_absolute(args[0]) != OK:
		push_error("Pass a writable PNG folder after --")
		get_tree().quit(1)
		return
	Game.in_hub = false
	Game.save.level = "cave"
	Game.save.quality = 0 if "low" in args else 2
	Game.reset_run()
	var level := Cave.new()
	level.light_only = "light" in args
	add_child(level)
	Look.apply(level, "cave")
	Game.apply_settings()
	var camera := Camera3D.new()
	camera.fov = 55.0
	camera.far = 400.0
	add_child(camera)
	camera.make_current()
	var result := 0
	for view: Array in VIEWS:
		var label: String = view[0]
		var origin: Vector3 = view[1]
		var target: Vector3 = view[2]
		camera.global_position = origin
		camera.look_at(target)
		camera.reset_physics_interpolation()
		for frame in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var triangles := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		print("%s %d draw calls, %d triangles" % [label, draws, triangles])
		var path := args[0].path_join(label + ".png")
		var image := get_viewport().get_texture().get_image()
		print("  size ", image.get_size(), " mean brightness ", _brightness(image), " / 255")
		if image.save_png(path) != OK:
			push_error(path)
			result = 1
	get_tree().quit(result)


func _brightness(image: Image) -> float:
	var sum := 0.0
	var count := 0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			var pixel := image.get_pixel(x, y)
			sum += 0.299 * pixel.r + 0.587 * pixel.g + 0.114 * pixel.b
			count += 1
	return 255.0 * sum / maxi(count, 1)
