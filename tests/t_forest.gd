extends "res://tests/t_bot.gd"
## Treasures of "Mantar Ormanı": places, reach with real moves, ghosts on replay.

const LevelScript := preload("res://scripts/levels/level_forest.gd")


func _ready() -> void:
	run("forest", LevelScript, _routes)


func _routes() -> void:
	var places := LevelScript.TREASURES
	await _walk_to(0, Vector3(44, 6.8, -38), [Vector3(39.6, 4.9, -38.4), places[0]], "drop into the hollow, round the mushrooms")
	await _way_back(0, [Vector3(39.6, 4.9, -38.4), Vector3(44, 6.8, -38)])
	# Up the wind beside the knoll.
	await _put(Vector3(52, 8, -79.6))
	var crown: Vector3 = LevelScript.CAPS[4][0]
	_check(await _ride(LevelScript.WINDS[1][0], crown), "the wind carries up to the crown: %s" % _p.global_position)
	_check(await _go(places[1]) and _held(1), "treasure 1 reached: on the crown")
	# Back: a step off the crown into the open side ends on the knoll again.
	_check(await _glide(Vector3(51, 8, -79.6)), "way back from the crown: %s" % _p.global_position)
	# Round the Mother Mushroom from shelf to shelf.
	var steps: Array[Vector3] = [Vector3(-3.6, 20.4, -191.6)]
	for i in LevelScript.SHELVES.size():
		steps.append(LevelScript.SHELVES[i][0])
	await _walk_to(2, Vector3(-3.6, 20.4, -188), steps, "up the shelves round the Mother Mushroom")
	_check(Game.state == Game.State.PLAYING, "the goal does not end the run on the way")
	steps.reverse()
	await _way_back(2, steps)


func _ride(wind: Vector3, place: Vector3) -> bool:
	for t in 600:
		var high := _p.global_position.y > place.y + 0.9
		_steer((_flat(_p.global_position, place if high else wind) * 0.8).limit_length(1.0))
		var edge := _p.is_on_floor() and _flat(_p.global_position, wind).length() < 3.6 and _p.global_position.y < place.y - 1.0
		if edge:
			Input.action_press("jump")
		elif _p.velocity.y <= 0.0:
			Input.action_release("jump")
		await _ticks(1)
		if high:
			return await _glide(place)
	_release()
	return false


## Steers through the air until the feet stand near the place.
func _glide(place: Vector3) -> bool:
	for t in 420:
		_steer((_flat(_p.global_position, place) * 0.8).limit_length(1.0))
		await _ticks(1)
		if _p.is_on_floor() and absf(_p.global_position.y - place.y) < 0.3 and _flat(_p.global_position, place).length() < 2.5:
			_release()
			return true
	_release()
	return false
