extends "res://tests/t_bot.gd"
## Rules of the challenges: the list, the save (old, damaged and new ones), reward and best time,
## and everything that can happen in the middle of one: hit, fall, time over, going away, giving up,
## "Takıldım", pause, finishing and leaving the level, checkpoints, coins, the clock and the ghost.

const List := preload("res://scripts/things/challenge_list.gd")
const I18n := preload("res://scripts/i18n.gd")
const Goals := preload("res://scripts/goals.gd")
const LevelScript := preload("res://scripts/level.gd")

var _node: Node3D
var _ends: Array[String] = []
var _stats := {}


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	_list()
	_saves()
	Game.save.merge({"level": "meadow", "character": "chick", "levels": {}, "challenges": {}, "goals": {}, "bank": 0}, true)
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	_node = _level.get_node("Challenges")
	_node.ended.connect(func(_i: int, result: String, stats: Dictionary) -> void:
		_ends.append(result)
		_stats = stats)
	await _ticks(20)
	Game.start_level()
	await _posts()
	await _bad_ends()
	await _free_falls()
	await _others()
	await _wins()
	await _leaving()
	_level = null
	_p.free()
	await _screen()
	Game.save = saved
	Game._save()
	print("RESULT challenge rules: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _list() -> void:
	var total := 0
	var missing: Array[String] = []
	for entry in Game.LEVELS:
		var ids := {}
		for one: Dictionary in List.of(entry.id):
			total += 1
			ids[one.id] = true
			for text: String in [one.name, one.goal]:
				if not I18n.EN.has(text):
					missing.append(text)
			if not (one.times[0] < one.times[1] and one.times[1] < one.times[2]):
				missing.append("times of " + one.id)
			if one.has("chase"):
				var chase: Dictionary = one.chase
				_check(float(chase.get("head", 0.0)) > 0.0 and chase.get("look", "") in ["tide", "stone"] and chase.get("from") is Vector3
					and one.get("order", false) and one.marks.size() in [7, 8] and float(one.times[2]) <= 42.0,
					"%s: valid chase config" % one.id)
		_check(ids.size() >= 2 and ids.size() == List.of(entry.id).size(), "%s: %d challenges, every id once" % [entry.id, ids.size()])
	_check(total == 19, "19 challenges in total, got %d" % total)
	_check(missing.is_empty(), "names, goals and times are complete %s" % [missing])
	var all_hats := 0
	for hat: Dictionary in Game.HATS + Game.ACCS:
		all_hats += int(hat.get("price", 0))
	_check(total * List.REWARD * 5 < all_hats, "all rewards together (%d) stay under a fifth of the shop (%d)" % [total * List.REWARD, all_hats])


func _saves() -> void:
	var one: Dictionary = List.of("meadow")[0]
	for bad: Variant in [null, 5, "x", [], {"meadow": 3}, {"meadow": {one.id: "a"}}, {"meadow": {one.id: -4}}, {"meadow": {one.id: NAN}}, {"meadow": {one.id: INF}}, {"moon": {}}]:
		Game.save.challenges = bad
		_check(List.best("meadow", one.id) == 0.0 and List.won("meadow") == 0, "damaged save reads as nothing won: %s" % [bad])
	Game.save.challenges = {"meadow": {one.id: 7, "gone": 3.0}}
	_check(List.best("meadow", one.id) == 7.0 and List.won("meadow") == 1, "a whole number and an unknown id are fine")
	Game.save.challenges = "broken"
	_check(List.note("meadow", one.id, 20.0) and List.best("meadow", one.id) == 20.0, "a win repairs a damaged entry")
	_check(not List.note("meadow", one.id, 25.0) and List.best("meadow", one.id) == 20.0, "a slower win changes nothing")
	_check(not List.note("meadow", one.id, 15.0) and List.best("meadow", one.id) == 15.0, "a faster one is kept, but is not a first win")
	Game._save()
	Game.save.challenges = {}
	Game._load()
	_check(List.best("meadow", one.id) == 15.0, "comes back from the disk")
	# A save from before the challenges.
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	old.erase("challenges")
	old.erase("compass")
	old.bank = 123
	FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(old))
	Game.save.challenges = {}
	Game.save.compass = false
	Game.save.bank = 0
	Game._load()
	_check(Game.save.bank == 123 and List.won("meadow") == 0 and not Game.save.compass, "old save file still loads")
	var t: Array = one.times
	_check([0.0, t[0], t[0] + 0.1, t[1] + 0.1, t[2]].map(func(x: float) -> int: return List.medal_for(one, x)) == [0, 3, 2, 1, 1], "medals by time")


## From the outside onto the post.
func _touch(index: int) -> void:
	await _put(_node.stand_place(index).origin)
	for i in 120:
		if _node.running >= 0:
			break
		_steer(_flat(_p.global_position, _node.list[index].post).normalized())
		await _ticks(1)
	_release()


func _posts() -> void:
	print("[posts]")
	await _touch(0)
	_check(_node.running == 0 and _node.clock < 0.1, "touching the post starts it")
	_node.give_up()
	await _ticks(60)
	_check(_ends == ["quit"] and _node.running < 0, "giving up ends it, standing at the post does not start it again")
	_check(Game.hearts == 3 and _respawns == 0 and Game.falls == 0, "giving up costs nothing and moves nobody")
	await _touch(0)
	_check(_node.running == 0, "a second try starts at once")
	_node.give_up()
	await _put(_node.stand_place(1).origin)
	_node.posts[1].hit(_p, &"attack")
	await _ticks(2)
	_check(_node.running == 1, "hitting a post starts it")
	_node.start(0)
	_check(_node.running == 1, "only one at a time")
	_node.give_up()
	# The attack of the player reaches it too.
	await _put(_node.stand_place(1).origin - _node.posts[1].global_basis.z * 0.5)
	for i in 20:
		_steer(_flat(_p.global_position, _node.list[1].post).normalized() * 0.3)
		_press("attack", i % 10 < 3)
		await _ticks(2)
		if _node.running >= 0:
			break
	_release()
	_check(_node.running == 1, "an attack starts it")
	_node.give_up()


func _press(action: String, down: bool) -> void:
	if down:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _begin(index := 0) -> void:
	await _put(_node.stand_place(index).origin)
	_ends.clear()
	_node.start(index)
	await _ticks(2)


func _at_post(index := 0) -> bool:
	return _p.global_position.distance_to(_node.stand_place(index).origin) < 0.6


func _bad_ends() -> void:
	print("[bad ends]")
	var bank: int = Game.save.bank
	await _begin()
	Game.shield = true
	await _ticks(70)
	_p.global_position = Vector3(1, 0.1, 2)
	_p.take_hit(_p.global_position + Vector3.LEFT)
	await _ticks(4)
	_check(_ends == ["hit"] and Game.hearts == 3 and Game.shield and _at_post(), "a hit ends it: no heart, the shield stays, back at the post")
	Game.shield = false
	await _begin()
	var before := _respawns
	Game.fall_out()
	await _ticks(4)
	_check(_ends == ["fall"] and Game.hearts == 3 and Game.falls == 0 and _respawns == before + 1 and _at_post(), "a fall ends it: no heart, no fall counted, one way back")
	await _begin()
	_node.clock = float(_node.list[0].times[2]) - 0.05
	await _ticks(8)
	_check(_ends == ["time"] and not _at_post(1) and Game.hearts == 3, "time over ends it")
	await _begin()
	_p.global_position = _node.list[0].post + Vector3(0, 0, 60)
	await _ticks(3)
	_check(_ends == ["far"], "going far away ends it")
	await _put(_node.stand_place(0).origin)
	await _begin()
	Game.unstuck()
	await _ticks(3)
	_check(_ends == ["left"] and _node.running < 0 and Game.hearts == 3, "\"Takildim\" ends it")
	_check(Game.save.bank == bank and List.won("meadow") == 0, "none of this pays or is noted")


func _free_falls() -> void:
	print("[free falls]")
	await _begin()
	_p.global_position = Vector3(0, 6, 60)
	await _ticks(2)
	_check(_ends == ["far"], "left the challenge in the air")
	var before := _respawns
	Game.fall_out()
	await _ticks(3)
	_check(Game.hearts == 3 and Game.falls == 0 and _respawns == before + 1 and _at_post(), "the fall right after it is free")
	await _ticks(90)
	Game.fall_out()
	await _ticks(3)
	_check(Game.hearts == 2 and Game.falls == 1, "a later fall costs a heart again")
	Game.hearts = 3
	await _begin()
	_node.give_up()
	await _ticks(90)
	_p.take_hit(_p.global_position + Vector3.LEFT)
	_check(Game.hearts == 2, "a hit after giving up costs a heart")
	Game.hearts = 3
	Game.falls = 0
	await _ticks(120)


func _others() -> void:
	print("[pause, clock, coins, checkpoints]")
	await _begin()
	var clock: float = _node.clock
	var time := Game.time
	await _ticks(30)
	_check(absf((_node.clock - clock) - (Game.time - time)) < 0.04 and Game.time > time + 0.4, "the level clock runs on during a challenge")
	Game.set_paused(true)
	clock = _node.clock
	time = Game.time
	for i in 20:
		await get_tree().process_frame
	_check(_node.clock == clock and Game.time == time and _node.running == 0, "the pause stops both clocks and ends nothing")
	Game.set_paused(false)
	await _ticks(3)
	_check(_node.running == 0 and _node.clock > clock, "and it goes on")
	var coins := Game.coins
	Game.add_coins()
	var checkpoint := Game.checkpoint
	var place := Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 4))
	Game.checkpoint = place
	_p.global_position = Vector3(1, 0.1, 2)
	await _ticks(70)
	_p.take_hit(_p.global_position + Vector3.LEFT)
	await _ticks(3)
	_check(Game.coins >= coins + 1 and Game.checkpoint == place, "coins and checkpoints taken on the way are kept: %d of %d" % [Game.coins, coins + 1])
	Game.checkpoint = checkpoint


func _win(index: int, time: float) -> void:
	await _begin(index)
	_node.clock = time
	_node.count = _node.needed()
	await _ticks(2)


func _wins() -> void:
	print("[wins]")
	var times: Array = _node.list[0].times
	var bank: int = Game.save.bank
	Game.save.goals = {"active": [{"key": "challenge:meadow", "kind": "challenge", "level": "meadow", "animal": "", "progress": 0, "start": 0}], "done": 0, "seen": [], "next": 0}
	var goal: int = Goals.pool_entry("challenge").coins
	await _win(0, times[1] + 1.0)
	_check(_ends == ["won"] and _stats.first and _stats.medal == 1 and _stats.coins == List.REWARD, "first win: bronze")
	_check(Game.save.bank == bank + List.REWARD + goal, "pays %d, and the goal %d" % [List.REWARD, goal])
	_check(Game.goals.done_count() == 1, "the goal is done")
	bank = Game.save.bank
	Game.save.goals = {}
	await _win(0, times[0] - 0.5)
	_check(not _stats.first and _stats.record and _stats.medal == 3 and _stats.coins == 2 * List.MEDAL_REWARD
		and Game.save.bank == bank + 2 * List.MEDAL_REWARD, "bronze to gold: +20 medal coins")
	bank = Game.save.bank
	await _win(0, times[0] - 0.8)
	_check(not _stats.first and _stats.record and _stats.medal == 3 and _stats.coins == 0 and Game.save.bank == bank,
		"faster time with same medal: no extra coins")
	await _win(0, times[2] - 1.0)
	_check(not _stats.record and _stats.coins == 0 and Game.save.bank == bank and List.medal("meadow", _node.list[0]) == 3,
		"a slower win takes nothing away and pays nothing")
	Game.save.challenges = {}
	Game._load()
	_check(List.medal("meadow", _node.list[0]) == 3, "the win is on the disk")
	_check(_node.posts[0].look.mesh != _node.posts[1].look.mesh, "the post shows the medal")
	_check(not Game.goals._challenge_left("nowhere") and Game.goals._challenge_left("meadow"), "goal is offered while one is left")
	var times1: Array = _node.list[1].times
	bank = Game.save.bank
	await _win(1, times1[0] + 1.0)
	_check(_stats.first and _stats.medal == 2 and _stats.coins == List.REWARD and Game.save.bank == bank + List.REWARD,
		"first win at silver: pays %d" % List.REWARD)
	bank = Game.save.bank
	await _win(1, times1[0] - 0.5)
	_check(not _stats.first and _stats.record and _stats.medal == 3 and _stats.coins == List.MEDAL_REWARD
		and Game.save.bank == bank + List.MEDAL_REWARD, "silver to gold: +%d medal coins" % List.MEDAL_REWARD)
	bank = Game.save.bank
	await _win(1, times1[1] + 1.0)
	_check(not _stats.record and _stats.coins == 0 and Game.save.bank == bank, "worse medal on second challenge: 0 coins")
	var one: Dictionary = _node.list[0].duplicate(true)
	one.floor = "ice"
	one.order = false
	_node.list = [one, _node.list[1], _node.list[2]]
	await _begin()
	_p.global_position = one.marks[0] + Vector3.UP * 0.1
	await _ticks(12)
	_check(_node.running == 0 and _node.count == 0 and _node.clock > 0.1, "wrong ground brings the marks back, the clock runs on")
	_node.give_up()
	_node.list = List.of("meadow")


func _leaving() -> void:
	print("[leaving]")
	await _begin()
	Game.complete_level()
	await _ticks(2)
	_check(_ends == ["left"] and Game.state == Game.State.WON, "finishing the level ends it")
	_check(int(Game.level_record("meadow").medal) >= 1 and Game.level_record("meadow").done, "the run still counts: medal %d" % Game.level_record("meadow").medal)
	Game.reset_run()
	_check(not Game.hit_taker.is_valid(), "a new run starts without the old challenge")
	Game.reset_run()
	_level.free()
	_level = LevelScript.new()
	add_child(_level)
	Game.player = _p
	Game.start_level()
	_node = _level.get_node("Challenges")
	_node.start(0)
	_check(_node.running == 0, "starts in the new level")
	_level.free()
	Game.hearts = 3
	_check(Game.damage(1) and Game.hearts == 2, "leaving in the middle: hits cost a heart again")


## Every goal in both languages on a 4:3 screen: inside the screen, clear of the buttons.
func _narrow(screen: CanvasLayer, hud: CanvasLayer) -> void:
	var before: Array = _node.list
	_node.set_physics_process(false)
	_node.set_process(false)
	screen.set_process(false)
	get_window().size = Vector2i(1024, 768)
	await _ticks(4)
	var bad: Array[String] = []
	for language: String in ["en", "tr"]:
		TranslationServer.set_locale(language)
		for entry in Game.LEVELS:
			for one: Dictionary in List.of(entry.id):
				_node.list = [one]
				screen._set_mode("run")
				await get_tree().process_frame
				await get_tree().process_frame
				var panel: Rect2 = screen.panel.get_global_rect()
				if not screen.root.get_global_rect().grow(-10.0).encloses(panel) or panel.position.y < 0.6 * screen.root.size.y:
					bad.append("%s %s %s" % [language, one.id, panel])
				for button: Control in [hud.pause_button] + hud.touch.buttons.values():
					if button.is_visible_in_tree() and button.get_global_rect().intersects(panel):
						bad.append("%s %s over %s" % [language, one.id, button.name])
	_node.list = before
	_node.set_physics_process(true)
	_node.set_process(true)
	screen.set_process(true)
	screen._set_mode("run")
	_check(bad.is_empty(), "4:3, all names and goals fit %s" % [bad])
	Game.apply_language()
	get_window().size = Vector2i(844, 390)
	await _ticks(4)


## The real game: card, panel, giving up by touch, the ghost's recording and leaving in the middle.
func _screen() -> void:
	print("[screen]")
	get_window().size = Vector2i(844, 390)
	Game.save.challenges = {}
	Game.skip_title = true
	Game.in_hub = false
	Game.reset_run()
	var main: Node = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await _ticks(10)
	_check(main.has_node("ChallengeHud") and Game.is_playing(), "the level runs")
	var screen: CanvasLayer = main.get_node("ChallengeHud")
	_node = main.get_node("Level/Challenges")
	Game.respawn_requested.emit(_node.stand_place(0))
	await _ticks(8)
	_check(screen.mode == "card" and screen.panel.visible, "near a post: the card")
	var recorded: int = Game.ghost._data.size()
	_node.start(0)
	await _ticks(30)
	_check(screen.mode == "run" and screen.pointer.target.is_finite() and screen.count_label.text == "0/%d" % _node.needed(), "a running one: name, count, time and arrow")
	_check(Game.ghost._recording and Game.ghost._data.size() > recorded, "the ghost goes on recording")
	var hud: CanvasLayer = main.get_node("Hud")
	var panel: Rect2 = screen.panel.get_global_rect()
	for one: Control in [hud.run_row, hud.pause_button] + hud.touch.buttons.values():
		_check(not one.is_visible_in_tree() or not one.get_global_rect().intersects(panel), "the panel is clear of %s" % one.name)
	await _narrow(screen, hud)
	Game.set_paused(true)
	await get_tree().process_frame
	_check(not screen.panel.visible, "not over the pause menu")
	Game.set_paused(false)
	await _ticks(2)
	_check(screen.panel.visible and _node.running == 0, "back after the pause")
	for down: bool in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 4
		touch.position = screen.quit_button.get_global_rect().get_center()
		touch.pressed = down
		get_viewport().push_input(touch, true)
		await _ticks(1)
	_check(_node.running < 0 and screen.mode == "result", "the button gives up")
	_node.start(1)
	Game.damage(1)
	await _ticks(2)
	_check(Game.hearts == Game.max_hearts and _node.running < 0, "a hit in the real game costs nothing")
	_node.start(0)
	main.free()
	Game.reset_run()
	await _ticks(2)
	_check(not Game.hit_taker.is_valid(), "left the level in the middle, nothing stays behind")
	Game.skip_title = false
