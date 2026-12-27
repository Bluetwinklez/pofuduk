extends Node
## Review checks: wallet autosave, and jumping past a sun stone's "won for good" zone.

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _disk_bank() -> int:
	return int(JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH)).bank)

var crossed := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	Game.save.level = "desert"
	Game.save.character = "chick"
	Game._save()
	Game.add_coins(5)
	# The autosave goes by the wall clock; a headless run with --fixed-fps is faster than that.
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 4600:
		await get_tree().process_frame
	print("autosave: memory bank ", Game.bank(), " disk ", _disk_bank(), " after 4.6 s of real time")
	Game.skip_title = true
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	await _ticks(30)
	var level: Node3D = main.get_node("Level")
	var p: CharacterBody3D = Game.player
	var stone: Node3D = level.switches[1]
	for start in [-36.0, -36.8]:
		stone.done = false
		stone.open = false
		stone.time_left = 0.0
		level.slabs[0].set_open(false)
		Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, stone.position + Vector3.UP * 0.1))
		await _ticks(60)
		Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, Vector3(0.6, 1.1, -30)))
		await _ticks(40)
		p.global_position = Vector3(0.6, 1.1, start + 3.0)
		Input.action_press("move_forward")
		while p.global_position.z > start:
			await get_tree().physics_frame
		Input.action_press("jump")
		await _ticks(18)
		Input.action_press("attack")
		await _ticks(2)
		Input.action_release("attack")
		await _ticks(5)
		var frames := 0
		while not p.is_on_floor() and frames < 120:
			await get_tree().physics_frame
			frames += 1
		Input.action_release("move_forward")
		Input.action_release("jump")
		await _ticks(30)
		print("bridge dive from z=", start, ": player ", p.global_position, " done=", stone.done)
		await _ticks(12 * 60)
		crossed = crossed and level.slabs[0].is_open and stone.done
		print("  after 12 s: bridge open=", level.slabs[0].is_open, " done=", stone.done, " checkpoint z=", Game.checkpoint.origin.z)
	get_tree().paused = false
	Game.save = saved
	Game._save()
	print("RESULT r5_checks: ", "ok" if crossed else "1 FAILED")
	get_tree().quit(0 if crossed else 1)
