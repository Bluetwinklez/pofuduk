extends "res://tests/cave_bot.gd"
## Run through the required route with real inputs, including both tutorial interactions.


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var old_path := Game.SAVE_PATH
	Game.SAVE_PATH = "user://cave_run_test.json"
	Game.save = Game._fresh.duplicate(true)
	Game.save.level = "cave"
	Game.save.character = "chick"
	Game.in_hub = false
	Game.brave = false
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	await _ticks(20)
	Game.start_level()

	_check(await _main_way(), "route traversed using real inputs")
	_check(Game.state == Game.State.WON and Game.friends_rescued == 6, "won with all 6 friends")
	_check(_respawns == 0, "no respawn")
	_check(Game.coins >= 30 and Game.level_record("cave").stars == 7, "route coins and 3 stars")
	Game.album.check(true)
	_check(Game.level_record("cave").medal > 0 and Game.album.has("cave"), "medal and cave sticker")
	_check(Game.ghost._find_best("cave"), "best run also has a cave ghost")
	_check(preload("res://scripts/brave.gd").available("cave"), "completion opens Brave")
	for index in [0, 1, 3]:
		_check(_level.caps[index].bounces == 1, "cap %d launched once" % index)
	for index in 3:
		_check(_level.resonators[index].strikes > 0, "resonator %d rung" % index)
	print("run time %.1f s, %d coins, %d friends" % [Game.time, Game.coins, Game.friends_rescued])

	_release()
	Game.erase_save_files()
	Game.SAVE_PATH = old_path
	Game.save = saved
	print("RESULT cave run: ", "ok" if _fails == 0 else "%d errors" % _fails)
	get_tree().quit(mini(_fails, 1))


func _main_way() -> bool:
	for stop: Array in LevelScript.main_path():
		var spot: Vector3 = stop[0]
		var ok := false
		match stop[1]:
			"walk", "jump":
				ok = await _go(spot, 0.54)
			"cage":
				if await _go(spot, 0.55):
					var cage: Node3D = _level.get_node("Cage%d" % (stop[2] + 1))
					ok = await _hit_at(cage.position, func() -> bool: return cage.broken)
			"hit":
				if await _go(spot, 0.45):
					var resonator: Node3D = _level.resonators[stop[2]]
					var before: int = resonator.strikes
					ok = await _hit_at(resonator.position, func() -> bool: return resonator.strikes > before)
			"cap":
				ok = await _launch_from(stop[2])
			"land":
				ok = await _land_at(spot)
		# The ring takes the player over before the bot reaches its middle.
		ok = ok or (spot == LevelScript.GOAL and Game.state == Game.State.WON)
		if not ok:
			print("FAIL route stop ", stop, " from ", _p.position)
			return false
	return true
