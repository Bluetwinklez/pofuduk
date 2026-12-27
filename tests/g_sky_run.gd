extends "res://tests/g_sky_bot.gd"
## A bot plays "Bulut Şatosu" with the real player: main path without losing a heart, the places that
## need the high throw, and the rules of the clouds and windmills.

const PadScript := preload("res://scripts/things/cloud_pad.gd")
const BossBot := preload("res://tests/boss_bot.gd")
## Waypoint after which the bot frees this cage: cage index -> [waypoint, spot next to the cage].
const CAGE_STOPS := {
	0: [Vector3(0, 4.6, -19), Vector3(-3.2, 4.6, -16.4)],
	1: [Vector3(43, 9, -45), Vector3(46, 9, -47.6)],
	2: [Vector3(43, 11.5, -77), Vector3(46, 11.5, -76.2)],
}

var _hurt := 0
var _log_hearts := 3


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "sky"
	Game.save.character = "chick"
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	Game.hearts_changed.connect(_on_hearts)
	await _ticks(20)
	Game.start_level()
	await _main_run()
	Game.state = Game.State.PLAYING
	await _optional_routes()
	await _mechanics()
	Game.save = saved
	Game._save()
	print("RESULT sky run: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _on_hearts(hearts: int, _max: int) -> void:
	if hearts < _log_hearts:
		_hurt += 1
		print("  heart lost at %s, %.1f s" % [_p.global_position, Game.time])
	_log_hearts = hearts


func _main_run() -> void:
	var path := LevelScript.main_path()
	var index := 0
	var pad := -1
	var ok := true
	while index < path.size() and ok:
		var stop: Array = path[index]
		match stop[1]:
			"walk":
				ok = await _go(stop[0])
			"pad":
				ok = await _board(stop[2]) if pad < 0 else await _wait_throw(pad) and await _fly(stop[0])
				pad = stop[2]
			"fly":
				ok = await _wait_throw(pad) and await _fly(stop[0])
				pad = -1
			"wheel":
				ok = await _mills(stop[2], stop[0])
			"boss":
				ok = await BossBot.sky(self, _level.boss)
		print("  %.1f s: %s %s" % [Game.time, stop[1], stop[0]])
		index += 1
		for cage: int in CAGE_STOPS:
			if ok and stop[0].is_equal_approx(CAGE_STOPS[cage][0]):
				_check(await _go(CAGE_STOPS[cage][1]) and await _free_friend(cage), "cage %d freed" % (cage + 1))
	_check(ok, "main path done, stop %d of %d" % [index, path.size()])
	_check(Game.state == Game.State.WON, "goal reached")
	var throws := 0
	var highs := 0
	for node in _level.pads:
		throws += node.throws
		highs += node.high_throws
	_check(_hurt == 0 and _respawns == 0, "no heart lost")
	_check(throws >= 7 and highs == 0, "%d throws from clouds, none of them needed the timed jump" % throws)
	print("bot run: %.1f s, coins %d, friends %d, hearts lost %d, respawns %d" % [Game.time, Game.coins, Game.friends_rescued, _hurt, _respawns])


func _optional_routes() -> void:
	var tower := LevelScript.TOWERS[0][0] + Vector3.UP * LevelScript.TOWERS[0][1].y as Vector3
	await _put(Vector3(-6.4, 5, -40.2))
	_check(await _board(7) and await _wait_throw(7), "the cloud below the high tower throws by itself")
	await _fly(tower)
	_check(_p.global_position.y < tower.y - 1.0, "that is not high enough for the tower: %.1f" % _p.global_position.y)
	await _put(Vector3(-6.4, 5, -40.2))
	_check(await _board(7) and await _wait_throw(7, true) and await _fly(tower + Vector3(0, 0, 0.9)), "the timed jump reaches the tower")
	_check(await _free_friend(3), "cage 4 freed")
	await _put(Vector3(4, 5, -50.6))
	var begun := Game.time
	_check(await _board(8) and await _wait_throw(8, true) and await _fly(LevelScript.ISLANDS.perch[0] + Vector3(-0.6, 0, 1.2)), "timed jump onto the perch")
	_check(await _free_friend(4), "cage 5 freed")
	_check(await _board(9) and await _wait_throw(9) and await _fly(Vector3(11.5, 10.5, -78)), "on to the castle wall")
	print("shortcut from the garden to the castle wall: %.1f s" % (Game.time - begun))
	await _put(Vector3(4, 5, -50.6))
	await _board(8)
	await _wait_throw(8)
	await _fly(LevelScript.ISLANDS.perch[0], 1.5)
	_check(_p.global_position.y < 11.0, "without the timed jump the perch stays out of reach")


func _mechanics() -> void:
	_level.queue_free()
	await _ticks(3)
	Game.reset_run()
	Game.player = _p
	_level = LevelScript.new()
	add_child(_level)
	await _ticks(3)
	Game.start_level()
	var pad: Node3D = _level.pads[0]
	var rest: Vector3 = LevelScript.PADS[0][0]
	# Doing nothing: thrown again and again, always back onto the cloud.
	await _put(rest)
	var top := 0.0
	for i in 480:
		_steer(_flat(_p.global_position, rest) * 0.5)
		await _ticks(1)
		top = maxf(top, _p.global_position.y)
	_check(pad.throws >= 3 and absf(top - rest.y - PadScript.LOW_THROW) < 0.25, "%d throws in 8 s, %.2f m high" % [pad.throws, top - rest.y])
	# A jump right after landing is an ordinary jump.
	await _put(Vector3(0, 0, -2))
	await _board(0)
	var before: int = pad.throws
	Input.action_press("jump")
	top = 0.0
	for i in 40:
		await _ticks(1)
		top = maxf(top, _p.global_position.y)
	_release()
	_check(pad.throws == before and top < rest.y + 2.7, "early jump stays an ordinary jump: %.2f m" % (top - rest.y))
	# Timed jump, and one pressed just after the throw.
	await _put(rest)
	_check(await _wait_throw(0, true), "jump while the ring is lit")
	top = await _apex()
	_check(absf(top - rest.y - PadScript.HIGH_THROW) < 0.3, "high throw: %.2f m" % (top - rest.y))
	await _put(rest)
	_check(await _wait_throw(0), "thrown")
	await _ticks(5)
	Input.action_press("jump")
	await _ticks(2)
	Input.action_release("jump")
	top = await _apex()
	_check(absf(top - rest.y - PadScript.HIGH_THROW) < 0.3, "a jump a little too late counts: %.2f m" % (top - rest.y))
	# A fall beside a cloud leads back to the checkpoint quickly.
	Game.hearts = 3
	before = _respawns
	_p.global_position = Vector3(4, 5, -30)
	var frames := 0
	while _respawns == before and frames < 300:
		await _ticks(1)
		frames += 1
	_check(_respawns == before + 1 and frames < 130, "fall ends after %.1f s" % (frames / 60.0))
	await _ticks(40)
	_check(_p.is_on_floor(), "respawn stands on ground at %s" % _p.global_position)
	# A whole turn in a basket is safe; nothing pushes the player off.
	await _put(Vector3(43, 9, -51.8))
	Game.hearts = 3
	_log_hearts = 3
	var basket := await _board_basket(0)
	_check(basket >= 0, "on a basket")
	_check(await _ride(0, basket, 180.0) and await _ride(0, basket, 270.0) and await _ride(0, basket, 355.0), "a whole turn in a basket")
	_check(Game.hearts == 3, "no heart lost in the basket")


func _apex() -> float:
	var top := -INF
	while _p.velocity.y > 0.0:
		await _ticks(1)
		top = maxf(top, _p.global_position.y)
	return top
