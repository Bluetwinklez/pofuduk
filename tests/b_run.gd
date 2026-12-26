extends Node3D
## A bot plays the real level with the real player (no camera: move_forward is -Z).
## Proves that the main path, the cages and the optional routes can be done, and times the run.

const LevelScript := preload("res://scripts/level.gd")
const PlayerScript := preload("res://scripts/player.gd")
const MOVES := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]

var _fails := 0
var _level: Node3D
var _p: CharacterBody3D
var _respawns := 0
var _hurt := 0
var _log_hearts := 3


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.reset_run()
	_level = LevelScript.new()
	add_child(_level)
	_p = PlayerScript.new()
	add_child(_p)
	_p.global_transform = Game.checkpoint
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	Game.hearts_changed.connect(_on_hearts)
	await _ticks(20)
	Game.start_level()
	await _main_run()
	await _optional_routes()
	Game.save = saved
	Game._save()
	print("RESULT run: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _on_hearts(hearts: int, _max: int) -> void:
	if hearts < _log_hearts:
		_hurt += 1
	_log_hearts = hearts


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _release() -> void:
	for action: String in MOVES:
		Input.action_release(action)


func _steer(dir: Vector3) -> void:
	for pair: Array in [["move_right", dir.x], ["move_left", -dir.x], ["move_back", dir.z], ["move_forward", -dir.z]]:
		if pair[1] > 0.02:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])


func _ray(from: Vector3, to: Vector3) -> bool:
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Game.WORLD)).is_empty()


func _flat(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0, to.z - from.z)


func _enemy_near(dir: Vector3) -> bool:
	for node in _level.get_children():
		if node.name.begins_with("Enemy") and not node.defeated:
			var to := _flat(_p.global_position, node.global_position)
			if to.length() < 2.0 and to.normalized().dot(dir) > 0.3 and absf(node.global_position.y - _p.global_position.y) < 1.5:
				return true
	return false


## Runs to a point, jumping at edges and steps like a player would. False after `seconds`.
func _go(goal: Vector3, reach := 0.7, seconds := 8.0) -> bool:
	var start_respawns := _respawns
	for i in int(seconds * 60):
		if Game.state == Game.State.WON:
			return true
		var here := _p.global_position
		var to := _flat(here, goal)
		if to.length() < reach and absf(here.y - goal.y) < 0.5 and _p.is_on_floor():
			_release()
			return true
		if _respawns > start_respawns:
			break
		var dir := to.normalized()
		_steer(dir * clampf(to.length(), 0.3, 1.0))
		Input.action_release("attack")
		if _p.is_on_floor():
			var ahead := here + dir * 0.7
			var edge := not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.6) and to.length() > 0.9
			var step := goal.y > here.y + 0.4 and _ray(here + Vector3.UP * 0.4, here + Vector3.UP * 0.4 + dir * 1.4)
			if edge or step:
				Input.action_press("jump")
			elif _enemy_near(dir) and i % 6 == 0:
				Input.action_press("attack")
			else:
				Input.action_release("jump")
		elif _p.velocity.y <= 0.0:
			Input.action_release("jump")
		await _ticks(1)
	_release()
	print("  bot stuck at %s going to %s" % [_p.global_position, goal])
	return false


func _ride(index: int, wait_at: Vector3) -> bool:
	var mover: Node3D = _level.get_node("Mover%d" % index)
	if not await _go(wait_at):
		return false
	while mover._clock > 0.6:
		await _ticks(1)
	if not await _go(mover.point_a, 1.2, 2.0):
		return false
	while mover.position.distance_to(mover.point_b) > 0.02:
		_steer(_flat(_p.global_position, mover.position).limit_length(1.0))
		await _ticks(1)
	_release()
	return _p.is_on_floor() and _flat(_p.global_position, mover.position).length() < 2.0


## Walks up to a cage and hits it.
func _free_friend(index: int) -> bool:
	var cage: Node3D = _level.get_node("Cage%d" % (index + 1))
	for attempt in 40:
		if not is_instance_valid(cage) or cage.broken:
			_release()
			return true
		_steer(_flat(_p.global_position, cage.global_position).normalized())
		if attempt % 4 == 0:
			Input.action_press("attack")
		await _ticks(4)
		Input.action_release("attack")
	_release()
	return false


func _main_run() -> void:
	var path := LevelScript.main_path()
	var index := 0
	var ok := true
	while index < path.size() and ok:
		var stop: Array = path[index]
		var next_is_ride: bool = index + 1 < path.size() and path[index + 1][1] == "ride"
		if next_is_ride:
			ok = await _ride(stop[2], _p.global_position)
			index += 2
		else:
			ok = await _go(stop[0])
			index += 1
		if ok and stop[0].is_equal_approx(Vector3(0, 1.2, -11)):
			_check(await _free_friend(0), "cage 1 freed")
		elif ok and stop[0].is_equal_approx(Vector3(-0.5, 2.4, -52)):
			await _spring_cage()
		elif ok and stop[0].is_equal_approx(Vector3(41, 10, -119.5)):
			_check(await _go(Vector3(44.6, 10, -119)) and await _free_friend(3), "cage 4 freed")
	_check(ok, "main path done, stop %d of %d" % [index, path.size()])
	_check(Game.state == Game.State.WON, "goal reached")
	print("bot run: %.1f s, coins %d, friends %d, hearts lost %d, respawns %d" % [Game.time, Game.coins, Game.friends_rescued, _hurt, _respawns])


func _spring_cage() -> void:
	_steer(_flat(_p.global_position, LevelScript.SPRINGS[0]).normalized())
	var top := -INF
	for i in 180:
		await _ticks(1)
		top = maxf(top, _p.global_position.y)
		var over: bool = _p.global_position.y > 6.1
		if _p.velocity.y > 8.0:
			_release()
		if over:
			_steer(Vector3.RIGHT)
		if _p.is_on_floor() and _p.global_position.y > 5.9:
			break
	print("spring height above the pad: %.2f" % (top - 2.4))
	_check(_p.is_on_floor() and _p.global_position.y > 5.9 and await _free_friend(1), "spring leads to cage 2")


func _jump_and_dive(dir: Vector3) -> void:
	_steer(dir)
	Input.action_press("jump")
	await _ticks(22)
	Input.action_press("attack")
	await _ticks(3)
	Input.action_release("attack")
	for i in 60:
		if _p.is_on_floor():
			break
		await _ticks(1)
	_release()


func _put(pos: Vector3) -> void:
	_release()
	_p.velocity = Vector3.ZERO
	_p.global_position = pos + Vector3.UP * 0.1
	await _ticks(30)


## The last ground before the edge, half a metre back, walking from `from` along `dir`.
func _edge(from: Vector3, dir: Vector3) -> Vector3:
	for i in 300:
		var spot := from + dir * i * 0.1
		if not _ray(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 0.6):
			return from + dir * (i * 0.1 - 0.5)
	return from


## Runs up over the last metres and leaves at full speed at the edge.
func _run_up(from: Vector3, dir: Vector3) -> void:
	var edge := _edge(from, dir)
	await _go(edge - dir * 2.0, 0.3)
	_steer(dir)
	for i in 60:
		if (_p.global_position - edge).dot(dir) > 0.0:
			break
		await _ticks(1)


func _dive_from(start: Vector3, dir: Vector3) -> void:
	await _put(start)
	await _run_up(start, dir)
	await _jump_and_dive(dir)


func _optional_routes() -> void:
	Game.state = Game.State.PLAYING
	await _dive_from(Vector3(-5, 2.4, -86), Vector3(-1, 0, 0.05).normalized())
	_check(_p.is_on_floor() and _p.global_position.x < -15.8, "dive reaches the side island: %s" % _p.global_position)
	_check(await _free_friend(2), "cage 3 freed")
	await _dive_from(Vector3(-19, 2.4, -85.4), Vector3(1, 0, -0.05).normalized())
	_check(_p.is_on_floor() and _p.global_position.x > -9.5, "dive back works: %s" % _p.global_position)
	await _short_cut()
	await _put(Vector3(-4, 1.2, -21))
	_check(await _go(Vector3(-5, -3.4, -28), 1.0, 4.0), "jump down into the hollow")
	await _leave_hollow()
	await _dive_from(LevelScript.ISLAND_TOP.stone, Vector3(-0.62, 0, -0.78).normalized())
	_check(_p.is_on_floor() and _p.global_position.y > 12.4, "dive from the stone skips the last platform: %s" % _p.global_position)
	await _put(Vector3(27, 13.4, -182))
	_check(await _go(Vector3(20.2, 13.4, -182), 0.7, 4.0), "jump to the tower")
	await _climb_shaft()
	await _put(Vector3(18.1, 20.9, -182))
	var step := LevelScript.spiral_step(2)
	await _jump_and_dive((step - _p.global_position).slide(Vector3.UP).normalized())
	_check(_p.is_on_floor() and absf(_p.global_position.y - step.y) < 0.3, "dive from the tower to the climb: %s" % _p.global_position)


func _short_cut() -> void:
	var begun := Engine.get_physics_frames()
	await _put(Vector3(9.5, 6.0, -55))
	var here := Vector3(9.5, 6.0, -55)
	for target: Vector3 in [LevelScript.ISLAND_TOP.pillar_a, LevelScript.ISLAND_TOP.pillar_b, Vector3(9.6, 2.4, -88)]:
		var dir := _flat(here, target).normalized()
		await _run_up(here, dir)
		await _jump_and_dive(dir)
		here = target
		_check(_p.is_on_floor() and absf(_p.global_position.y - target.y) < 0.3, "short cut: landed at %s" % _p.global_position)
	print("short cut takes %.1f s" % ((Engine.get_physics_frames() - begun) / 60.0))


func _leave_hollow() -> void:
	_steer(_flat(_p.global_position, LevelScript.SPRINGS[1]).normalized())
	for i in 200:
		await _ticks(1)
		if _p.velocity.y > 8.0:
			_release()
		if _p.global_position.y > 1.5:
			_steer(Vector3(0.35, 0, 1).normalized())
		if _p.is_on_floor() and _p.global_position.y > 1.0:
			break
		if i % 30 == 29 and _p.is_on_floor():
			_steer(_flat(_p.global_position, LevelScript.SPRINGS[1]).normalized())
	_release()
	_check(_p.is_on_floor() and _p.global_position.y > 1.0, "the spring leads out of the hollow: %s" % _p.global_position)


func _climb_shaft() -> void:
	await _put(Vector3(15, 13.4, -182))
	var side := Vector3.RIGHT
	var jumps := 0
	Input.action_press("jump")
	for i in 420:
		_steer(side)
		await _ticks(1)
		if i > 10:
			Input.action_release("jump")
		if _p.is_on_wall() and not _p.is_on_floor() and _p.get_wall_normal().dot(side) < -0.5 and _p.velocity.y < 3.0 and _p.global_position.y < 19.2:
			await _ticks(2)
			Input.action_press("jump")
			await _ticks(2)
			side = -side
			jumps += 1
		elif _p.move == PlayerScript.Move.LEDGE:
			# Hanging on the edge of the cage block: pull up.
			side = Vector3.LEFT
			await _ticks(2)
			Input.action_press("jump")
			await _ticks(2)
		elif _p.global_position.y > 19.2:
			side = Vector3.LEFT
		if _p.is_on_floor() and _p.global_position.y > 19.2:
			break
	_release()
	_check(_p.is_on_floor() and _p.global_position.y > 19.2, "wall jumps reach cage 5: %d jumps, at %s" % [jumps, _p.global_position])
	_check(await _free_friend(4), "cage 5 freed")
