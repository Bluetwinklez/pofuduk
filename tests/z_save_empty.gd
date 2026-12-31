extends Node
## Empty or unknown main save files never overwrite a good backup, and fall back to fresh without
## one. Uses only the test save file and restores everything next to it afterwards.

const SUFFIXES: Array[String] = ["", ".bak", ".tmp", ".broken"]
const OLD := preload("res://tests/wardrobe.gd")
const SLOTS := preload("res://tests/z_old_slots.gd")

var _fails := 0
var _path := ""
var _defaults: Dictionary


func _ready() -> void:
	_path = Game.SAVE_PATH
	if not _path.ends_with("_test.json"):
		print("FAIL  not the test save: ", _path)
		get_tree().quit(1)
		return
	Game.set_process(false)
	var kept: Dictionary = {}
	for suffix: String in SUFFIXES:
		if FileAccess.file_exists(_path + suffix):
			kept[suffix] = FileAccess.get_file_as_string(_path + suffix)
	var saved: Dictionary = Game.save.duplicate(true)
	var unsaved: bool = Game._unsaved
	var saved_at: int = Game._saved_at
	_defaults = saved.duplicate(true)
	_defaults.bank = 0

	_check_old_saves()
	for by_rename: bool in [true, false]:
		print("[%s]" % ("temporary file and rename" if by_rename else "web: copy and in place"))
		_empty_with_backup(by_rename)
		_empty_without_backup()

	_clear()
	for suffix: String in kept:
		_put(suffix, kept[suffix])
	Game.save = saved
	Game._unsaved = unsaved
	Game._saved_at = saved_at
	print("RESULT z_save_empty: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check_old_saves() -> void:
	var old_data: Variant = JSON.parse_string(OLD.OLD_SAVE)
	_check(Game._is_save(old_data), "wardrobe OLD_SAVE passes _is_save")
	_check(Game._is_save(SLOTS.FOUR), "z_old_slots FOUR passes _is_save")
	_check(not Game._is_save({"bank": "not_a_number"}) and not Game._is_save({"levels": 7}),
		"wrong field types fail _is_save")


func _empty_with_backup(by_rename: bool) -> void:
	var good := JSON.stringify({"bank": 137, "character": "cat"})
	for bad: String in ["{}", "[]", "{\"x\":1}", ""]:
		_clear()
		_put(".bak", good)
		_put("", bad)
		_check(_loaded() == 137 and Game._unsaved, "bad '%s' with .bak loads bank 137" % bad)
		_check(_has(".broken") and FileAccess.get_file_as_string(_path + ".broken") == bad,
			"bad '%s' kept in .broken" % bad)
		var ok: bool = Game._write_save(by_rename)
		_check(ok and _bank_in(".bak") == 137 and FileAccess.get_file_as_string(_path + ".bak") != bad,
			"save after bad '%s' never puts bad text into .bak" % bad)
		_check(_loaded() == 137, "reload after save keeps bank 137 for '%s'" % bad)
	# Also verify default Game._save() path.
	_clear()
	_put(".bak", good)
	_put("", "{}")
	_check(_loaded() == 137, "default _save path: loads 137 from .bak")
	Game._save()
	_check(not Game._unsaved and _bank_in(".bak") == 137 and _loaded() == 137,
		"default _save and reload keep 137 and good .bak")


func _empty_without_backup() -> void:
	for bad: String in ["{}", "[]", "{\"x\":1}", ""]:
		_clear()
		_put("", bad)
		_check(_loaded() == 0 and not Game._unsaved and Game.save.character == Game._fresh.character,
			"bad '%s' without .bak loads fresh player" % bad)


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
