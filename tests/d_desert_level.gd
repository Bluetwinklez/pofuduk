extends Node3D
## "Kum Harabeleri" builds, its counts are right and the main path obeys the rules of CONTRACT.md.

const LevelScript := preload("res://scripts/levels/level_desert.gd")
const MAX_GAP := 3.5
const MAX_RISE := 2.0

var _fails := 0
var _level: Node3D


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "desert"
	Game.reset_run()
	_check(Game.level_entry().script == "res://scripts/levels/level_desert.gd", "Game.LEVELS names this script")
	var begun := Time.get_ticks_msec()
	_level = LevelScript.new()
	add_child(_level)
	print("build ms: ", Time.get_ticks_msec() - begun)
	await _ticks(3)
	_check(Game.friends_total == 5 and Game.friends_needed == 3, "5 friends, 3 needed")
	var coins := _level.get_node("Coins").get_child_count()
	_check(coins >= 80 and coins <= 110, "coin count %d" % coins)
	_check(LevelScript.CHECKPOINTS.size() == 6 and LevelScript.CRATES.size() == 6 and LevelScript.ENEMIES.size() == 8, "checkpoints, crates, enemies")
	_check(_level.switches.size() == 5 and _level.lanes.size() == 7 and _level.slabs.size() == 5 and _level.doors.size() == 2, "sun stones, ball lanes, slabs, doors")
	_check_windows()
	_check(Game.medal_times.size() == 3 and Game.kill_y < -5.0, "medal times, kill height %.1f" % Game.kill_y)
	_check(get_tree().get_nodes_in_group("sun").size() == 1, "one sun in the group")
	var spawn := Game.checkpoint.origin
	_check(absf(_ground(spawn, 0.5, 2.0) - spawn.y) < 0.3 and (-Game.checkpoint.basis.z).dot(Vector3.FORWARD) > 0.99, "spawn on ground, faces -Z")
	_count_looks()
	_check_places()
	for i in 3:
		Game.rescue_friend()
	await _ticks(3)
	_check(_level.get_node("Gate").opened, "gate opens with 3 friends")
	_walk_shut()
	for target: Node3D in _level.slabs + _level.doors:
		target.set_open(true)
	await _ticks(90)
	_walk_path()
	_check_enemy_walks()
	_check_coins()
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT desert level: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Height of the ground at this place, NAN when there is none.
func _ground(pos: Vector3, up := 2.6, down := 3.0) -> float:
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * up, pos + Vector3.DOWN * down, Game.WORLD)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if result.is_empty() else result.position.y


func _walk_path() -> void:
	var path := LevelScript.main_path()
	var length := 0.0
	var worst := Vector2.ZERO
	for i in path.size():
		var here: Vector3 = path[i][0]
		var ground := _ground(here, 0.5, 0.5)
		if here != LevelScript.GOAL and (is_nan(ground) or absf(ground - here.y) > 0.15):
			_check(false, "no ground at waypoint %d %s" % [i, here])
		if i == 0:
			continue
		var from: Vector3 = path[i - 1][0]
		length += from.distance_to(here)
		var found := _measure(from, here)
		worst = worst.max(found)
		if found.x > MAX_GAP or found.y > MAX_RISE + 0.01:
			_check(false, "segment %d %s -> %s gap %.2f rise %.2f" % [i, from, here, found.x, found.y])
	_check(worst.x <= MAX_GAP and worst.y <= MAX_RISE + 0.01, "path: worst gap %.2f, worst rise %.2f, length %.0f m, %.0f s at 7 m/s" % [worst.x, worst.y, length, length / 7.0])


## With everything closed the doors and bridges must really stop the way.
func _walk_shut() -> void:
	var space := get_world_3d().direct_space_state
	for entry in LevelScript.DOORS:
		var query := PhysicsRayQueryParameters3D.create(entry[0] + Vector3(0, 1, 2), entry[0] + Vector3(0, 1, -2), Game.WORLD)
		_check(not space.intersect_ray(query).is_empty(), "closed door %s stops the way" % entry[0])
	for i in 2:
		_check(is_nan(_ground(LevelScript.SLABS[i][0])), "sunken bridge %d is not there to stand on" % i)


## How late a player who runs across a groove at full speed may start: the longest stretch of safe
## starting moments between two balls.
func _check_windows() -> void:
	var path := LevelScript.main_path()
	for i in _level.lanes.size():
		var lane: Node3D = _level.lanes[i]
		for k in range(1, path.size()):
			var from: Vector3 = path[k - 1][0]
			var to: Vector3 = path[k][0]
			var way: Array[Vector3] = []
			for step in 60:
				var pos := from.lerp(to, step / 59.0)
				if lane.in_lane(pos):
					way.append(pos)
			if way.size() < 3:
				continue
			var longest := 0.0
			var now := 0.0
			var cross := way[0].distance_to(way[-1]) / 7.0
			for t in int(lane.period * 2.0 * 30.0):
				var safe := true
				for n: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
					if _hit_at(lane, way[0].lerp(way[-1], n), t / 30.0 + cross * n):
						safe = false
				now = now + 1.0 / 30.0 if safe else 0.0
				longest = maxf(longest, now)
			_check(longest >= 1.5, "ball lane %d: %.1f s to start across at run speed, every %.1f s" % [i, longest, lane.period])


func _hit_at(lane: Node3D, pos: Vector3, ahead: float) -> bool:
	for i: int in lane._count:
		var age: float = lane._age(i, ahead)
		if age < lane._life() and lane._center(age).distance_to(pos + Vector3.UP * 0.55) <= lane.REACH:
			return true
	return false


## x = longest stretch without ground, y = highest step up, walking straight from one point to the other.
func _measure(from: Vector3, to: Vector3) -> Vector2:
	var steps := int(ceilf(Vector2(to.x - from.x, to.z - from.z).length() / 0.1))
	var gap := 0.0
	var worst := Vector2.ZERO
	var last := from.y
	for i in steps + 1:
		var pos := from.lerp(to, i / float(maxi(steps, 1)))
		pos.y = last
		var ground := _ground(pos)
		if is_nan(ground):
			gap += 0.1
			worst.x = maxf(worst.x, gap)
		else:
			gap = 0.0
			worst.y = maxf(worst.y, ground - last)
			last = ground
	return worst


func _near_path(pos: Vector3, reach: float) -> bool:
	var path := LevelScript.main_path()
	for i in range(1, path.size()):
		if Geometry3D.get_closest_point_to_segment(pos, path[i - 1][0], path[i][0]).distance_to(pos) <= reach:
			return true
	return false


func _check_places() -> void:
	var on_path := 0
	for i in LevelScript.CAGES.size():
		var cage: Array = LevelScript.CAGES[i]
		_check(absf(_ground(cage[0] + Vector3(0, 0, 1.2), 0.5, 0.5) - cage[0].y) < 0.1, "cage %d stands on ground" % (i + 1))
		if cage[2] == "":
			on_path += 1
			_check(_near_path(cage[0], 7.0), "cage %d near the path" % (i + 1))
	_check(on_path >= 3, "cages beside the path: %d" % on_path)
	for entry in LevelScript.CHECKPOINTS:
		_check(_near_path(entry[0], 1.0) and absf(_ground(entry[0], 0.5, 0.5) - entry[0].y) < 0.1, "checkpoint %s on the path" % entry[0])
	_check(_near_path(LevelScript.GATE, 0.5) and _near_path(LevelScript.GOAL, 0.5), "gate and goal on the path")
	for pos in LevelScript.CRATES:
		_check(absf(_ground(pos + Vector3(0.8, 0, 0), 0.5, 0.5) - pos.y) < 0.1 and absf(_ground(pos + Vector3(-0.8, 0, 0), 0.5, 0.5) - pos.y) < 0.1, "crate %s on ground" % pos)
	for entry in LevelScript.RUINS:
		var clear: bool = entry[0] in ["arch", "sun", "banner"] or not _near_path(entry[1], 1.6)
		_check(absf(_ground(entry[1] + Vector3(0, 0, 1.0 if entry[0] != "sun" else 1.4), 0.5, 0.5) - entry[1].y) < 0.1 and clear, "%s %s on ground, off the path" % [entry[0], entry[1]])
	for block in LevelScript.POUND_BLOCKS:
		var rise: float = block[1].y
		_check(rise > 4.3 and rise < 5.6, "pound block %.1f m: more than jump and ledge grab" % rise)
	for entry in LevelScript.WALLS:
		var clear := true
		for i in 9:
			var pos: Vector3 = entry[0].lerp(entry[1], i / 8.0)
			clear = clear and not _near_path(pos, 1.6) and absf(_ground(pos, 5.0, 0.5) - pos.y) < entry[2] + 0.1
		_check(clear, "broken wall %s on ground, off the path" % entry[0])
	# The plates of the shortcut leave gaps a plain jump can cross (5.5 m at most).
	var way := LevelScript.shortcut()
	for i in range(1, way.size()):
		var found := _measure(way[i - 1], way[i])
		_check(found.x <= 4.4 and found.y <= MAX_RISE, "shortcut step %d: gap %.1f, rise %.1f" % [i, found.x, found.y])


func _check_enemy_walks() -> void:
	for entry in LevelScript.ENEMIES:
		var ok := true
		for i in 21:
			var pos: Vector3 = entry[0].lerp(entry[1], i / 20.0)
			ok = ok and absf(_ground(pos, 1.0, 0.5) - pos.y) < 0.1
		_check(ok, "enemy walk %s clear and on ground" % entry[0])


func _check_coins() -> void:
	var shape := SphereShape3D.new()
	shape.radius = 0.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Game.WORLD
	var buried := 0
	for coin: Node3D in _level.get_node("Coins").get_children():
		query.transform = coin.global_transform
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			buried += 1
			print("coin inside something: ", coin.global_position)
	_check(buried == 0, "no coin inside a solid")


## Upper limit for draw calls: every surface in the level, as if all were on screen.
func _count_looks() -> void:
	var surfaces := 0
	var shadowed := 0
	var triangles := 0
	for node: GeometryInstance3D in _level.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		var copies := 1
		if node is MeshInstance3D:
			mesh = node.mesh
		elif node is MultiMeshInstance3D:
			mesh = node.multimesh.mesh
			copies = node.multimesh.instance_count
		if mesh == null:
			surfaces += 2
			continue
		surfaces += mesh.get_surface_count()
		if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadowed += mesh.get_surface_count()
		triangles += mesh.get_faces().size() / 3 * copies
	print("draw surfaces in the whole level: %d, of which cast shadows: %d, triangles: %d" % [surfaces, shadowed, triangles])
	_check(surfaces + shadowed < 350, "draw calls below 350 even with everything visible")
