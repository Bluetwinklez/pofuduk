extends Node3D
## "Mantar Ormanı" builds, its counts are right and the main path obeys the rules of CONTRACT.md.

const LevelScript := preload("res://scripts/levels/level_forest.gd")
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
	Game.save.level = "forest"
	Game.reset_run()
	_check(Game.level_entry().script == "res://scripts/levels/level_forest.gd", "Game.LEVELS names this script")
	var begun := Time.get_ticks_msec()
	_level = LevelScript.new()
	add_child(_level)
	print("build ms: ", Time.get_ticks_msec() - begun)
	await _ticks(3)
	_check(Game.friends_total == 5 and Game.friends_needed == 3, "5 friends, 3 needed")
	var coins := _level.get_node("Coins").get_child_count()
	_check(coins >= 80 and coins <= 110, "coin count %d" % coins)
	_check(LevelScript.CHECKPOINTS.size() == 5 and LevelScript.CRATES.size() == 6 and LevelScript.ENEMIES.size() == 8, "checkpoints, crates, enemies")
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
	_level.boss.beaten.emit()  # the last mushrooms grow
	await _ticks(180)
	_walk_path()
	_check_enemy_walks()
	_check_coins()
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT forest level: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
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
		if path[i][1] not in ["walk", "boss"]:
			_check_used(path[i], from)
			continue
		var found := _measure(from, here)
		worst = worst.max(found)
		if found.x > MAX_GAP or found.y > MAX_RISE + 0.01:
			_check(false, "segment %d %s -> %s gap %.2f rise %.2f" % [i, from, here, found.x, found.y])
	_check(worst.x <= MAX_GAP and worst.y <= MAX_RISE + 0.01, "path: worst gap %.2f, worst rise %.2f, length %.0f m, %.0f s at 7 m/s" % [worst.x, worst.y, length, length / 7.0])


## Gaps and rises over the bounce caps and spin caps between two waypoints. Edge to edge: a round
## thing is its centre and its outer radius; a bounce adds the height it can throw.
func _check_used(stop: Array, from: Vector3) -> void:
	var kinds: PackedStringArray = stop[1].split(" ")
	var last := {"center": from, "radius": 0.0, "lift": MAX_RISE, "from_ground": true}
	for i in stop[2].size() + 1:
		var next := {"center": stop[0], "radius": 0.0, "lift": 0.0, "from_ground": true}
		if i < stop[2].size():
			var kind := kinds[mini(i, kinds.size() - 1)]
			var data: Array = (LevelScript.BOUNCES if kind == "bounce" else LevelScript.SPINS)[stop[2][i]]
			next = {"center": data[0], "radius": data[1] if kind == "bounce" else data[1] + data[3], "lift": 4.2 if kind == "bounce" else MAX_RISE, "from_ground": false}
		var gap: float = Vector2(next.center.x - last.center.x, next.center.z - last.center.z).length() - next.radius - last.radius
		var ground_end: Vector3 = last.center if last.from_ground else next.center
		var other: Vector3 = next.center if last.from_ground else last.center
		if last.from_ground or next.from_ground:
			gap -= _ground_reach(ground_end, other)
		var rise: float = next.center.y - last.center.y
		_check(gap <= MAX_GAP and rise <= last.lift, "%s %s: gap %.2f, rise %.2f of %.1f" % [stop[1], next.center, gap, rise, last.lift])
		last = next


## How far the ground goes on from here towards a place.
func _ground_reach(from: Vector3, to: Vector3) -> float:
	var dir := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	var reach := 0.0
	while reach < 12.0 and absf(_ground(from + dir * (reach + 0.1), 0.3, 0.3) - from.y) < 0.2:
		reach += 0.1
	return reach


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
	for entry in LevelScript.TALLS + LevelScript.TWINS + LevelScript.STUMPS:
		var side: float = entry[1]
		_check(absf(_ground(entry[0] + Vector3(0, 0, side * 0.8 + 0.2), 0.5, 0.5) - entry[0].y) < 0.1 and not _near_path(entry[0], 1.9), "decoration %s on ground, off the path" % entry[0])
	for entry in LevelScript.LOGS:
		_check(not _near_path((entry[0] + entry[1]) * 0.5, 1.9), "trunk %s off the path" % entry[0])
	# The shelves behind the goal climb in steps a jump can take.
	var last: Vector3 = LevelScript.ISLANDS.goal[0]
	for entry in LevelScript.SHELVES:
		_check(absf(_ground(entry[0], 0.5, 0.5) - entry[0].y) < 0.1 and entry[0].y - last.y <= MAX_RISE, "shelf %s: rise %.1f" % [entry[0], entry[0].y - last.y])
		last = entry[0]
	# The root of the shortcut has no gap.
	var bridge := LevelScript.ForestParts.bend(LevelScript.ROOT_BRIDGE, 60)
	var holes := 0
	for point in bridge:
		if is_nan(_ground(point, 0.6, 0.6)):
			holes += 1
	_check(holes == 0, "the long root carries everywhere, holes %d" % holes)
	var rise: float = LevelScript.POUND_CAP[0].y - LevelScript.ISLANDS.grove[0].y
	_check(rise > 4.3 and rise < 5.6, "pound cap %.1f m: more than jump and ledge grab" % rise)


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
