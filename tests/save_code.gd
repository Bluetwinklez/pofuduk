extends Node
## Local codes: bounded decoding, strict progress, old saves, settings, backup, two questions and
## the manual field. Uses a separate test path throughout, including the real menus and reloads.

const Code := preload("res://scripts/save_code.gd")
const Brave := preload("res://scripts/brave.gd")
const Rows := preload("res://scripts/ui/setting_rows.gd")
const Album := preload("res://scripts/album.gd")

var _fails := 0
var _sample := {}


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	_run.call_deferred()


func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	var path := Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_code_test.json"
	Game.set_process(false)
	Game.save = Game._fresh.duplicate(true)
	Game.in_hub = false
	Game.brave = false
	_sample = Code.progress(Game.save)
	_sample.bank = 1234
	_sample.hats = ["cap"]
	_sample.hat = "cap"
	_sample.accs = [Game.ACCS[1].id]
	_sample.neck = Game.ACCS[1].id
	_sample.levels = {"meadow": {"done": true, "best_time": 98.5, "best_friends": 5, "medal": 2, "stars": 7, "treasures": 7}}
	_sample.brave = {"meadow": {"done": true, "best_time": 110.25}}
	_sample.challenges = {"meadow": {Code.Challenges.of("meadow")[0].id: 10.5}}
	_sample.level_coins = {"meadow": [34, 100]}
	_sample.goals = {"active": [{"key": "finish:snow:", "kind": "finish", "level": "snow", "animal": "", "progress": 0, "start": 0}],
		"done": 2, "seen": ["animal:meadow:cat"], "next": 2}
	_round_trip()
	_bad_codes()
	_types()
	_old_saves()
	_backup()
	_game_saves()
	_album()
	await _screens()
	get_tree().paused = false
	if get_tree().current_scene != self:
		get_tree().current_scene.free()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.save = saved
	Game.in_hub = false
	Game.brave = false
	Game.skip_title = false
	Game.reset_run()
	print("RESULT save_code: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _round_trip() -> void:
	var from := Game._fresh.duplicate(true)
	from.merge(_sample, true)
	from.language = "en"
	from.music = 0.2
	from.muted = true
	from.compass = true
	from.progress_backup = {"bank": 99}
	var before := from.duplicate(true)
	var code := Code.encode(from)
	var decoded := Code.decode(code)
	_check(not code.is_empty() and code.begins_with(Code.VERSION + ".") and code.length() < JSON.stringify(_sample).length(), "versioned compact code")
	_check(not decoded.is_empty() and decoded == _sample, "round trip keeps all progress, including brave and challenges")
	_check(Code.encode(decoded) == code and from == before, "stable round trip, exporting mutates nothing")
	_check(not decoded.has("language") and not decoded.has("muted") and not decoded.has("compass")
			and not decoded.has("progress_backup"), "settings and backup never travel")
	_check(Code.summary(decoded) == Vector3i(1, 3, 1234), "preview counts finished levels, stars and coins")
	_check(Code.decode(" \n" + code + "\n ") == decoded, "outside whitespace is fine")
	_check(not code.get_slice(".", 2).contains("+") and not code.get_slice(".", 2).contains("/")
			and not code.get_slice(".", 2).contains("="), "payload is base64url without padding")


func _reject(code: String, what: String) -> void:
	var before := Game.save.duplicate(true)
	var decoded := Code.decode(code)
	_check(decoded.is_empty() and not Code.replace(decoded) and Game.save == before, what + ": no change")


func _wrap(raw: PackedByteArray, size: int) -> String:
	var payload := Code._url(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	var body := "%s.%d.%s" % [Code.VERSION, size, payload]
	return body + "." + body.sha256_text().left(16)


func _bad_codes() -> void:
	var code := Code.encode(_sample)
	for bad: String in ["", "hello", "OTHER.1.abc.123", code.replace("PF1.", "PF2."), code.left(code.length() - 1),
			code + "x", code.substr(1), "x".repeat(Code.MAX_CODE + 1)]:
		_reject(bad, "damaged, oversized or foreign code")
	var parts := code.split(".")
	parts[2] = ("A" if parts[2][0] != "A" else "B") + parts[2].substr(1)
	_reject(".".join(parts), "changed payload fails checksum")
	_reject(_wrap("{}".to_utf8_buffer(), Code.MAX_RAW + 1), "declared size too big")
	_reject(_wrap("{}".to_utf8_buffer(), 3), "actual and declared sizes disagree")
	_reject(_wrap("[]".to_utf8_buffer(), 2), "foreign root type")
	_reject(_wrap("{ ".to_utf8_buffer(), 2), "broken JSON")
	# A valid compressed stream whose expansion is over the cap, even with a small claimed size.
	var raw := ("{\"bank\":1,\"foreign\":\"" + "x".repeat(Code.MAX_RAW) + "\"}").to_utf8_buffer()
	var errors := Engine.print_error_messages
	Engine.print_error_messages = false  # expected decompressor refusal, not a script failure
	_reject(_wrap(raw, 20), "expansion over the hard limit")
	Engine.print_error_messages = errors


func _types() -> void:
	for pair: Array in [["foreign", 1], ["music", 0.5], ["progress_backup", {}], ["bank", -1], ["bank", 1.5],
			["bank", Code.MAX_BANK + 1], ["bank", true], ["bank", "5"], ["best_time", -1], ["best_friends", 101],
			["character", "dragon"], ["character", "penguin"], ["level", "moon"], ["hat", "wizard"],
			["hats", ["cap", "cap"]], ["accs", [2]], ["hub_party", 1], ["hub_coins", 1048576], ["levels", []],
			["levels", {"moon": {}}], ["levels", {"meadow": {"done": "yes"}}],
			["levels", {"meadow": {"stars": 8}}], ["levels", {"meadow": {"treasures": -1}}],
			["levels", {"meadow": {"medal": 4}}], ["levels", {"meadow": {"foreign": 2}}],
			["brave", {"meadow": {"done": true, "best_time": -2}}], ["brave", {"snow": {"done": true, "best_time": 20}}],
			["brave", {"meadow": {"done": true, "best_time": 20, "reward": true}}],
			["level_coins", {"meadow": [6, 5]}], ["level_coins", {"meadow": [3]}],
			["challenges", {"meadow": {"foreign": 5}}], ["challenges", {"meadow": {Code.Challenges.of("meadow")[0].id: 0}}],
			["goals", {"foreign": 1}], ["goals", {"active": [], "done": 0, "seen": ["animal:moon:cat"], "next": 0}],
			["goals", {"active": [], "done": 0, "seen": ["animal:meadow:dragon"], "next": 0}]]:
		var data := _sample.duplicate(true)
		data[pair[0]] = pair[1]
		_reject(Code.pack(data), "strict key/type/range/list: " + str(pair[0]))
	var unknown := _sample.duplicate(true)
	unknown.hats = ["cap", "moon"]
	_check(Code.decode(Code.pack(unknown)).get("hats") == ["cap"], "an unknown bought id is dropped")
	for number: float in [NAN, INF, -INF]:
		var data := _sample.duplicate(true)
		data.bank = number
		_check(Code.validate(data).is_empty(), "nonfinite numbers refused before encoding")
	var goals := _sample.duplicate(true)
	goals.goals.active[0].key = "finish:meadow:"
	_reject(Code.pack(goals), "goal fields must match the known key")
	goals = _sample.duplicate(true)
	goals.goals.active[0].progress = -1
	_reject(Code.pack(goals), "goal progress is bounded")


func _old_saves() -> void:
	var old := Game._fresh.duplicate(true)
	old.erase("brave")
	old.erase("progress_backup")
	old.bank = 41
	old.levels = {"meadow": {"done": true, "best_time": 61.5}}
	FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(old))
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	var decoded := Code.decode(Code.encode(Game.save))
	_check(decoded.bank == 41 and decoded.brave.is_empty() and Game.save.progress_backup.is_empty(), "old save without new fields loads and exports")
	var first := Code.decode(Code.encode({"best_time": 61.5, "best_friends": 2, "bank": 41}))
	_check(first.levels.meadow.done and first.levels.meadow.best_time == 61.5, "old single-level progress migrates")


func _backup() -> void:
	Game.save = Game._fresh.duplicate(true)
	Game.save.bank = 11
	Game.save.language = "en"
	Game.save.music = 0.2
	Game.save.muted = true
	Game.save.compass = true
	_check(Code.replace(_sample), "valid import")
	_check(Game.save.bank == 1234 and Game.save.progress_backup.bank == 11 and Code.can_restore(), "old progress kept in one backup")
	_check(Game.save.language == "en" and Game.save.music == 0.2 and Game.save.muted and Game.save.compass, "device choices stay")
	Game.save.bank += 1
	Game._save()
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	_check(Game.save.bank == 1235 and Game.save.progress_backup.bank == 11, "backup survives ordinary saving and loading")
	_check(Code.restore() and Game.save.bank == 11 and not Code.can_restore(), "undo restores and consumes the backup")
	var before := Game.save.duplicate(true)
	_check(not Code.restore() and Game.save == before, "second undo changes nothing")
	Code.replace(_sample)
	Game.save.bank = 77
	Code.replace(_sample)
	_check(Game.save.progress_backup.bank == 77 and not Game.save.progress_backup.has("progress_backup"), "next import replaces the one backup, never nests it")
	before = Game.save.duplicate(true)
	Game.save.progress_backup = {"bank": -2}
	var damaged := Game.save.duplicate(true)
	_check(not Code.restore() and Game.save == damaged, "damaged backup changes nothing")
	Game.save = before
	# A write failure is also atomic in memory.
	var path := Game.SAVE_PATH
	Game.SAVE_PATH = path.path_join("missing/save.json")
	before = Game.save.duplicate(true)
	_check(not Code.replace(_sample) and Game.save == before, "failed write leaves progress and backup intact")
	Game.SAVE_PATH = path


## A code can be made for every save the game itself writes, and it brings all of it back.
func _exports(what: String) -> void:
	Game._save()
	var code := Code.encode(Game.save)
	var back := Code.decode(code)
	_check(not code.is_empty() and code.length() < Code.MAX_CODE and back == Code.validate(Code.progress(Game.save)),
			"a code for a %s save (%d letters)" % [what, code.length()])
	# The same after the save has been read from disk, where whole numbers are floats.
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	_check(Code.decode(Code.encode(Game.save)) == back and not back.is_empty(), what + " save: the same after loading")


func _finish(level: String, seconds: float, friends: int, brave := false) -> void:
	Game.save.level = level
	Game.brave = brave
	Game.reset_run()
	Game.start_level()
	Game.friends_total = 5
	Game.friends_rescued = friends
	Game.time = seconds
	Game.complete_level()
	Game.brave = false
	Game.reset_run()


func _game_saves() -> void:
	Game.save = Game._fresh.duplicate(true)
	_exports("fresh")
	# Half way: some levels, treasures, bought things, goals on the board, a village coin.
	Game.goals.fill()
	for id: String in ["meadow", "snow", "forest"]:
		Game.save.level = id
		Game.collect_treasure(0)
		Game.collect_treasure(1)
		Game.note_level_coins(0, 80)
		_finish(id, 201.37, 3)
	Game.reward_coins(500)
	Game.buy_hat("cap")
	Game.buy_acc("bowtie")
	Game.mark_hub_coin(0)
	Game.mark_hub_coin(19)
	Game.set_character("frog")
	Game.goals.fill()
	Game.album.check(true)
	_exports("half finished")
	# Everything: all times, treasures, challenges, goals, village coins, brave records, stickers,
	# every bought thing, and the earned hat and medal worn.
	Game.reward_coins(100000)
	for level in Game.LEVELS:
		Game.save.level = level.id
		for i in Game.TREASURES_PER_LEVEL:
			Game.collect_treasure(i)
		Game.note_level_coins(0, 90)
		Game.save.level_coins[level.id] = [90, 90]
		_finish(level.id, 20.0, 5)
		_finish(level.id, 31.119, 5, true)
		for one: Dictionary in Code.Challenges.of(level.id):
			Code.Challenges.note(level.id, one.id, 1.004)
	for i in Code.Goals.VILLAGE_COINS:
		Game.mark_hub_coin(i)
	Game.save.hub_party = true
	for entry in Game.HATS:
		Game.buy_hat(entry.id)
	for entry in Game.ACCS:
		Game.buy_acc(entry.id)
	for i in 40:
		Game.goals.fill()
		var open: Array = Game.goals.active()
		if not open.is_empty():
			Game.goals._complete(open[0])
	Game.goals._late.clear()
	Game.album.win("photo")
	Game.album.win("dance")
	Game.album.check(true)
	Game.album._late.clear()
	Game.set_character("penguin")
	Game.set_hat("nest")
	Game.set_acc("medal")
	_check(Game.album.won().size() == Album.all().size() and Game.save.hat == "nest" and Game.save.neck == "medal"
			and not Game.save.hats.has("nest") and Game.save.character == "penguin" and Game.save.brave.size() == Game.LEVELS.size(),
			"everything is reached and the earned things are worn")
	_exports("finished")


func _album() -> void:
	var data := Code.validate(Code.progress(_sample))
	var page: Array = Album.PAGES[2].stickers.map(func(one: Dictionary) -> String: return one.id)
	data.hat = "nest"
	_reject(Code.pack(data), "earned hat without the album")
	data.album = {"won": page.slice(0, 4)}
	_reject(Code.pack(data), "earned hat with a page that is not full")
	data.album = {"won": page}
	_check(not Code.decode(Code.pack(data)).is_empty(), "earned hat with its full page")
	data.neck = "medal"
	_reject(Code.pack(data), "earned medal without its page")
	data.neck = ""
	data.hats = ["nest"]
	_reject(Code.pack(data), "an earned hat is never in the bought ones")
	data.hats = []
	for bad: Variant in [[], {"won": 5}, {"won": ["meadow", "meadow"]}, {"won": ["gone"]}, {"won": [3]}, {"lost": []}]:
		data.hat = ""
		data.album = bad
		_reject(Code.pack(data), "album %s" % [bad])
	var older := Code.progress(_sample)
	older.erase("album")
	var decoded := Code.decode(Code.pack(older))
	_check(not decoded.is_empty() and decoded.album.is_empty(), "a code without an album is good")
	# Imported progress shows its stickers at once, without a word.
	var told: Array[String] = []
	var hear := func(text: String) -> void: told.append(text)
	Game.toast.connect(hear)
	Game.save = Game._fresh.duplicate(true)
	Game.album._late.assign(["old"])
	Game.goals._late.assign(["old"])
	_check(Code.replace(decoded) and Game.album.has("meadow") and Game.album.has("treasure")
			and Game.album._late.is_empty() and Game.goals._late.is_empty() and told.is_empty(),
			"after an import the album is filled quietly, old messages are dropped")
	_check(Game.goals.done_count() == 2 and Game._read_save(Game.SAVE_PATH).album.won == Game.album.won(),
			"goals follow the import and the stickers are on disk")
	Game.album._late.assign(["old"])
	_check(Code.restore() and Game.album.won().is_empty() and Game.album._late.is_empty() and told.is_empty(),
			"after undo the old album is back, quietly")
	Game.toast.disconnect(hear)


func _frames(count := 12) -> void:
	for i in count:
		await get_tree().physics_frame


func _hud() -> CanvasLayer:
	return get_tree().current_scene.get_node("Hud")


func _screens() -> void:
	Game.save = Game._fresh.duplicate(true)
	Game.save.bank = 9
	Game.save.language = "en"
	Game.skip_title = false
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await _frames()
	_check(["show_code", "enter_code", "undo_code"].all(func(key: String) -> bool:
		return Rows.page_of(key) == Rows.PAGES.size() - 1 and _hud().settings_view.actions.has(key)), "three actions on the data page")
	_hud()._open_overlay("settings")
	_hud().settings_action("show_code")
	var view: RefCounted = _hud().save_code_view
	_check(view.field.visible and not view.field.editable and not Code.decode(view.field.text).is_empty(), "show code in a selectable field without clipboard access")
	_hud().close_overlay()
	_hud().settings_action("enter_code")
	view.field.text = "broken"
	view.yes_button.pressed.emit()
	_check(Game.save.bank == 9 and view.field.visible, "bad typed input leaves progress alone")
	view.field.text = Code.encode(_sample)
	var before := Game.save.duplicate(true)
	view.yes_button.pressed.emit()
	_check(Game.save == before and not view.field.visible and view.note.text.contains("1")
			and view.note.text.contains("1234"), "first question previews levels, stars, coins without replacing")
	view.yes_button.pressed.emit()
	_check(Game.save == before and view.yes_button.get_index() == 0, "second question still changes nothing and swaps the buttons")
	view.no_button.pressed.emit()
	_check(Game.save == before and _hud()._overlay == "settings", "cancel even at the final question changes nothing")
	_hud().settings_action("enter_code")
	view.field.text = Code.encode(_sample)
	for i in 3:
		view.yes_button.pressed.emit()
	view.yes_button.pressed.emit()  # a second press before the queued reload must do nothing
	await _frames()
	_check(Game.save.bank == 1234 and Game.save.progress_backup.bank == 9 and Game.save.language == "en"
			and Game.state == Game.State.TITLE and not Game.brave, "final yes imports, saves backup and returns to title")
	_hud()._open_overlay("settings")
	_hud().settings_action("undo_code")
	view = _hud().save_code_view
	view.yes_button.pressed.emit()
	_check(Game.save.bank == 1234, "undo also asks before replacement")
	view.yes_button.pressed.emit()
	await _frames()
	_check(Game.save.bank == 9 and not Code.can_restore(), "undo action brings back old progress")
	Code.replace(_sample)
	Game.erase_progress()
	await _frames()
	Game.save = Game._fresh.duplicate(true)
	Game._load()
	_check(Game.save.bank == 0 and Game.save.brave.is_empty() and Game.save.progress_backup.is_empty()
			and not Brave.record("meadow").done and not Code.can_restore(), "erase clears brave and backup on disk too")
	_check(Game.save.language == "en", "erase keeps device settings")


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1
