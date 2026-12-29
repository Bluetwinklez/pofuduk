extends Node
## The sticker album: six pages for things a player does anyway. A full page gives
## a dance (things/dance_list.gd) or something to wear (things/reward_wear.gd) that is never sold.
## Child of the Game autoload. State in the save: Game.save.album = {won: ids of the stickers}.
## What an old save already knows counts at once; a sticker that was won stays. The pictures of the
## stickers are in ui/sticker_art.gd, the pages in ui/album_view.gd.

const Challenges := preload("res://scripts/things/challenge_list.gd")

## reward: [kind, id]; kind is "dance", "hat" or "acc".
## Stickers: id (in the save, never changes), name, task (%d = need), count: the method that tells
## how much is done, need: how much is asked for, hidden: only a hint is shown until it is won.
## Without `count` it is won by an event, see _ready().
const PAGES: Array[Dictionary] = [
	{"name": "İlk adımlar", "reward": ["dance", "twirl"], "stickers": [
		{"id": "meadow", "name": "Çayır gezgini", "task": "Çayır Adaları'nı bitir", "count": "_done", "of": "meadow"},
		{"id": "friend", "name": "İlk dost", "task": "Bir dostu kurtar ve bölümü bitir", "count": "_any_friend"},
		{"id": "treasure", "name": "İlk hazine", "task": "Bir gizli hazine bul", "count": "_treasures"},
		{"id": "photo", "name": "İlk fotoğraf", "task": "Oyunu duraklat ve bir fotoğraf çek"},
		{"id": "dance", "name": "Dans arkadaşı", "task": "Köyde birinin yanında dans et", "hidden": true},
		{"id": "palm", "name": "Palmiye izi", "task": "Palmiye Adası'nı bitir", "count": "_done", "of": "palm", "bonus": true},
	]},
	{"name": "Uzak yollar", "reward": ["dance", "sit"], "stickers": [
		{"id": "snow", "name": "Kar kâşifi", "task": "Kar Tepeleri'ni bitir", "count": "_done", "of": "snow"},
		{"id": "forest", "name": "Orman kâşifi", "task": "Mantar Ormanı'nı bitir", "count": "_done", "of": "forest"},
		{"id": "desert", "name": "Çöl kâşifi", "task": "Kum Harabeleri'ni bitir", "count": "_done", "of": "desert"},
		{"id": "sky", "name": "Gök kâşifi", "task": "Bulut Şatosu'nu bitir", "count": "_done", "of": "sky"},
		{"id": "lantern", "name": "Gece kâşifi", "task": "Fener Vadisi'ni bitir", "count": "_done", "of": "lantern"},
		{"id": "cave", "name": "Kristal izi", "task": "Kristal Mağara'yı bitir", "count": "_done", "of": "cave", "bonus": true},
	]},
	{"name": "Dostlar", "reward": ["hat", "nest"], "stickers": [
		{"id": "friends_1", "name": "Kafes açan", "task": "Bir bölümde bütün dostları kurtar", "count": "_all_friends"},
		{"id": "friends_3", "name": "Dost canlısı", "task": "%d bölümde bütün dostları kurtar", "count": "_all_friends", "need": 3},
		{"id": "friends_6", "name": "Herkesin dostu", "task": "%d bölümde bütün dostları kurtar", "count": "_all_friends", "need": 8},
		{"id": "animals", "name": "Sekiz kafadar", "task": "Bütün hayvanları aç", "count": "_animals", "need": 8},
		{"id": "party", "name": "Bayram var", "task": "Bütün bölümleri bitir, sonra köye uğra", "count": "_party", "hidden": true},
	]},
	{"name": "Hazine avı", "reward": ["dance", "wiggle"], "stickers": [
		{"id": "treasure_4", "name": "Meraklı burun", "task": "%d gizli hazine bul", "count": "_treasures", "need": 4},
		{"id": "treasure_9", "name": "Hazine avcısı", "task": "%d gizli hazine bul", "count": "_treasures", "need": 9},
		{"id": "treasure_18", "name": "Hazine ustası", "task": "%d gizli hazine bul", "count": "_treasures", "need": 24},
		{"id": "village_10", "name": "Köy kumbarası", "task": "Köyde %d gizli altın bul", "count": "_village_coins", "need": 10},
		{"id": "village_20", "name": "Keskin göz", "task": "Köyde saklı altın kalmasın", "count": "_village_coins", "need": 20, "hidden": true},
	]},
	{"name": "Ustalar", "reward": ["dance", "cheer"], "stickers": [
		{"id": "silver", "name": "Çevik pati", "task": "Bir bölümde gümüş süreyi geç", "count": "_silver"},
		{"id": "gold", "name": "Rüzgâr pati", "task": "Bir bölümde altın süreyi geç", "count": "_gold"},
		{"id": "gold_3", "name": "Şimşek pati", "task": "%d bölümde altın süreyi geç", "count": "_gold", "need": 3},
		{"id": "coins", "name": "Para avcısı", "task": "Bir koşuda bölümün bütün paralarını topla", "count": "_all_coins", "hidden": true},
		{"id": "boss", "name": "Homur yenildi", "task": "Ormanın sonunda biri homurdanıyor", "count": "_done", "of": "forest", "hidden": true},
	]},
	{"name": "Şampiyonlar", "reward": ["acc", "medal"], "stickers": [
		{"id": "challenge", "name": "Gözü pek", "task": "Bir meydan okuma kazan", "count": "_challenges"},
		{"id": "challenge_6", "name": "Yarışçı", "task": "%d meydan okuma kazan", "count": "_challenges", "need": 6},
		{"id": "challenge_13", "name": "Büyük yarışçı", "task": "Bütün meydan okumaları kazan", "count": "_challenges", "need": 19},
		{"id": "challenge_gold", "name": "Altın yarışçı", "task": "Bir meydan okumada altın madalya al", "count": "_gold_challenges", "hidden": true},
		{"id": "goals", "name": "Yardımsever", "task": "Köy panosunda %d hedef tamamla", "count": "_goals", "need": 10},
	]},
]
const LOOK_SECONDS := 1.5

## Messages wait here while the result screen or a menu covers them.
var _late: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# What the save knows from before the album is put in without a word.
	check(true)
	# Nearly everything is seen in the save itself, so looking there now and then is enough.
	var timer := Timer.new()
	timer.wait_time = LOOK_SECONDS
	timer.autostart = true
	timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	timer.timeout.connect(func() -> void:
		if Game.is_playing():
			check())
	add_child(timer)
	Game.photo_taken.connect(win.bind("photo"))
	Game.villagers_danced.connect(win.bind("dance"))
	Game.level_completed.connect(func(_stats: Dictionary) -> void: check())
	Game.state_changed.connect(_on_state_changed)


static func all() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for page in PAGES:
		for sticker: Dictionary in page.stickers:
			list.append(sticker)
	return list


static func entry(id: String) -> Dictionary:
	for sticker in all():
		if sticker.id == id:
			return sticker
	return {}


## The won stickers. Whatever a damaged save holds, only known ids come out, each once.
func won() -> Array[String]:
	var stored: Variant = Game.save.get("album")
	var list: Variant = stored.get("won") if stored is Dictionary else null
	var known: Array[String] = []
	if list is Array:
		for sticker in all():
			if list.has(sticker.id):
				known.append(sticker.id)
	return known


func has(id: String) -> bool:
	return id in won()


func page_full(page: int) -> bool:
	return _full(page, won())


## True when a full page has given this dance ("dance"), hat ("hat") or thing to wear ("acc").
func has_reward(kind: String, id: String) -> bool:
	return earns(won(), kind, id)


## The same for any list of won stickers, also one that is not in the save.
static func earns(list: Array, kind: String, id: String) -> bool:
	for i in PAGES.size():
		if PAGES[i].reward == [kind, id]:
			return _full(i, list)
	return false


## The things to wear of one kind, for the shop.
static func wear(kind: String) -> Array[Dictionary]:
	return Game.WEAR.filter(func(one: Dictionary) -> bool: return one.get("kind", "") == kind)


static func wear_entry(kind: String, id: String) -> Dictionary:
	for one: Dictionary in wear(kind):
		if one.id == id:
			return one
	return {}


static func reward_name(page: int) -> String:
	var reward: Array = PAGES[page].reward
	if reward[0] == "dance":
		return load("res://scripts/things/dance_list.gd").entry(reward[1]).name
	return wear_entry(reward[0], reward[1]).name


static func need(sticker: Dictionary) -> int:
	return sticker.get("need", 1)


static func task_text(sticker: Dictionary) -> String:
	var text := Game.tr(sticker.task)
	# Nothing to open while everything is open: the sticker asks for the treasures that count.
	if Game.everything_open and sticker.id == "animals":
		return Game.tr("%d gizli hazine bul") % Game.CROCODILE_TREASURES
	return text % need(sticker) if "%d" in text else text


## How much of a sticker is done, at most what it needs.
func progress(sticker: Dictionary) -> int:
	if has(sticker.id):
		return need(sticker)
	return mini(_count(sticker), need(sticker))


## Puts in every sticker that is reached by now; `quiet` without a message.
func check(quiet := false) -> void:
	var have := won()
	var fresh: Array[String] = []
	for sticker in all():
		if not sticker.id in have and _count(sticker) >= need(sticker):
			fresh.append(sticker.id)
	if not fresh.is_empty():
		_put_in(have, fresh, quiet)


## Another progress was put in place: what waits to be told belongs to the old one.
func reload() -> void:
	_late.clear()
	check(true)


## For stickers that an event gives.
func win(id: String) -> void:
	var have := won()
	if not id in have and not entry(id).is_empty():
		_put_in(have, [id], false)


func _put_in(have: Array[String], fresh: Array[String], quiet: bool) -> void:
	var now: Array[String] = have + fresh
	# A new dictionary, so a copy of the save taken earlier stays as it was.
	Game.save.album = {"won": now}
	Game._save()
	if quiet:
		return
	# The closing star is drawn by the HUD.
	_late.append(tr("Yeni çıkartma: %s ★") % tr(entry(fresh[0]).name) if fresh.size() == 1
			else tr("%d yeni çıkartma! ★") % fresh.size())
	for i in PAGES.size():
		if _full(i, now) and not _full(i, have) and not Game.everything_open:
			_late.append(tr("Sayfa doldu! Ödülün: %s ★") % tr(reward_name(i)))
	_tell.call_deferred()


func _on_state_changed(state: int) -> void:
	if state == Game.State.PLAYING:
		_tell.call_deferred()
		if Game.level_id() == "forest" and not Game.in_hub and Game.time == 0.0 and not has("boss"):
			_watch_boss()


func _tell() -> void:
	if _late.is_empty() or not Game.is_playing():
		return
	Sfx.play(&"friend", 1.3)
	for text in _late:
		Game.toast.emit(text)
	_late.clear()


## The big beetle says itself when it is beaten; an old save knows it from the finished level.
func _watch_boss() -> void:
	if not is_instance_valid(Game.player) or Game.player.get_parent() == null:
		return
	var script: Script = load("res://scripts/things/boss.gd")
	for node in Game.player.get_parent().find_children("*", "CharacterBody3D", true, false):
		if node.get_script() == script and not node.beaten.is_connected(win):
			node.beaten.connect(win.bind("boss"))


static func _full(page: int, list: Array) -> bool:
	# Bonus stickers extend a page without taking away its existing reward.
	return PAGES[page].stickers.all(func(sticker: Dictionary) -> bool: return sticker.get("bonus", false) or sticker.id in list)


# --- What the save knows ------------------------------------------------------------------------

func _count(sticker: Dictionary) -> int:
	if not sticker.has("count"):
		return 0
	return call(sticker.count, sticker.of) if sticker.has("of") else call(sticker.count)


func _levels(fits: Callable) -> int:
	return Game.LEVELS.filter(func(level: Dictionary) -> bool: return fits.call(Game.level_record(level.id))).size()


func _done(level: String) -> int:
	return int(Game.level_record(level).done)


func _any_friend() -> int:
	return _levels(func(record: Dictionary) -> bool: return record.best_friends > 0)


func _all_friends() -> int:
	return _levels(func(record: Dictionary) -> bool: return int(record.stars) & Game.STAR_FRIENDS != 0)


func _silver() -> int:
	return _levels(func(record: Dictionary) -> bool: return record.medal >= 2)


func _gold() -> int:
	return _levels(func(record: Dictionary) -> bool: return record.medal >= 3)


func _treasures() -> int:
	return Game.total_treasures()


func _animals() -> int:
	return Game.CHARACTERS.filter(func(one: Dictionary) -> bool: return Game.character_earned(one.id)).size()


func _party() -> int:
	return int(Game.save.hub_party)


func _village_coins() -> int:
	return Game.goals._village_coins()


func _all_coins() -> int:
	return Game.LEVELS.filter(func(level: Dictionary) -> bool:
		var found: Vector2i = Game.level_coins(level.id)
		return found.y > 0 and found.x >= found.y).size()


func _challenges() -> int:
	var count := 0
	for level in Game.LEVELS:
		count += Challenges.won(level.id)
	return count


func _gold_challenges() -> int:
	var count := 0
	for level in Game.LEVELS:
		count += Challenges.medals(level.id).count(3)
	return count


func _goals() -> int:
	return Game.goals.done_count()
