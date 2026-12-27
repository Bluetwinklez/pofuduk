extends Node3D
## Every interactive thing with a stand-in player.

const StandIn := preload("res://tests/b_stand_in.gd")
const LevelScript := preload("res://scripts/level.gd")
const CoinField := preload("res://scripts/things/coin_field.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const AWAY := Vector3(0, 60, 0)

var _fails := 0
var _player: CharacterBody3D
var _toasts: Array[String] = []


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	# The texts compared below are the Turkish ones.
	Game.device_locale = "tr"
	Game.save.language = ""
	Game.apply_language()
	# complete_level() writes the save file: put the owner's save back at the end.
	var saved := Game.save.duplicate()
	Game.reset_run()
	Game.toast.connect(func(text: String) -> void: _toasts.append(text))
	var floor_body := StaticBody3D.new()
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(30, 1, 30)
	node.shape = shape
	node.position.y = -0.5
	floor_body.add_child(node)
	add_child(floor_body)
	_player = StandIn.new()
	add_child(_player)
	await _teleport(AWAY)
	await _test_hint()
	Game.start_level()
	await _ticks(2)
	_check(_toasts.has("selam"), "hint shows once play starts")
	await _test_coins()
	await _test_cage_and_gate()
	await _test_crate()
	await _test_enemy()
	await _test_mover()
	await _test_spring_hazard_checkpoint()
	await _test_goal()
	await _test_level_patrol()
	Game.save = saved
	Game._save()
	print("RESULT things: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _teleport(pos: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.falling = false
	_player.global_position = pos
	await _ticks(3)


func _spawn(script: GDScript, pos := Vector3.ZERO) -> Node3D:
	var thing: Node3D = script.new()
	thing.position = pos
	add_child(thing)
	return thing


func _test_hint() -> void:
	var hint := _spawn(LevelScript.HintScript, AWAY - Vector3.UP)
	hint.text = "selam"
	await _ticks(3)
	_check(_toasts.is_empty(), "hint silent on the title screen")


func _test_coins() -> void:
	var field: Node3D = CoinField.new()
	add_child(field)
	field.place(PackedVector3Array([Vector3(0, 0.7, 0), Vector3(5, 0.7, 0)]))
	await _teleport(Vector3.ZERO)
	_check(Game.coins == 1, "coin collected: %d" % Game.coins)
	await _teleport(AWAY)
	await _teleport(Vector3.ZERO)
	_check(Game.coins == 1, "coin counts once")
	await _teleport(AWAY)
	field.queue_free()


func _test_cage_and_gate() -> void:
	Game.friends_needed = 3
	var gate := _spawn(LevelScript.GateScript, Vector3(0, 0, -8))
	var reduced: bool = Game.setting("reduce_motion")
	var veil: MeshInstance3D = gate._veil
	var material: StandardMaterial3D = gate._veil_material
	var veil_start := veil.transform
	if Style.NEW_LOOK["gate"]:
		_check_closed_veil(gate, material)
	var cages: Array[Node3D] = []
	for i in 5:
		cages.append(_spawn(LevelScript.CageScript, Vector3(-8 + i * 4, 0, 6)))
		cages[i].friend_index = i
	_check(Game.friends_total == 5, "cages register")
	_toasts.clear()
	await _teleport(Vector3(0, 0, -6))
	_check(_toasts.has("Kapı için 3 arkadaş gerek"), "gate notice: %s" % [_toasts])
	await _teleport(AWAY)
	cages[0].hit(_player, &"attack")
	cages[0].hit(_player, &"dive")
	_check(Game.friends_rescued == 1, "cage counts once")
	cages[1].hit(_player, &"roll")
	await _ticks(3)
	_check(not gate.opened and _blocked(), "gate closed at 2")
	cages[2].hit(_player, &"pound")
	await _ticks(3)
	_check(gate.opened and not _blocked(), "gate opens at 3")
	_check(_toasts.back() == "Kapı açıldı!", "gate message comes last: %s" % [_toasts])
	if Style.NEW_LOOK["gate"]:
		_check(gate._door.visible and gate._shimmer == null, "door sinks independently of the posts")
	await _ticks(260)
	if Style.NEW_LOOK["gate"]:
		_check(not veil.visible and is_zero_approx(material.albedo_color.a) and veil.transform == veil_start,
			"reduced motion fades the veil in place")
		Game.save.reduce_motion = reduced
		Game.settings_changed.emit()
	_check(not is_instance_valid(cages[0]), "freed friend leaves, cage is gone")
	for thing in [gate, cages[3], cages[4]]:
		thing.queue_free()
	await _ticks(2)


func _check_closed_veil(gate: Node3D, material: StandardMaterial3D) -> void:
	Game.save.reduce_motion = false
	Game.settings_changed.emit()
	_check(not gate._door.visible and gate._shimmer != null, "closed door shares the post draw and the veil shimmers")
	var closed_mesh: ArrayMesh = gate._posts.mesh
	_check(closed_mesh.get_surface_count() == 1 and closed_mesh.get_faces().size() == 440 * 3,
		"closed gate uses the imported single-surface mesh")
	var image := material.albedo_texture.get_image()
	var size := image.get_size()
	var edges_clear := true
	for x in size.x:
		edges_clear = edges_clear and image.get_pixel(x, 0).a == 0.0 and image.get_pixel(x, size.y - 1).a == 0.0
	for y in size.y:
		edges_clear = edges_clear and image.get_pixel(0, y).a == 0.0 and image.get_pixel(size.x - 1, y).a == 0.0
	_check(edges_clear and image.get_pixel(size.x >> 1, size.y >> 1).a > 0.5, "veil is visible with clear edges")
	Game.save.reduce_motion = true
	Game.settings_changed.emit()
	_check(gate._shimmer == null and is_equal_approx(material.albedo_color.a, LevelScript.GateScript.VEIL_ALPHA),
		"reduced motion holds the closed veil still")


func _blocked() -> bool:
	var query := PhysicsRayQueryParameters3D.create(Vector3(0, 1, -5), Vector3(0, 1, -11), Game.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _test_crate() -> void:
	var before := Game.coins
	var crate := _spawn(LevelScript.CrateScript)
	if Style.NEW_LOOK["crate"]:
		var mesh: ArrayMesh = LevelScript.CrateScript.crate_mesh()
		_check(mesh.get_surface_count() == 1 and mesh.get_faces().size() == 84 * 3,
			"crate keeps its one-surface geometry budget")
	await _teleport(Vector3(3, 0, 0))
	crate.hit(_player, &"attack")
	await _ticks(150)
	_check(Game.coins == before + 3 and not is_instance_valid(crate), "crate gives 3 coins: %d" % (Game.coins - before))


func _enemy(spiky := false) -> Node3D:
	var enemy: Node3D = LevelScript.EnemyScript.new()
	enemy.setup(Vector3(-3, 0, 0), Vector3(3, 0, 0), spiky)
	add_child(enemy)
	return enemy


## Drops the stand-in on a beetle and tells whether the beetle is defeated.
func _drop_on(enemy: Node3D) -> bool:
	await _ticks(3)
	await _teleport(enemy.global_position + Vector3.UP * 2.0)
	_player.hits = 0
	_player.bounces = 0
	_player.falling = true
	for i in 60:
		await _ticks(1)
		if enemy.defeated or _player.hits > 0:
			break
	return enemy.defeated


func _test_enemy() -> void:
	var enemy := _enemy()
	_check(await _drop_on(enemy) and _player.bounces == 1 and _player.hits == 0, "stomp defeats")
	var before := Game.coins
	await _teleport(Vector3(0, 0, 5))
	await _ticks(100)
	_check(not is_instance_valid(enemy) and Game.coins == before + 1, "beetle leaves 1 coin")
	var spiky := _enemy(true)
	_check(not await _drop_on(spiky) and _player.hits > 0, "spiky beetle hurts a stomper")
	await _teleport(AWAY)
	spiky.hit(_player, &"pound")
	_check(spiky.defeated, "spiky beetle falls to the shockwave")
	await _ticks(60)
	enemy = _enemy()
	await _ticks(20)
	_player.hits = 0
	await _teleport(enemy.global_position)
	_check(_player.hits > 0 and not enemy.defeated, "walking into a beetle hurts")
	await _teleport(AWAY)
	_player.rolling = true
	await _teleport(enemy.global_position)
	_check(enemy.defeated, "roll defeats")
	_player.rolling = false
	await _teleport(AWAY)
	# Ends of the walk far outside the floor: it must turn at the edge.
	var lost: Node3D = LevelScript.EnemyScript.new()
	lost.setup(Vector3(10, 0, 0), Vector3(40, 0, 0))
	add_child(lost)
	Game.player = null
	Engine.time_scale = 4.0
	var highest := 0.0
	var lowest := 0.0
	for i in 1200:
		await _ticks(1)
		highest = maxf(highest, lost.global_position.x)
		lowest = minf(lowest, lost.global_position.y)
	Engine.time_scale = 1.0
	Game.player = _player
	_check(highest > 13.0 and highest < 15.0 and lowest > -0.2, "beetle turns at the edge: x max %.2f, y min %.2f" % [highest, lowest])
	lost.queue_free()
	await _ticks(60)


func _test_mover() -> void:
	var mover: Node3D = LevelScript.MovingPlatformScript.new()
	mover.setup(Vector3(0, 5, 0), Vector3(0, 5, -10), 2.0)
	add_child(mover)
	await _teleport(Vector3(0, 5.05, 0))
	_player.falling = true
	var far := 0.0
	var apart := 0.0
	var ticks := int(mover.cycle_time() * 60.0)
	for i in ticks:
		await _ticks(1)
		far = minf(far, mover.position.z)
		apart = maxf(apart, Vector2(_player.global_position.x - mover.global_position.x, _player.global_position.z - mover.global_position.z).length())
	_check(far < -9.95 and mover.position.distance_to(mover.point_a) < 0.2, "platform goes to B and back")
	_check(apart < 0.5 and _player.global_position.y > 4.8, "rider stays on: drift %.2f" % apart)
	await _teleport(AWAY)
	mover.queue_free()


func _test_spring_hazard_checkpoint() -> void:
	var spring := _spawn(LevelScript.SpringScript)
	await _teleport(Vector3.ZERO)
	_check(_player.launched == Vector3(0, 17, 0), "spring launches")
	await _teleport(AWAY)
	spring.queue_free()
	var thorns := _spawn(LevelScript.HazardScript)
	_player.hits = 0
	await _teleport(Vector3.ZERO)
	_check(_player.hits > 0, "thorns hurt")
	await _teleport(AWAY)
	thorns.queue_free()
	var later := _spawn(LevelScript.CheckpointScript, Vector3(0, 0, -6))
	later.order = 1
	later.rotation_degrees.y = -90
	var earlier := _spawn(LevelScript.CheckpointScript, Vector3(0, 0, 6))
	if Style.NEW_LOOK["checkpoint"]:
		_check(later._flag.material_override != null, "unused flag has the muted finish")
	await _teleport(Vector3(0, 0, -6))
	_check(Game.checkpoint.origin.distance_to(Vector3(0, 0.1, -6)) < 0.01 and (-Game.checkpoint.basis.z).x > 0.99, "checkpoint saved, faces +X")
	if Style.NEW_LOOK["checkpoint"]:
		_check(later._flag.material_override == null and earlier._flag.material_override != null,
			"only the reached flag shows the bright cloth")
	await _teleport(Vector3(0, 0, 6))
	_check(earlier.used and Game.checkpoint.origin.z < 0.0, "earlier checkpoint does not override")
	await _teleport(AWAY)
	later.queue_free()
	earlier.queue_free()


func _test_goal() -> void:
	_spawn(LevelScript.GoalScript)
	await _teleport(Vector3.ZERO)
	_check(Game.state == Game.State.WON, "goal completes the level")
	await _teleport(AWAY)


## The real level: 20 seconds of patrols, nobody falls off.
func _test_level_patrol() -> void:
	Game.reset_run()
	var level: Node3D = LevelScript.new()
	level.position = Vector3.ZERO
	add_child(level)
	await _ticks(2)
	var start := {}
	var moved := {}
	var fallen := 0
	for i in LevelScript.ENEMIES.size():
		var enemy: Node3D = level.get_node("Enemy%d" % i)
		start[enemy] = enemy.position
		moved[enemy] = 0.0
	for i in 1200:
		await _ticks(1)
		for enemy: Node3D in start:
			moved[enemy] = maxf(moved[enemy], enemy.position.distance_to(start[enemy]))
			if absf(enemy.position.y - start[enemy].y) > 0.4:
				fallen += 1
	_check(fallen == 0, "level beetles stay on their islands for 20 s")
	print("farthest from start: ", moved.values())
	_check(moved.values().min() > 4.0, "every beetle walks its route")
