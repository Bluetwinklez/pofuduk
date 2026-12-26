extends Node3D
## Pictures of the village: first plain views with triangles and draw calls, counted like
## tests/q_budget.gd (shadow pass included, no HUD), then the real main scene with the HUD.
## Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 6000 res://tests/h_hub_shot.tscn -- C:/some/folder

const HubScript := preload("res://scripts/levels/level_hub.gd")
const PlayerScript := preload("res://scripts/player.gd")
const MAX_TRIANGLES := 90000
const MAX_DRAW_CALLS := 90

var _folder := ""
var _worst := Vector2i.ZERO
var _player: CharacterBody3D
var _camera: Camera3D


## Player position and direction the camera looks. Also used by tests/q_budget.gd.
static func views() -> Array[Array]:
	var out: Array[Array] = [[HubScript.SPAWN, Vector3.FORWARD]]
	for i in Game.LEVELS.size():
		var spot := HubScript.around(HubScript.gate_angle(i, Game.LEVELS.size()), HubScript.GATE_REACH - 4.5)
		out.append([spot, spot])
	for place in [HubScript.STALL, HubScript.TENT]:
		var spot := HubScript.around(place.x, place.y - 4.8)
		out.append([spot, spot])
	# From the edges across the whole village.
	for angle in 8:
		var spot := HubScript.around(angle * 45.0 + 8.0, 12.0)
		out.append([spot, -spot])
	out.append([HubScript.SPAWN, Vector3.BACK])
	out.append([Vector3(0, 0.4, 23.6), Vector3.FORWARD])
	return out


func _ready() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_folder)
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "hat": "", "hats": ["cap"], "character": "chick", "level": "forest", "bank": 148, "hub_coins": 0, "muted": true}, true)
	Game.save.levels = {
		"meadow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7},
		"snow": {"best_time": 200.0, "best_friends": 5, "medal": 1, "done": true, "stars": 3, "treasures": 2},
		"forest": {"best_time": 130.0, "best_friends": 4, "medal": 2, "done": true, "stars": 5, "treasures": 1},
		"desert": {"best_time": 0.0, "best_friends": 2, "medal": 0, "done": false, "stars": 0, "treasures": 0},
		"sky": {"best_time": 0.0, "best_friends": 0, "medal": 0, "done": false, "stars": 0, "treasures": 0},
	}
	Game.in_hub = true
	await _plain_views()
	await _with_hud()
	Game.in_hub = false
	Game.save = saved
	Game._save()
	Game.apply_settings()
	var ok := _worst.x <= MAX_TRIANGLES and _worst.y <= MAX_DRAW_CALLS
	print("worst view: %d triangles (budget %d), %d draw calls (budget %d)" % [_worst.x, MAX_TRIANGLES, _worst.y, MAX_DRAW_CALLS])
	print("RESULT hub views: ", "ok" if ok else "FAILED")
	get_tree().quit(0 if ok else 1)


func _plain_views() -> void:
	Game.reset_run()
	var hub := HubScript.new()
	add_child(hub)
	Game.apply_settings()
	_player = PlayerScript.new()
	_player.transform = Game.checkpoint
	add_child(_player)
	_player.set_physics_process(false)
	_camera = Camera3D.new()
	_camera.fov = 55
	_camera.far = 400
	add_child(_camera)
	var list := views()
	for i in list.size():
		var look: Vector3 = (list[i][1] as Vector3).normalized()
		_player.global_position = list[i][0]
		_player.rotation.y = atan2(-look.x, -look.z)
		_player.reset_physics_interpolation()
		_camera.global_position = list[i][0] + Vector3.UP * 3.2 - look * 6.0
		_camera.look_at(_camera.global_position + look + Vector3.DOWN * 0.3)
		_camera.reset_physics_interpolation()
		await _shoot("plain%02d" % i)
		var found := Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		_worst = Vector2i(maxi(_worst.x, found.x), maxi(_worst.y, found.y))
		print("plain%02d at %s: %d triangles, %d draw calls" % [i, (list[i][0] as Vector3).snapped(Vector3.ONE * 0.1), found.x, found.y])
	hub.free()
	_player.free()
	_camera.free()


func _with_hud() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	var hub: Node3D = main.get_node("Level")
	var hud: CanvasLayer = main.get_node("Hud")
	await _wait(1.4)
	await _shoot("hud_arrival")
	for i in hub.portals.size():
		var gate: Node3D = hub.portals[i]
		_put(gate.to_global(Vector3(0, 0.05, 4.4)), -gate.global_basis.z)
		await _wait(1.2)
		await _shoot("hud_gate_%s" % gate.entry.id)
	# In the ring, stopped before the gate opens.
	var snow: Node3D = hub.portals[1]
	_put(snow.to_global(snow.SPOT + Vector3.UP * 0.05), -snow.global_basis.z)
	for k in 200:
		await get_tree().process_frame
		if snow.spot.fill > 0.7:
			break
	await _shoot("hud_entering", 1)
	print("ring lit to %.2f" % snow.spot.fill)
	_put(HubScript.around(HubScript.STALL.x, HubScript.STALL.y - 5.6), HubScript.around(HubScript.STALL.x, 1.0))
	await _wait(1.2)
	await _shoot("hud_stall")
	_put(HubScript.around(HubScript.TENT.x, HubScript.TENT.y - 6.0), HubScript.around(HubScript.TENT.x, 1.0))
	await _wait(1.2)
	await _shoot("hud_tent")
	var board: Node3D = hub.get_node("Board")
	_put(board.to_global(Vector3(0, 0.05, 3.2)), -board.global_basis.z)
	await _wait(1.2)
	await _shoot("hud_board")
	_put(HubScript.around(127, 8.2), HubScript.around(140, 1.0))
	await _wait(1.2)
	await _shoot("hud_houses")
	hub.stall_spot.chosen.emit()
	await _wait(1.6)
	await _shoot("hud_shop")
	hud.close_overlay()
	await _wait(1.2)
	await _shoot("hud_after_shop")
	hub.tent_spot.chosen.emit()
	await _wait(1.6)
	await _shoot("hud_animals")
	Game.set_character("penguin")
	await _wait(0.4)
	await _shoot("hud_animals_locked")
	hud.close_overlay()
	await _wait(0.5)
	Game.set_paused(true)
	await _shoot("hud_pause_village")
	main.free()
	Game.in_hub = false
	Game.skip_title = true
	Game.save.level = "meadow"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	Game.set_paused(true)
	await _shoot("hud_pause_level")
	Game.set_paused(false)
	Game.complete_level()
	await _wait(1.6)
	await _shoot("hud_result")
	main.free()
	Game.save.level = "desert"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(0.5)
	Game.complete_level()
	await _wait(1.6)
	await _shoot("hud_result_last")
	main.free()
	Game.skip_title = false
	Game.save.level = "snow"
	main = load("res://main.tscn").instantiate()
	add_child(main)
	await _wait(1.0)
	await _shoot("hud_title")
	main.free()
	Game.reset_run()


func _put(pos: Vector3, look: Vector3) -> void:
	look.y = 0.0
	Game.respawn_requested.emit(Transform3D(Basis.looking_at(look.normalized()), Vector3(pos.x, 0.05, pos.z)))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shoot(picture: String, frames := 8) -> void:
	for k in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
