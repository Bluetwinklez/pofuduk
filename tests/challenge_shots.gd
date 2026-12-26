extends Node3D
## Pictures of the challenges and the compass in the real game (needs a window):
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/challenge_shots.tscn -- <folder> <tr|en> [level ...]

const List := preload("res://scripts/things/challenge_list.gd")
const MOVES := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]

var _main: Node
var _folder := ""


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	var language: String = args[1]
	var only := args.slice(2)
	var saved := Game.save.duplicate(true)
	Game.save.character = "chick"
	Game.save.challenges = {}
	Game.save.language = language
	Game.save.muted = true
	Game.save.compass = false
	for entry in Game.LEVELS:
		if only.is_empty() or entry.id in only:
			await _level(entry.id, language)
	if only.is_empty() or "hub" in only:
		await _hub(language)
	Game.in_hub = false
	Game.skip_title = false
	Game.save = saved
	Game._save()
	print("RESULT challenge shots: ok")
	get_tree().quit()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [_folder, name, "4x3" if get_window().size.x < get_window().size.y * 1.5 else "wide"])


func _level(id: String, language: String) -> void:
	Game.save.level = id
	Game.save.levels = {id: {"best_time": 100.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7, "treasures": 1}}
	Game.skip_title = true
	_main = load("res://main.tscn").instantiate()
	add_child(_main)
	await _frames(12)
	var node: Node3D = _main.get_node("Level/Challenges")
	var rig: Node3D = _main.get_node("CameraRig")
	if rig.has_method("skip_intro"):
		rig.skip_intro()
	for i in node.list.size():
		var one: Dictionary = node.list[i]
		Game.kill_y = -50.0
		Game.respawn_requested.emit(node.stand_place(i))
		await _frames(50)
		await _shot("%s_%s_%s_1card" % [language, id, one.id])
		node.start(i)
		await _frames(26)
		await _shot("%s_%s_%s_2run" % [language, id, one.id])
		if i == 0:
			node.clock = float(one.times[1]) - 0.3
			node.count = node.needed()
			node._win()
			await _frames(16)
			await _shot("%s_%s_%s_3won" % [language, id, one.id])
		elif i == 1:
			node.give_up()
			await _frames(12)
			await _shot("%s_%s_%s_3quit" % [language, id, one.id])
			await _frames(170)
		else:
			node.give_up()
	var compass: CanvasLayer = _main.get_node("Compass")
	compass.toggle()
	Game.respawn_requested.emit(Game.checkpoint)
	await _frames(200)
	await _shot("%s_%s_compass" % [language, id])
	Game.save.compass = false
	_main.free()
	await _frames(2)


## The gates of the village: nothing, some and all challenges won.
func _hub(language: String) -> void:
	Game.save.level = "meadow"
	Game.in_hub = true
	Game.skip_title = true
	Game.save.challenges = {"meadow": {"trail": 8.0, "drums": 9.0, "rain": 30.0}, "snow": {"ice": 9.0}}
	Game.save.levels = {}
	for entry in Game.LEVELS:
		Game.save.levels[entry.id] = {"best_time": 100.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7, "treasures": 5}
	_main = load("res://main.tscn").instantiate()
	add_child(_main)
	await _frames(30)
	var gates := _main.find_children("Picture", "MeshInstance3D", true, false)
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 50
	for i in 2:
		var gate: Node3D = gates[i].get_parent()
		camera.global_position = gate.global_position + gate.global_basis.z * 8.0 + Vector3.UP * 3.0
		camera.look_at(gate.global_position + Vector3.UP * 2.8)
		camera.make_current()
		await _frames(6)
		await _shot("%s_gate%d" % [language, i])
	camera.free()
	_main.free()
	await _frames(2)
