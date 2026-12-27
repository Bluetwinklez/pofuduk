extends Node3D
## Fight rules and progress with a controllable player. The route tests use the real player.

const SnowLevel := preload("res://scripts/levels/level_snow.gd")
const SkyLevel := preload("res://scripts/levels/level_sky.gd")
const SnowBoss := preload("res://scripts/things/boss_snow.gd")
const SkyBoss := preload("res://scripts/things/boss_sky.gd")
const BossBase := preload("res://scripts/things/boss_base.gd")
const Prize := preload("res://scripts/things/boss_prize.gd")
const Code := preload("res://scripts/save_code.gd")
const Ghost := preload("res://scripts/things/ghost.gd")

const TICK := 1.0 / 60.0
const OLD_RECORD := {"done": true, "best_time": 40.0, "best_friends": 4, "medal": 3, "stars": 7, "treasures": 7}

class Probe extends CharacterBody3D:
	var blows := 0
	var rolling := false

	func take_hit(_from: Vector3) -> void:
		blows += 1

	func is_rolling() -> bool:
		return rolling

	func is_pounding() -> bool:
		return false

	func launch(next: Vector3) -> void:
		velocity = next


var _fails := 0
var _level: Node3D
var _boss: BossBase
var _p: Probe


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.in_hub = false
	Game.save.reduce_motion = true
	Game.save.goals = {}
	Game.save.erase("bosses")
	Game.save.levels = {"snow": OLD_RECORD.duplicate(), "sky": OLD_RECORD.duplicate()}
	await _visit("snow", SnowLevel, SnowLevel.Arena.PORCH)
	_snow()
	await _win(SnowBoss.State.DIZZY, true)
	_check(Game.level_record("snow") == OLD_RECORD, "legacy snow time, stars and treasures are preserved")
	await _visit("snow", SnowLevel, SnowLevel.Arena.PORCH)
	await _win(SnowBoss.State.DIZZY, false)
	await _visit("sky", SkyLevel, SkyLevel.Arena.PORCH, true)
	_sky()
	await _win(SkyBoss.State.TIRED, false)
	_check(not Prize.has("sky"), "a brave win leaves the normal prize available")
	await _visit("sky", SkyLevel, SkyLevel.Arena.PORCH)
	await _win(SkyBoss.State.TIRED, true)
	Game.save.bosses = {}
	Game.room_active = true
	await _visit("snow", SnowLevel, SnowLevel.Arena.PORCH)
	await _win(SnowBoss.State.DIZZY, true)
	await _visit("snow", SnowLevel, SnowLevel.Arena.PORCH)
	await _win(SnowBoss.State.DIZZY, false)
	await _visit("sky", SkyLevel, SkyLevel.Arena.PORCH)
	await _win(SkyBoss.State.TIRED, true)
	await _visit("sky", SkyLevel, SkyLevel.Arena.PORCH)
	await _win(SkyBoss.State.TIRED, false)
	Game.room_active = false
	_check(Code.validate({"bosses": Game.save.bosses}).get("bosses") == Game.save.bosses, "portable progress preserves both rewards")
	_check(Code.validate({"bank": 12}).get("bosses") == {}, "portable progress predating bosses still loads")
	var ghost := Ghost.new()
	ghost._best_level = "snow"
	ghost._best = {"time": 110.0}
	_check(ghost._find_best("snow") and Game.level_record("snow").best_time == 40.0
		and Ghost.path_of("snow").ends_with("_snow_arena.bin"), "the new route can have a ghost without replacing the old best time")
	ghost.free()
	_level.free()
	_p.free()
	Game.brave = false
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT boss arenas: ", "ok" if _fails == 0 else "%d errors" % _fails)
	get_tree().quit(mini(_fails, 1))


func _visit(id: String, script: GDScript, porch: Vector3, brave := false) -> void:
	if is_instance_valid(_level):
		_level.free()
		_p.free()
	Game.save.level = id
	Game.brave = brave
	Game.reset_run()
	_level = script.new()
	add_child(_level)
	_boss = _level.get_node(^"Boss") as BossBase
	_boss.set_physics_process(false)
	_p = Probe.new()
	_p.position = porch
	add_child(_p)
	Game.player = _p
	await get_tree().physics_frame
	Game.start_level()
	var goal := _level.get_node(^"Goal") as Area3D
	_boss._physics_process(TICK)
	_check(not goal.visible and not goal.monitoring and not _boss.is_fighting(), "%s starts closed at the porch" % id)
	_p.position = _boss.center + Vector3.RIGHT * 6.0
	_boss._physics_process(TICK)
	_check(_boss.is_fighting() and Game.checkpoint.origin.distance_to(porch) < 0.2, "%s starts with the porch checkpoint" % id)
	_boss.hits = 1
	Game.fall_out()
	_check(not _boss.is_fighting() and _boss.hits == 0 and not _boss._marks.visible,
		"%s resets health and marks on a fall" % id)
	_check(Game.checkpoint.origin.distance_to(porch) < 0.2, "%s keeps the safe checkpoint" % id)
	_boss._physics_process(TICK)
	var age := _boss._age
	Game.set_paused(true)
	_boss._physics_process(1.0)
	_check(_boss._age == age, "%s freezes during pause and photo mode" % id)
	Game.set_paused(false)


func _snow() -> void:
	var snow := _boss as SnowBoss
	var pillar := 0
	var aim := snow.pillars.place(pillar) - snow.center
	snow._enter(SnowBoss.State.WARN_ROLL)
	snow._plan(aim, 0)
	snow._age = 0.6
	snow._marks.begin(TICK)
	snow._show_marks()
	snow._marks.finish()
	_check(SnowBoss.AIM_LOCK >= 0.8 and snow._marks.covers(snow.center + aim * 0.3),
		"snow shows the fixed lane before rolling")
	snow.hit(_p, &"attack")
	_check(snow.hits == 0 and snow.target == pillar, "snow needs a pillar crash before taking hits")
	snow._enter(SnowBoss.State.ROLL)
	_check_dodge(snow._check_touch, snow.global_position)
	snow._roll(aim.length())
	_check(snow.is_vulnerable() and not snow.pillars.stands(pillar), "rolling into ice exposes snow")
	snow.hit(_p, &"attack")
	snow.hit(_p, &"attack")
	_check(snow.hits == 1, "one opening removes one heart")
	snow.reset()
	_check(snow.pillars.stands(pillar) and SnowBoss.BOUNCES == [0, 1, 2]
		and SnowBoss.ROLL_SPEED[2] > SnowBoss.ROLL_SPEED[0], "retry restores pillars and later phases roll faster")


func _sky() -> void:
	var sky := _boss as SkyBoss
	sky._enter(SkyBoss.State.WARN_BOLTS)
	sky.spots.assign([sky.center])
	sky._age = 0.7
	sky._marks.begin(TICK)
	sky._show_marks()
	sky._marks.finish()
	_check(SkyBoss.BOLTS_WARN.min() >= 1.2 and sky._marks.covers(sky.center), "sky marks lightning before impact")
	_check_dodge(sky._strike, sky.center)
	sky._turn = 1
	sky.hits = 1
	sky._next_attack(_p)
	sky._animate(TICK)
	_check(sky.state == SkyBoss.State.WARN_WIND and sky.get_node(^"Gusts").visible and SkyBoss.WIND_WARN[2] >= 1.3,
		"sky shows the wind direction during the warning")
	sky._turn = SkyBoss.ROUNDS[2].size()
	sky._after_attack(_p)
	_p.position = sky.center
	sky.hit(_p, &"attack")
	_check(sky.is_vulnerable() and sky.hits == 1, "a hit from below fails when sky is tired")
	sky.reset()
	_check(not sky.get_node(^"Gusts").visible and SkyBoss.SPOTS == [3, 4, 5], "sky clears gusts and adds bolts each phase")


func _check_dodge(attack: Callable, ground: Vector3) -> void:
	_p.position = ground
	_p.blows = 0
	attack.call(_p)
	_p.position = ground + Vector3.UP * 1.25
	attack.call(_p)
	_p.position = ground
	_p.rolling = true
	attack.call(_p)
	_p.rolling = false
	_check(_p.blows == 1, "jump and roll each evade the warned attack")


func _win(vulnerable: int, pays: bool) -> void:
	_boss.reset()
	var bank: int = Game.bank()
	if Game.room_active:
		var guest := preload("res://scripts/things/remote_player.gd").new()
		_level.add_child(guest)
		guest.global_position = _boss.center
		_boss._enter(vulnerable)
		_p.position = _boss.global_position + Vector3.UP * 0.5  # the cloud is only hit from above
		_boss.hit(_p, &"dive")
		guest.free()
		_check(_boss.hits == 1 and not _level.get_node(^"GoalLock").opened, "guest leaving keeps local fight and lock")
		_boss.reset()
	for i in BossBase.HEALTH:
		_boss._enter(vulnerable)
		_p.position = _boss.global_position + Vector3.UP * 0.5
		_boss.hit(_p, &"dive")
	await get_tree().process_frame
	var goal := _level.get_node(^"Goal") as Area3D
	_check(_boss.is_friend() and not _boss.is_fighting() and _boss.collision_layer == 0 and not _boss._hearts.visible,
		"winning leaves a harmless friend")
	_check(goal.monitoring and goal.visible and _level.get_node(^"GoalLock").opened, "winning opens the goal")
	_check(Game.bank() == bank + (Prize.COINS if pays else 0), "the normal first win pays once")
	Game.respawn_requested.emit(Game.checkpoint)
	_check(_boss.is_friend() and goal.monitoring, "another fall leaves the goal open")
	Game.time = 110.0
	goal.body_entered.emit(_p)
	_check(Game.state == Game.State.WON, "the open goal finishes the run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + what)
