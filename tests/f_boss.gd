extends Node3D
## Focused tests of the boss of "Mantar Ormanı" with the real player and the real level.

const LevelScript := preload("res://scripts/levels/level_forest.gd")
const PlayerScript := preload("res://scripts/player.gd")
const Boss := preload("res://scripts/things/boss.gd")
const RingScript := preload("res://scripts/things/boss_ring.gd")
const PodScript := preload("res://scripts/things/boss_pod.gd")

var _fails := 0
var _level: Node3D
var _p: CharacterBody3D
var _boss: Node3D
var _mid := Vector3.ZERO
var _respawns := 0


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "forest"
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	_boss = _level.boss
	_mid = _boss.center
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	await _ticks(20)
	Game.start_level()
	_check_warnings()
	await _start_fight()
	Game.room_active = true
	Game.set_paused(true)
	var age: float = _boss._age
	await _ticks(3)
	_check(_boss._age == age, "forest fight waits during a room pause")
	Game.set_paused(false)
	Game.room_active = false
	await _wrong_moment()
	await _contact()
	await _hazards()
	await _walls()
	await _death()
	await _win()
	Game.room_active = true
	_boss.hit(_p, &"dive")
	await _ticks(3)
	_check(_boss.hits == Boss.HEALTH and not _level.get_node("Exit").closed, "room win stays local and final")
	Game.room_active = false
	Game.save = saved
	Game._save()
	print("RESULT boss: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _put(offset: Vector3) -> void:
	_p.velocity = Vector3.ZERO
	_p.global_position = _mid + offset
	Game.kill_y = 0.0


func _tap(action: String, ticks := 3) -> void:
	Input.action_press(action)
	await _ticks(ticks)
	Input.action_release(action)


## The boss alone in the middle, in this state.
func _stage(state: int) -> void:
	_boss.global_position = _mid
	_boss.rotation.y = PI
	_boss._enter(state)


func _wait_state(state: int, seconds := 15.0) -> bool:
	for i in int(seconds * 60):
		if _boss.state == state:
			return true
		await _ticks(1)
	return false


func _check_warnings() -> void:
	var shortest: float = minf(Boss.PODS_WARN, PodScript.WARN)
	for times: Array in [Boss.CHARGE_WARN, Boss.SLAM_WARN]:
		shortest = minf(shortest, times.min())
	_check(shortest >= 0.6, "shortest warning %.2f s" % shortest)


func _start_fight() -> void:
	_put(Vector3(0, 0.1, 19))
	await _ticks(60)
	_check(_boss.state == Boss.State.WAIT and Game.checkpoint.origin.z < -125.0, "boss sleeps while the player is at the checkpoint before the arena")
	_put(Vector3(0, 0.1, 9))
	await _ticks(10)
	_check(_boss.state == Boss.State.INTRO and _boss._hearts.visible and _level.get_node("Entrance").closed, "fight starts, hearts shown, entrance closed")


func _wrong_moment() -> void:
	Game.hearts = 3
	for state: int in [Boss.State.CHASE, Boss.State.WARN_CHARGE, Boss.State.CHARGE, Boss.State.WARN_SLAM, Boss.State.RECOVER]:
		_put(Vector3(0, 0.1, -9))
		_stage(state)
		for kind: StringName in [&"attack", &"roll", &"dive", &"pound"]:
			_boss.hit(_p, kind)
		_check(_boss.hits == 0 and _boss.state == state, "hit() in state %s does nothing" % Boss.State.keys()[state])
	# A stomp and a ground pound from above while it walks.
	for pound: bool in [false, true]:
		_stage(Boss.State.CHASE)
		_put(Vector3(0, 4.5, 0))
		if pound:
			await _tap("roll", 2)
		var up := 0.0
		for i in 60:
			_boss._age = 0.0
			await _ticks(1)
			up = maxf(up, _p.velocity.y)
			if up > 5.0:
				break
		_check(up > 5.0 and _boss.hits == 0 and Game.hearts == 3, "%s at the wrong moment: thrown off (%.1f m/s up), nobody hurt" % ["pound" if pound else "stomp", up])
		_put(Vector3(0, 0.1, -9))
		await _ticks(20)


func _contact() -> void:
	Game.hearts = 3
	_stage(Boss.State.CHASE)
	_put(Vector3(0, 0.1, 1.5))
	await _ticks(20)
	_check(Game.hearts == 2 and _boss.hits == 0, "touching it costs one heart")
	_put(Vector3(0, 0.1, -9))
	await _ticks(90)
	Game.hearts = 3
	_stage(Boss.State.DIZZY)
	_put(Vector3(0, 0.1, 1.5))
	await _ticks(20)
	_check(Game.hearts == 3 and _boss.hits == 0, "walking into it while it is dizzy is harmless")


func _hazards() -> void:
	# Ring: hurts on the ground, not in the air.
	for jump: bool in [false, true]:
		Game.hearts = 3
		_stage(Boss.State.DIZZY)
		_put(Vector3(0, 0.1, 6))
		await _ticks(90)
		_boss._enter(Boss.State.DIZZY)
		var ring := RingScript.new()
		_boss._add_hazard(ring)
		while is_instance_valid(ring) and ring.radius < 9.0:
			if jump and ring.radius > 4.6 and ring.radius < 4.8:
				Input.action_press("jump")
			elif ring.radius > 7.5:
				Input.action_release("jump")
			await _ticks(1)
		_check(Game.hearts == (3 if jump else 2), "ring: %s" % ("jumped over" if jump else "one heart when it is not jumped over"))
		_boss._clear_hazards()
	# Pod: hurts on the shadow, not beside it.
	for beside: float in [0.0, 2.2]:
		_stage(Boss.State.DIZZY)
		_put(Vector3(beside, 0.1, 6))
		await _ticks(90)
		Game.hearts = 3
		_boss._enter(Boss.State.DIZZY)
		var pod := PodScript.new()
		_boss._add_hazard(pod)
		pod.global_position = _mid + Vector3(0, 0, 6)
		await _ticks(100)
		_check(Game.hearts == (2 if beside == 0.0 else 3), "seed pod %.1f m away: hearts %d" % [beside, Game.hearts])


func _walls() -> void:
	Game.hearts = 3
	_put(Vector3(10, 0.1, 0))
	var before := _respawns
	var farthest := 0.0
	Input.action_press("move_right")
	for i in 150:
		_boss.global_position = _mid
		_boss._enter(Boss.State.DIZZY)
		if i % 50 == 5:
			Input.action_press("jump")
		elif i % 50 == 30:
			Input.action_release("jump")
		await _ticks(1)
		farthest = maxf(farthest, _p.global_position.x - _mid.x)
	Input.action_release("move_right")
	Input.action_release("jump")
	_check(farthest < 12.0 and _respawns == before, "nobody jumps out of the arena: %.2f m" % farthest)


func _death() -> void:
	_put(Vector3(0, 0.1, 7))
	await _ticks(80)
	_stage(Boss.State.DIZZY)
	_boss.hit(_p, &"attack")
	_check(_boss.hits == 1, "one hit taken")
	var before := _respawns
	Game.hearts = 1
	_stage(Boss.State.CHASE)
	_put(Vector3(0, 0.1, 1.5))
	await _ticks(40)
	_check(_respawns == before + 1 and Game.hearts == 3, "death: back to the checkpoint with full hearts")
	_check(_boss.state == Boss.State.WAIT and _boss.hits == 0 and _boss.global_position.is_equal_approx(_mid) and not _level.get_node("Entrance").closed, "death resets the boss and opens the entrance")
	_check(_p.global_position.distance_to(Game.checkpoint.origin) < 1.0, "player stands before the arena: %s" % _p.global_position)


## Three real charges, each followed by another kind of hit.
func _win() -> void:
	_put(Vector3(0, 0.1, 9))
	await _ticks(5)
	_check(_boss.state == Boss.State.INTRO and _boss._hearts.get_child(2).visible, "fight starts again from full health")
	for round_index in 3:
		var charges := await _wait_state(Boss.State.CHARGE)
		var arrived := await _wait_state(Boss.State.DIZZY, 4.0)
		_check(charges and arrived, "round %d: charge ends dizzy at the wall, %.1f m from the middle" % [round_index + 1, _boss.global_position.distance_to(_mid)])
		var at: Vector3 = _boss.global_position - _mid
		var inside := -at.normalized()
		match round_index:
			0:  # stomp
				_put(at + inside * 0.4 + Vector3.UP * 3.0)
				await _ticks(50)
			1:  # ground pound
				_put(at + inside * 0.4 + Vector3.UP * 3.5)
				await _tap("roll")
				await _ticks(50)
			2:  # attack from the ground
				_put(at + inside * 2.3 + Vector3.UP * 0.1)
				await _ticks(5)
				var face: Vector3 = -inside
				_p.rotation.y = atan2(-face.x, -face.z)
				for pair: Array in [["move_right", face.x], ["move_left", -face.x], ["move_back", face.z], ["move_forward", -face.z]]:
					if pair[1] > 0.02:
						Input.action_press(pair[0], pair[1])
				await _ticks(3)
				await _tap("attack")
				for action: String in ["move_right", "move_left", "move_back", "move_forward"]:
					Input.action_release(action)
				await _ticks(20)
		_check(_boss.hits == round_index + 1, "hit %d counts once (%s)" % [round_index + 1, ["stomp", "ground pound", "attack"][round_index]])
		Game.hearts = 3
	var coins := Game.coins
	_check(_boss.state == Boss.State.BEATEN, "beaten after three hits")
	await _ticks(420)
	_check(Game.coins >= coins + Boss.REWARD_COINS, "coins for the win: %d" % (Game.coins - coins))
	var grown: bool = _level.get_node("Grow0").global_position.is_equal_approx(LevelScript.GROW_CAPS[0][0]) and _level.get_node("Grow1").global_position.is_equal_approx(LevelScript.GROW_CAPS[1][0])
	_check(grown and not _level.get_node("Exit").closed, "exit open, both mushrooms have grown")
	Game.respawn_requested.emit(Game.checkpoint)
	await _ticks(60)
	_check(_boss.state == Boss.State.BEATEN, "a later respawn does not bring it back")
