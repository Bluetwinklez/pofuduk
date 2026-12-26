extends Node
## The save file survives interrupted and damaged writes. Uses only the test save file and puts
## everything next to it back as it was.

const SUFFIXES: Array[String] = ["", ".bak", ".tmp", ".broken"]

var _fails := 0
var _path := ""
var _defaults: Dictionary


func _ready() -> void:
	_path = Game.SAVE_PATH
	if not _path.ends_with("_test.json"):
		print("FAIL  not the test save: ", _path)
		get_tree().quit(1)
		return
	Game.set_process(false)  # no retries behind the test's back
	var kept := {}
	for suffix: String in SUFFIXES:
		if FileAccess.file_exists(_path + suffix):
			kept[suffix] = FileAccess.get_file_as_string(_path + suffix)
	var saved: Dictionary = Game.save.duplicate(true)
	_defaults = saved.duplicate(true)
	_defaults.bank = 0

	for by_rename: bool in [true, false]:
		print("[%s]" % ("temporary file and rename" if by_rename else "web: copy and in place"))
		_damaged(by_rename)
		_blocked(by_rename)
	_old_format()
	_reset()

	_clear()
	for suffix: String in kept:
		_put(suffix, kept[suffix])
	Game.save = saved
	Game._unsaved = false
	print("RESULT s_save: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _damaged(by_rename: bool) -> void:
	_clear()
	_write(100, by_rename)
	_check(_loaded() == 100 and not Game._unsaved, "round trip")
	for bank: int in [101, 102, 103]:
		_write(bank, by_rename)
	_check(_loaded() == 103 and _bank_in(".bak") == 102, "several saves: newest and the one before")
	_check(not _has(".tmp") and not _has(".broken"), "nothing left over")

	var whole := FileAccess.get_file_as_string(_path)
	for damaged: String in [whole.left(whole.length() / 2), "", "[1, 2]"]:
		_put("", damaged)
		_check(_loaded() == 102 and Game._unsaved, "main '%s...' (%d chars): backup" % [damaged.left(8), damaged.length()])
		_check(_has(".broken") and FileAccess.get_file_as_string(_path + ".broken") == damaged, "damaged file kept")
		_write(200, by_rename)
		_check(_bank_in("") == 200 and _bank_in(".bak") == 102, "damaged main does not replace the backup")

	_remove("")
	_check(_loaded() == 102 and Game._unsaved, "main missing: backup")

	_clear()
	_put("", "{\"bank\": 5")
	_put(".bak", "{")
	_check(_loaded() == 0 and not Game._unsaved, "both damaged: defaults")
	_check(_has(".broken"), "damaged file kept")
	_write(7, by_rename)
	_check(_loaded() == 7, "saving works again")

	_clear()
	_put(".tmp", JSON.stringify({"bank": 33}))
	_check(_loaded() == 33 and _bank_in(".bak") == 33, "only the temporary file: used and backed up")
	_put("", JSON.stringify({"bank": 44}))
	_put(".tmp", JSON.stringify({"bank": 55}))
	_check(_loaded() == 44, "main comes before a leftover temporary file")
	_put("", "x")
	_put(".bak", JSON.stringify({"bank": 66}))
	_check(_loaded() == 66, "backup comes before a leftover temporary file")


## A folder where a file has to go makes that step fail.
func _blocked(by_rename: bool) -> void:
	_clear()
	_write(10, by_rename)
	_write(11, by_rename)
	var blocker := ".tmp" if by_rename else ".bak"
	if not by_rename:
		_remove(".bak")
	DirAccess.make_dir_absolute(_path + blocker)
	Game.save.bank = 12
	var ok: bool = Game._write_save(by_rename)
	_check(not ok and _bank_in("") == 11, "a failed step leaves the save alone")
	if by_rename:
		_check(_bank_in(".bak") == 10, "and the backup")
		Game._unsaved = false
		Game._save()
		_check(Game._unsaved, "still marked unsaved")
	DirAccess.remove_absolute(_path + blocker)
	Game._save()
	_check(not Game._unsaved and _bank_in("") == 12, "written on the next try")


func _old_format() -> void:
	_clear()
	# Before levels, hats and settings: one record, numbers as floats, a key nobody knows.
	_put("", "{\"best_time\":61.5,\"best_friends\":2,\"bank\":41,\"muted\":true,\"gone\":1,\"hats\":\"x\"}")
	Game.save = _defaults.duplicate(true)
	Game._load()
	_check(Game.save.bank == 41 and typeof(Game.save.bank) == TYPE_INT and Game.save.muted
			and is_equal_approx(Game.save.best_time, 61.5) and Game.save.best_friends == 2, "old save loads")
	_check(not Game.save.has("gone") and Game.save.hats is Array and not Game._unsaved, "unknown and wrong values ignored")


func _reset() -> void:
	_clear()
	_write(1, true)
	_write(2, true)
	_put(".tmp", "{}")
	_put(".broken", "x")
	Game.erase_save_files()
	_check(SUFFIXES.all(func(suffix: String) -> bool: return not _has(suffix)), "erase removes every copy")
	_check(_loaded() == 0, "old progress does not come back")


func _write(bank: int, by_rename: bool) -> void:
	Game.save = _defaults.duplicate(true)
	Game.save.bank = bank
	Game._unsaved = not Game._write_save(by_rename)
	_check(not Game._unsaved, "write %d" % bank)


## The wallet after a fresh start.
func _loaded() -> int:
	Game.save = _defaults.duplicate(true)
	Game._unsaved = false
	Game._load()
	return Game.save.bank


func _bank_in(suffix: String) -> int:
	var data: Variant = Game._read_save(_path + suffix)
	return -1 if data == null else int(data.bank)


func _has(suffix: String) -> bool:
	return FileAccess.file_exists(_path + suffix)


func _put(suffix: String, text: String) -> void:
	var file := FileAccess.open(_path + suffix, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _remove(suffix: String) -> void:
	DirAccess.remove_absolute(_path + suffix)


func _clear() -> void:
	for suffix: String in SUFFIXES:
		if _has(suffix) or DirAccess.dir_exists_absolute(_path + suffix):
			_remove(suffix)


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1
