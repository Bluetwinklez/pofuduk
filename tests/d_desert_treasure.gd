extends "res://tests/t_bot.gd"
## Treasures of "Kum Harabeleri": places, reach with real moves, ghosts on replay.

const LevelScript := preload("res://scripts/levels/level_desert.gd")


func _ready() -> void:
	run("desert", LevelScript, _routes)


func _routes() -> void:
	var places := LevelScript.TREASURES
	await _put(Vector3(36, 6, -44))
	_check(not _held(0), "treasure 0 is still there before the walk")
	var ok := await _go(Vector3(43.4, 6, -35.6))
	ok = ok and await _drop_to(Vector3(41.4, 2.6, -31))
	ok = ok and await _go(places[0])
	_check(ok and _held(0), "treasure 0 reached: over the edge of the oasis, down to the waterfall")
	await _way_back(0, [Vector3(42.4, 2.6, -32.2), Vector3(42.4, 6, -36)])
	var tower := LevelScript.TOWER
	await _walk_to(1, Vector3(36, 8, -113.6), [Vector3(36.2, 8, -116.8), Vector3(36.2, 9.2, -119), Vector3(38.8, 10.5, -118.6), Vector3(43.6, 11.6, -118.2), Vector3(44.4, 11.6, -117.2), tower[0] + Vector3.UP * tower[1].y], "awning, roof, watch tower")
	await _way_back(1, [Vector3(37, 8, -113.6)])
	await _put(Vector3(21.6, 18.6, -187))
	_check(not _held(2), "treasure 2 is still there before the walk")
	_check(await _go(Vector3(21.4, 18.6, -198.4)) and await _go(Vector3(26.2, 18.6, -197.9), 0.4), "round the statue")
	await _pound_jump(Vector3.FORWARD, 23.3)
	ok = await _go(places[2])
	_check(ok and _held(2), "treasure 2 reached: jump after a ground pound behind the statue")
	_check(Game.state == Game.State.PLAYING, "the goal does not end the run on the way")
	await _way_back(2, [Vector3(21.4, 18.6, -198.4)])


## Walks slowly over an edge and steers onto a place below.
func _drop_to(place: Vector3) -> bool:
	for i in 300:
		var to := _flat(_p.global_position, place)
		if _p.is_on_floor() and absf(_p.global_position.y - place.y) < 0.3:
			_release()
			return true
		_steer(to.normalized() * (0.5 if _p.is_on_floor() else clampf(to.length() * 0.5, 0.0, 1.0)))
		await _ticks(1)
	_release()
	print("  no landing: %s" % _p.global_position)
	return false


## Ground pound on the spot, jump at once, grab the edge ahead and pull up.
func _pound_jump(ahead: Vector3, height: float) -> void:
	await _ticks(10)
	Input.action_press("jump")
	await _ticks(12)
	Input.action_release("jump")
	Input.action_press("roll")
	await _ticks(3)
	Input.action_release("roll")
	for i in 90:
		if _p.move == PlayerScript.Move.POUND_LAND:
			break
		await _ticks(1)
	Input.action_press("jump")
	await _ticks(4)
	Input.action_release("jump")
	for i in 120:
		_steer(ahead)
		await _ticks(1)
		if _p.move == PlayerScript.Move.LEDGE:
			await _ticks(3)
			Input.action_press("jump")
			await _ticks(3)
			Input.action_release("jump")
		if _p.is_on_floor() and _p.global_position.y > height:
			break
	_release()
