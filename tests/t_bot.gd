extends Node3D
## Shared part of the treasure tests t_meadow, t_snow and t_forest: builds a level with an empty
## record, checks the three hiding places, then drives the real player to them (no camera:
## move_forward is -Z).

const PlayerScript := preload("res://scripts/player.gd")
const TreasureScript := preload("res://scripts/things/treasure.gd")
const MOVES := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]
const PATH_FREE := 2.5

var _fails := 0
var _level: Node3D
var _p: CharacterBody3D
var _respawns := 0


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func run(id: String, script: GDScript, routes: Callable) -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = id
	Game.save.levels = {}
	Game.save.character = "chick"
	Game.reset_run()
	_level = script.new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	await _ticks(20)
	Game.start_level()
	_check_places(script)
	await routes.call()
	_check(Game.level_treasures(id) == 3, "all treasures of the level found: %d" % Game.level_treasures(id))
	await _check_ghosts(script)
	Game.save = saved
	Game._save()
	print("RESULT treasures %s: " % id, "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _treasures(level: Node3D) -> Array[Node]:
	return level.get_children().filter(func(n: Node) -> bool: return n.get_script() == TreasureScript)


func _check_places(script: GDScript) -> void:
	var found := _treasures(_level)
	_check(found.size() == 3 and found.map(func(t: Node) -> int: return t.index) == [0, 1, 2], "exactly three treasures")
	var path: Array = script.main_path()
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.5
	for t: Node3D in found:
		var pos := t.global_position
		var near := INF
		for i in range(1, path.size()):
			near = minf(near, Geometry3D.get_closest_point_to_segment(pos, path[i - 1][0], path[i][0]).distance_to(pos))
		_check(near >= PATH_FREE, "treasure %d is %.1f m from the required path" % [t.index, near])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.6, pos + Vector3.DOWN * 0.6, Game.WORLD))
		_check(not hit.is_empty() and absf(hit.position.y - pos.y) < 0.12, "treasure %d stands on ground" % t.index)
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = ball
		query.collision_mask = Game.WORLD
		query.transform.origin = pos + Vector3.UP * TreasureScript.FLOAT_HEIGHT
		_check(space.intersect_shape(query, 1).is_empty(), "treasure %d is not inside anything" % t.index)


## The same level again: every found treasure is a ghost that gives nothing.
func _check_ghosts(script: GDScript) -> void:
	_level.queue_free()
	await _ticks(3)
	_level = script.new()
	add_child(_level)
	await _ticks(3)
	var found := _treasures(_level)
	_check(found.size() == 3 and found.all(func(t: Node) -> bool: return t.ghost), "all three are ghosts on replay")
	var told: Array[int] = []
	var on_treasure := func(index: int, _count: int) -> void: told.append(index)
	Game.treasure_collected.connect(on_treasure)
	await _put(found[0].global_position)
	Game.treasure_collected.disconnect(on_treasure)
	_check(told.is_empty() and is_instance_valid(found[0]), "walking into a ghost gives nothing")


func _held(index: int) -> bool:
	return Game.has_treasure(Game.level_id(), index)


## Walks from a place to the treasure like a player would, by the points in between.
func _walk_to(index: int, start: Vector3, way: Array[Vector3], what: String) -> void:
	await _put(start)
	_check(not _held(index), "treasure %d is still there before the walk" % index)
	var ok := true
	for point in way:
		ok = ok and await _go(point)
	_check(ok and _held(index), "treasure %d reached: %s" % [index, what])


func _way_back(index: int, way: Array[Vector3]) -> void:
	var ok := true
	for point in way:
		ok = ok and await _go(point)
	_check(ok, "way back from treasure %d" % index)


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


func _put(pos: Vector3) -> void:
	_release()
	_p.velocity = Vector3.ZERO
	Game.hearts = 3
	Game.kill_y = -50.0  # the level sets it again within a few frames
	_p.global_position = pos + Vector3.UP * 0.1
	await _ticks(30)


## Runs to a point, jumping at edges and steps and slowing down in time like a player would.
func _go(goal: Vector3, reach := 0.7, seconds := 8.0) -> bool:
	var start_respawns := _respawns
	for i in int(seconds * 60):
		var here := _p.global_position
		var to := _flat(here, goal)
		if to.length() < reach and absf(here.y - goal.y) < 0.5 and _p.is_on_floor():
			_release()
			return true
		if _respawns > start_respawns:
			break
		var dir := to.normalized()
		_steer(dir * clampf(sqrt(2.0 * 12.0 * to.length()) / 7.0, 0.3, 1.0))
		if _p.is_on_floor():
			var ahead := here + dir * 0.7
			var edge := not _ray(ahead + Vector3.UP * 0.4, ahead + Vector3.DOWN * 0.6) and to.length() > 0.9
			var step := goal.y > here.y + 0.4 and _ray(here + Vector3.UP * 0.4, here + Vector3.UP * 0.4 + dir * 1.4)
			if edge or step:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
		elif _p.move == PlayerScript.Move.LEDGE:
			if i % 8 == 0:
				Input.action_press("jump")
			elif i % 8 == 4:
				Input.action_release("jump")
		elif _p.velocity.y <= 0.0:
			Input.action_release("jump")
		await _ticks(1)
	_release()
	print("  bot stuck at %s going to %s" % [_p.global_position, goal])
	return false
