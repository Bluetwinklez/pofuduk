extends Node
## One picture of every screen, and the changing tent and the other village signs from close by.
## Needs a window:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/u_shots.tscn -- <folder> [tent|screens] [name of the tent pictures] [older copy of level_hub.gd]

const HubScript := preload("res://scripts/levels/level_hub.gd")

var _folder := ""
var _hud: CanvasLayer
var _main: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	var part := args[1] if args.size() > 1 else ""
	var title := args[2] if args.size() > 2 else "tent_after"
	DirAccess.make_dir_recursive_absolute(_folder)
	var older: GDScript
	if args.size() > 3:
		# main.gd loads the village by path: it gets this copy instead.
		older = GDScript.new()
		older.source_code = FileAccess.get_file_as_string(args[3])
		older.take_over_path("res://scripts/levels/level_hub.gd")
		older.reload()
	var saved := Game.save.duplicate(true)
	Game.save.merge({"quality": 1, "hat": "", "hats": ["cap"], "face": "", "neck": "", "back": "", "accs": [], "character": "chick", "level": "forest", "bank": 148, "hub_coins": 0, "muted": true}, true)
	Game.save.levels = {
		"meadow": {"best_time": 80.0, "best_friends": 5, "medal": 3, "done": true, "stars": 7, "treasures": 7},
		"snow": {"best_time": 200.0, "best_friends": 5, "medal": 1, "done": true, "stars": 3, "treasures": 2},
		"forest": {"best_time": 130.0, "best_friends": 4, "medal": 2, "done": true, "stars": 5, "treasures": 1},
		"desert": {"best_time": 0.0, "best_friends": 2, "medal": 0, "done": false, "stars": 0, "treasures": 0},
		"sky": {"best_time": 0.0, "best_friends": 0, "medal": 0, "done": false, "stars": 0, "treasures": 0},
	}
	if part != "screens":
		await _tent(title)
	if part != "tent":
		await _screens()
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT u_shots: ok")
	get_tree().quit()


func _start(level: String, hub: bool, playing: bool) -> void:
	if _main:
		_main.free()
	Game.save.level = level
	Game.in_hub = hub
	Game.skip_title = playing
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_hud = _main.get_node("Hud")
	await _wait(1.2)


func _tent(title: String) -> void:
	await _start("forest", true, true)
	var hub: Node3D = _main.get_node("Level")
	hub.tent_spot._armed = false
	hub.stall_spot._armed = false
	for gate in hub.portals:
		gate.spot._armed = false
	var out: Vector3 = -HubScript.around(HubScript.TENT.x, 1.0)
	var side := out.cross(Vector3.UP)
	var foot := HubScript.around(HubScript.TENT.x, HubScript.TENT.y)
	# Walking away from the tent, then along its side, then towards it.
	for view: Array in [["leaving", foot + out * 4.95, out], ["at_door", foot + out * 2.9, out], ["beside", foot + side * 2.9 + out * 1.4, side],
			["behind", foot - out * 2.9, -out], ["towards", foot + out * 5.4, -out]]:
		_put(view[1], view[2])
		await _wait(0.8)
		await _shot("%s_%s" % [title, view[0]])
	_put(foot + out * 2.9, out)
	Game.look_input.emit(Vector2(0, 260))
	await _wait(0.6)
	await _shot("%s_high" % title)
	hub.tent_spot.chosen.emit()
	await _wait(1.0)
	await _shot("%s_menu" % title)
	_hud.close_overlay()
	for i in 4:
		await _wait(0.12)
		await _shot("%s_closing%d" % [title, i], 0)
	await _wait(1.0)
	await _shot("%s_closed" % title)
	var stall := HubScript.around(HubScript.STALL.x, HubScript.STALL.y)
	_put(stall * 0.77, -stall)
	await _wait(0.8)
	await _shot("%s_stall" % title)
	for i in hub.portals.size():
		var gate: Node3D = hub.portals[i]
		_put(gate.to_global(Vector3(0, 0, 2.0)), gate.global_basis.z)
		await _wait(0.8)
		await _shot("%s_gate%d" % [title, i])
	var gate: Node3D = hub.portals[1]
	_put(gate.to_global(Vector3(0, 0, -3.0)), -gate.global_basis.z)
	await _wait(0.8)
	await _shot("%s_gate_behind" % title)
	var board: Node3D = hub.get_node("Board")
	_put(board.to_global(Vector3(0, 0, 1.6)), board.global_basis.z)
	await _wait(0.8)
	await _shot("%s_board" % title)


func _screens() -> void:
	await _start("snow", false, false)
	await _shot("title")
	Game.set_character("penguin")
	await _wait(0.4)
	await _shot("title_locked")
	Game.cancel_preview()
	for overlay: String in ["settings", "help", "shop"]:
		_hud._open_overlay(overlay)
		await _wait(0.5)
		await _shot(overlay)
		_hud.close_overlay()
	Game.save.bank = 548
	_hud._open_overlay("shop")
	_hud.wardrobe.turn_to("neck")
	await _wait(0.3)
	await _shot("shop_accs")
	_hud.wardrobe.cell_for("scarf").pressed.emit()
	await _wait(0.4)
	await _shot("shop_accs_bought")
	_hud.wardrobe.turn_to("head")
	await _wait(0.3)
	var pirate: Button = _hud.wardrobe.cell_for("pirate")
	pirate.grab_focus()
	pirate.pressed.emit()
	await _wait(0.4)
	await _shot("shop_hat_bought")
	_hud.close_overlay()
	Game.save.merge({"hat": "", "face": "", "neck": "", "back": "", "bank": 148}, true)
	await _start("forest", true, true)
	var hub: Node3D = _main.get_node("Level")
	await _shot("village")
	for i in [0, 3]:
		var gate: Node3D = hub.portals[i]
		_put(gate.to_global(Vector3(0, 0, 3.9)), -gate.global_basis.z)
		await _wait(1.0)
		await _shot("gate_card%d" % i)
	hub.tent_spot.chosen.emit()
	await _wait(1.0)
	await _shot("animals")
	_hud.close_overlay()
	await _wait(1.0)
	hub.stall_spot.chosen.emit()
	await _wait(1.0)
	await _shot("village_shop")
	_hud.close_overlay()
	await _wait(0.3)
	Game.set_paused(true)
	await _wait(0.4)
	await _shot("village_pause")
	Game.set_paused(false)
	await _start("meadow", false, true)
	_hud._toast_queue.clear()
	Game.add_coins(128)
	Game.toast.emit("Bütün arkadaşlar kurtuldu! ★")
	await _wait(1.0)
	await _shot("playing")
	Game.save.left_handed = true
	Game.save.button_size = 2
	Game.settings_changed.emit()
	await _wait(0.3)
	await _shot("playing_left_large")
	Game.save.left_handed = false
	Game.save.button_size = 0
	Game.settings_changed.emit()
	await _wait(0.3)
	await _shot("playing_small")
	Game.save.button_size = 1
	Game.settings_changed.emit()
	Game.set_paused(true)
	await _wait(0.4)
	await _shot("pause")
	Game.set_paused(false)
	Game.save.levels.meadow.stars = 1
	Game.time = 62.0
	Game.friends_rescued = Game.friends_total
	Game.complete_level()
	await _wait(2.4)
	await _shot("result")
	_main.free()


func _put(pos: Vector3, look: Vector3) -> void:
	look.y = 0.0
	Game.respawn_requested.emit(Transform3D(Basis.looking_at(look.normalized()), Vector3(pos.x, 0.05, pos.z)))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(picture: String, frames := 3) -> void:
	for k in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	print("  picture ", picture)
