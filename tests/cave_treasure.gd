extends "res://tests/cave_bot.gd"
## All three cave acorns can be reached by walking off the main route.


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var old_path := Game.SAVE_PATH
	Game.SAVE_PATH = "user://cave_treasure_test.json"
	Game.save = Game._fresh.duplicate(true)
	Game.save.level = "cave"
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
	await _walk_to(0, LevelScript.SPAWN, [Vector3(-4, 0, 8), places[0]] as Array[Vector3], "entrance shelf")
	await _walk_to(1, Vector3(11, 0, -49), [Vector3(18, 0, -49), Vector3(25, 0, -49), places[1]] as Array[Vector3], "hidden geode room")
	await _way_back(1, [Vector3(25, 0, -49), Vector3(18, 0, -49), Vector3(11, 0, -49)] as Array[Vector3])
	await _walk_to(2, Vector3(13, 2.6, -136), [Vector3(8, 2.6, -137), places[2]] as Array[Vector3], "behind the crystal ring")
	_check(Game.level_treasures("cave") == 3, "all 3 acorns stored")
	await _check_ghosts(LevelScript)
	Game.erase_save_files()
	Game.SAVE_PATH = old_path
	Game.save = saved
	print("RESULT cave treasure: ", "ok" if _fails == 0 else "%d errors" % _fails)
	get_tree().quit(mini(_fails, 1))
