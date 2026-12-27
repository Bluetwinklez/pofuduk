extends RefCounted
## Portable progress only. PF1, uncompressed byte count, deflate in base64url, checksum.
## Both sizes are bounded before JSON is read. Nothing is applied until every field is checked.
## The checksum catches copying damage; this is a local save, not proof of how it was earned.

const Challenges := preload("res://scripts/things/challenge_list.gd")
const Goals := preload("res://scripts/goals.gd")
const Album := preload("res://scripts/album.gd")
const BossPrize := preload("res://scripts/things/boss_prize.gd")
const Extras := preload("res://scripts/extras.gd")
const VERSION := "PF1"
const MAX_CODE := 24000
const MAX_RAW := 48000
const MAX_BANK := 10000000
const MAX_TIME := 604800.0
const KEYS: Array[String] = ["best_time", "best_friends", "bank", "character", "level", "levels",
	"hat", "hats", "face", "neck", "back", "accs", "hub_coins", "goals", "level_coins", "hub_party", "challenges", "brave",
	"album", "bosses", "coats", "outfit_presets", "daily_wish", "trail", "village_treats"]


## Missing fields of older saves keep their defaults; the first single-level record migrates too.
static func progress(from: Dictionary) -> Dictionary:
	var out := {}
	for key in KEYS:
		var value: Variant = from.get(key, Game._fresh[key])
		out[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	if out.levels is Dictionary and out.levels.is_empty() and _number(out.best_time, 0.001, MAX_TIME):
		out.levels[Game.LEVELS[0].id] = {"best_time": out.best_time,
			"best_friends": out.best_friends, "done": true, "stars": Game.STAR_FINISH}
	var outfit: Dictionary = Game.clean_outfit(from)
	for slot: String in Game.WEAR_SLOTS:
		out[Game.WEAR_KEYS[slot]] = outfit[slot]
	out.outfit_presets = Extras.presets(out.outfit_presets)
	out.daily_wish = Goals.clean_wish(out.daily_wish)
	out.trail = out.trail if out.trail is String and Extras.TRAILS.has(out.trail) else ""
	out.village_treats = Extras.treat_states(out.village_treats)
	return out


## The progress of the running game, to be sent or kept. A brave run of an unfinished level (played
## while everything was open) does not travel under the old rules. Imports are never tidied.
static func _exported(from: Dictionary) -> Dictionary:
	var out := progress(from)
	if not Game.everything_open and out.brave is Dictionary and out.levels is Dictionary:
		for id: Variant in out.brave.keys():
			if not out.levels.get(id, {}).get("done", false):
				out.brave.erase(id)
	return out


static func encode(from: Dictionary) -> String:
	var checked := validate(_exported(from))
	return pack(checked) if not checked.is_empty() else ""


## Kept separate so the tests can also wrap foreign payloads with a correct checksum.
static func pack(data: Dictionary) -> String:
	var raw := JSON.stringify(data).to_utf8_buffer()
	if raw.size() > MAX_RAW:
		return ""
	var payload := _url(raw.compress(FileAccess.COMPRESSION_DEFLATE))
	var body := "%s.%d.%s" % [VERSION, raw.size(), payload]
	var code := body + "." + body.sha256_text().left(16)
	return code if code.length() <= MAX_CODE else ""


static func decode(code: String) -> Dictionary:
	# Do not even trim an unbounded input.
	if code.length() > MAX_CODE:
		return {}
	var parts := code.strip_edges().split(".")
	if parts.size() != 4 or parts[0] != VERSION or not parts[1].is_valid_int():
		return {}
	var size := parts[1].to_int()
	if size < 2 or size > MAX_RAW or str(size) != parts[1]:
		return {}
	var body := ".".join([parts[0], parts[1], parts[2]])
	if parts[3] != body.sha256_text().left(16) or parts[2].is_empty():
		return {}
	if parts[2].length() % 4 == 1:
		return {}
	for i in parts[2].length():
		if not parts[2][i] in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_":
			return {}
	var base := parts[2].replace("-", "+").replace("_", "/")
	base += "=".repeat(posmod(-base.length(), 4))
	var zipped := Marshalls.base64_to_raw(base)
	if zipped.is_empty() or _url(zipped) != parts[2]:
		return {}
	var raw := zipped.decompress_dynamic(MAX_RAW, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != size:
		return {}
	var json := JSON.new()
	if json.parse(raw.get_string_from_utf8()) != OK:
		return {}
	return validate(json.data)


static func _url(raw: PackedByteArray) -> String:
	return Marshalls.raw_to_base64(raw).replace("+", "-").replace("/", "_").replace("=", "")


## Check the import before applying it. Unknown or misplaced wear ids are discarded.
static func validate(data: Variant) -> Dictionary:
	if not _keys(data, KEYS + ["acc"]) or data.is_empty():
		return {}
	for key: String in ["hat", "acc", "face", "neck", "back"]:
		if data.has(key) and not data[key] is String:
			return {}
	if data.has("outfit_presets") and (not data.outfit_presets is Array or data.outfit_presets.size() > Extras.PRESET_COUNT):
		return {}
	if data.has("trail") and (not data.trail is String or not Extras.TRAILS.has(data.trail)):
		return {}
	if data.has("village_treats") and (not _keys(data.village_treats, Extras.TREATS.keys()) or Extras.treat_states(data.village_treats) != data.village_treats):
		return {}
	if data.has("daily_wish") and (not data.daily_wish is Dictionary or (not data.daily_wish.is_empty() and Goals.clean_wish(data.daily_wish).is_empty())):
		return {}
	var out: Dictionary = progress(data)
	if not out.coats is Dictionary:
		return {}
	for id: Variant in out.coats:
		if not id is String or Game.coat_name(id).is_empty() or not out.coats[id] is bool:
			return {}
	for key: String in ["best_time", "best_friends", "bank", "hub_coins"]:
		var high: float = MAX_TIME if key == "best_time" else (1048575.0 if key == "hub_coins" else (100.0 if key == "best_friends" else MAX_BANK))
		if not (_number(out[key], 0.0, high) if key == "best_time" else _whole(out[key], 0, int(high))):
			return {}
		out[key] = float(out[key]) if key == "best_time" else int(out[key])
	if not out.hub_party is bool or not _id(out.level, Game.LEVELS) or not _id(out.character, Game.CHARACTERS):
		return {}
	var hats: Variant = _checked_bought(out.hats, true)
	var accessories: Variant = _checked_bought(out.accs, false)
	if hats == null or accessories == null or not _album(out.album):
		return {}
	out.hats = hats
	out.accs = accessories
	var won: Array = out.album.get("won", [])
	for slot: String in Game.WEAR_SLOTS:
		var id: String = out[Game.WEAR_KEYS[slot]]
		if id.is_empty() or Game.everything_open:
			continue
		var entry: Dictionary = Game.wear_entry(slot, id)
		var bought: Array = out.hats if slot == "head" else out.accs
		if id not in bought and not Album.earns(won, entry.get("kind", ""), id):
			return {}
	var ids: Array = Game.LEVELS.map(func(one: Dictionary) -> String: return one.id)
	for key: String in ["levels", "brave", "level_coins", "challenges"]:
		if not _keys(out[key], ids):
			return {}
	if not _keys(out.bosses, BossPrize.LEVELS):
		return {}
	for id: String in out.bosses:
		if not out.bosses[id] is bool or not out.bosses[id]:
			return {}
	var treasures := 0
	for id: String in out.levels:
		var one: Variant = out.levels[id]
		if not _keys(one, ["best_time", "ghost_time", "best_friends", "medal", "done", "stars", "treasures"]):
			return {}
		if not one.get("done", false) is bool or not _number(one.get("best_time", 0), 0, MAX_TIME):
			return {}
		for key: String in ["best_friends", "medal", "stars", "treasures"]:
			var high := 100 if key == "best_friends" else (3 if key == "medal" else 7)
			if not _whole(one.get(key, 0), 0, high):
				return {}
			if one.has(key):
				one[key] = int(one[key])
		if one.has("best_time"):
			one.best_time = float(one.best_time)
		if one.has("ghost_time"):
			if not _number(one.ghost_time, 0.0, MAX_TIME) \
					or (one.ghost_time != 0 and one.ghost_time < one.get("best_time", 0.0)):
				return {}
			one.ghost_time = float(one.ghost_time)
		var bits := int(one.get("treasures", 0))
		treasures += (bits & 1) + ((bits >> 1) & 1) + ((bits >> 2) & 1)
	for entry in Game.LEVELS:
		if entry.needs != "" and not out.levels.get(entry.needs, {}).get("done", false):
			if out.level == entry.id or out.levels.has(entry.id):
				return {}
	if not Game.everything_open and treasures < int(Game.CHARACTER_TREASURES.get(out.character, 0)):
		return {}
	for id: String in out.brave:
		var one: Variant = out.brave[id]
		if not _keys(one, ["done", "best_time"]) or not one.get("done") is bool:
			return {}
		if not one.done or not _number(one.get("best_time"), 0.001, MAX_TIME) \
				or not (Game.everything_open or out.levels.get(id, {}).get("done", false)):
			return {}
		one.best_time = float(one.best_time)
	for id: String in out.level_coins:
		var one: Variant = out.level_coins[id]
		if not one is Array or one.size() != 2 or not _whole(one[0], 0, 10000) or not _whole(one[1], 1, 10000):
			return {}
		if one[0] > one[1]:
			return {}
		out.level_coins[id] = [int(one[0]), int(one[1])]
	for id: String in out.challenges:
		var names: Array = Challenges.of(id).map(func(one: Dictionary) -> String: return one.id)
		if not _keys(out.challenges[id], names):
			return {}
		for name: String in out.challenges[id]:
			if not _number(out.challenges[id][name], 0.001, MAX_TIME):
				return {}
			out.challenges[id][name] = float(out.challenges[id][name])
	if not _goals(out.goals, treasures):
		return {}
	if not out.goals.is_empty():
		out.goals.done = int(out.goals.done)
		out.goals.next = int(out.goals.next)
		for one: Dictionary in out.goals.active:
			one.progress = int(one.progress)
			one.start = int(one.start)
	return out


## Bought pieces can travel even when their assets are absent in this build.
static func _checked_bought(value: Variant, head: bool) -> Variant:
	if not value is Array or value.size() > Game.WEAR.size():
		return null
	var seen: Dictionary = {}
	var bought: Array[String] = []
	for id: Variant in value:
		if not id is String:
			return null
		var entry: Dictionary = Game.wear_catalog_entry(id)
		if entry.is_empty() or (entry.slot == "head") != head:
			continue
		if seen.has(id) or entry.get("earned", false):
			return null
		seen[id] = true
		bought.append(id)
	return bought


static func _keys(value: Variant, known: Array) -> bool:
	if not value is Dictionary:
		return false
	for key: Variant in value:
		if not key is String or not key in known:
			return false
	return true


static func _number(value: Variant, low: float, high: float) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= low and value <= high


static func _whole(value: Variant, low: int, high: int) -> bool:
	return _number(value, low, high) and float(value) == floorf(float(value))


static func _id(value: Variant, list: Array) -> bool:
	return value is String and list.any(func(one: Dictionary) -> bool: return one.id == value)


static func _owned(value: Variant, list: Array) -> bool:
	if not value is Array or value.size() > list.size():
		return false
	var seen := {}
	for id: Variant in value:
		if not _id(id, list) or seen.has(id):
			return false
		seen[id] = true
	return true


## {} (nothing won) or {won: known sticker ids, each once}.
static func _album(value: Variant) -> bool:
	if not _keys(value, ["won"]):
		return false
	return value.is_empty() or _owned(value.won, Album.all())


static func _goal_key(key: Variant, treasures: int) -> bool:
	if not key is String or key.length() > 100:
		return false
	var parts: PackedStringArray = key.split(":")
	if parts.size() != 3:
		return false
	var entry := Goals.pool_entry(parts[0])
	if entry.is_empty() or (parts[1] == "") != (entry.each == ""):
		return false
	if parts[1] != "" and not _id(parts[1], Game.LEVELS):
		return false
	if entry.each != "animal":
		return parts[2] == ""
	return _id(parts[2], Game.CHARACTERS) and treasures >= int(Game.CHARACTER_TREASURES.get(parts[2], 0))


static func _goals(value: Variant, treasures: int) -> bool:
	if not _keys(value, ["active", "done", "seen", "next"]):
		return false
	if value.is_empty():
		return true
	if not _whole(value.get("done"), 0, 1000000) or not _whole(value.get("next"), 0, Goals.POOL.size() - 1):
		return false
	var active: Variant = value.get("active")
	var seen: Variant = value.get("seen")
	if not active is Array or active.size() > Goals.ACTIVE or not seen is Array or seen.size() > 512:
		return false
	var kinds := {}
	for one: Variant in active:
		if not _keys(one, ["key", "kind", "level", "animal", "progress", "start"]) or one.size() != 6:
			return false
		if not _goal_key(one.key, treasures) or not one.kind is String or not one.level is String or not one.animal is String:
			return false
		if one.key != ":".join([one.kind, one.level, one.animal]) or kinds.has(one.kind):
			return false
		if not _whole(one.progress, 0, 10000) or not _whole(one.start, 0, 20):
			return false
		kinds[one.kind] = true
	for key: Variant in seen:
		if not _goal_key(key, treasures):
			return false
	return true


static func summary(data: Dictionary) -> Vector3i:
	var done := 0
	var stars := 0
	for one: Dictionary in data.levels.values():
		done += int(one.get("done", false))
		var bits := int(one.get("stars", Game.STAR_FINISH if one.get("done", false) else 0))
		stars += (bits & 1) + ((bits >> 1) & 1) + ((bits >> 2) & 1)
	return Vector3i(done, stars, int(data.bank))


## The caller has asked twice. One previous progress snapshot survives later ordinary saves.
static func replace(data: Dictionary) -> bool:
	var checked := validate(data)
	if checked.is_empty():
		return false
	return _store(checked, _exported(Game.save))


static func can_restore() -> bool:
	return not validate(Game.save.get("progress_backup")).is_empty()


static func restore() -> bool:
	var checked := validate(Game.save.get("progress_backup"))
	return false if checked.is_empty() else _store(checked, {})


static func _store(data: Dictionary, backup: Dictionary) -> bool:
	var before: Dictionary = Game.save.duplicate(true)
	for key in KEYS:
		Game.save[key] = data[key]
	# A code or progress backup from earlier today must not reopen a paid wish.
	var local := Goals.clean_wish(before.daily_wish)
	var imported: Dictionary = data.daily_wish
	var local_date: String = local.get("date", "")
	var imported_date: String = imported.get("date", "")
	if local_date > imported_date or (local_date == imported_date and (local.get("paid", false) or not imported.get("paid", false))):
		Game.save.daily_wish = local
	Game.save.erase("acc")
	Game.save.progress_backup = backup
	if not Game._write_save():
		Game.save = before
		return false
	Game._unsaved = false
	# What caches progress starts over: stickers the new progress already earned go in without a
	# word, and messages of the old run are dropped. The world itself is built again by the caller.
	Game.ghost.forget()
	Game.goals.forget_messages()
	Game.album.reload()
	return true
