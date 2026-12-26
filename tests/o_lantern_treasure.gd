extends "res://tests/o_lantern_bot.gd"
## Treasures of "Fener Vadisi": places, reach with real moves, ghosts on replay.


func _ready() -> void:
	run("lantern", LevelScript, _routes)


func _routes() -> void:
	var places := LevelScript.TREASURES
	await _put(Vector3(1.4, 4.6, -21.2))
	_check(await _set_lit(1, true), "lanterns lit on the terrace")
	await _walk_to(0, Vector3(6, 4.6, -17.5), [LevelScript.PLATFORMS[5][0], Vector3(18.0, 5.4, -17.5), places[0]] as Array[Vector3], "over the amber square beside the terrace")
	await _way_back(0, [Vector3(18.0, 5.4, -17.5), LevelScript.PLATFORMS[5][0], Vector3(6, 4.6, -17.5)] as Array[Vector3])
	await _put(Vector3(53.6, 10, -41.4))
	_check(not _held(1), "treasure 1 is still there before the walk")
	_check(await _bounce(3) and await _fly(Vector3(51.4, 15, -36.8), 1.0) == false, "the low bounce does not reach the block")
	await _put(Vector3(53.6, 10, -41.4))
	Input.action_press("jump")
	_check(await _bounce(3, true) and await _fly(Vector3(51.4, 15, -36.8)), "high bounce onto the block")
	_check(await _go(places[1], 0.5) and _held(1), "treasure 1 reached")
	_check(await _drop_to(Vector3(54.4, 10, -36.2)), "way back from treasure 1")
	await _put(Vector3(-11.4, 22.4, -156.6))
	_check(not _held(2), "treasure 2 is still there before the walk")
	_check(await _set_lit(13, false), "lanterns out in the great garden")
	_check(await _go(Vector3(-11.0, 22.4, -160)) and await _go(Vector3(-14.6, 22.4, -160)), "to the edge")
	await _walk_to(2, Vector3(-14.6, 22.4, -160), [LevelScript.PLATFORMS[27][0], LevelScript.PLATFORMS[28][0], Vector3(-27.4, 23.4, -160), places[2]] as Array[Vector3], "over the two discs behind the garden")
	await _way_back(2, [Vector3(-27.4, 23.4, -160), LevelScript.PLATFORMS[28][0], LevelScript.PLATFORMS[27][0], Vector3(-14.6, 22.4, -160)] as Array[Vector3])
	_check(Game.state == Game.State.PLAYING, "the goal does not end the run on the way")
