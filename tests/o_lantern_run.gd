extends "res://tests/o_lantern_bot.gd"
## A bot plays "Fener Vadisi" with the real player: the main way without losing a heart, the quiet
## way and the dive through the floating lantern.

## Waypoint after which the bot frees this cage: cage index -> [waypoint, spot next to the cage].
const CAGE_STOPS := {
	0: [Vector3(0, 4.6, -18.6), Vector3(-3.2, 4.6, -16.4)],
	1: [Vector3(1.4, 5.6, -41.4), Vector3(-3.2, 5.6, -44.0)],
	2: [Vector3(57, 10, -44), Vector3(60.8, 10, -44.4)],
}

var _hurt := 0
var _log_hearts := 3


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "lantern"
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
	await _other_ways()
	Game.save = saved
	Game._save()
	print("RESULT lantern run: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _on_hearts(hearts: int, _max: int) -> void:
	if hearts < _log_hearts:
		_hurt += 1
		print("  heart lost at %s, %.1f s" % [_p.global_position, Game.time])
	_log_hearts = hearts


func _main_run() -> void:
	var ok := await _follow(LevelScript.main_path(), _after_stop)
	_check(ok, "main path done")
	_check(Game.state == Game.State.WON, "goal reached")
	_check(_hurt == 0 and _respawns == 0, "no heart lost")
	_check(_level.field.switches == 12, "%d switches of the lanterns" % _level.field.switches)
	print("bot run: %.1f s, coins %d, friends %d, hearts lost %d, respawns %d" % [Game.time, Game.coins, Game.friends_rescued, _hurt, _respawns])


func _after_stop(stop: Array) -> void:
	for cage: int in CAGE_STOPS:
		if stop[1] == "walk" and stop[0].is_equal_approx(CAGE_STOPS[cage][0]):
			_check(await _go(CAGE_STOPS[cage][1]) and await _free_friend(cage), "cage %d freed" % (cage + 1))


func _other_ways() -> void:
	# The quiet way from the orchard to the yard: no lantern is touched.
	await _put(Vector3(64, 10, -47))
	var before: int = _level.field.switches
	var begun := Game.time
	var ok := true
	for spot: Vector3 in [Vector3(68.2, 10.9, -53.0), Vector3(69.4, 10.9, -55.4), LevelScript.PLATES[0], Vector3(70.6, 12.2, -65.4)]:
		ok = ok and await _go(spot)
	_check(ok and await _go(Vector3(70.6, 12.2, -67.0)) and await _free_friend(3), "cage 4 freed on the quiet way")
	for spot: Vector3 in [Vector3(70.2, 12.2, -68.4), LevelScript.PLATES[1], Vector3(66.8, 13.7, -78.6), Vector3(66.0, 13.7, -81.6), Vector3(62.4, 15.4, -86.6)]:
		ok = ok and await _go(spot)
	_check(ok and _level.field.switches == before, "quiet way done without a lantern, %.1f s" % (Game.time - begun))
	# The dive: amber square, through the floating lantern, onto the disc that it makes.
	await _put(Vector3(1.2, 16.4, -97.6))
	_check(await _set_lit(9, true), "lanterns lit in the court")
	await _put(LevelScript.PLATFORMS[19][0])
	_check(await _dive_through(Vector3.LEFT, LevelScript.PLATFORMS[20][0]), "dive through the floating lantern")
	_check(await _go(Vector3(-25.0, 17.0, -91.6)) and await _free_friend(4), "cage 5 freed")
	_check(await _go(LevelScript.PLATFORMS[20][0]) and await _dive_through(Vector3.RIGHT, LevelScript.PLATFORMS[19][0]), "and back the same way")
	_check(await _go(Vector3(-8.4, 16.4, -91.6)), "back on the court")


func _dive_through(dir: Vector3, place: Vector3) -> bool:
	var before: int = _level.field.switches
	Input.action_press("jump")
	for i in 150:
		_steer(dir)
		if i == 17:
			Input.action_press("attack")
		elif i == 21:
			Input.action_release("attack")
		if i > 30:
			Input.action_release("jump")
			_steer(_flat(_p.global_position, place) * 0.8)
		await _ticks(1)
		if i > 10 and _p.is_on_floor():
			break
	_release()
	await _ticks(12)
	return _level.field.switches == before + 1 and absf(_p.global_position.y - place.y) < 0.3
