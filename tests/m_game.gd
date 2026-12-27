extends Node
## Checks the round-two Game API: levels, wallet, hats, settings, save round trip.

var failures := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print(("ok   " if ok else "FAIL ") + what)


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	var saved: Dictionary = Game.save.duplicate(true)
	# The test save is shared: progress left by an earlier test would pay coins here.
	Game.save = Game._fresh.duplicate(true)
	Game.save.language = ""
	Game.save.levels = {}
	Game.save.bank = 0
	Game.save.hats = []
	Game.save.hat = ""
	Game.save.level = "meadow"

	# Levels
	check(Game.level_id() == "meadow" and Game.level_name() == "Çayır Adaları", "current level")
	check(Game.next_level_id() == "snow", "next level")
	check(Game.level_unlocked("snow"), "snow open")
	check(Game.level_record().best_time == 0.0 and not Game.level_record().done, "empty record")
	for entry in Game.LEVELS:
		check(ResourceLoader.exists(entry.script), "level script exists: " + entry.id)

	# Wallet and hats
	Game.state = Game.State.PLAYING
	Game.add_coins(50)
	check(Game.bank() == 50 and Game.coins == 50, "coins go to the wallet")
	check(not Game.buy_hat("crown"), "crown too expensive")
	check(Game.buy_hat("cap") and Game.bank() == 10 and Game.hat_id() == "cap", "buy cap")
	check(not Game.buy_hat("cap"), "cannot buy twice")
	Game.set_hat("tophat")
	check(Game.hat_id() == "cap", "cannot wear a hat that is not owned")
	Game.set_hat("")
	check(Game.hat_id() == "", "hat off")
	Game.set_hat("cap")

	# Completing a level writes its record
	Game.time = 100.0
	Game.medal_times = [80.0, 150.0, 270.0]
	Game.friends_rescued = 4
	var got := {}
	var on_done := func(stats: Dictionary) -> void: got.merge(stats)
	Game.level_completed.connect(on_done)
	Game.complete_level()
	Game.level_completed.disconnect(on_done)
	var record := Game.level_record("meadow")
	check(record.done and is_equal_approx(record.best_time, 100.0) and record.medal == 2 and record.best_friends == 4, "record written")
	check(got.get("medal") == 2 and got.get("new_best") == true, "stats sent")
	check(got.get("stars") == 5 and got.get("new_stars") == 5 and Game.level_stars("meadow") == 2, "finish and time stars")
	Game.state = Game.State.PLAYING
	Game.time = 200.0
	Game.friends_total = 5
	Game.friends_rescued = 5
	got.clear()
	Game.level_completed.connect(on_done)
	Game.complete_level()
	Game.level_completed.disconnect(on_done)
	check(got.get("stars") == 3 and got.get("new_stars") == 2 and Game.level_stars("meadow") == 3, "friends star adds up")
	check(Game.total_stars() == 3 and Game.max_stars() == Game.LEVELS.size() * 3, "star totals")
	check(is_equal_approx(Game.level_record("meadow").best_time, 100.0), "slower run keeps the best time")

	# Settings
	Game.set_setting("sensitivity", 5.0)
	check(is_equal_approx(Game.setting("sensitivity"), 2.0), "sensitivity clamped")
	Game.set_setting("quality", 0)
	check(is_equal_approx(get_tree().root.scaling_3d_scale, 0.6), "quality sets render scale")
	Game.set_setting("music", 0.5)
	check(is_equal_approx(Sfx.music_volume, 0.5), "music volume applied")
	Game.set_setting("nonsense", 1)
	check(not Game.save.has("nonsense"), "unknown setting ignored")

	# Save round trip: whole numbers must survive JSON
	Game._save()
	Game.save.bank = -1
	Game.save.hats = []
	Game.save.levels = {}
	Game.save.quality = 2
	Game._load()
	check(Game.save.bank == 10 and typeof(Game.save.bank) == TYPE_INT, "bank survives save and load")
	check(Game.save.hats == ["cap"] and Game.save.hat == "cap", "hats survive")
	check(Game.level_record("meadow").medal == 2 and Game.save.quality == 0 and Game.level_stars("meadow") == 3, "records and settings survive")

	_check_treasures()
	_check_village()

	Game.save = saved
	Game._save()
	Game.apply_settings()
	Game.state = Game.State.TITLE
	print("RESULT game: ", "ok" if failures == 0 else "%d failures" % failures)
	get_tree().quit(1 if failures else 0)


## A save from before the village loads with no village coin found; found coins stay found.
func _check_village() -> void:
	Game.save.levels = {"meadow": {"best_time": 90.0, "done": true, "stars": 7, "treasures": 1}}
	Game.save.bank = 33
	Game.save.erase("hub_coins")
	Game._save()
	# As at a start of the game: default values, then the file.
	Game.save.merge({"levels": {}, "bank": 0, "hub_coins": 0}, true)
	Game._load()
	check(not Game.has_hub_coin(0) and Game.level_stars("meadow") == 3 and Game.bank() == 33, "old save: no village coins, records and wallet kept")
	Game.mark_hub_coin(0)
	Game.mark_hub_coin(19)
	Game.save.hub_coins = 0
	Game._load()
	check(Game.has_hub_coin(0) and Game.has_hub_coin(19) and not Game.has_hub_coin(1) and typeof(Game.save.hub_coins) == TYPE_INT, "village coins are on disk at once")


func _check_treasures() -> void:
	# A record from before treasures existed
	Game.save.levels = {"meadow": {"best_time": 90.0, "best_friends": 5, "medal": 2, "done": true, "stars": 7}}
	Game.save.level = "meadow"
	Game.save.character = "chick"
	check(Game.level_treasures("meadow") == 0 and Game.total_treasures() == 0 and Game.level_stars("meadow") == 3,
			"old record: no treasures, stars kept")
	check(Game.max_treasures() == Game.LEVELS.size() * 3, "treasures in the whole game: %d" % Game.max_treasures())

	# Collecting
	var heard: Array[Array] = []
	var unlocked: Array[String] = []
	var on_treasure := func(index: int, count: int) -> void: heard.append([index, count])
	var on_unlock := func(id: String) -> void: unlocked.append(id)
	Game.treasure_collected.connect(on_treasure)
	Game.character_unlocked.connect(on_unlock)
	var older: Dictionary = Game.save.duplicate()
	check(Game.collect_treasure(2) and Game.has_treasure("meadow", 2) and not Game.has_treasure("meadow", 0), "third treasure found")
	check(not Game.collect_treasure(2) and Game.level_treasures() == 1 and heard == [[2, 1]], "counts once, one signal %s" % [heard])
	check(not Game.collect_treasure(3) and not Game.collect_treasure(-1) and Game.level_treasures() == 1, "unknown numbers refused")
	check(int(older.levels.meadow.get("treasures", 0)) == 0, "a copy of the save taken earlier is not changed")

	# Saved at once: load without another _save
	Game.save.levels = {}
	Game._load()
	check(Game.has_treasure("meadow", 2) and Game.level_treasures("meadow") == 1 and Game.level_stars("meadow") == 3,
			"treasure is on disk at once, stars too")
	Game.state = Game.State.PLAYING
	Game.time = 300.0
	Game.complete_level()
	check(Game.has_treasure("meadow", 2), "finishing the level keeps the treasure")

	# Animals
	check(["chick", "cat", "rabbit"].all(Game.character_free), "three animals are free")
	check(Game.character_missing("frog") == 1 and Game.character_missing("fox") == 3 and Game.character_missing("penguin") == 5, "missing with 1 treasure")
	Game.set_character("cat")
	Game.set_character("frog")
	check(Game.character_id() == "cat" and Game.shown_character_id() == "frog" and Game.save.character == "cat", "locked frog is only shown")
	Game.start_level()
	check(Game.shown_character_id() == "cat", "a run starts with the last free animal")
	Game.set_character("rabbit")
	Game.cycle_character(1)
	Game.cycle_character(1)
	check(Game.shown_character_id() == "fox" and Game.character_id() == "rabbit", "browsing goes over locked animals")
	Game.cancel_preview()
	var wanted := {2: ["frog"], 4: ["frog", "fox"], 6: ["frog", "fox", "penguin"]}
	var steps: Array[Array] = [["meadow", 0], ["meadow", 1], ["snow", 0], ["snow", 1], ["forest", 2]]
	for step in steps:
		Game.save.level = step[0]
		Game.collect_treasure(step[1])
		var total := Game.total_treasures()
		var open: Array = Game.CHARACTER_TREASURES.keys().filter(Game.character_free)
		var expect: Array = wanted[total - total % 2]
		check(open == expect and unlocked == expect, "%d treasures: %s" % [total, open])
	Game.set_character("penguin")
	check(Game.character_id() == "penguin", "penguin can be chosen with 6")
	Game.treasure_collected.disconnect(on_treasure)
	Game.character_unlocked.disconnect(on_unlock)

	# A save that has a locked animal selected
	Game._load()
	Game._drop_locked_character()
	check(Game.character_id() == "penguin", "unlocked animal survives a load")
	Game.save.levels = {}
	Game._save()
	Game._load()
	Game._drop_locked_character()
	check(Game.character_id() == "chick", "locked animal in the save falls back to chick")
