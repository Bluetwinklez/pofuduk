extends "res://tests/t_bot.gd"
## Treasures of "Çayır Adaları": places, reach with real moves, ghosts on replay.

const LevelScript := preload("res://scripts/level.gd")


func _ready() -> void:
	run("meadow", LevelScript, _routes)


func _routes() -> void:
	var places := LevelScript.TREASURES
	await _walk_to(0, Vector3(4, 2.4, -88), [Vector3(8.5, 2.4, -89.5), Vector3(9.3, 2.4, -96), places[0]], "through the waterfall into the cave")
	await _way_back(0, [Vector3(9.3, 2.4, -95), Vector3(6, 2.4, -88)])
	await _walk_to(1, Vector3(-4, 1.2, -21), [Vector3(-5, -3.4, -28), places[1]], "down into the hollow under the bridge")
	await _way_back(1, [Vector3(-5.5, -3.4, -29)])
	await _leave_hollow()
	await _climb_shaft()
	_check(await _go(places[2]) and _held(2), "treasure 2 reached: jump across the top of the tower")
	await _way_back(2, [Vector3(20, 13.4, -182)])


func _leave_hollow() -> void:
	for i in 260:
		if _p.global_position.y > 1.5:
			_steer(Vector3(0.35, 0, 1).normalized())
		elif _p.velocity.y > 8.0:
			_release()
		else:
			_steer(_flat(_p.global_position, LevelScript.SPRINGS[1]).normalized())
		await _ticks(1)
		if _p.is_on_floor() and _p.global_position.y > 1.0:
			break
	_release()
	_check(_p.is_on_floor() and _p.global_position.y > 1.0, "the spring leads out of the hollow: %s" % _p.global_position)


## Wall jumps between the two blocks, as in tests/b_run.gd.
func _climb_shaft() -> void:
	await _put(Vector3(15, 13.4, -182))
	var side := Vector3.RIGHT
	Input.action_press("jump")
	for i in 420:
		_steer(side)
		await _ticks(1)
		if i > 10:
			Input.action_release("jump")
		if _p.is_on_wall() and not _p.is_on_floor() and _p.get_wall_normal().dot(side) < -0.5 and _p.velocity.y < 3.0 and _p.global_position.y < 19.2:
			await _ticks(2)
			Input.action_press("jump")
			await _ticks(2)
			side = -side
		elif _p.move == PlayerScript.Move.LEDGE:
			side = Vector3.LEFT
			await _ticks(2)
			Input.action_press("jump")
			await _ticks(2)
		elif _p.global_position.y > 19.2:
			side = Vector3.LEFT
		if _p.is_on_floor() and _p.global_position.y > 19.2:
			break
	_release()
	_check(_p.is_on_floor() and _p.global_position.y > 19.2 and not _held(2), "wall jumps lead to the left block: %s" % _p.global_position)
