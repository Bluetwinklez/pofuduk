extends "res://tests/t_bot.gd"
## Check an old save, the vent rhythm, and the camera corridor at each landing.

const LevelScript := preload("res://scripts/levels/level_palm.gd")
const List := preload("res://scripts/things/challenge_list.gd")
const I18n := preload("res://scripts/i18n.gd")
const Brave := preload("res://scripts/brave.gd")
const Raft := preload("res://scripts/things/palm_raft.gd")
const Vent := preload("res://scripts/things/palm_vent.gd")


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var old_path := Game.SAVE_PATH
	var open := Game.everything_open
	Game.SAVE_PATH = "user://palm_layout_test.json"
	Game.save = Game._fresh.duplicate(true)
	Game.everything_open = false
	Game.in_hub = false
	Game.brave = false
	Game.save.levels.cave = {"done": true, "best_time": 110.0, "medal": 2, "stars": 5, "treasures": 3}
	Game._save()
	Game._load()
	_check(Game.LEVELS.size() == 8 and Game.max_stars() == 24 and Game.max_treasures() == 24, "8 levels, 24 stars, 24 treasures")
	_check(Game.level_record("cave").stars == 5 and Game.level_record("palm").stars == 0 and not Game.level_record("palm").done,
		"old save keeps its progress and palm starts new")
	Game.save.level = "cave"
	_check(Game.next_level_id() == "palm" and Game.level_unlocked("palm") and not Brave.available("palm"),
		"the next level is open before Brave")
	_check(Game.level_entry("palm").name == "Palmiye Adası" and I18n.EN["Palmiye Adası"] == "Palm Volcano Island", "the level name in both languages")
	Game.save.level = "palm"
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	await _ticks(3)
	_count_objects()
	_check_places(LevelScript)
	_check(_ground(LevelScript.SPRING), "spring has solid ground")
	_check(_ground(LevelScript.TREASURES[0]), "the bridge island has solid ground")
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
	print("RESULT palm layout: ", "ok" if _fails == 0 else "%d errors" % _fails)
	get_tree().quit(mini(_fails, 1))


func _count_objects() -> void:
	_check(Game.friends_total == 6 and Game.friends_needed == 4, "6 cages, 4 friends needed")
	_check(get_tree().get_nodes_in_group("checkpoints").size() == 7, "7 checkpoints")
	_check(_level.get_node("Coins").multimesh.instance_count >= 50, "coin trail")
	_check(_level.get_children().filter(func(node: Node) -> bool: return String(node.name).begins_with("Enemy")).size() == 7, "7 beetles")
	_check(_level.rafts.size() == 6 and _level.vents.size() == 6, "6 rafts and 6 vents")
	_check(List.of("palm").size() == 3 and _level.get_node("Challenges").posts.size() == 3, "3 challenge posts")
	_check(_level.find_children("*", "Light3D", true, false).size() == 1, "1 scene light")
	_check(_level.get_node("Goal").get_child(1).mesh.get_surface_count() == 1, "the sun goal is one mesh surface")
	for hint: Array in LevelScript.HINTS:
		_check(I18n.EN.has(hint[2]), "hint has an English translation")


func _timer() -> void:
	var vent: Vent = _level.vents[0]
	var raft: Raft = _level.rafts[1]
	vent.phase = 0.0
	await _ticks(75)
	_check(vent._stones[1].visible and not vent._stones[2].visible, "second stone at one second")
	var before := vent.phase
	var deck: Vector3 = raft.position
	Game.state = Game.State.PAUSED
	await _ticks(20)
	_check(vent.phase == before and raft.position == deck, "pause holds deck and rhythm")
	Game.state = Game.State.PLAYING
	Game.save.reduce_motion = true
	vent.phase = 3.1
	await _ticks(5)
	_check(vent._plume.visible and vent._plume.position.y == 0, "steady plume with reduced motion")
	_check(raft.vent.phase == 0.0, "vent waits for the far dock")
	_p = PlayerScript.new()
	_p.position = raft.point_a + Vector3.RIGHT * 1.7
	add_child(_p)
	await _ticks(540)
	_check(raft.docked(), "the passenger reaches the far dock")
	await _ticks(10)
	_check(raft.vent.phase > 0.0, "far dock starts countdown")
	await _ticks(480)
	_check(raft.docked() and raft.vent.lifts == 0, "the countdown repeats at the dock")
	_p.position = raft.point_a + Vector3.BACK * 3.0
	await _ticks(3)
	_check(raft.vent.phase == 0.0, "return resets countdown")
	Game.save.reduce_motion = false
	vent.phase = 3.95
	await _ticks(8)
	_check(vent.phase < 0.2 and not vent._plume.visible, "plume ends after one second")


func _water_motion() -> void:
	var start: float = _level._water_phase
	await _ticks(15)
	_check(_level._water_phase != start, "falls flow while playing")
	Game.save.reduce_motion = true
	var frozen: float = _level._water_phase
	await _ticks(15)
	_check(_level._water_phase == frozen, "falls hold still with reduced motion")
	Game.save.reduce_motion = false


func _ground(spot: Vector3) -> bool:
	return _ray(spot + Vector3.UP * 0.16, spot + Vector3.DOWN * 0.14)


func _clearance() -> void:
	var path: Array = LevelScript.main_path()
	for i in range(1, path.size()):
		var foot: Vector3 = path[i][0]
		var before: Vector3 = path[i - 1][0]
		var back := _flat(foot, before).normalized() * 5.0
		var eye := foot + Vector3.UP * 2.0
		_check(not _ray(eye, foot + Vector3.UP * 9.0), "headroom at %d" % i)
		_check(back.is_zero_approx() or not _ray(eye, eye + back), "camera room at %d" % i)
		if path[i][1] in ["walk", "cage", "land"] or foot == LevelScript.SPRING:
			_check(_ground(foot), "ground at %d" % i)
	for raft: Raft in _level.rafts:
		_check(raft.point_a.distance_to(raft.point_b) == 34.0, "channel length")
		_check(raft.travel_time == 8.0 and raft.pause_time == 0.5, "ride and boarding times")
		var deck: MeshInstance3D = raft.get_node("Deck")
		_check(deck.visibility_range_end >= 45.0 and deck.mesh.get_surface_count() == 1, "a single deck surface visible from either bank")
