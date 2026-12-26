extends Node
## The level builds, and the main path obeys the movement rules of CONTRACT.md.

const LevelScript := preload("res://scripts/level.gd")
const MAX_GAP := 3.5
const MAX_RISE := 2.0

var _fails := 0
var _level: Node3D


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	Game.reset_run()
	var begun := Time.get_ticks_msec()
	_level = LevelScript.new()
	add_child(_level)
	print("build ms: ", Time.get_ticks_msec() - begun)
	await _ticks(3)
	_check(Game.friends_total == 5, "5 friends, got %d" % Game.friends_total)
	var coins := _level.get_node("Coins").get_child_count()
	_check(coins >= 80 and coins <= 110, "coin count %d" % coins)
	var spawn := Game.checkpoint.origin
	var ground := _ground(spawn, 0.5, 2.0)
	_check(not is_nan(ground) and spawn.y - ground < 0.5, "spawn ground at %.2f" % ground)
	_check((-Game.checkpoint.basis.z).dot(Vector3.FORWARD) > 0.99, "spawn faces -Z")
	_check(Game.medal_times.size() == 3 and Game.friends_needed == 3, "run settings")
	_count_looks()
	_check_places()
	# Clear out what stands on the way but is not terrain.
	for i in 3:
		Game.rescue_friend()
	await _ticks(3)
	_check(_level.get_node("Gate").opened, "gate open for the path walk")
	await _walk_path()
	_check_enemy_walks()
	_check_optional()
	_check_coins()
	Game.reset_run()
	print("RESULT level: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Height of the ground at this place, NAN when there is none.
func _ground(pos: Vector3, up := 2.6, down := 3.0) -> float:
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * up, pos + Vector3.DOWN * down, Game.WORLD)
	var result := _level.get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if result.is_empty() else result.position.y


func _hold_mover(index: int, end: int) -> void:
	var mover: Node3D = _level.get_node("Mover%d" % index)
	mover.running = false
	mover.position = mover.point_a if end == 0 else mover.point_b
	await _ticks(3)


func _walk_path() -> void:
	var path := LevelScript.main_path()
	var length := 0.0
	var worst_gap := 0.0
	var worst_rise := 0.0
	for i in path.size():
		var stop: Array = path[i]
		if stop.size() > 2:
			await _hold_mover(stop[2], stop[3])
		var here: Vector3 = stop[0]
		var ground := _ground(here, 0.5, 0.5)
		if is_nan(ground) or absf(ground - here.y) > 0.15:
			_check(false, "no ground at waypoint %d %s" % [i, here])
		if i == 0:
			continue
		var from: Vector3 = path[i - 1][0]
		length += from.distance_to(here)
		if stop[1] == "ride":
			continue
		var found := _measure(from, here)
		worst_gap = maxf(worst_gap, found.x)
		worst_rise = maxf(worst_rise, found.y)
		if found.x > MAX_GAP or found.y > MAX_RISE + 0.01:
			_check(false, "segment %d %s -> %s gap %.2f rise %.2f" % [i, from, here, found.x, found.y])
	_check(worst_gap <= MAX_GAP and worst_rise <= MAX_RISE + 0.01, "path: worst gap %.2f, worst rise %.2f, length %.0f m, %.0f s at 7 m/s" % [worst_gap, worst_rise, length, length / 7.0])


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
		var close := Geometry3D.get_closest_point_to_segment(pos, path[i - 1][0], path[i][0])
		if close.distance_to(pos) <= reach:
			return true
	return false


func _check_places() -> void:
	var on_path := 0
	for i in LevelScript.CAGES.size():
		var cage: Array = LevelScript.CAGES[i]
		# The spring rock stands beside the path, so its height does not count.
		var near := _near_path(cage[0] - Vector3.UP * (3.6 if cage[2] == "spring" else 0.0), 7.5)
		_check(near or cage[2] != "", "cage %d near the path or optional (%s)" % [i + 1, cage[2]])
		var ground := _ground(cage[0] + Vector3(0, 0, 1.2), 0.5, 0.5)
		_check(absf(ground - cage[0].y) < 0.1, "cage %d stands on ground" % (i + 1))
		if near and cage[2] != "dive" and cage[0].z > LevelScript.GATE.z:
			on_path += 1
	_check(on_path >= 3, "cages beside the path before the gate: %d" % on_path)
	for entry in LevelScript.CHECKPOINTS:
		var pos: Vector3 = entry[0]
		_check(_near_path(pos, 1.0) and absf(_ground(pos, 0.5, 0.5) - pos.y) < 0.1, "checkpoint %s on the path" % pos)
	_check(_near_path(LevelScript.GATE, 0.5), "gate on the path")
	_check(_near_path(LevelScript.GOAL, 0.5), "goal on the path")
	for pos in LevelScript.CRATES + LevelScript.SPRINGS:
		_check(absf(_ground(pos + Vector3(0.8, 0, 0), 0.5, 0.5) - pos.y) < 0.1, "crate or spring %s on ground" % pos)
	for entry in LevelScript.TREES + LevelScript.BOULDERS:
		_check(absf(_ground(entry[0] + Vector3(0, 0, entry[1] + 0.2), 0.5, 0.5) - entry[0].y) < 0.1 and not _near_path(entry[0], 2.0), "tree or boulder %s on ground, off the path" % entry[0])
	for entry in LevelScript.THORNS:
		_check(not _near_path(entry[0], entry[1].y + 0.6), "thorns %s leave the path free" % entry[0])


func _check_enemy_walks() -> void:
	for entry in LevelScript.ENEMIES:
		var ok := true
		for i in 21:
			var pos: Vector3 = entry[0].lerp(entry[1], i / 20.0)
			ok = ok and absf(_ground(pos, 1.0, 0.5) - pos.y) < 0.1
		_check(ok, "enemy walk %s clear and on ground" % entry[0])


## Optional routes: gap and rise against the special moves.
func _check_optional() -> void:
	var dive := _measure(Vector3(-5, 2.4, -86.2), Vector3(-20, 2.4, -85.2))
	_check(dive.x > 7.7 and dive.x <= 8.4 and dive.y < 0.1, "dive to the side island: gap %.2f" % dive.x)
	# The short cut: three dives from the mill rock over two pillars to the waterfall.
	var hops: Array[Vector3] = [Vector3(9.5, 6.0, -55), LevelScript.ISLAND_TOP.pillar_a, LevelScript.ISLAND_TOP.pillar_b, Vector3(9.6, 2.4, -88)]
	for i in 3:
		var hop := _measure(hops[i], hops[i + 1])
		_check(hop.x > 7.7 and hop.x <= 8.9 and hop.y < 0.1, "short cut dive %d: gap %.2f" % [i + 1, hop.x])
	var islet := _measure(Vector3(29, 13.4, -182), Vector3(20.2, 13.4, -182))
	_check(islet.x <= 3.5, "to the tower: gap %.2f" % islet.x)
	var step := LevelScript.spiral_step(2)
	_check(step.y < 20.9 and 20.9 - step.y < 3.0 and step.x - 1.8 - 18.7 <= 7.6, "from the tower to the climb: gap %.2f, %.1f m down" % [step.x - 1.8 - 18.7, 20.9 - step.y])
	# Every hidden or low place has a way out: the spring of the hollow throws high enough.
	var speed: float = LevelScript.SPRING_SPEEDS[1]
	_check(speed * speed / (2.0 * 29.5) > 1.2 - LevelScript.SPRINGS[1].y + 1.0, "the hollow's spring reaches the terrace")
	var space := _level.get_world_3d().direct_space_state
	var a := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(15, 17.6, -182), Vector3(5, 17.6, -182), Game.WORLD))
	var b := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(15, 17.6, -182), Vector3(27, 17.6, -182), Game.WORLD))
	var width: float = b.position.x - a.position.x
	_check(width >= 2.5 and width <= 3.5, "shaft width %.2f" % width)


func _check_coins() -> void:
	var shape := SphereShape3D.new()
	shape.radius = 0.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Game.WORLD
	var buried := 0
	for coin: Node3D in _level.get_node("Coins").get_children():
		query.transform = coin.global_transform
		var hits := _level.get_world_3d().direct_space_state.intersect_shape(query, 1)
		# The lift passes through its own coins; that is intended.
		if not hits.is_empty() and not hits[0].collider is AnimatableBody3D:
			buried += 1
			print("coin inside something: ", coin.global_position, " ", hits[0].collider.name)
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
