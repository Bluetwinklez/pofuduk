extends Node
## Optional goals of the notice board in the village: always three, taken from POOL by what the
## player has not done yet. A finished one pays coins, puts a stamp on the board and makes room for
## a new one. Nothing runs out and nothing is lost by ignoring them. Child of the Game autoload.
##
## Goals start with the first visit to the village (the board calls fill()). State in the save:
## Game.save.goals = {active: [{key, kind, level, animal, progress, start}], done: finished so far,
## seen: keys of finished repeatable goals, next: place in POOL where the next search starts}.

signal changed
signal completed(goal: Dictionary, coins: int)
signal wish_changed

const Challenges := preload("res://scripts/things/challenge_list.gd")
const ACTIVE := 3
const WISH_REWARD := 40
## Everything there is to choose from, in the order it is offered.
## task: text on the board (%d = need, %s = animal). coins: reward. need: how often.
## open: method that says whether the goal makes sense for a level now.
## done: method that says whether it is reached; `on` is the event after which it is asked.
## each: "level" = one for every level, "animal" = for every level and free animal, "" = one.
## again: may come back after everything else was done.
const POOL: Array[Dictionary] = [
	{"kind": "finish", "task": "Bölümü bitir", "coins": 30, "each": "level", "open": "_not_finished", "on": "finish", "done": "_always"},
	{"kind": "treasure", "task": "Bir gizli hazine bul", "coins": 40, "each": "level", "open": "_treasure_left", "on": "treasure", "done": "_always"},
	{"kind": "stomps", "task": "%d böceğin üstünde zıpla", "coins": 40, "need": 4, "each": "level", "open": "_always_open", "on": "stomp", "done": "_enough_stomps", "again": true},
	{"kind": "friends", "task": "5 dostu tek koşuda kurtar", "coins": 60, "each": "level", "open": "_friends_left", "on": "finish", "done": "_all_friends"},
	{"kind": "animal", "task": "%s ile bitir", "coins": 40, "each": "animal", "open": "_finished", "on": "finish", "done": "_right_animal", "again": true},
	{"kind": "silver", "task": "Gümüş süreyi geç", "coins": 60, "each": "level", "open": "_silver_left", "on": "finish", "done": "_silver_time"},
	{"kind": "unhurt", "task": "Hiç kalp kaybetmeden bitir", "coins": 70, "each": "level", "open": "_finished", "on": "finish", "done": "_not_hurt", "again": true},
	{"kind": "village", "task": "%d gizli altın bul", "coins": 30, "need": 5, "each": "", "open": "_village_left", "on": "village", "done": "_village_found"},
	{"kind": "coins", "task": "Bütün paraları topla", "coins": 80, "each": "level", "open": "_coins_left", "on": "coins", "done": "_all_coins"},
	{"kind": "gold", "task": "Altın süreyi geç", "coins": 80, "each": "level", "open": "_gold_left", "on": "finish", "done": "_gold_time"},
	{"kind": "challenge", "task": "Bir meydan okuma kazan", "coins": 40, "each": "level", "open": "_challenge_left", "on": "challenge", "done": "_always"},
	{"kind": "photo", "task": "Bir fotoğraf çek", "coins": 30, "each": "", "open": "_always_open", "on": "photo", "done": "_always", "again": true},
	{"kind": "dance", "task": "Köylülerle dans et", "coins": 30, "each": "", "open": "_always_open", "on": "dance", "done": "_always", "again": true},
]
## How many coins the village hides (level_hub.gd, coin_places()).
const VILLAGE_COINS := 20
## Upward speed after which a beetle that has just been beaten counts as jumped on.
const BOUNCE_SPEED := 6.0

## The run that is played now.
var hurt := false
var stomps := 0
## Coins of the level: placed ones, in crates, from beetles and the boss. 0 = not in a level.
var coins_there := 0
var wish_date_source: Callable = func() -> String: return Time.get_date_string_from_system()

var _hearts := 0
var _wish_stomps := 0
var _beetles: Array[Node] = []
var _stats := {}
## Messages from the finish: the result screen covers them, so they come with the next scene.
var _late: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	set_physics_process(false)
	Game.state_changed.connect(_on_state_changed)
	Game.hearts_changed.connect(_on_hearts_changed)
	Game.coins_changed.connect(_on_coins_changed)
	Game.seconds_changed.connect(func(_seconds: int) -> void: daily_wish())
	Game.level_completed.connect(_on_level_completed)
	Game.treasure_collected.connect(func(_index: int, _count: int) -> void: _check("treasure"))
	Game.photo_taken.connect(_check.bind("photo"))
	Game.villagers_danced.connect(_check.bind("dance"))
	# A village coin is noted in the save right after it is paid.
	Game.bank_changed.connect(func(_bank: int) -> void:
		if Game.in_hub:
			_check.call_deferred("village"))


# --- Asked by the board -------------------------------------------------------------------------

func active() -> Array:
	return _state().active


## Finished goals so far: the stamps on the board.
func done_count() -> int:
	return _state().done


## The latest offered date is also the high-water mark. An older date can't replace the wish
## or clear its paid flag. Only the local calendar date participates.
func daily_wish(start := false) -> Dictionary:
	var saved := clean_wish(Game.save.daily_wish)
	if saved.is_empty() and not start:
		return {}
	var today: String = wish_date_source.call()
	var previous: String = saved.get("date", "")
	if today <= previous:
		return saved if today == previous else {}
	if not _valid_date(today):
		return {}
	var goal := _pick_wish(int(today.replace("-", "")))
	if goal.is_empty():
		return {}
	saved = {"date": today, "goal": goal, "paid": false}
	_wish_stomps = 0
	Game.save.daily_wish = saved
	Game._save()
	if goal.kind == "stomps" and not _beetles.is_empty():
		set_physics_process(true)
	return saved.duplicate(true)


func _pick_wish(seed: int) -> Dictionary:
	var board: Array = active().map(func(goal: Dictionary) -> String: return goal.key)
	var fallback: Dictionary = {}
	for step: int in POOL.size():
		var entry: Dictionary = POOL[(seed + step) % POOL.size()]
		var goal := _offer(entry, {"done": seed, "seen": board})
		if goal.is_empty():
			goal = _offer(entry, {"done": seed, "seen": []})
		if goal.is_empty():
			continue
		if goal.key not in board:
			return goal
		if fallback.is_empty():
			fallback = goal
	return fallback


static func clean_wish(value: Variant) -> Dictionary:
	if not value is Dictionary or not _valid_date(value.get("date")) or not value.get("paid") is bool:
		return {}
	var goal: Variant = value.get("goal")
	if not goal is Dictionary:
		return {}
	for key: String in ["kind", "level", "animal"]:
		if not goal.get(key) is String:
			return {}
	var entry := pool_entry(goal.kind)
	if entry.is_empty() or (goal.level == "") != (entry.each == ""):
		return {}
	if not goal.level.is_empty() and not Game._level_exists(goal.level):
		return {}
	if (goal.animal != "") != (entry.each == "animal"):
		return {}
	if not goal.animal.is_empty() and Game.character_name(goal.animal).is_empty():
		return {}
	return {"date": value.date, "paid": value.paid, "goal": {
		"key": ":".join([goal.kind, goal.level, goal.animal]), "kind": goal.kind,
		"level": goal.level, "animal": goal.animal, "progress": clampi(_int(goal.get("progress")), 0, 10000),
		"start": clampi(_int(goal.get("start")), 0, VILLAGE_COINS - 1) if goal.kind == "village" else 0,
	}}


static func _valid_date(date: Variant) -> bool:
	if not date is String or date.length() != 10 or date[4] != "-" or date[7] != "-":
		return false
	var year: int = date.substr(0, 4).to_int()
	var month: int = date.substr(5, 2).to_int()
	var day: int = date.substr(8, 2).to_int()
	if year < 1 or month < 1 or month > 12 or day < 1 or date != "%04d-%02d-%02d" % [year, month, day]:
		return false
	var days: Array[int] = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if month == 2 and year % 4 == 0 and (year % 100 != 0 or year % 400 == 0):
		return day <= 29
	return day <= days[month - 1]


static func pool_entry(kind: String) -> Dictionary:
	for entry in POOL:
		if entry.kind == kind:
			return entry
	return {}


static func reward(goal: Dictionary) -> int:
	return pool_entry(goal.kind).coins


## Where the goal is played.
static func place_name(goal: Dictionary) -> String:
	return Game.tr(Game.HUB.name) if goal.level == "" else Game.level_name(goal.level)


static func task_text(goal: Dictionary) -> String:
	var entry := pool_entry(goal.kind)
	if entry.has("need"):
		return Game.tr(entry.task) % _need(goal)
	return Game.tr(entry.task) % Game.character_name(goal.animal) if goal.animal != "" else Game.tr(entry.task)


## "2/5" for goals that are counted, otherwise "".
static func progress_text(goal: Dictionary) -> String:
	if goal.kind == "coins":
		var found: Vector2i = Game.level_coins(goal.level)
		return "%d/%d" % [found.x, found.y] if found.y > 0 else ""
	if not pool_entry(goal.kind).has("need"):
		return ""
	return "%d/%d" % [mini(int(goal.progress), _need(goal)), _need(goal)]


## Throws out goals that no longer make sense and fills the free places. Called when the board is built.
func fill() -> void:
	var state := _state()
	var before := JSON.stringify(state)
	var kept := []
	for goal: Dictionary in state.active:
		if call(pool_entry(goal.kind).open, goal.level):
			kept.append(goal)
	state.active = kept
	_draw(state)
	if JSON.stringify(state) != before:
		_store(state)
		Game._save()
		changed.emit()


# --- Choosing -----------------------------------------------------------------------------------

func _draw(state: Dictionary) -> void:
	while state.active.size() < ACTIVE:
		var goal := _next(state)
		if goal.is_empty() and not state.seen.is_empty():
			# Nothing new is left: the kinds that are not on the board start over.
			var shown: Array = state.active.map(func(other: Dictionary) -> String: return other.kind)
			state.seen = state.seen.filter(func(key: String) -> bool: return key.get_slice(":", 0) in shown)
			goal = _next(state)
		if goal.is_empty():
			return
		state.active.append(goal)


## The next kind of POOL, not on the board yet, that has something to offer.
func _next(state: Dictionary) -> Dictionary:
	for i in POOL.size():
		var at: int = (int(state.next) + i) % POOL.size()
		var kind: String = POOL[at].kind
		if state.active.any(func(goal: Dictionary) -> bool: return goal.kind == kind):
			continue
		var goal := _offer(POOL[at], state)
		if not goal.is_empty():
			state.next = (at + 1) % POOL.size()
			return goal
	return {}


## The first level (repeatable goals: another one each time) where this kind makes sense.
func _offer(entry: Dictionary, state: Dictionary) -> Dictionary:
	if entry.each == "":
		var alone := _make(entry, "", "")
		# A photo or a dance takes seconds: once done it waits its turn like the others, or it would
		# come back at once when nothing else is new and pay again and again.
		var done_before: bool = entry.on in ["photo", "dance"] and state.seen.has(alone.key)
		return alone if not done_before and call(entry.open, "") else {}
	var animals: Array[String] = [""]
	if entry.each == "animal":
		animals.clear()
		for character in Game.CHARACTERS:
			if Game.character_earned(character.id) and character.id != Game.character_id():
				animals.append(character.id)
	var first: int = state.done if entry.get("again", false) else 0
	for i in Game.LEVELS.size() * animals.size():
		var level: String = Game.LEVELS[(first + i) % Game.LEVELS.size()].id
		var animal: String = animals[(first + i % Game.LEVELS.size() + i / Game.LEVELS.size()) % animals.size()]
		var goal := _make(entry, level, animal)
		if Game.level_unlocked(level) and call(entry.open, level) and not state.seen.has(goal.key):
			return goal
	return {}


func _make(entry: Dictionary, level: String, animal: String) -> Dictionary:
	return {"key": ":".join([entry.kind, level, animal]), "kind": entry.kind, "level": level, "animal": animal,
		"progress": 0, "start": _village_coins() if entry.kind == "village" else 0}


# --- State in the save --------------------------------------------------------------------------

## A checked copy: whatever an old or damaged save holds, the fields are there and of the right kind.
func _state() -> Dictionary:
	var stored: Variant = Game.save.get("goals")
	var from: Dictionary = stored if stored is Dictionary else {}
	var state := {"active": [], "done": maxi(_int(from.get("done")), 0), "seen": [], "next": posmod(_int(from.get("next")), POOL.size())}
	var seen: Variant = from.get("seen")
	if seen is Array:
		for key: Variant in seen:
			state.seen.append(str(key))
	var list: Variant = from.get("active")
	if list is Array:
		for item: Variant in list:
			if not item is Dictionary or pool_entry(str(item.get("kind"))).is_empty() or state.active.size() >= ACTIVE:
				continue
			var level := str(item.get("level", ""))
			var animal := str(item.get("animal", ""))
			if (level == "") != (pool_entry(item.kind).each == "") or (level != "" and not Game._level_exists(level)):
				continue
			if (animal == "") != (pool_entry(item.kind).each != "animal") or (animal != "" and Game.character_name(animal) == ""):
				continue
			state.active.append({"key": ":".join([item.kind, level, animal]), "kind": str(item.kind), "level": level, "animal": animal,
				"progress": _int(item.get("progress")), "start": _int(item.get("start"))})
	return state


static func _int(value: Variant) -> int:
	return int(value) if value is float or value is int else 0


func _store(state: Dictionary) -> void:
	Game.save.goals = state


# --- Following the run --------------------------------------------------------------------------

func _on_state_changed(state: int) -> void:
	if state == Game.State.PLAYING and not _late.is_empty():
		_tell_late.call_deferred()
	# Brave runs count for no goal and leave the coins of the level alone.
	if state == Game.State.TITLE or Game.in_hub or Game.brave:
		_leave_run()
	elif state == Game.State.PLAYING and Game.time == 0.0:
		_start_run()
	elif state == Game.State.WON:
		set_physics_process(false)


## Another progress was put in place: nothing of the old one is told any more.
func forget_messages() -> void:
	_late.clear()
	_wish_stomps = 0


func _tell_late() -> void:
	for text in _late:
		Game.toast.emit(text)
	_late.clear()


func _leave_run() -> void:
	coins_there = 0
	_beetles.clear()
	set_physics_process(false)


func _start_run() -> void:
	_leave_run()
	hurt = false
	stomps = 0
	_wish_stomps = 0
	_hearts = Game.max_hearts
	if not is_instance_valid(Game.player) or Game.player.get_parent() == null:
		return
	var beetle: Script = load("res://scripts/things/enemy.gd")
	var crate: Script = load("res://scripts/things/crate.gd")
	var field: Script = load("res://scripts/things/coin_field.gd")
	var boss: Script = load("res://scripts/things/boss.gd")
	for node in Game.player.get_parent().find_children("*", "Node3D", true, false):
		match node.get_script():
			null:
				continue
			beetle:
				_beetles.append(node)
				coins_there += 1
			crate:
				coins_there += node.coins
			field:
				coins_there += node.multimesh.instance_count
			boss:
				coins_there += boss.REWARD_COINS
	Game.note_level_coins(Game.coins, coins_there)
	var wish := daily_wish()
	var goal: Dictionary = wish.get("goal", {})
	var wish_stomps: bool = not wish.get("paid", false) and goal.get("kind") == "stomps" and goal.level == Game.level_id()
	set_physics_process(_active_of("stomp").size() > 0 or wish_stomps)


func _on_hearts_changed(hearts: int, _most: int) -> void:
	if hearts < _hearts:
		hurt = true
	_hearts = hearts


func _on_coins_changed(count: int) -> void:
	if Game.in_hub or Game.brave or coins_there == 0:
		return
	Game.note_level_coins(count, coins_there)
	_check("coins")


func _on_level_completed(stats: Dictionary) -> void:
	if stats.get("brave", false):
		return
	_stats = stats
	_check("finish")
	_stats = {}


## Only while a goal asks for it: beetles beaten since the last tick, with the player thrown up.
func _physics_process(_delta: float) -> void:
	if not Game.is_playing() or not is_instance_valid(Game.player):
		return
	for i in range(_beetles.size() - 1, -1, -1):
		var beetle := _beetles[i]
		if not is_instance_valid(beetle):
			_beetles.remove_at(i)
		elif beetle.defeated:
			_beetles.remove_at(i)
			if Game.player.velocity.y > BOUNCE_SPEED and beetle.global_position.distance_to(Game.player.global_position) < 2.5:
				stomps += 1
				_note_progress("stomps", stomps)
				_check("stomp")


## The active goals of this level that wait for an event.
func _active_of(event: String) -> Array:
	return active().filter(func(goal: Dictionary) -> bool:
		return pool_entry(goal.kind).on == event and goal.level == ("" if Game.in_hub else Game.level_id()))


## The best try is remembered and shown on the board.
func _note_progress(kind: String, count: int) -> void:
	var state := _state()
	for goal: Dictionary in state.active:
		if goal.kind == kind and goal.level in ["", Game.level_id()]:
			goal.progress = maxi(goal.progress, count)
	_store(state)


func _check(event: String) -> void:
	_check_wish(event)
	if event == "village" and _active_of(event).size() > 0:
		_note_progress("village", _village_coins() - int(_active_of(event)[0].start))
		changed.emit()
	# Only what was on the board before: a goal drawn now waits for the next time.
	for goal: Dictionary in _active_of(event):
		if call(pool_entry(goal.kind).done, goal):
			_complete(goal)


func _check_wish(event: String) -> void:
	if Game.brave or Game.state == Game.State.TITLE:
		return
	var wish := daily_wish()
	if wish.is_empty() or wish.paid:
		return
	var goal: Dictionary = wish.goal
	var entry := pool_entry(goal.kind)
	if entry.on != event or goal.level != ("" if Game.in_hub else Game.level_id()):
		return
	if event == "stomp":
		_wish_stomps += 1
	var reached: bool = _wish_stomps >= _need(goal) if event == "stomp" else call(entry.done, goal)
	if reached:
		wish.paid = true
		Game.save.daily_wish = wish
		Game.reward_coins(WISH_REWARD)
		wish_changed.emit()
	elif goal.kind in ["stomps", "village"]:
		var progress: int = _wish_stomps if goal.kind == "stomps" else _village_coins() - int(goal.start)
		if progress > int(goal.progress):
			goal.progress = progress
			Game.save.daily_wish = wish
			Game._save()
			wish_changed.emit()


func _complete(goal: Dictionary) -> void:
	var state := _state()
	state.active = state.active.filter(func(other: Dictionary) -> bool: return other.key != goal.key)
	state.done += 1
	state.seen.append(goal.key)
	_draw(state)
	_store(state)
	var coins := reward(goal)
	Sfx.play(&"friend", 1.2)
	# The closing star is drawn by the HUD.
	var text := tr("Hedef tamam: +%d altın ★") % coins
	if Game.state == Game.State.WON:
		_late.append(text)
	else:
		Game.toast.emit(text)
	Game.reward_coins(coins)
	completed.emit(goal, coins)
	changed.emit()


# --- Rules: does the goal make sense? -----------------------------------------------------------

func _always_open(_level: String) -> bool:
	return true


func _finished(level: String) -> bool:
	return Game.level_record(level).done


func _not_finished(level: String) -> bool:
	return not _finished(level)


func _treasure_left(level: String) -> bool:
	return Game.level_treasures(level) < Game.TREASURES_PER_LEVEL


func _friends_left(level: String) -> bool:
	return int(Game.level_record(level).stars) & Game.STAR_FRIENDS == 0


func _silver_left(level: String) -> bool:
	return _finished(level) and int(Game.level_record(level).medal) < 2


func _gold_left(level: String) -> bool:
	return int(Game.level_record(level).medal) == 2


func _coins_left(level: String) -> bool:
	var found: Vector2i = Game.level_coins(level)
	return _finished(level) and (found.y == 0 or found.x < found.y)


## A challenge of the level that was never won (told by things/challenges.gd after a win).
func _challenge_left(level: String) -> bool:
	return Challenges.won(level) < Challenges.of(level).size()


func _village_coins() -> int:
	var count := 0
	for i in VILLAGE_COINS:
		count += int(Game.has_hub_coin(i))
	return count


func _village_left(_level: String) -> bool:
	return _village_coins() < VILLAGE_COINS


# --- Rules: is it reached? ----------------------------------------------------------------------

## How many are asked for; in the village never more than are left.
static func _need(goal: Dictionary) -> int:
	var need: int = pool_entry(goal.kind).need
	return mini(need, VILLAGE_COINS - int(goal.start)) if goal.kind == "village" else need


func _always(_goal: Dictionary) -> bool:
	return true


func _enough_stomps(goal: Dictionary) -> bool:
	return stomps >= _need(goal)


func _all_friends(_goal: Dictionary) -> bool:
	return int(_stats.get("stars", 0)) & Game.STAR_FRIENDS != 0


func _right_animal(goal: Dictionary) -> bool:
	return Game.character_id() == goal.animal


func _silver_time(_goal: Dictionary) -> bool:
	return int(_stats.get("medal", 0)) >= 2


func _gold_time(_goal: Dictionary) -> bool:
	return int(_stats.get("medal", 0)) >= 3


func _not_hurt(_goal: Dictionary) -> bool:
	return not hurt


func _village_found(goal: Dictionary) -> bool:
	return _village_coins() - int(goal.start) >= _need(goal)


func _all_coins(_goal: Dictionary) -> bool:
	return coins_there > 0 and Game.coins >= coins_there
