extends Node
## The optional goals (scripts/goals.gd): what is offered for which save, progress, payout,
## replacement, the save file, old and damaged saves, and the coins of every level.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/z_goals.tscn

const Goals := preload("res://scripts/goals.gd")
const Store := preload("res://scripts/photo_store.gd")

var _fails := 0
var _paid: Array = []
var _toasts: Array[String] = []


func _ready() -> void:
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	Game.goals.completed.connect(func(goal: Dictionary, coins: int) -> void: _paid.append([goal.key, coins]))
	Game.toast.connect(func(text: String) -> void: _toasts.append(text))
	_pool()
	_offers()
	_never_stuck()
	await _levels()
	await _finish_goals()
	await _counted_goals()
	await _village()
	_event_goals()
	_no_endless_photo()
	await _real_events()
	_save_file()
	_broken_saves()
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT goals: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _fresh(levels := {}) -> void:
	Game.save.merge({"character": "chick", "hat": "", "face": "", "neck": "", "back": "", "level": "meadow", "bank": 0, "hub_coins": 0, "goals": {}, "level_coins": {}, "hub_party": true, "levels": levels}, true)
	_paid.clear()
	_toasts.clear()


func _record(stars: int, medal: int, treasures: int) -> Dictionary:
	return {"best_time": 100.0, "best_friends": 5 if stars & 2 else 3, "medal": medal, "done": true, "stars": stars, "treasures": treasures}


func _all_levels(stars: int, medal: int, treasures: int) -> Dictionary:
	var out := {}
	for entry in Game.LEVELS:
		out[entry.id] = _record(stars, medal, treasures)
	return out


func _kinds() -> Array:
	return Game.goals.active().map(func(goal: Dictionary) -> String: return goal.kind)


## Puts exactly this goal on the board, with two that cannot be reached in this test.
func _hang(kind: String, level: String, animal := "") -> void:
	Game.save.goals = {"active": [{"kind": kind, "level": level, "animal": animal}], "done": 0, "seen": [], "next": 0}


func _pool() -> void:
	print("[pool]")
	var kinds := {}
	for entry in Goals.POOL:
		kinds[entry.kind] = true
		_check(entry.coins >= 30 and entry.coins <= 80, "%s pays %d" % [entry.kind, entry.coins])
		_check(Game.goals.has_method(entry.open) and Game.goals.has_method(entry.done), "%s has its rules" % entry.kind)
	_check(kinds.size() == Goals.POOL.size() and kinds.size() >= Goals.ACTIVE + 3, "%d kinds" % kinds.size())
	_check(Goals.VILLAGE_COINS == preload("res://scripts/levels/level_hub.gd").coin_places().size(), "number of village coins")


func _offers() -> void:
	print("[offers]")
	_fresh()
	_check(Game.goals.active().is_empty(), "no goals before the first visit")
	Game.goals.fill()
	_check(_kinds() == ["finish", "treasure", "stomps"], "new game: %s" % [_kinds()])
	var first := JSON.stringify(Game.save.goals)
	Game.goals.fill()
	_check(JSON.stringify(Game.save.goals) == first, "the board stays the same on the next visit")
	# Done in the meantime: the goal leaves without a payout.
	Game.save.levels = {"meadow": _record(1, 1, 7)}
	Game.goals.fill()
	_check(Game.goals.active().size() == 3 and not Game.goals.active().any(func(goal: Dictionary) -> bool: return goal.key == "finish:meadow:"), "a goal that is done already goes away: %s" % [_kinds()])
	_check(Game.bank() == 0 and Game.goals.done_count() == 0, "and pays nothing")
	# Every offer has to fit the save.
	for state: Dictionary in [{}, {"meadow": _record(1, 1, 0)}, _all_levels(1, 1, 3), _all_levels(7, 2, 7), _all_levels(7, 3, 7)]:
		_fresh(state)
		for start in Goals.POOL.size():
			Game.save.goals = {"next": start}
			Game.goals.fill()
			var list: Array = Game.goals.active()
			var seen := {}
			for goal: Dictionary in list:
				seen[goal.kind] = true
				if not Game.goals.call(Goals.pool_entry(goal.kind).open, goal.level):
					_check(false, "%s does not fit" % goal.key)
				if goal.animal != "" and (not Game.character_free(goal.animal) or goal.animal == "chick"):
					_check(false, "%s asks for an animal that is locked or played already" % goal.key)
			if list.size() != 3 or seen.size() != 3:
				_check(false, "three different goals from %d: %s" % [start, _kinds()])
	_check(true, "all offers fit, always three different kinds")


## Finishing goal after goal, also with everything done, never leaves the board empty.
func _never_stuck() -> void:
	print("[long run]")
	_fresh(_all_levels(7, 3, 7))
	Game.save.level_coins = {}
	for entry in Game.LEVELS:
		Game.save.level_coins[entry.id] = [50, 50]
	Game.save.hub_coins = (1 << Goals.VILLAGE_COINS) - 1
	Game.goals.fill()
	var keys := {}
	var twice := 0
	for i in 120:
		var goal: Dictionary = Game.goals.active()[0]
		if keys.has(goal.key) and i < 15:
			twice += 1
		keys[goal.key] = true
		Game.goals._complete(goal)
		if Game.goals.active().size() != 3:
			_check(false, "only %d goals after %d" % [Game.goals.active().size(), i + 1])
			break
	_check(Game.goals.done_count() == 120 and Game.goals.active().size() == 3, "120 goals finished, still three on the board")
	_check(twice == 0, "none twice among the first 15, %d different ones" % keys.size())
	_check(Game.save.goals.seen.size() < 80, "the list of finished ones does not grow without end: %d" % Game.save.goals.seen.size())


## Loads the level for real; returns the main scene, running.
func _play(level: String) -> Node:
	Game.in_hub = false
	Game.skip_title = true
	Game.save.level = level
	Game.reset_run()
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	await _ticks(20)
	Game.player.set_physics_process(false)
	return main


func _leave(main: Node) -> void:
	main.free()
	Game.reset_run()
	await _ticks(2)


func _levels() -> void:
	print("[levels]")
	_fresh()
	for entry in Game.LEVELS:
		var main := await _play(entry.id)
		var there: int = Game.goals.coins_there
		var soft: int = Game.goals._beetles.filter(func(beetle: Node) -> bool: return not beetle.spiky).size()
		_check(Game.is_playing() and there >= 40, "%s has %d coins" % [entry.id, there])
		_check(soft >= Goals.pool_entry("stomps").need, "%s has %d beetles to jump on" % [entry.id, soft])
		_check(Game.level_coins(entry.id) == Vector2i(Game.coins, there) and Game.level_coins_text(entry.id) == "Para %d/%d" % [Game.coins, there], Game.level_coins_text(entry.id))
		Game.add_coins(7)
		_check(Game.level_coins(entry.id).x == Game.coins, "7 more counted: %s" % Game.level_coins_text(entry.id))
		await _leave(main)
		main = await _play(entry.id)
		_check(Game.level_coins(entry.id).x >= 7, "the best run stays: %s" % Game.level_coins_text(entry.id))
		Game.add_coins(500)
		_check(Game.level_coins(entry.id).x == there, "never more than there are")
		await _leave(main)


func _finish_goals() -> void:
	print("[goals of the finish]")
	var done := {"meadow": _record(1, 1, 0)}
	# Unhurt: a hit spoils this run only.
	_fresh(done)
	_hang("unhurt", "meadow")
	var main := await _play("meadow")
	Game.damage(1)
	Game.complete_level()
	_check(_paid.is_empty(), "hurt: no payout")
	await _leave(main)
	main = await _play("meadow")
	Game.complete_level()
	_check(_paid == [["unhurt:meadow:", 70]] and Game.bank() == 70 and Game.coins == 0, "unhurt in the next run: +70 into the wallet, not onto the run")
	_check(Game.goals.done_count() == 1 and Game.goals.active().size() == 3 and not _kinds().has("unhurt"), "stamp and new goals: %s" % [_kinds()])
	_check(_toasts.filter(func(text: String) -> bool: return text.contains("Hedef")).is_empty(), "nothing is said behind the result screen")
	await _leave(main)
	main = await _play("meadow")
	_check(_toasts.has("Hedef tamam: +70 altın ★"), "told when the next scene starts: %s" % [_toasts])
	await _leave(main)
	# Another level does not count.
	_fresh(done)
	_hang("finish", "snow")
	main = await _play("meadow")
	Game.complete_level()
	_check(_paid.is_empty(), "another level does not count")
	await _leave(main)
	main = await _play("snow")
	Game.complete_level()
	_check(_paid.size() == 1 and _paid[0][1] == 30, "finish: %s" % [_paid])
	await _leave(main)
	_fresh(done)
	_hang("friends", "meadow")
	main = await _play("meadow")
	Game.friends_rescued = Game.friends_total
	Game.complete_level()
	_check(_paid == [["friends:meadow:", 60]], "all friends: %s" % [_paid])
	await _leave(main)
	for medal: Array in [["silver", 1, 60], ["gold", 0, 80]]:
		_fresh(done)
		_hang(medal[0], "meadow")
		main = await _play("meadow")
		Game.time = Game.medal_times[medal[1]] + 5.0
		Game.complete_level()
		_check(_paid.is_empty(), "%s: too slow" % medal[0])
		await _leave(main)
		main = await _play("meadow")
		Game.time = Game.medal_times[medal[1]] - 5.0
		Game.complete_level()
		_check(_paid.size() == 1 and _paid[0][1] == medal[2], "%s: %s" % [medal[0], _paid])
		await _leave(main)
	_fresh(done)
	_hang("animal", "meadow", "rabbit")
	main = await _play("meadow")
	Game.complete_level()
	_check(_paid.is_empty(), "the wrong animal")
	await _leave(main)
	Game.save.character = "rabbit"
	main = await _play("meadow")
	Game.complete_level()
	_check(_paid == [["animal:meadow:rabbit", 40]], "the right animal: %s" % [_paid])
	await _leave(main)


func _counted_goals() -> void:
	print("[goals on the way]")
	_fresh()
	_hang("treasure", "meadow")
	var main := await _play("meadow")
	Game.collect_treasure(1)
	_check(_paid == [["treasure:meadow:", 40]] and _toasts.has("Hedef tamam: +40 altın ★"), "treasure: %s" % [_paid])
	await _leave(main)
	_fresh({"meadow": _record(1, 1, 0)})
	_hang("coins", "meadow")
	main = await _play("meadow")
	var there: int = Game.goals.coins_there
	Game.add_coins(there - 1)
	_check(_paid.is_empty() and Goals.progress_text(Game.goals.active()[0]) == "%d/%d" % [there - 1, there], "one coin missing")
	Game.add_coins(1)
	_check(_paid == [["coins:meadow:", 80]] and Game.bank() == there + 80, "all coins: %s" % [_paid])
	await _leave(main)
	_fresh()
	_hang("stomps", "meadow")
	main = await _play("meadow")
	var soft: Array = Game.goals._beetles.filter(func(beetle: Node) -> bool: return not beetle.spiky)
	for i in 5:
		var beetle: Node3D = soft[i % soft.size()]
		Game.player.global_position = beetle.global_position + Vector3.UP * 0.9
		# The second one is hit, not jumped on.
		Game.player.velocity = Vector3.UP * (0.0 if i == 1 else 11.0)
		beetle.defeated = true
		await _ticks(2)
		if i == 1:
			_check(Game.goals.stomps == 1, "a beaten beetle is no jump")
		if i == 2:
			_check(Goals.progress_text(Game.goals.active()[0]) == "2/4", "progress %s" % Goals.progress_text(Game.goals.active()[0]))
	_check(_paid == [["stomps:meadow:", 40]], "four beetles: %s" % [_paid])
	await _leave(main)


func _village() -> void:
	print("[village]")
	_fresh({"meadow": _record(7, 3, 7)})
	Game.save.hub_coins = (1 << 17) - 1
	_hang("village", "")
	Game.save.goals.active[0].start = 17
	Game.in_hub = true
	Game.skip_title = false
	Game.reset_run()
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	await _ticks(20)
	var board: Node3D = main.get_node("Level").goal_board
	_check(board.texts.text.contains("3 gizli altın bul  0/3") and board.stamps == 0, "asks only for what is left")
	for i in 3:
		Game.add_coins(1)
		Game.mark_hub_coin(17 + i)
		await _ticks(2)
		if i == 0:
			_check(board.texts.text.contains("1/3"), "the board counts at once")
	_check(_paid == [["village::", 30]] and Game.bank() == 33, "village coins: %s, wallet %d" % [_paid, Game.bank()])
	_check(board.stamps == 1 and not board.texts.text.contains("gizli altın") and Game.goals.active().size() == 3, "a stamp and new papers while standing there")
	_check(Game.level_coins("meadow") == Vector2i.ZERO, "village coins are no level coins")
	main.free()
	Game.in_hub = false


func _event_goals() -> void:
	print("[photo and dance goals]")
	_fresh({"meadow": _record(1, 1, 0)})
	Game.save.goals = {"active": [], "done": 0, "seen": [], "next": Goals.POOL.size() - 2}
	Game.goals.fill()
	_check(_kinds().has("photo") and _kinds().has("dance"), "photo and dance goals offered: %s" % [_kinds()])
	for goal: Dictionary in Game.goals.active():
		if goal.kind in ["photo", "dance"]:
			_check(Goals.reward(goal) == 30 and Goals.place_name(goal) == "Pawhop Köyü", "%s reward/place" % goal.kind)
	_fresh({"meadow": _record(1, 1, 0)})
	_hang("photo", "")
	Game.in_hub = true
	Game.photo_taken.emit()
	_check(_paid == [["photo::", 30]] and Game.bank() == 30, "photo goal pays 30")
	Game.photo_taken.emit()
	_check(_paid.size() == 1 and Game.bank() == 30, "photo goal pays once")
	_fresh({"meadow": _record(1, 1, 0)})
	_hang("dance", "")
	Game.villagers_danced.emit()
	_check(_paid == [["dance::", 30]] and Game.bank() == 30, "dance goal pays 30")
	Game.villagers_danced.emit()
	_check(_paid.size() == 1 and Game.bank() == 30, "dance goal pays once")
	Game.in_hub = false


## Nothing else is new: the finished photo goal must not come straight back and pay again.
func _no_endless_photo() -> void:
	print("[no endless photo]")
	var seen: Array = []
	for entry: Dictionary in Goals.POOL:
		if entry.kind in ["photo", "dance"]:
			continue
		for level: Dictionary in Game.LEVELS:
			seen.append("%s:%s:" % [entry.kind, level.id])
			for character: Dictionary in Game.CHARACTERS:
				seen.append("%s:%s:%s" % [entry.kind, level.id, character.id])
	_fresh(_all_levels(1, 1, 0))
	Game.save.goals = {"active": [], "done": 0, "seen": [], "next": Goals.POOL.size() - 2}
	Game.goals.fill()
	Game.save.goals.seen = seen
	Game.in_hub = true
	for i in 5:
		Game.photo_taken.emit()
	_check(_paid == [["photo::", 30]] and not _kinds().has("photo") and Game.goals.active().size() == 3,
			"five photos in a row pay once, the board shows %s" % [_kinds()])
	Game.in_hub = false


## In the village, by the real photo mode and a real dance, not by emitting the signals:
## the board goals and the daily wish.
func _real_events() -> void:
	print("[real photo and dance]")
	var today: String = Game.goals.wish_date_source.call()
	# An empty board: a kind that hangs there is passed over by the wish.
	_fresh({"meadow": _record(1, 1, 0)})
	var offered := {}
	for seed: int in Goals.POOL.size():
		offered[Game.goals._pick_wish(seed).get("kind", "")] = true
	_check(offered.has("photo") and offered.has("dance"), "the daily wish can be a photo or a dance")
	_fresh({"meadow": _record(1, 1, 0)})
	_hang("photo", "")
	Game.save.goals.active.append({"key": "dance::", "kind": "dance", "level": "", "animal": "", "progress": 0, "start": 0})
	Game.save.daily_wish = {"date": today, "paid": false, "goal": {"key": "photo::", "kind": "photo", "level": "", "animal": "", "progress": 0, "start": 0}}
	Game.in_hub = true
	Game.skip_title = true
	Game.reset_run()
	var main: Node = load("res://main.tscn").instantiate()
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(main)
	await _ticks(150)
	var hud: CanvasLayer = main.get_node("Hud")
	var taken := Store.list()
	var bank := Game.bank()
	Game.set_paused(true)
	await _ticks(3)
	hud.open_photo()
	await _ticks(3)
	hud.photo_view.take()
	await _ticks(8)
	_check(_paid == [["photo::", 30]], "a photo taken in photo mode completes the goal: %s" % [_paid])
	_check(Game.save.daily_wish.paid and Game.bank() == bank + 30 + Goals.WISH_REWARD, "and the photo wish pays: %d" % (Game.bank() - bank))
	for number: int in Store.list():
		if number not in taken:
			Store.forget(number)
	hud.close_overlay()
	hud.close_overlay()
	Game.set_paused(false)
	await _ticks(10)
	Game.save.daily_wish = {"date": today, "paid": false, "goal": {"key": "dance::", "kind": "dance", "level": "", "animal": "", "progress": 0, "start": 0}}
	bank = Game.bank()
	var folk: Node3D = main.get_node("Level").villagers
	Game.player.set_physics_process(false)
	Game.player.global_position = folk._folk[1].pos + Vector3(0, 0.1, 1.6)
	await _ticks(60)
	Game.set_dance("wave")
	await _ticks(120)
	_check(_paid == [["photo::", 30], ["dance::", 30]], "a dance with the villagers completes the goal: %s" % [_paid])
	_check(Game.save.daily_wish.paid and Game.bank() == bank + 30 + Goals.WISH_REWARD, "and the dance wish pays: %d" % (Game.bank() - bank))
	Game.set_dance("")
	Game.save.daily_wish = {}
	main.queue_free()
	await _ticks(3)
	get_tree().paused = false
	Game.in_hub = false
	Game.reset_run()


func _save_file() -> void:
	print("[save file]")
	_fresh({"meadow": _record(1, 1, 1)})
	Game.goals.fill()
	Game.goals._complete(Game.goals.active()[0])
	Game.goals._note_progress("stomps", 2)
	Game.save.level_coins = {"meadow": [57, 94]}
	Game.save.hub_party = true
	var list := JSON.stringify(Game.goals.active())
	Game._save()
	Game.save.merge({"goals": {}, "level_coins": {}, "hub_party": false}, true)
	Game._load()
	_check(JSON.stringify(Game.goals.active()) == list and Game.goals.done_count() == 1, "goals come back: %s" % [_kinds()])
	_check(Game.level_coins("meadow") == Vector2i(57, 94) and Game.level_coins_text("meadow") == "Para 57/94" and Game.save.hub_party, "coins and feast come back")
	_check(Game.level_coins_text("snow") == "", "no text for a level that was not played")


func _broken_saves() -> void:
	print("[old and damaged saves]")
	_fresh()
	var old := Game.save.duplicate(true)
	for key: String in ["goals", "level_coins", "hub_party"]:
		old.erase(key)
	var file_path := _save_path()
	_check(file_path != "", "save file %s" % file_path)
	if file_path != "":
		var file := FileAccess.open(file_path, FileAccess.WRITE)
		file.store_string(JSON.stringify(old))
		file.close()
		Game.save.merge({"goals": {}, "level_coins": {}, "hub_party": false}, true)
		Game._load()
		Game.goals.fill()
		_check(Game.goals.active().size() == 3 and Game.goals.done_count() == 0 and Game.level_coins("meadow") == Vector2i.ZERO, "a save without the fields starts with three goals")
		for old_next: int in [11, 25]:
			var past := old.duplicate(true)
			past.goals = {"active": [], "done": 2, "seen": [], "next": old_next}
			FileAccess.open(file_path, FileAccess.WRITE).store_string(JSON.stringify(past))
			Game.save.goals = {}
			Game._load()
			Game.goals.fill()
			_check(Game.goals.active().size() == 3 and Game.save.goals.next >= 0 and Game.save.goals.next < Goals.POOL.size(),
					"old save with next=%d past old pool end loads: %s" % [old_next, _kinds()])
	for bad: Variant in [{"active": "x", "done": "y", "seen": 5, "next": -3}, {"active": [1, {}, {"kind": "nope"}, {"kind": "finish", "level": "moon"}, {"kind": "animal", "level": "meadow", "animal": "cow"}, {"kind": "stomps", "level": "meadow", "progress": "a"}]},
			{"next": 999.0, "done": 3.0, "active": [{"kind": "finish", "level": "meadow"}, {"kind": "treasure", "level": "snow"}, {"kind": "coins", "level": "sky"}, {"kind": "gold", "level": "sky"}]}]:
		Game.save.goals = bad
		Game.goals.fill()
		_check(Game.goals.active().size() == 3, "repaired: %s" % [_kinds()])
	Game.save.level_coins = {"meadow": "x", "snow": [1]}
	_check(Game.level_coins("meadow") == Vector2i.ZERO and Game.level_coins("snow") == Vector2i.ZERO, "damaged coin counts are ignored")


func _save_path() -> String:
	for name: String in ["_save_path", "save_path", "SAVE_PATH"]:
		var value: Variant = Game.get(name)
		if value is String:
			return value
	return "user://pofuduk_save_test.json" if FileAccess.file_exists("user://pofuduk_save_test.json") else ""


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("ok   " if ok else "FAIL ", text)
