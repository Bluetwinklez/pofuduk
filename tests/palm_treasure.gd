extends "res://tests/palm_bot.gd"
## All three palm acorns can be reached by walking off the main route.


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var old_path := Game.SAVE_PATH
	Game.SAVE_PATH = "user://palm_treasure_test.json"
	Game.save = Game._fresh.duplicate(true)
	Game.save.level = "palm"
	Game.in_hub = false
	Game.brave = false
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	await _ticks(20)
	Game.start_level()
	_check_places(LevelScript)
	var places: Array[Vector3] = LevelScript.TREASURES
	await _walk_to(0, Vector3(4, 0, 3), [Vector3(10, 0, 3), places[0]] as Array[Vector3], "rope bridge")
	await _way_back(0, [Vector3(10, 0, 3), Vector3(4, 0, 3)] as Array[Vector3])
	await _walk_to(1, Vector3(11, 4, -93), [places[1]] as Array[Vector3], "east bank")
	await _walk_to(2, Vector3(-6, 24, -486), [places[2]] as Array[Vector3], "behind the gate")
	_check(Game.level_treasures("palm") == 3, "all 3 acorns stored")
	await _check_ghosts(LevelScript)
	Game.erase_save_files()
	Game.SAVE_PATH = old_path
	Game.save = saved
	print("RESULT palm treasure: ", "ok" if _fails == 0 else "%d errors" % _fails)
	get_tree().quit(mini(_fails, 1))
