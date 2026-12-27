extends Node
## The title that goes on screen before its world: the village follows in steps, and Play, a touch
## or a level choice that come earlier find everything they need.

const Main := preload("res://scripts/main.gd")
const MainScene := preload("res://main.tscn")
const WAIT_FRAMES := 600

var _fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	var saved := Game.save.duplicate(true)
	Game.save.character = "chick"
	Main.force_staged = true

	# Left alone: the card first, then the world.
	var main := _open()
	_check(main.get_node_or_null("Hud") != null and main.get_node_or_null("TitleScene") != null,
			"the card and the picture are there at once")
	_check(main.get_node_or_null("Level") == null and Game.player == null, "the world is not built yet")
	var frames := 0
	while not main._steps.is_empty() and frames < WAIT_FRAMES:
		await tree.process_frame
		frames += 1
	_check(main._steps.is_empty(), "every step is done (%d frames)" % frames)
	_check_world(main)
	var level := main.get_node("Level") as Node3D
	_check(not level.visible and Game.title_village == level and Game.state == Game.State.TITLE,
			"the village waits hidden behind the title")
	_check(get_viewport().get_camera_3d() == main._picture.camera, "the title keeps its own camera")
	_check(main._hud._preview_light != null, "the chosen animal is lit")
	await _close(main)

	# Play on the very first frame.
	main = _open()
	await tree.process_frame
	_check(main.get_node_or_null("Level") == null, "still no world on the first frame")
	main._hud.play_button.pressed.emit()
	_check_world(main)
	_check(Game.in_hub and Game.is_playing() and main.get_node("Level").visible
			and get_viewport().get_camera_3d() == main._rig.camera, "early Play starts in the village")
	var spawn := Game.checkpoint.origin
	for i in 30:
		await tree.physics_frame
	_check(tree.current_scene == main and Game.player.global_position.distance_to(spawn) < 1.0,
			"the same scene, and the animal stands on the ground")
	await _close(main)

	# A touch completes the world before any button can act on it.
	main = _open()
	await tree.process_frame
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(2, 2)
	touch.pressed = true
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	_check(main.get_node_or_null("Level") != null and main.get_node_or_null("Perf") != null,
			"a touch finishes the world at once")
	_check_world(main)
	await _close(main)

	# Another level chosen and started before the world is there.
	main = _open()
	await tree.process_frame
	Game.save.level = String(Game.LEVELS[0].id)
	Game.start_level()
	await tree.process_frame
	_check_world(main)
	_check(Game.is_playing() and not Game.in_hub and main.get_node_or_null("Level") != null
			and main.get_node_or_null("Compass") != null, "an early level start has its level and screen parts")
	await _close(main)

	Main.force_staged = false
	Game.save = saved
	Game._save()
	print("RESULT boot staged: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	tree.quit(mini(_fails, 1))


func _open() -> Node3D:
	Game.in_hub = false
	Game.skip_title = false
	Game.brave = false
	var main := MainScene.instantiate() as Node3D
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	return main


func _close(main: Node3D) -> void:
	get_tree().current_scene = null
	main.queue_free()
	for i in 3:
		await get_tree().process_frame


func _check_world(main: Node3D) -> void:
	var names: Array = main.get_children().slice(0, 3).map(func(child: Node) -> StringName: return child.name)
	_check(names == [&"Level", &"Player", &"CameraRig"] and Game.player == main.get_node_or_null("Player")
			and main.get_node_or_null("DanceHud") != null and main.get_node_or_null("Perf") != null,
			"level, player, camera, dances and performance helper are there")


func _check(ok: bool, label: String) -> void:
	print("ok   " if ok else "FAIL ", label)
	if not ok:
		_fails += 1
