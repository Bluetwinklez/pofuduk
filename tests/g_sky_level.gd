extends Node3D
## "Bulut Şatosu" builds, its counts are right and the main path obeys the rules of CONTRACT.md.

const LevelScript := preload("res://scripts/levels/level_sky.gd")
const MAX_GAP := 3.5
const MAX_RISE := 2.0
## Longest way from the middle of a cloud to the next edge, highest rise there: the throw goes about
## 7 m far at its own height and 4.2 m high.
const MAX_FLIGHT := 5.5
const MAX_LIFT := 3.0
## Without the clouds and windmills these gaps must stay impossible.
const MIN_VOID := 8.5

var _fails := 0
var _level: Node3D


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "sky"
	Game.reset_run()
	_check(Game.level_entry().script == "res://scripts/levels/level_sky.gd", "Game.LEVELS names this script")
	var begun := Time.get_ticks_msec()
	_level = LevelScript.new()
	add_child(_level)
	print("build ms: ", Time.get_ticks_msec() - begun)
	await _ticks(3)
	_check(Game.friends_total == 5 and Game.friends_needed == 3, "5 friends, 3 needed")
	var coins := _level.get_node("Coins").get_child_count()
	_check(coins >= 80 and coins <= 110, "coin count %d" % coins)
	_check(LevelScript.CHECKPOINTS.size() == 6 and LevelScript.CRATES.size() == 6 and LevelScript.ENEMIES.size() == 8, "checkpoints, crates, enemies")
	_check(_level.pads.size() == 12 and _level.wheels.size() == 3, "cloud pads, windmills")
	_check(_level.landmark_position.distance_to(LevelScript.CASTLE) < 30.0, "the camera intro looks at the castle")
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
	_check_voids()
	_walk_path()
	_check_enemy_walks()
	_check_coins()
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT sky level: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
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
		match path[i][1]:
			"pad", "fly":
				var on_pad: bool = path[i - 1][1] == "pad"
				var far: float = _reach(from, here) if on_pad else _reach(here, from) - LevelScript.PADS[path[i][2]][1]
				_check(far <= (MAX_FLIGHT if on_pad else MAX_GAP) and here.y - from.y <= (MAX_LIFT if on_pad else MAX_RISE) + 0.6, "%s to %s: %.1f m far, %.1f m up" % ["throw" if on_pad else "jump", here, far, here.y - from.y])
				continue
			"wheel":
				var near: Vector3 = _level.wheels[path[i][2][0]].position + Vector3(0, 0, 5.2 + 1.35)
				var end: Vector3 = _level.wheels[path[i][2][-1]].position - Vector3(0, 0, 5.2 + 1.35)
				_check(absf(near.y - from.y) < 1.0 and _edge_gap(from, near) < 2.0, "first basket %.1f m from the edge" % _edge_gap(from, near))
				_check(here.y - end.y < 2.5 and here.y >= end.y and _edge_gap(here, end) < 2.0, "last basket %.1f m from the edge" % _edge_gap(here, end))
				continue
		var found := _measure(from, here)
		worst = worst.max(found)
		if found.x > MAX_GAP or found.y > MAX_RISE + 0.01:
			_check(false, "segment %d %s -> %s gap %.2f rise %.2f" % [i, from, here, found.x, found.y])
	_check(worst.x <= MAX_GAP and worst.y <= MAX_RISE + 0.01, "path: worst gap %.2f, worst rise %.2f, length %.0f m, %.0f s at 7 m/s" % [worst.x, worst.y, length, length / 7.0])


## From the edge of one court to the next, without clouds and baskets.
func _check_voids() -> void:
	for pair: Array in [["terrace", "garden"], ["garden", "bailey"], ["bailey", "millyard"], ["yard", "bell"], ["bell", "top"]]:
		var from: Array = LevelScript.ISLANDS[pair[0]]
		var to: Array = LevelScript.ISLANDS[pair[1]]
		var offset: Vector3 = to[0] - from[0]
		var gap: float = absf(offset.x) - from[1] - to[1] if absf(offset.x) > absf(offset.z) else absf(offset.z) - from[2] - to[2]
		_check(gap >= MIN_VOID, "void %s - %s: %.1f m" % [pair[0], pair[1], gap])


## Distance from the middle of a cloud to the edge of the court it throws to.
func _reach(from: Vector3, to: Vector3) -> float:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	for i in int(flat.length() / 0.1):
		var pos := from + flat.normalized() * i * 0.1
		pos.y = to.y
		if i > 20 and not is_nan(_ground(pos, 0.4, 0.4)):
			return i * 0.1
	return flat.length()


## Free distance between a court and a point beside it.
func _edge_gap(court: Vector3, beside: Vector3) -> float:
	var flat := Vector3(court.x - beside.x, 0, court.z - beside.z)
	for i in int(flat.length() / 0.05):
		var pos := beside + flat.normalized() * i * 0.05
		pos.y = court.y
		if not is_nan(_ground(pos, 0.3, 0.3)):
			return i * 0.05
	return INF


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
	for entry in LevelScript.PROPS:
		_check(absf(_ground(entry[1] + Vector3(0, 0, 1.3), 0.5, 0.5) - entry[1].y) < 0.1 and not _near_path(entry[1], 1.6), "%s %s on ground, off the path" % [entry[0], entry[1]])
	# Blocks for the high throw only: above the ordinary throw with a ledge grab, below the high one.
	for pair: Array in [[7, LevelScript.TOWERS[0]], [11, LevelScript.TOWERS[1]], [8, [LevelScript.ISLANDS.perch[0], Vector3.ZERO]]]:
		var rise: float = pair[1][0].y + pair[1][1].y - LevelScript.PADS[pair[0]][0].y
		_check(rise > 4.2 + 1.7 and rise < 7.5 - 0.6, "cloud %d: %.1f m up needs the timed jump" % [pair[0], rise])
	var tower: float = LevelScript.MILL_TOPS[0] - LevelScript.WHEELS[0].y
	_check(tower > 4.6 and tower < 5.6, "windmill tower level with the highest basket")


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
