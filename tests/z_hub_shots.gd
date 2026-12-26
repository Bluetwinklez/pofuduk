extends Node3D
## Pictures of the village for three saves (new game, half way, everything done), in the real main
## scene. Needs a window; the folder is build/shots/hub_progress unless another one is given:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/z_hub_shots.tscn

const HubScript := preload("res://scripts/levels/level_hub.gd")
const Progress := preload("res://tests/z_hub_progress.gd")

var _folder := "res://build/shots/hub_progress"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		_folder = args[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
	var saved := Game.save.duplicate(true)
	for state: String in ["fresh", "mid", "complete"]:
		await _shoot_state(state)
	Game.in_hub = false
	Game.save = saved
	Game._save()
	print("RESULT hub shots: ok")
	get_tree().quit(0)


func _shoot_state(state: String) -> void:
	Progress.apply_save(state)
	Game.save.muted = true
	Game.save.quality = 2
	Game.apply_settings()
	Game.in_hub = true
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	var hub: Node3D = main.get_node("Level")
	await _wait(1.6)
	await _picture(state + "_1_arrival")
	if state == "complete":
		await _wait(1.2)
		await _picture(state + "_1_fireworks")
	var views := {
		"2_goals": [hub.goal_board.to_global(Vector3(0, 0, 3.4)), -hub.goal_board.global_basis.z],
		"3_case": [Vector3(-5.0, 0, 5.0), Vector3(-3.4, 0, -1.3)],
		"4_fire": [Vector3(-3.2, 0, 8.6), Vector3(-2.7, 0, -1.5)],
		"5_gates_left": [HubScript.around(-45, 8.0), HubScript.around(-45, 1.0)],
		"6_gates_right": [HubScript.around(38, 8.0), HubScript.around(38, 1.0)],
		"7_talk": [HubScript.around(-66, 7.4), HubScript.around(-69, 1.0)],
		"8_back": [HubScript.around(-150, 13.0), HubScript.around(30, 1.0)],
	}
	for key: String in views:
		_put(views[key][0], views[key][1])
		await _wait(1.3)
		await _picture("%s_%s" % [state, key])
	# From above, to judge the layout.
	var eye := Camera3D.new()
	add_child(eye)
	eye.fov = 50
	eye.position = Vector3(0, 17, 17)
	eye.look_at(Vector3(0, 0, -0.5))
	eye.make_current()
	main.get_node("Hud").visible = false
	await _wait(0.3)
	await _picture(state + "_9_above")
	eye.free()
	main.free()
	Game.reset_run()


func _put(pos: Vector3, look: Vector3) -> void:
	look.y = 0.0
	Game.respawn_requested.emit(Transform3D(Basis.looking_at(look.normalized()), Vector3(pos.x, 0.05, pos.z)))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _picture(picture: String) -> void:
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	print("%s: %d triangles, %d draw calls (with HUD)" % [picture, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
