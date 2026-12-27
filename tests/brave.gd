extends Node
## Rules, old saves, speeds, separate records and the real title, gate, restart and return paths.

const Brave := preload("res://scripts/brave.gd")
const Enemy := preload("res://scripts/things/enemy.gd")
const Lane := preload("res://scripts/things/ball_lane.gd")
const Boss := preload("res://scripts/things/boss.gd")
const Ring := preload("res://scripts/things/boss_ring.gd")

var _fails := 0
var _stats := {}
var _respawn := Transform3D.IDENTITY


class Flag extends Area3D:
	var order := 0
	var used := false


func _ready() -> void:
	# The rules of buying and unlocking are checked, not the open development build.
	Game.everything_open = false
	_run.call_deferred()


func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	var path := Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_brave_test.json"
	Game.set_process(false)
	Game.save = Game._fresh.duplicate(true)
	Game.in_hub = false
	Game.brave = false
	Game.level_completed.connect(func(stats: Dictionary) -> void: _stats = stats)
	Game.respawn_requested.connect(func(place: Transform3D) -> void: _respawn = place)
	_old_save()
	_rules()
	_speeds()
	_finishes()
	await _screens()
	await _pickups()
	await _edges()
	get_tree().paused = false
	if get_tree().current_scene != self:
		get_tree().current_scene.free()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.save = saved
	Game.brave = false
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	print("RESULT brave: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _old_save() -> void:
	var old := Game._fresh.duplicate(true)
	old.erase("brave")
	old.erase("progress_backup")
	old.levels = {"meadow": {"done": true, "best_time": 100.0, "stars": 1}}
	FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(JSON.stringify(old))
	Game._load()
	_check(Brave.available("meadow") and not Brave.record("meadow").done
			and Game.save.progress_backup.is_empty(), "old save: normal finish opens brave, no brave record or backup")
	_check(not Brave.available("snow") and not Brave.available("moon"), "unfinished and foreign levels stay closed")
	_check(not Game.set_level("snow", true, true) and not Game.set_level("moon", true, true)
			and not Game.set_level("meadow", false, true) and not Game.brave, "invalid starts do not change the mode")
	for bad: Variant in [null, [], "x", {"meadow": 4}, {"meadow": {"done": true, "best_time": NAN}}]:
		Game.save.brave = bad
		_check(not Brave.record("meadow").done, "damaged brave record reads as empty")
	Game.save.brave = {}


func _rules() -> void:
	Game.brave = true
	Game.reset_run()
	Game.start_level()
	_check(Game.max_hearts == 2 and Game.hearts == 2, "two hearts")
	Game.damage()
	var clock := Game.time
	Game._process(Game.REGEN_SECONDS * 2.0)
	_check(Game.hearts == 1 and is_equal_approx(Game.time - clock, Game.REGEN_SECONDS * 2.0), "no regeneration; its run clock still counts game seconds")
	Game.set_paused(true)
	clock = Game.time
	Game._process(2.0)
	_check(Game.time == clock, "pause stops the clock")
	Game.set_paused(false)
	var place := Transform3D(Basis.IDENTITY, Vector3(3, 2, 1))
	Game.set_checkpoint(place, false)
	Game.damage()
	_check(_respawn == place and Game.hearts == 2 and Game.falls == 1, "last heart: checkpoint and two fresh hearts")
	Game.fall_out()
	_check(_respawn == place and Game.hearts == 1 and Game.falls == 2, "fall still returns to the checkpoint")
	Game.falls = Game.SHIELD_FALLS
	_check(Game.assist_offer() == "shield", "fall help still offers the shield")
	Game.accept_assist()
	Game.damage()
	_check(Game.hearts == 1 and not Game.shield, "the shield works as usual")
	var flag := Flag.new()
	add_child(flag)
	flag.add_to_group(&"checkpoints")
	flag.body_entered.connect(func(_body: Node3D) -> void:
		flag.used = true
		Game.set_checkpoint(place, false))
	Game.falls = Game.SKIP_FALLS
	_check(Game.assist_offer() == "skip", "fall help still offers a checkpoint skip")
	Game.accept_assist()
	_check(flag.used and Game.assisted and Game.falls == 0, "checkpoint skip still works")
	flag.free()
	Game.brave = false
	Game.reset_run()
	Game.start_level()
	Game.damage()
	Game._process(Game.REGEN_SECONDS)
	_check(Game.hearts == 3 and Game.max_hearts == 3, "normal hearts and regeneration unchanged")


func _speeds() -> void:
	Game.player = null
	Game.save.level = "meadow"
	var normal := Enemy.new()
	normal.point_b = Vector3.RIGHT * 10.0
	add_child(normal)
	normal.set_physics_process(false)
	Game.brave = false
	normal._patrol(0.01)
	var speed := normal.velocity.x
	Game.brave = true
	normal._patrol(0.01)
	_check(is_equal_approx(normal.velocity.x, speed * 1.2), "beetle movement is twenty percent faster")
	normal._turn_back()
	_check(normal._pause == Enemy.TURN_PAUSE, "turn pauses keep their timing")
	normal.free()
	for mode: bool in [false, true]:
		Game.brave = mode
		var lane := Lane.new()
		lane.setup(Vector3.ZERO, Vector3.FORWARD * 20.0, 5.0, 4.0)
		add_child(lane)
		_check(is_equal_approx(lane.speed, 6.0 if mode else 5.0) and lane.period == 4.0
				and lane.PEEK_TIME == 1.1, "rolling speed changes alone; normal timing stays")
		lane.free()
	Game.brave = true
	Game.save.level = "forest"
	_check(is_equal_approx(Game.danger_speed(), 1.1) and Boss.AIM_LOCK >= Boss.MARK_MIN
			and Boss.DIZZY_TIME[2] == 3.6, "forest: ten percent, full warning and hit windows")
	Game.brave = false
	_check(Game.danger_speed() == 1.0, "normal speed is exactly the old speed")
	var boss := Boss.new()
	boss.arena_radius = 100.0
	add_child(boss)
	boss.set_physics_process(false)
	var target := Node3D.new()
	add_child(target)
	target.position = Vector3.FORWARD * 20.0
	for mode: bool in [false, true]:
		Game.brave = mode
		boss.global_position = Vector3.ZERO
		boss.state = Boss.State.CHARGE
		boss._aim = Vector3.FORWARD
		boss._run(target, 0.1)
		_check(is_equal_approx(-boss.position.z, 1.1 if mode else 1.0), "boss charge uses only the slight speed increase")
		boss.state = Boss.State.WARN_CHARGE
		boss._age = Boss.CHARGE_WARN[0] - 0.01
		boss._run(target, 0.1)
		_check(boss.state == Boss.State.WARN_CHARGE, "full charge warning in either mode")
		boss.state = Boss.State.DIZZY
		boss._age = Boss.DIZZY_TIME[0] - 0.01
		boss._run(target, 0.1)
		_check(boss.state == Boss.State.DIZZY, "full dizzy window in either mode")
		var ring := Ring.new()
		add_child(ring)
		ring.set_physics_process(false)
		var radius: float = ring.radius
		ring._physics_process(0.1)
		_check(is_equal_approx(ring.radius - radius, Ring.SPEED * (1.1 if mode else 1.0) * 0.1), "boss moving hazard uses the same slight factor")
		ring.free()
	boss.free()
	target.free()


func _finishes() -> void:
	Game.save.brave = {}
	Game.save.goals = {}
	Game.save.bank = 0
	Game.save.best_time = 99.0
	Game.save.best_friends = 2
	for entry in Game.LEVELS:
		Game.save.levels[entry.id] = {"done": true, "best_time": 99.0, "best_friends": 2, "medal": 2, "stars": 3, "treasures": 0}
	var normal: Dictionary = Game.save.levels.duplicate(true)
	Game.ghost._best = {"sentinel": true}
	Game.ghost._best_level = "meadow"
	var keeping: bool = Game.ghost.keep_files
	Game.ghost.keep_files = true
	var ghost_path: String = Game.ghost.path_of("meadow")
	var bytes := PackedByteArray([1, 2, 3, 4])
	FileAccess.open(ghost_path, FileAccess.WRITE).store_buffer(bytes)
	var paid := 0
	for entry in Game.LEVELS:
		Game.save.level = entry.id
		Game.brave = true
		for seconds: float in [80.0, 90.0, 70.0]:
			Game.reset_run()
			Game.start_level()
			Game.time = seconds
			Game.complete_level()
			if seconds == 80.0:
				paid += Brave.REWARD
			Game.complete_level()
			_check(Game.save.bank == paid, "first brave finish pays once per level, also after repeated finish calls")
		_check(Brave.record(entry.id).done and Brave.record(entry.id).best_time == 70.0, "own finish and best time: " + entry.id)
	_check(Game.save.levels == normal and Game.save.best_time == 99.0 and Game.save.best_friends == 2,
			"normal stars, medals, times and friends stay untouched")
	_check(_stats.brave and _stats.medal == 0 and _stats.stars == 0 and not _stats.new_best
			and Game.ghost._best == {"sentinel": true}, "brave result cannot replace the normal ghost")
	_check(FileAccess.get_file_as_bytes(ghost_path) == bytes, "normal ghost file stays byte for byte")
	Game.ghost.keep_files = keeping
	Game.ghost.forget()
	Game.save.brave = {}
	Game._load()
	_check(Brave.record("meadow").best_time == 70.0, "brave progress comes back from disk")


func _hud() -> CanvasLayer:
	return get_tree().current_scene.get_node("Hud")


func _frames(count := 12) -> void:
	for i in count:
		await get_tree().physics_frame


func _screens() -> void:
	Game.brave = false
	Game.in_hub = false
	Game.skip_title = false
	Game.save.level = "meadow"
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await _frames()
	_check(_hud().brave_view.title_button.visible and _hud().brave_view.title_button.text == "Cesur tamam", "title card shows the choice and done mark")
	_hud().brave_view.title_button.pressed.emit()
	await _frames()
	_check(Game.brave and Game.is_playing() and Game.hearts == 2, "title card starts brave")
	_check(_hud().time_label.text.contains(_hud().tr("Cesur mod")) and not Game.ghost._recording, "in-play mark, normal ghost asleep")
	Game.save.show_clock = false
	_hud()._refresh_settings()
	_check(_hud().time_label.is_visible_in_tree() and _hud().time_label.text == "Cesur mod", "brave mark stays when the clock is hidden")
	Game.save.show_clock = true
	_hud()._refresh_settings()
	var challenges: Node3D = get_tree().current_scene.get_node("Level/Challenges")
	challenges.start(0)
	challenges.posts[0].hit(Game.player, &"attack")
	await _frames(2)
	_check(challenges.running == -1, "touch and attack cannot wake a brave challenge")
	var before: Dictionary = Game.save.challenges.duplicate(true)
	Game.player.global_position = challenges.posts[0].global_position
	await _frames(3)
	_check(challenges.running == -1 and Game.save.challenges == before, "touching a post does not start or pay a challenge")
	var challenge_hud: CanvasLayer = get_tree().current_scene.get_node("ChallengeHud")
	_check(challenge_hud.goal_label.text == "Cesur modda dinleniyor", "sleeping post has a short hint")
	Game.set_paused(true)
	Game.restart_level()
	await _frames()
	_check(Game.brave and Game.hearts == 2 and Game.is_playing(), "restart keeps brave, also from pause")
	Game.enter_hub()
	await _frames()
	_check(not Game.brave and Game.in_hub and Game.max_hearts == 3, "village ends brave")
	_hud().show_gate("meadow")
	_check(_hud().brave_view.gate_button.visible, "gate card offers brave")
	var portal: Node3D = get_tree().current_scene.get_node("Level").portals[0]
	_hud().brave_view.gate_button.pressed.emit()
	portal._enter()
	_check(Game.brave, "the ring cannot override a card choice on the same tick")
	await _frames()
	_check(Game.brave and not Game.in_hub, "gate choice starts brave")
	Game.set_level("meadow")
	await _frames()
	_check(not Game.brave and Game.state == Game.State.TITLE and Game.max_hearts == 3, "return to title ends brave")
	Game.set_level("meadow", true)
	await _frames()
	_check(not Game.brave and Game.max_hearts == 3 and Game.ghost._recording, "normal run still records the normal ghost")
	challenges = get_tree().current_scene.get_node("Level/Challenges")
	challenges.start(0)
	_check(challenges.running == 0, "normal challenges still start")


func _open(brave: bool, id := "meadow") -> void:
	Game.set_level(id, true, brave)
	await _frames()


## What is picked up in a brave run, and what stays as it was.
func _pickups() -> void:
	Game.save = Game._fresh.duplicate(true)
	Game.save.levels = {"meadow": {"done": true, "best_time": 100.0, "stars": 1, "treasures": 1}}
	Game.save.level_coins = {"meadow": [3, 90]}
	Game.goals.fill()
	var goals: String = JSON.stringify(Game.save.goals)
	await _open(true)
	var level: Node = get_tree().current_scene.get_node("Level")
	var treasures: Array = level.find_children("*", "Area3D", true, false).filter(
			func(node: Node) -> bool: return node.get_script() == load("res://scripts/things/treasure.gd"))
	_check(treasures.size() == 3 and treasures.all(func(one: Node) -> bool: return one.ghost == one.visible and not one.monitoring),
			"brave: only found treasures show, none can be picked up")
	_check(not Game.collect_treasure(1) and Game.level_record("meadow").treasures == 1, "brave: no treasure is noted")
	Game.add_coins(7)
	var cage: Node = level.find_children("*", "StaticBody3D", true, false).filter(
			func(node: Node) -> bool: return node.get_script() == load("res://scripts/things/cage.gd"))[0]
	cage.hit(Game.player, &"attack")
	_check(Game.save.bank == 7 and Game.coins == 7 and Game.friends_rescued == 1, "brave: coins go into the wallet, friends count in the run")
	var compass: Node = get_tree().current_scene.find_children("*", "CanvasLayer", true, false).filter(
			func(node: Node) -> bool: return node.get_script() == load("res://scripts/compass.gd"))[0]
	var next: Array = compass.missing()
	_check(next.is_empty() or next[0] != "treasure", "brave: the compass does not send to a sleeping treasure")
	# Dance and photo work as in a normal run.
	var moves: RefCounted = Game.player.get(&"_model").get(&"moves")
	await _frames(150)
	_check(Game.player.get(&"_model").perform("wave"), "brave: a dance starts")
	await _frames(4)
	_check(Game.dance == "wave", "brave: dancing")
	Game.set_paused(true)
	await _frames(4)
	_hud().open_photo()
	await _frames(30)
	_check(_hud()._overlay == "photo" and _hud().photo_view.visible, "brave: the photo mode opens")
	_hud().close_overlay()
	await _frames(4)
	_check(Game.brave and _hud()._overlay == "" and moves != null, "brave: back to the pause, still brave")
	Game.set_paused(false)
	await _frames(4)
	_check(Game.save.levels.meadow == {"done": true, "best_time": 100.0, "stars": 1, "treasures": 1}
			and Game.save.level_coins == {"meadow": [3, 90]} and JSON.stringify(Game.save.goals) == goals,
			"brave: level record, level coins and goals as before")
	Game.complete_level()
	_check(Game.save.levels.meadow.treasures == 1 and Game.save.level_coins == {"meadow": [3, 90]}
			and Game.save.bank == 7 + Brave.REWARD and Game.save.levels.meadow.get("best_friends", 0) == 0,
			"brave finish: nothing lost, nothing twice")
	await _open(false)
	treasures = get_tree().current_scene.get_node("Level").find_children("*", "Area3D", true, false).filter(
			func(node: Node) -> bool: return node.get_script() == load("res://scripts/things/treasure.gd"))
	_check(treasures.all(func(one: Node) -> bool: return one.visible and (one.ghost or one.monitoring)),
			"normal run afterwards: the treasures are there to be found")


## The faster beetles of a brave run turn at edges as before, in every level.
func _edges() -> void:
	for entry in Game.LEVELS:
		Game.save.levels[entry.id] = {"done": true, "best_time": 99.0}
	var script := load("res://scripts/things/enemy.gd")
	for entry in Game.LEVELS:
		await _open(true, entry.id)
		var beetles: Array = get_tree().current_scene.get_node("Level").find_children("*", "CharacterBody3D", true, false).filter(
				func(node: Node) -> bool: return node.get_script() == script)
		if beetles.is_empty():
			continue
		# The player is away, so every beetle walks on the test's ticks only.
		var away: Node3D = Game.player
		Game.player = null
		var fallen := {}
		for beetle: Node in beetles:
			beetle.set_physics_process(false)
		for i in 900:
			await get_tree().physics_frame
			for beetle: Node3D in beetles:
				beetle._patrol(get_physics_process_delta_time())
				var low: float = minf(beetle.point_a.y, beetle.point_b.y)
				if beetle.global_position.y < low - 0.6:
					fallen[beetle] = true
		Game.player = away
		_check(fallen.is_empty(), "%s: %d beetles stay on their ground at brave speed" % [entry.id, beetles.size()])


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1
