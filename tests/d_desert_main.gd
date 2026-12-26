extends Node3D
## Starts the whole game (main.tscn) in "Kum Harabeleri" with the real camera and HUD and walks a bit. With a folder as user argument and a window it also saves pictures.

## Places on the way and the direction the player walks a little.
const PLACES: Array[Array] = [
	[Vector3(0, 0, 8), Vector3(0, 0, -1)], [Vector3(3.0, 1, -23.6), Vector3(-0.9, 0, -1)],
	[Vector3(3.5, 1, -42), Vector3(1, 0, 0)], [Vector3(35, 7, -64), Vector3(0, 0, -1)],
	[Vector3(12, 9, -133), Vector3(0, 0, -1)], [Vector3(10.4, 14, -160.2), Vector3(0.6, 0, -1)],
]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var saved := Game.save.duplicate(true)
	Game.save.level = "desert"
	Game.skip_title = true
	add_child(load("res://main.tscn").instantiate())
	await _ticks(10)
	var level: Node3D = find_child("Level", true, false)
	var ok: bool = level != null and level.get_script().resource_path == "res://scripts/levels/level_desert.gd" and Game.is_playing()
	print("main builds the desert level: ", ok)
	for i in PLACES.size():
		Game.kill_y = -50.0
		Game.player.global_position = PLACES[i][0] + Vector3.UP * 0.1
		Game.player.reset_physics_interpolation()
		var way: Vector3 = PLACES[i][1]
		Game.set_checkpoint(Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), PLACES[i][0] + Vector3.UP * 0.1), false)
		Game.respawn_requested.emit(Game.checkpoint)
		await _ticks(80)
		Input.action_press("move_forward", 0.7)
		await _ticks(35)
		Input.action_release("move_forward")
		await _ticks(5)
		print("place %d: player at %s, camera at %s" % [i, Game.player.global_position, get_viewport().get_camera_3d().global_position])
		if not args.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(args[0] + "/main%d.png" % i)
			print("draw calls %d" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	Game.save = saved
	Game._save()
	print("RESULT desert main: ", "ok" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
