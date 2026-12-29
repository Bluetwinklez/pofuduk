extends "res://tests/t_bot.gd"
## Count the built objects, check takeoff/landing clearance, and exercise the timer's boundaries.

const LevelScript := preload("res://scripts/levels/level_cave.gd")
const List := preload("res://scripts/things/challenge_list.gd")
const I18n := preload("res://scripts/i18n.gd")
const Brave := preload("res://scripts/brave.gd")
const Cap := preload("res://scripts/things/cave_cap.gd")


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var old_path := Game.SAVE_PATH
	var open := Game.everything_open
	Game.SAVE_PATH = "user://cave_layout_test.json"
	Game.save = Game._fresh.duplicate(true)
	Game.everything_open = false
	Game.in_hub = false
	Game.brave = false
	Game.save.levels.lantern = {"done": true, "best_time": 110.0, "medal": 2, "stars": 5, "treasures": 3}
	Game._save()
	Game._load()
	_check(Game.LEVELS.size() == 8 and Game.max_stars() == 24 and Game.max_treasures() == 24, "8 levels, 24 stars, 24 treasures")
	_check(Game.level_record("lantern").stars == 5 and Game.level_record("cave").stars == 0 and not Game.level_record("cave").done,
		"old save keeps its progress and cave starts new")
	Game.save.level = "lantern"
	_check(Game.next_level_id() == "cave" and Game.level_unlocked("cave") and not Brave.available("cave"),
		"the next level is open before Brave")
	_check(Game.level_entry("cave").name == "Kristal Mağara" and I18n.EN["Kristal Mağara"] == "Crystal Cave", "the level name in both languages")
	Game.save.level = "cave"
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	await _ticks(3)
	_count_objects()
	_check_places(LevelScript)
	_check(_ground(LevelScript.OVERLOOK), "overlook has solid ground")
	_check(_ground(LevelScript.HIDDEN_ROOM), "the hidden room has solid ground")
	_check(_ray(LevelScript.GATE + Vector3.UP + Vector3.BACK, LevelScript.GATE + Vector3.UP + Vector3.FORWARD), "gate blocks the route before friends are freed")
	Game.start_level()
	Game.friends_changed.emit(4, 6)
	await _ticks(3)
	_check(not _ray(LevelScript.GATE + Vector3.UP + Vector3.BACK, LevelScript.GATE + Vector3.UP + Vector3.FORWARD), "gate opens for 4 friends")
	await _timer()
	await _water_motion()
	await _clearance()
	Game.erase_save_files()
	Game.SAVE_PATH = old_path
	Game.save = saved
	Game.everything_open = open
	print("RESULT cave layout: ", "ok" if _fails == 0 else "%d errors" % _fails)
	get_tree().quit(mini(_fails, 1))


func _count_objects() -> void:
	_check(Game.friends_total == 6 and Game.friends_needed == 4, "6 cages, 4 friends needed")
	_check(get_tree().get_nodes_in_group("checkpoints").size() == 6, "6 checkpoints")
	_check(_level.get_node("Coins").multimesh.instance_count == 105, "105 coins")
	_check(_level.get_children().filter(func(node: Node) -> bool: return String(node.name).begins_with("Enemy")).size() == 7, "7 beetles")
	_check(_level.resonators.size() == 3 and _level.caps.size() == 4, "3 resonators and 4 caps")
	_check(List.of("cave").size() == 3 and _level.get_node("Challenges").posts.size() == 3, "3 challenge posts")
	_check(_level.find_children("*", "Light3D", true, false).size() == 1, "1 scene light")
	_check(_level.get_node("Goal/CrystalRing").mesh.get_surface_count() == 1, "the crystal goal is one mesh surface")
	for hint: Array in LevelScript.HINTS:
		_check(I18n.EN.has(hint[2]), "hint has an English translation")


func _timer() -> void:
	var crystal: Node3D = _level.resonators[1]
	var step: Vector3 = LevelScript.RESONATORS[1][2][0][0]
	_check(not _ground(step), "unlit step has no floor")
	crystal.hit(null, &"attack")
	await _ticks(3)
	_check(_ground(step) and crystal.get_node("LitSteps").visible, "ringing lights a solid step")
	var seconds: float = crystal.remaining
	var text: String = crystal.get_node("Countdown").text
	_check("15" in text, "countdown shows 15 seconds")
	Game.state = Game.State.PAUSED
	await _ticks(45)
	_check(is_equal_approx(seconds, crystal.remaining), "timer stops while paused")
	Game.state = Game.State.PLAYING
	await _ticks(65)
	_check(crystal.get_node("Countdown").text != text, "shown seconds decrease")
	crystal.hit(null, &"attack")
	_check(crystal.remaining == 15.0, "a second strike refreshes the time")
	crystal.remaining = 0.05
	await _ticks(8)
	_check(not _ground(step) and not crystal.get_node("LitSteps").visible and not crystal.get_node("LandingCountdown").visible, "expired steps and landing clock go out")
	crystal.hit(null, &"attack")
	Game.respawn_requested.emit(Game.checkpoint)
	await _ticks(3)
	_check(not _ground(step) and crystal.remaining == 0, "respawn clears a lit route")


func _water_motion() -> void:
	Game.save.reduce_motion = false
	var start: float = _level._water_phase
	await _ticks(15)
	_check(not is_equal_approx(start, _level._water_phase), "the waterfall flows in normal play")
	Game.save.reduce_motion = true
	var frozen: float = _level._water_phase
	await _ticks(15)
	_check(is_equal_approx(frozen, _level._water_phase), "reduced motion freezes the waterfall")


func _ground(spot: Vector3) -> bool:
	return _ray(spot + Vector3.UP * 0.16, spot + Vector3.DOWN * 0.14)


func _clearance() -> void:
	for crystal: Node3D in _level.resonators:
		crystal.hit(null, &"attack")
	await _ticks(3)
	var path: Array = LevelScript.main_path()
	var roofs_clear := true
	var behind_clear := true
	for i in range(1, path.size()):
		var foot: Vector3 = path[i][0]
		var before: Vector3 = path[i - 1][0]
		var back := _flat(foot, before).normalized() * 5.0
		var eye := foot + Vector3.UP * 2.0
		roofs_clear = roofs_clear and not _ray(eye, foot + Vector3.UP * 9.0)
		behind_clear = behind_clear and (is_zero_approx(back.length()) or not _ray(eye, eye + back))
		_check(_ground(foot), "surface under route point %d" % i)
	_check(roofs_clear and behind_clear, "9 m headroom and 5 m of room behind route points")
	for cap: Cap in _level.caps:
		_check(_ground(cap.arc_point(1.0)), "arc ends on the designated landing")
		var clear := true
		for i in range(1, 10):
			var point: Vector3 = cap.arc_point(i / 10.0) + Vector3.UP * 0.45
			clear = clear and not _ray(point, point + Vector3.UP * 0.9)
		_check(clear, "standing player fits along the flight")
