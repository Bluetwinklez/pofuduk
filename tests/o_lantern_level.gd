extends Node3D
## "Fener Vadisi" builds, its counts are right and the main path obeys the rules of CONTRACT.md.

const LevelScript := preload("res://scripts/levels/level_lantern.gd")
const MAX_GAP := 3.5
const MAX_RISE := 2.0
## The low bounce of a mushroom goes about 4 m far and 2.5 m high.
const MAX_FLIGHT := 5.0
const MAX_LIFT := 2.0
## Without the platforms and mushrooms these gaps must stay impossible.
const MIN_VOID := 8.5

var _fails := 0
var _level: Node3D


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.level = "lantern"
	Game.reset_run()
	_check(Game.level_entry().script == "res://scripts/levels/level_lantern.gd", "Game.LEVELS names this script")
	var begun := Time.get_ticks_msec()
	_level = LevelScript.new()
	add_child(_level)
	print("build ms: ", Time.get_ticks_msec() - begun)
	await _ticks(3)
	_check(Game.friends_total == 5 and Game.friends_needed == 3, "5 friends, 3 needed")
	var coins := _level.get_node("Coins").get_child_count()
	_check(coins >= 80 and coins <= 110, "coin count %d" % coins)
	_check(LevelScript.CHECKPOINTS.size() == 6 and LevelScript.CRATES.size() == 6 and LevelScript.ENEMIES.size() == 8, "checkpoints, crates, enemies")
	_check(_level.field.lit and _level.field.lanterns.size() == 15 and _level.caps.size() == 4, "lanterns lit at the start, mushrooms")
	_check(_level.landmark_position.distance_to(LevelScript.TOWER) < 30.0, "the camera intro looks at the great lantern")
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
	await _walk_path()
	_check_enemy_walks()
	_check_coins()
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT lantern level: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


## Height of the ground at this place, NAN when there is none.
func _ground(pos: Vector3, up := 2.6, down := 3.0) -> float:
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * up, pos + Vector3.DOWN * down, Game.WORLD)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if result.is_empty() else result.position.y


func _show(lit: bool) -> void:
	if _level.field.lit != lit:
		_level.field._rest = 0.0
		_level.field.switch(0)


func _walk_path() -> void:
	var path := LevelScript.main_path()
	var length := 0.0
	var worst := Vector2.ZERO
	for i in path.size():
		var here: Vector3 = path[i][0]
		if path[i][1] in ["field", "fly"]:
			_show(path[i][2])
			await _ticks(2)
		var ground := _ground(here, 0.6, 0.6)
		if here != LevelScript.GOAL and (is_nan(ground) or absf(ground - here.y) > 0.2):
			_check(false, "no ground at waypoint %d %s" % [i, here])
		if i == 0:
			continue
		var from: Vector3 = path[i - 1][0]
		length += from.distance_to(here)
		if path[i][1] == "fly":
			var way := Vector2(here.x - from.x, here.z - from.z).length()
			_check(way <= MAX_FLIGHT and here.y - from.y <= MAX_LIFT, "bounce to %s: %.1f m far, %.1f m up" % [here, way, here.y - from.y])
			continue
		var found := _measure(from, here)
		worst = worst.max(found)
		if found.x > MAX_GAP or found.y > MAX_RISE + 0.01:
			_check(false, "segment %d %s -> %s gap %.2f rise %.2f" % [i, from, here, found.x, found.y])
	_check(worst.x <= MAX_GAP and worst.y <= MAX_RISE + 0.01, "path: worst gap %.2f, worst rise %.2f, length %.0f m, %.0f s at 7 m/s" % [worst.x, worst.y, length, length / 7.0])


## From the edge of one court to the next, without clouds and baskets.
func _check_voids() -> void:
	for pair: Array in [["terrace", "garden"], ["garden", "islet_a"], ["islet_a", "islet_b"], ["islet_b", "orchard"], ["orchard", "islet_c"], ["islet_c", "yard"], ["court", "islet_d"], ["islet_d", "islet_e"], ["islet_e", "top"], ["top", "back"], ["court", "perch"]]:
		var from: Array = LevelScript.ISLANDS[pair[0]]
		var to: Array = LevelScript.ISLANDS[pair[1]]
		var offset: Vector3 = to[0] - from[0]
		var gap: float = absf(offset.x) - from[1] - to[1] if absf(offset.x) > absf(offset.z) else absf(offset.z) - from[2] - to[2]
		_check(gap >= MIN_VOID, "void %s - %s: %.1f m" % [pair[0], pair[1], gap])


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
		if _near_path(cage[0], 7.0):
			on_path += 1
	_check(on_path >= 3, "cages beside the path: %d" % on_path)
	for entry in LevelScript.CHECKPOINTS:
		_check(_near_path(entry[0], 1.0) and absf(_ground(entry[0], 0.5, 0.5) - entry[0].y) < 0.1, "checkpoint %s on the path" % entry[0])
	_check(_near_path(LevelScript.GATE, 0.5) and _near_path(LevelScript.GOAL, 0.5), "gate and goal on the path")
	for pos in LevelScript.CRATES:
		_check(absf(_ground(pos + Vector3(0.8, 0, 0), 0.5, 0.5) - pos.y) < 0.1 and absf(_ground(pos + Vector3(-0.8, 0, 0), 0.5, 0.5) - pos.y) < 0.1, "crate %s on ground" % pos)
	for entry in LevelScript.PROPS:
		# Flowers have no body, so they may grow closer to the way.
		_check(absf(_ground(entry[1] + Vector3(0, 0, 0.6), 0.5, 0.5) - entry[1].y) < 0.1 and not _near_path(entry[1], 1.2 if entry[0] == "bells" else 1.6), "%s %s on ground, off the path" % [entry[0], entry[1]])
	var rise: float = LevelScript.BLOCK[1].y
	_check(rise > 2.6 + 1.7 and rise < 0.5 + 5.0 - 0.3, "the block needs the high bounce: %.1f m" % rise)
	for i in LevelScript.LANTERNS.size():
		var lantern: Array = LevelScript.LANTERNS[i]
		if not lantern[1]:
			_check(absf(_ground(lantern[0] + Vector3(0.9, 0, 0), 0.5, 0.5) - lantern[0].y) < 0.1 and not _near_path(lantern[0], 0.7), "lantern %d on ground, beside the path" % i)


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
