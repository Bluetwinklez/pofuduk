extends "res://tests/g_sky_bot.gd"
## Treasures of "Bulut Şatosu": places, reach with real moves, ghosts on replay.


func _ready() -> void:
	run("sky", LevelScript, _routes)


func _routes() -> void:
	var places := LevelScript.TREASURES
	await _put(Vector3(-3, 4.6, -18.6))
	_check(not _held(0), "treasure 0 is still there before the walk")
	_check(await _drop_to(Vector3(-11.8, 1.2, -18.8)) and await _go(places[0]) and _held(0), "treasure 0 reached: over the left edge of the terrace")
	_check(await _go(Vector3(-12.6, 1.2, -18)) and await _board(10) and await _wait_throw(10) and await _fly(Vector3(-5.6, 4.6, -16.8)), "way back from treasure 0 by the cloud")
	await _put(Vector3(43, 9, -51.8))
	_check(not _held(1), "treasure 1 is still there before the walk")
	var basket := await _board_basket(0)
	_check(basket >= 0 and await _ride(0, basket, 84.0), "up with the windmill")
	_check(await _jump_to(Vector3(38.6, 14.6, -61)) and await _go(places[1], 0.5) and _held(1), "treasure 1 reached: from the highest basket onto the tower")
	await _go(Vector3(40, 14.6, -61), 0.4)
	basket = await _top_basket()
	_check(basket >= 0 and await _ride(0, basket, 150.0), "way back from treasure 1: into the next basket")
	await _put(Vector3(14, 15, -165))
	_check(not _held(2), "treasure 2 is still there before the walk")
	_check(await _board(11) and await _wait_throw(11, true) and await _fly(Vector3(14, 22.5, -175.2)), "high throw beside the castle")
	_check(await _go(places[2], 0.5) and _held(2), "treasure 2 reached")
	_check(Game.state == Game.State.PLAYING, "the goal does not end the run on the way")
	_check(await _drop_to(Vector3(14, 15, -168)), "way back from treasure 2")


func _jump_to(place: Vector3) -> bool:
	Input.action_press("jump")
	await _ticks(2)
	var ok := await _fly(place)
	Input.action_release("jump")
	return ok


func _top_basket() -> int:
	for i in 300:
		var index := _basket(0, PI / 2)
		if absf(rad_to_deg(angle_difference(_level.wheels[0].basket_angle(index), deg_to_rad(80)))) < 4.0:
			return index if await _to_basket(0, index) else -1
		await _ticks(1)
	return -1
