extends "res://tests/palm_bot.gd"
## Sea splash on Palm Island: once per fall over the sea, none on the route or in Meadow,
## and Fx.water_y resets when leaving the level.

const Fx := preload("res://scripts/fx.gd")
const MeadowScript := preload("res://scripts/level.gd")

var _watching_splashes := false
var _splash_starts := 0
var _splash_height := -INF
var _last_splash_vis: Array[bool] = []


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var old_path := Game.SAVE_PATH
	Game.SAVE_PATH = "user://z_splash_test.json"
	Game.save = Game._fresh.duplicate(true)
	Game.save.character = "chick"
	Game.in_hub = false
	Game.brave = false
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)

	await _test_sea_drop()
	# The whole route takes too long with a screen on a slow renderer; headless covers it.
	if DisplayServer.get_name() == "headless":
		await _test_palm_route()
	await _test_meadow_fall()
	await _test_main_flow()

	_release()
	Game.erase_save_files()
	Game.SAVE_PATH = old_path
	Game.save = saved
	print("RESULT z_splash: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _physics_process(_delta: float) -> void:
	if _watching_splashes:
		_record_splashes()


func _test_sea_drop() -> void:
	await _setup_scene("palm", LevelScript)
	_check(is_equal_approx(Fx.water_y, -1.374), "palm sets Fx.water_y to sea level")
	_check(_live_splash_count() == 0, "splash emitters idle after warm-up")

	var cam: Camera3D = null
	var draws_with := -1
	var draws_without := -1
	if DisplayServer.get_name() != "headless":
		cam = Camera3D.new()
		cam.fov = 55.0
		add_child(cam)
		cam.global_position = Vector3(-20.0, 2.5, 6.0)
		cam.look_at(Vector3(-20.0, -1.374, 0.0))

	var next_before: int = Fx._next.get(&"splash", 0)
	_reset_splash_watch(true)
	_p.velocity = Vector3.ZERO
	_p.global_position = Vector3(-20.0, 0.5, 0.0)
	var start_respawns := _respawns
	for i in 180:
		await _ticks(1)
		if cam != null and draws_with < 0 and _live_splash_count() > 0:
			# The same frozen frame with and without the splash and its ring.
			await _ticks(3)
			get_tree().paused = true
			draws_with = await _draw_calls()
			var hidden: Array = []
			for kind: StringName in [&"splash", &"ring"]:
				for emitter: CPUParticles3D in Fx._emitters.get(kind, []):
					if emitter.visible:
						emitter.hide()
						hidden.append(emitter)
			draws_without = await _draw_calls()
			for emitter: CPUParticles3D in hidden:
				emitter.show()
			get_tree().paused = false
		if _respawns > start_respawns:
			break
	_record_splashes()
	_watching_splashes = false
	_check(absf(_splash_height + 1.105) < 0.02,
		"the splash sits on the raised sea by the island: %.3f" % _splash_height)
	_check(_respawns == start_respawns + 1, "sea drop reached fall_out")
	_check(_splash_starts == 1 and int(Fx._next.get(&"splash", 0)) != next_before,
		"exactly one splash emitter started before fall_out: %d" % _splash_starts)
	if cam != null:
		print("info  draw calls without splash: %d, with: %d" % [draws_without, draws_with])
		_check(draws_with >= 0 and draws_with - draws_without <= 2, "a splash adds at most 2 draw calls")
		cam.queue_free()

	# Wait for the emitter to finish, then confirm the splash re-arms after respawning above water.
	for i in 60:
		if _live_splash_count() == 0:
			break
		await _ticks(1)
	var next_rearm: int = Fx._next.get(&"splash", 0)
	_reset_splash_watch(true)
	_p.velocity = Vector3.ZERO
	_p.global_position = Vector3(-20.0, 0.5, 0.0)
	start_respawns = _respawns
	for i in 180:
		await _ticks(1)
		if _respawns > start_respawns:
			break
	_record_splashes()
	_watching_splashes = false
	_check(_respawns == start_respawns + 1 and _splash_starts == 1 and int(Fx._next.get(&"splash", 0)) != next_rearm,
		"splash re-arms after returning above water: %d" % _splash_starts)

	await _teardown_scene()
	_check(Fx.water_y == -INF, "after leaving palm Fx.water_y == -INF")


func _test_palm_route() -> void:
	await _setup_scene("palm", LevelScript)
	_respawns = 0
	var next_before: int = Fx._next.get(&"splash", 0)
	_reset_splash_watch(true)
	var ok := await _main_way()
	_record_splashes()
	_watching_splashes = false
	_check(ok and Game.state == Game.State.WON, "full palm_run bot route completed")
	_check(_respawns == 0, "palm_run bot route had no falls")
	_check(_splash_starts == 0 and int(Fx._next.get(&"splash", 0)) == next_before,
		"palm_run bot route gave 0 splashes: %d" % _splash_starts)
	await _teardown_scene()
	_check(Fx.water_y == -INF, "after leaving palm route Fx.water_y == -INF")


func _test_meadow_fall() -> void:
	await _setup_scene("meadow", MeadowScript)
	_check(Fx.water_y == -INF, "meadow keeps Fx.water_y == -INF")
	var next_before: int = Fx._next.get(&"splash", 0)
	_reset_splash_watch(true)
	_p.velocity = Vector3.ZERO
	_p.global_position = Vector3(-35.0, 0.0, 0.0)
	var start_respawns := _respawns
	for i in 180:
		await _ticks(1)
		if _respawns > start_respawns:
			break
	_record_splashes()
	_watching_splashes = false
	_check(_respawns == start_respawns + 1, "meadow fall reached fall_out")
	_check(_splash_starts == 0 and int(Fx._next.get(&"splash", 0)) == next_before,
		"meadow fall gave 0 splashes: %d" % _splash_starts)
	await _teardown_scene()


## The real flow: main.tscn, with Game's own restart, level change and title. This node stays
## beside it while the current scene is reloaded, so an old level's exit meets a new level's ready.
func _test_main_flow() -> void:
	Game.save = Game._fresh.duplicate(true)
	Game.save.character = "chick"
	Game.save.level = "palm"
	Game.everything_open = true
	Game.skip_title = true
	Game.in_hub = false
	get_tree().paused = false
	var main: Node = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await _main_drop("main.tscn palm", true)
	Game.restart_level()
	await _main_drop("palm restarted", true)
	Game.set_level("meadow", true)
	await _main_drop("palm -> meadow", false)
	Game.set_level("palm", true)
	await _main_drop("meadow -> palm", true)
	Game.return_to_title()
	await _ticks(60)
	_check(Fx.water_y == -INF, "title village has no sea level")
	Game.start_level()
	await _main_drop("palm from the title", true)
	get_tree().current_scene.queue_free()
	await _ticks(3)


## Waits for the scene, then on Palm drops the player into the open sea.
func _main_drop(what: String, sea: bool) -> void:
	await _ticks(90)
	var scene := get_tree().current_scene
	_p = scene.get("_player")
	_level = scene.get("_level")
	if not sea:
		_check(Fx.water_y == -INF, "%s: no sea level" % what)
		return
	_check(is_equal_approx(Fx.water_y, -1.374), "%s: sea level is %s" % [what, Fx.water_y])
	for i in 90:
		if _live_splash_count() == 0:
			break
		await _ticks(1)
	_reset_splash_watch(true)
	var start_respawns := _respawns
	_p.velocity = Vector3.ZERO
	_p.global_position = Vector3(-20.0, 0.5, 0.0)
	for i in 180:
		await _ticks(1)
		if _respawns > start_respawns:
			break
	_record_splashes()
	_watching_splashes = false
	_check(_respawns == start_respawns + 1 and _splash_starts == 1,
		"%s: one splash, then fall_out: %d" % [what, _splash_starts])


func _draw_calls() -> int:
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _setup_scene(level_id: String, script: Script) -> void:
	Game.save = Game._fresh.duplicate(true)
	Game.save.character = "chick"
	Game.save.level = level_id
	Game.reset_run()
	_level = script.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	# Wait past Fx.warm_up (0.65 s max) so every pooled emitter is idle before testing.
	await _ticks(60)
	for i in 60:
		if _live_splash_count() == 0:
			break
		await _ticks(1)
	Game.start_level()
	await _ticks(2)


func _teardown_scene() -> void:
	_release()
	if is_instance_valid(_level):
		_level.queue_free()
	if is_instance_valid(_p):
		_p.queue_free()
	await _ticks(3)


func _reset_splash_watch(active: bool) -> void:
	_splash_starts = 0
	var emitters: Array = Fx._emitters.get(&"splash", [])
	_last_splash_vis.resize(emitters.size())
	_last_splash_vis.fill(false)
	_watching_splashes = active


func _record_splashes() -> void:
	var emitters: Array = Fx._emitters.get(&"splash", [])
	if _last_splash_vis.size() != emitters.size():
		_last_splash_vis.resize(emitters.size())
		_last_splash_vis.fill(false)
	for i in emitters.size():
		var emitter := emitters[i] as CPUParticles3D
		var vis := emitter != null and emitter.visible
		if vis and not _last_splash_vis[i]:
			_splash_starts += 1
			_splash_height = emitter.global_position.y
		_last_splash_vis[i] = vis


func _live_splash_count() -> int:
	var count := 0
	var emitters: Array = Fx._emitters.get(&"splash", [])
	for emitter: CPUParticles3D in emitters:
		if emitter.visible:
			count += 1
	return count


func _main_way() -> bool:
	for stop: Array in LevelScript.main_path():
		var spot: Vector3 = stop[0]
		var kind: String = stop[1]
		var ok := false
		match kind:
			"walk", "jump":
				ok = await _go(spot, 0.54)
			"cage":
				if await _go(spot, 0.55):
					var cage_idx: int = stop[2]
					var cage: Node3D = _level.get_node("Cage%d" % (cage_idx + 1))
					ok = await _hit_at(cage.position, func() -> bool: return cage.broken)
			"board":
				var board_idx: int = stop[2]
				ok = await _board(board_idx)
			"ride":
				var ride_idx: int = stop[2]
				ok = await _ride(ride_idx)
			"vent":
				var vent_idx: int = stop[2]
				ok = await _lift(vent_idx)
			"land":
				ok = await _land(spot)
		ok = ok or (spot == LevelScript.GOAL and Game.state == Game.State.WON)
		if not ok:
			print("FAIL route stop ", stop, " from ", _p.position)
			return false
	return true
