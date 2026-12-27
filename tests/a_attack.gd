extends Node3D

const PlayerScript := preload("res://scripts/player.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const AttackPose := preload("res://scripts/things/attack_pose.gd")
const Ghost := preload("res://scripts/things/ghost.gd")
const Fx := preload("res://scripts/fx.gd")
const Enemy := preload("res://scripts/things/enemy.gd")

class Target extends Area3D:
	var hits := 0
	var defeated := false
	var enemy := false

	func hit(_from: Node3D, kind: StringName) -> void:
		if kind == &"attack":
			hits += 1
			defeated = enemy

var _p: CharacterBody3D
var _failed := 0
var _shakes := 0


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.merge({"character": "cat", "hat": "", "face": "", "neck": "", "back": "", "reduce_motion": true, "shake": true}, true)
	Game.reset_run()
	Game.kill_y = -40.0
	_floor(Vector3(0, -0.5, 0), Vector3(32, 1, 32))
	_floor(Vector3(30, -0.5, 1), Vector3(6, 1, 2))
	_p = PlayerScript.new()
	add_child(_p)
	Game.start_level()
	Game.shake.connect(func(_amount: float) -> void: _shakes += 1)
	await _ticks(8)
	await _chain()
	await _cancels()
	await _edge()
	await _ranges()
	await _beetles()
	await _moving_floor()
	_faces()
	_poses()
	Game.reset_run()
	Game.save = saved
	Game.apply_settings()
	print("RESULT a_attack: ", "ok" if _failed == 0 else "%d FAILED" % _failed)
	get_tree().quit(mini(_failed, 1))


func _chain() -> void:
	await _press("attack")
	_check(_p.attack_hit == 1 and is_equal_approx(_p.velocity.z, -9.0), "first press lunges in the first tick")
	_check(Ghost._pose_of(_p) == Ghost.Pose.STRIKE, "hit one uses STRIKE")
	await _press("attack")
	_check(_p.attack_hit == 1, "early press buffers without skipping hit one")
	await _until_hit(2)
	_check(_p.attack_hit == 2 and is_equal_approx(_p.velocity.z, -5.0), "buffered press starts spin at 5 m/s")
	_check(Ghost._pose_of(_p) == Ghost.Pose.STRIKE, "hit two uses STRIKE")
	await _press("attack")
	await _until_hit(3)
	_check(_p.attack_hit == 3 and is_equal_approx(_p.velocity.z, -6.0), "buffered press starts slam at 6 m/s")
	_check(Ghost._pose_of(_p) == Ghost.Pose.STRIKE, "hit three uses STRIKE")
	var top := 0.0
	for i in 32:
		await _ticks(1)
		top = maxf(top, _p.position.y)
	_check(absf(top - 0.6) < 0.08 and _p.is_on_floor(), "slam hops 0.6 m and lands (%.2f m)" % top)
	_check(_p.attack_hit == 0 and _shakes == 0, "chain ends and reduced motion has no slam shake")

	await _place(Vector3.ZERO)
	await _press("attack")
	await _ticks(21)
	_check(_p.attack_hit == 0, "one press plays one hit")
	await _press("attack")
	_check(_p.attack_hit == 2, "a new press after recovery still chains inside 0.45 s")

	await _place(Vector3.ZERO)
	await _press("attack")
	await _ticks(28)
	await _press("attack")
	_check(_p.attack_hit == 1, "a press after 0.45 s starts over")
	await _place(Vector3.ZERO)
	await _press("jump")
	await _ticks(8)
	await _press("attack")
	_check(_p.move == PlayerScript.Move.DIVE and _p.attack_hit == 0, "air attack is the existing dive")
	await _press("attack")
	_check(_p._dives == 0 and _p.attack_hit == 0, "a second air press neither chains nor refills the dive")


func _cancels() -> void:
	await _place(Vector3.ZERO)
	await _press("attack")
	await _press("attack")
	await _until_hit(2)
	await _ticks(11)
	await _press("jump")
	_check(_p.attack_hit == 2, "jump cannot interrupt the spin hit window")
	await _ticks(5)
	_check(_p.attack_hit == 0 and _p.velocity.y > 0.0, "buffered jump cancels spin recovery")

	await _place(Vector3.ZERO)
	await _press("attack")
	await _press("attack")
	await _until_hit(2)
	await _press("attack")
	await _until_hit(3)
	await _ticks(18)
	await _press("roll")
	_check(_p.attack_hit == 3, "roll cannot interrupt the slam hit window")
	await _ticks(5)
	_check(_p.move == PlayerScript.Move.ROLL, "buffered roll cancels slam recovery")

	# A platform can leave the player's feet during recovery.
	await _place(Vector3.ZERO)
	_p.set_physics_process(false)
	for hit in [2, 3]:
		_p._start_attack(Vector3.ZERO, hit)
		_p._grounded = false
		_p._dives = 1
		_p._attack_buffer = 0.12
		var window: Vector2 = PlayerScript.ATTACK_WINDOWS[hit - 1]
		_p._move_time = window.y
		_p._update_attack(Vector3.ZERO, 1.0 / 60.0)
		_check(_p.attack_hit == hit, "hit %d cannot dive before recovery" % hit)
		_p._move_time += 1.0 / 60.0
		_p._update_attack(Vector3.ZERO, 1.0 / 60.0)
		_check(_p.move == PlayerScript.Move.DIVE and _p._dives == 0, "hit %d can dive in airborne recovery" % hit)
	_p.set_physics_process(true)


func _edge() -> void:
	await _place(Vector3(30, 0, 0.55))
	await _press("attack")
	await _press("attack")
	await _until_hit(2)
	await _press("attack")
	await _until_hit(3)
	await _ticks(35)
	_check(_p.is_on_floor() and _p.position.z >= 0.08 and _p.position.z < 0.45, "all three lunges stop above the edge")


func _ranges() -> void:
	await _place(Vector3.ZERO)
	_p.set_physics_process(false)
	for hit in [1, 2, 3]:
		var reach: Vector3 = [Vector3(0.8, 0.55, -0.75), Vector3(1.0, 0.55, 0), Vector3(1.2, 0.3, 0)][hit - 1]
		var near := _target(_p.position + reach - Vector3.RIGHT * 0.10, hit == 3)
		var far := _target(_p.position + reach + Vector3.RIGHT * 0.10)
		await _ticks(2)
		_p._start_attack(Vector3.ZERO, hit)
		_p._slam_lifted = true
		var window: Vector2 = PlayerScript.ATTACK_WINDOWS[hit - 1]
		_p._move_time = window.x - 0.01
		_p._update_attack(Vector3.ZERO, 1.0 / 60.0)
		_check(near.hits == 0, "hit %d has no reach before its window" % hit)
		_p._move_time = window.x + 0.01
		_p._update_attack(Vector3.ZERO, 1.0 / 60.0)
		_p._update_attack(Vector3.ZERO, 1.0 / 60.0)
		_check(near.hits == 1 and far.hits == 0, "hit %d reaches %.2f m once" % [hit, reach.x])
		if hit == 3:
			_check(near.defeated and not Fx._frozen, "reduced motion disables hit-stop on a slam defeat")
			Game.save["reduce_motion"] = false
			near.defeated = false
			_p._start_attack(Vector3.ZERO, hit)
			_p._slam_lifted = true
			_p._move_time = window.x + 0.01
			_p._update_attack(Vector3.ZERO, 1.0 / 60.0)
			_check(near.hits == 2 and Fx._frozen, "normal slam defeat triggers hit-stop and resets target deduplication")
			await get_tree().create_timer(0.08, true, false, true).timeout
		near.free()
		far.free()


## Real beetles: the chain from 1.2 m, and a beetle met during the slam before its hit window.
func _beetles() -> void:
	_p.set_physics_process(true)  # _ranges() drives it by hand
	for spiky in [false, true]:
		var kind: String = "spiky" if spiky else "plain"
		await _place(Vector3.ZERO)
		var hearts: int = Game.hearts
		var beetle := await _beetle(Vector3(0, 0, -1.2), spiky)
		for hit in 3:
			await _press("attack")
			await _ticks(8)
		await _ticks(40)
		_check(_gone(beetle) and Game.hearts == hearts, "three presses into a %s beetle at 1.2 m defeat it, no heart lost" % kind)

		await _place(Vector3.ZERO)
		hearts = Game.hearts
		_p._start_attack(Vector3.ZERO, 3)
		beetle = await _beetle(Vector3(0, 0, -1.2), spiky)
		await _ticks(40)
		_check(_gone(beetle) and Game.hearts == hearts, "the slam meets a %s beetle unharmed before its window" % kind)


func _beetle(at: Vector3, spiky: bool) -> Enemy:
	var beetle := Enemy.new()
	beetle.setup(at, at + Vector3.RIGHT * 3.0, spiky)
	add_child(beetle)
	await _ticks(1)  # its first step sets its home; place() is for a running beetle
	beetle.place(at, 0.0)
	return beetle


func _gone(beetle: Variant) -> bool:
	return not is_instance_valid(beetle) or beetle.defeated


## The hop of hit three keeps the floor's own motion: without it the floor leaves from under.
func _moving_floor() -> void:
	var raft := AnimatableBody3D.new()
	raft.collision_layer = Game.WORLD
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, 1, 4)
	var node := CollisionShape3D.new()
	node.shape = shape
	raft.add_child(node)
	raft.position = Vector3(60, -0.5, 0)
	add_child(raft)
	await _place(Vector3(61.9, 0, 0))  # at the leading rim, where the edge brake looks
	for i in 20:
		raft.position.x += 4.0 / 60.0
		await _ticks(1)
	var was := _p.position.x - raft.position.x
	_p._start_attack(Vector3.RIGHT, 3)  # over the rim: the brake takes the lunge, not the ride
	for i in 45:
		raft.position.x += 4.0 / 60.0
		await _ticks(1)
	var drift := _p.position.x - raft.position.x - was
	_check(_p.is_on_floor() and absf(drift) < 0.2, "slam lands where it began on a moving floor (%.2f m off)" % drift)
	raft.queue_free()


func _faces() -> void:
	_p._model.set_mood(&"")
	_p.notice_beetle()
	_check(_p._model.mood == &"surprise", "beetle notice shows surprise")
	_p.launch(Vector3.UP)
	_check(_p._model.mood == &"surprise", "launch shows surprise")
	Game.checkpoint_reached.emit(Transform3D.IDENTITY)
	_check(_p._model.mood == &"happy", "checkpoint shows happy")
	_p._model.set_mood(&"")
	_p._on_coins_changed(0)  # the beetles above dropped coins
	for count in range(1, 5):
		_p._on_coins_changed(count)
	_check(_p._model.mood == &"", "four quick coins leave the face alone")
	_p._on_coins_changed(5)
	_check(_p._model.mood == &"happy", "fifth quick coin shows happy")
	_p._land_pound()
	_check(_p._model.mood == &"dizzy", "pound landing shows dizzy")
	_p._model.set_mood(&"")
	_p._set_move(PlayerScript.Move.LEDGE)
	_p._update_attack_face()
	_check(_p._model.lids.visible and _p._model.lids.mesh == _p._model.looks[&"effort"], "ledge hang shows effort")
	_p._set_move(PlayerScript.Move.NORMAL)
	_p._update_attack_face()
	_check(not _p._model.lids.visible, "effort ends when the move ends")


func _poses() -> void:
	var signatures := {}
	for animal in Game.CHARACTERS:
		var rows: Array = AttackPose.POSES[animal.id]
		_check(rows.size() == 3, "%s has three strikes" % animal.id)
		for hit in range(1, 4):
			var row: Dictionary = rows[hit - 1]
			var strong := 0.0
			for part: String in row:
				if part in ["Body", "Head"] or part.ends_with("At"):
					continue
				var keys: Vector3 = AttackPose.KEYS[hit - 1]
				var wind := AttackPose.sample(row, part, hit, keys.x)
				var contact := AttackPose.sample(row, part, hit, keys.y)
				var follow := AttackPose.sample(row, part, hit, keys.z)
				strong = maxf(strong, maxf(contact.length(), wind.distance_to(contact)))
				_check(follow != contact and AttackPose.sample(row, part, hit, 1.0).is_zero_approx(),
						"%s hit %d %s follows through and settles" % [animal.id, hit, part])
			var signature := str(row)
			_check(strong > 0.95 and not signatures.has(signature), "%s hit %d has a distinct large limb swing" % [animal.id, hit])
			signatures[signature] = true
		var model: Node3D = PlayerModel.build(animal.id)
		for look in PlayerModel.LOOKS:
			model.set_mood(look)
			_check(model.lids.visible and model.lids.mesh.get_surface_count() == 1, "%s %s is one surface" % [animal.id, look])
		model.set_mood(&"")
		_check(not model.lids.visible, "%s open eyes have no extra draw" % animal.id)
		model.free()
	_check(is_equal_approx(AttackPose.spin(1.0, false), TAU) and absf(AttackPose.spin(0.7, true)) < 1.2,
			"spin turns fully with a smaller reduced-motion version")


func _place(at: Vector3) -> void:
	_p._respawn(Transform3D(Basis.IDENTITY, at))
	_p._invulnerable = 0.0
	await _ticks(8)


func _until_hit(hit: int) -> void:
	for i in 30:
		if _p.attack_hit == hit:
			return
		await _ticks(1)


## A pressed action is seen by the player in the following physics step.
func _press(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _floor(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Game.WORLD
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)


func _target(at: Vector3, enemy := false) -> Target:
	var target := Target.new()
	target.enemy = enemy
	target.collision_layer = Game.ENEMY if enemy else Game.HITTABLE
	target.collision_mask = 0
	target.position = at
	var ball := SphereShape3D.new()
	ball.radius = 0.04
	var collider := CollisionShape3D.new()
	collider.shape = ball
	target.add_child(collider)
	add_child(target)
	return target


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed += 1
	print(("ok   " if ok else "FAIL ") + label)
