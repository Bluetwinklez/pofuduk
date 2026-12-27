extends Node3D
## A real player, a flat floor, and separate walls for sliding and hanging.

const PlayerScript := preload("res://scripts/player.gd")
const WALL_SLIDE_SECONDS := 2.0
const ACTIONS: Array[StringName] = [&"jump", &"attack", &"roll", &"move_forward"]

var _p: PlayerScript
var _fails: int = 0


func _ready() -> void:
	var saved_speed: int = Game.save.game_speed
	Game.save.game_speed = 0
	Game.reset_run()
	Game.kill_y = -20.0
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_box(Vector3(12, 9, -2.5), Vector3(6, 18, 1))
	_box(Vector3(-12, 2.3, -4), Vector3(6, 4.6, 4))
	_p = PlayerScript.new()
	add_child(_p)
	await _ticks(8)
	Game.start_level()

	await _test_jump_and_landing()
	await _test_wall()
	await _test_ledge()
	await _test_airborne_refills()

	_release_actions()
	Game.save.game_speed = saved_speed
	Game.reset_run()
	print("RESULT r_dive: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _test_jump_and_landing() -> void:
	await _place(Vector3.ZERO)
	_check(_p.is_on_floor(), "standing on the floor before jumping")
	Input.action_press(&"jump")
	await _ticks(12)
	Input.action_release(&"jump")
	_check(not _p.is_on_floor() and _p.global_position.y > 1.0, "first jump leaves the floor")
	_check(await _press_attack(), "first air attack dives")
	await _ticks(16)
	var repeated: bool = await _press_attack()
	_check(not repeated and not _p.is_on_floor(), "second press during the same jump gives no dive")
	for i in 90:
		if _p.is_on_floor():
			break
		await _ticks(1)
	_check(_p.is_on_floor() and _p.move == PlayerScript.Move.SLIDE, "landing ends the dive with a slide")
	Input.action_press(&"jump")
	await _ticks(4)
	Input.action_release(&"jump")
	_check(not _p.is_on_floor() and _p.velocity.y > 0.0, "jump leaves the floor after the slide")
	_check(await _press_attack(), "landing makes a dive available for the next jump")


func _test_wall() -> void:
	await _place(Vector3(12, 11, 0))
	Input.action_press(&"move_forward")
	_check(await _press_attack(), "dive into the tall wall")
	for i in 45:
		if _p._wall_sliding:
			break
		await _ticks(1)
	var slide_ticks: int = ceili(WALL_SLIDE_SECONDS * Engine.physics_ticks_per_second)
	var slid: int = 0
	while slid < slide_ticks and _p._wall_sliding and not _p.is_on_floor():
		await _ticks(1)
		if _p._wall_sliding and not _p.is_on_floor():
			slid += 1
	_check(slid == slide_ticks, "continuous wall slide for two seconds")
	var repeated: bool = await _press_attack()
	_check(not repeated and _p._wall_sliding and not _p.is_on_floor(), "wall slide gives no second dive")
	# Let the rejected press expire so the next dive has to come from a new press.
	await _ticks(ceili(PlayerScript.BUFFER_TIME * Engine.physics_ticks_per_second) + 1)
	Input.action_release(&"move_forward")
	Input.action_press(&"jump")
	await _ticks(2)
	Input.action_release(&"jump")
	_check(not _p.is_on_floor() and _p.velocity.y > 0.0 and _p.velocity.z > 0.0, "wall jump pushes up and away")
	_check(await _press_attack(), "wall jump refills the dive")


func _test_ledge() -> void:
	await _place(Vector3(-12, 3, 0))
	Input.action_press(&"move_forward")
	_check(await _press_attack(), "dive toward a reachable ledge")
	for i in 45:
		if _p.move == PlayerScript.Move.LEDGE:
			break
		await _ticks(1)
	Input.action_release(&"move_forward")
	await _ticks(8)
	_check(_p.move == PlayerScript.Move.LEDGE, "airborne ledge grab holds")
	Input.action_press(&"roll")
	await _ticks(2)
	Input.action_release(&"roll")
	_check(_p.move == PlayerScript.Move.NORMAL and not _p.is_on_floor(), "drop leaves the player in the air")
	var repeated: bool = await _press_attack()
	_check(not repeated and not _p.is_on_floor(), "ledge grab and drop give no second dive")


func _test_airborne_refills() -> void:
	var start := Vector3(0, 9, 0)
	for source: String in ["spring", "stomp", "respawn"]:
		await _place(start)
		_check(await _press_attack(), "%s case spends the initial dive" % source)
		await _ticks(18)
		_check(not _p.is_on_floor() and _p._dives == 0, "%s starts with the dive spent in midair" % source)
		match source:
			"spring":
				_p.launch(Vector3.UP * 17.0)
			"stomp":
				_p.bounce()
			"respawn":
				await _place(start)
		_check(await _press_attack(), "%s refills the dive" % source)
		await _ticks(18)
		var repeated: bool = await _press_attack()
		_check(not repeated and not _p.is_on_floor(), "%s grants exactly one dive" % source)


func _press_attack() -> bool:
	Input.action_press(&"attack")
	await _ticks(2)
	Input.action_release(&"attack")
	return _p.move == PlayerScript.Move.DIVE and _p._move_time <= 3.0 / Engine.physics_ticks_per_second


func _place(pos: Vector3) -> void:
	_release_actions()
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, pos))
	await _ticks(4)


func _release_actions() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _box(center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center
	body.collision_layer = Game.WORLD
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("%s  %s" % ["ok" if ok else "FAIL", what])
