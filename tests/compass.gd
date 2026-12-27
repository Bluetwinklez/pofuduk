extends "res://tests/t_bot.gd"
## The treasure compass in the real game, all levels: when it is there, what it points to and in
## which order, never at something taken or behind a closed gate or a boss, off by default, kept in
## the save, hidden during a challenge, in the pause and in the village. Also pressed by touch.

const Compass := preload("res://scripts/compass.gd")
const Pointer := preload("res://scripts/pointer.gd")

var _main: Node
var _compass: CanvasLayer


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = Vector2i(844, 390)
	var saved := Game.save.duplicate(true)
	_pointer()
	Game.save.merge({"character": "chick", "compass": false, "challenges": {}, "levels": {}, "goals": {}, "muted": true}, true)
	for entry in Game.LEVELS:
		await _level_test(entry.id)
	await _village()
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT compass: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _pointer() -> void:
	_check([0.4, 3.2, 9.4, 12.0, 13.0, 48.0].map(func(x: float) -> int: return Pointer.rough(x)) == [1, 3, 9, 10, 15, 50], "rough distances")
	var straight := Basis.IDENTITY
	_check(absf(Pointer.screen_angle(Vector3(0, 0, -5), straight) + PI / 2) < 0.01, "ahead is up")
	_check(absf(Pointer.screen_angle(Vector3(5, 0, 0), straight)) < 0.01, "right is right")
	_check(absf(Pointer.screen_angle(Vector3(-5, 0, 0), Basis(Vector3.UP, PI / 2)) + PI / 2) < 0.01, "follows the turn of the camera")


func _open(id: String, hub := false) -> void:
	Game.save.level = id
	Game.in_hub = hub
	Game.skip_title = true
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	await _ticks(10)
	_p = Game.player
	_compass = _main.get_node_or_null("Compass")
	_level = _main.get_node("Level")


func _close() -> void:
	_main.free()
	await _ticks(2)


func _level_test(id: String) -> void:
	print("[%s]" % id)
	Game.save.levels = {}
	Game.save.compass = false
	await _open(id)
	_compass._look()
	_check(not _compass.button.visible and not _compass.pointer.target.is_finite(), "first visit: no compass")
	Game.time = Compass.LONG_TIME + 1.0
	_compass._look()
	_check(_compass.button.visible and not _compass.pointer.target.is_finite(), "after ten minutes the button is there, still off")
	Game.time = 5.0
	Game.save.levels = {id: {"best_time": 100.0, "best_friends": 1, "medal": 1, "done": true, "stars": 1, "treasures": 0}}
	_compass._look()
	_check(_compass.button.visible, "finished once: the button is there")
	if id == "meadow":
		await _press_it()
	Game.save.compass = true
	await _order(id)
	await _close()


## By touch, and what the save keeps.
func _press_it() -> void:
	var at: Vector2 = _compass.button.get_global_rect().get_center()
	for down: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 3
		touch.position = at
		touch.pressed = down
		get_viewport().push_input(touch, true)
		await _ticks(1)
	_check(Game.save.compass and _compass.pointer.target.is_finite(), "a tap turns it on and the arrow points")
	Game.save.compass = false
	Game._load()
	_check(Game.save.compass, "the choice is on the disk")
	await _ticks(2)
	_check(_compass.pointer.is_shown(), "the arrow is drawn")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_C
	key.pressed = true
	get_viewport().push_input(key, true)
	_check(not Game.save.compass, "the C key turns it off")
	var hud: CanvasLayer = _main.get_node("Hud")
	var mine: Rect2 = _compass.button.get_global_rect()
	var others: Array = [hud.run_row, hud.treasure_view, hud.pause_button] + hud.touch.buttons.values()
	_check(others.all(func(one: Control) -> bool: return not one.get_global_rect().intersects(mine)), "the button covers nothing")
	Game.save.compass = true
	Game.set_paused(true)
	_check(not _compass.button.visible and not _compass.pointer.target.is_finite(), "hidden in the pause")
	Game.set_paused(false)
	var node: Node3D = _level.get_node("Challenges")
	node.start(0)
	_compass._look()
	_check(not _compass.pointer.target.is_finite(), "no arrow during a challenge")
	node.give_up()
	_compass._look()
	_check(_compass.pointer.target.is_finite(), "and there again after it")


## Takes away what it points at, until nothing is left.
func _order(id: String) -> void:
	var walls: Array[Node] = _compass._walls
	var kinds: Array[String] = []
	var wrong := 0
	var steps := 0
	var before := Vector3.INF
	while steps < 400:
		var next: Array = _compass.missing()
		if next.is_empty():
			break
		steps += 1
		if kinds.is_empty() or kinds.back() != next[0]:
			kinds.append(next[0])
		wrong += int(next[1] == before)
		before = next[1]
		_take(next, id)
	_check(steps > 10 and steps < 400 and wrong == 0, "%d things, none twice" % steps)
	_check(not _closed(walls).is_empty() or walls.is_empty(), "gates are still closed: %d" % _closed(walls).size())
	# Treasures, friends and coins behind the gate are left; they come when it opens.
	var behind := _left(id)
	_check(behind.values().max() > 0 or walls.is_empty(), "left out behind the gate: %s" % [behind])
	for wall in walls:
		if wall.get_script() == Compass.GateScript:
			wall.opened = true
		else:
			wall.state = Compass.BossScript.State.BEATEN
	var more: Array = _compass.missing()
	_check(not more.is_empty() or behind.values().max() == 0, "open gate: %s" % [more])
	for i in 400:
		more = _compass.missing()
		if more.is_empty():
			break
		_take(more, id)
	_check(_left(id).values().max() == 0, "everything was shown once: %s" % [_left(id)])
	_check(kinds == ["treasure", "friend", "coin"], "order: %s" % [kinds])


func _closed(walls: Array[Node]) -> Array:
	return walls.filter(func(wall: Node) -> bool: return wall.get("opened") == false or wall.get_script() == Compass.BossScript and wall.state != Compass.BossScript.State.BEATEN)


func _take(what: Array, id: String) -> void:
	match what[0]:
		"treasure":
			for node in _compass._treasures:
				if node.global_position.distance_to(what[1]) < 0.6:
					Game.save.levels[id].treasures = int(Game.save.levels[id].treasures) | (1 << node.index)
		"friend":
			for node in _compass._cages:
				if node.global_position.distance_to(what[1]) < 0.6:
					node.broken = true
		_:
			for node in _compass._fields:
				for i in node._places.size():
					if node.to_global(node._places[i]).distance_to(what[1]) < 0.01:
						node._taken[i] = 1


func _left(id: String) -> Dictionary:
	var coins := 0
	for node in _compass._fields:
		coins += node._taken.count(0)
	return {"treasure": 3 - Game.level_treasures(id), "friend": _compass._cages.filter(func(c: Node) -> bool: return not c.broken).size(), "coin": coins}


func _village() -> void:
	print("[village]")
	await _open("meadow", true)
	_check(_compass == null and not _main.has_node("ChallengeHud"), "nothing of it in the village")
	await _close()
