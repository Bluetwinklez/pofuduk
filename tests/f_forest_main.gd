extends Node3D
## Starts the whole game (main.tscn) in "Mantar Ormanı" with the real camera and HUD, walks a bit
## and wakes the boss. With a folder as user argument and a window it also saves pictures.

const PLACES: Array[Vector3] = [Vector3(0, 0, 8), Vector3(13.6, 6.8, -38), Vector3(-7, 19, -129.6), Vector3(-7, 19.4, -140)]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var saved := Game.save.duplicate(true)
	Game.save.level = "forest"
	Game.skip_title = true
	add_child(load("res://main.tscn").instantiate())
	await _ticks(10)
	var level: Node3D = find_child("Level", true, false)
	var ok: bool = level != null and level.get_script().resource_path == "res://scripts/levels/level_forest.gd" and Game.is_playing()
	print("main builds the forest level: ", ok)
	for i in PLACES.size():
		Game.kill_y = -50.0
		Game.player.global_position = PLACES[i] + Vector3.UP * 0.1
		Game.player.reset_physics_interpolation()
		await _ticks(60)
		Input.action_press("move_forward", 0.6 if i < 3 else 0.0)
		await _ticks(40)
		Input.action_release("move_forward")
		await _ticks(5)
		print("place %d: player at %s, camera at %s" % [i, Game.player.global_position, get_viewport().get_camera_3d().global_position])
		if not args.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(args[0] + "/main%d.png" % i)
			print("draw calls %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	ok = ok and level.boss.is_fighting()
	print("boss awake: ", level.boss.is_fighting())
	Game.save = saved
	Game._save()
	print("RESULT forest main: ", "ok" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
