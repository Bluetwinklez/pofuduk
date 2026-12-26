extends Node3D
## "Kar Tepeleri" builds, its counts are right and the main path obeys the rules of CONTRACT.md.

const LevelScript := preload("res://scripts/levels/level_snow.gd")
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
	Game.save.level = "snow"
	Game.reset_run()
	_check(Game.level_entry().script == "res://scripts/levels/level_snow.gd", "Game.LEVELS names this script")
	var begun := Time.get_ticks_msec()
	_level = LevelScript.new()
	add_child(_level)
	print("build ms: ", Time.get_ticks_msec() - begun)
	await _ticks(3)
	_check(Game.friends_total == 5 and Game.friends_needed == 3, "5 friends, 3 needed")
	var coins := _level.get_node("Coins").get_child_count()
	_check(coins >= 80 and coins <= 110, "coin count %d" % coins)
	_check(LevelScript.CHECKPOINTS.size() == 5 and LevelScript.CRATES.size() == 6 and LevelScript.ENEMIES.size() == 10, "checkpoints, crates, enemies")
	_check(Game.medal_times.size() == 3 and Game.kill_y < -5.0, "medal times, kill height %.1f" % Game.kill_y)
	_check(get_tree().get_nodes_in_group("sun").size() == 1, "one sun in the group")
	var spawn := Game.checkpoint.origin
	_check(absf(_ground(spawn, 0.5, 2.0) - spawn.y) < 0.3 and (-Game.checkpoint.basis.z).dot(Vector3.FORWARD) > 0.99, "spawn on ground, faces -Z")
	_count_looks()
	_check_places()
	_check_short_cuts()
	for i in 3:
		Game.rescue_friend()
	await _ticks(3)
	_check(_level.get_node("Gate").opened, "gate opens with 3 friends")
	_walk_path()
	_check_enemy_walks()
	_check_coins()
	Game.reset_run()
	Game.save = saved
	Game._save()
	print("RESULT snow level: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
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
		if path[i][1] == "wind":
			_check_wind(path[i][2], from, here)
			continue
		var found := _measure(from, here)
		worst = worst.max(found)
		if found.x > MAX_GAP or found.y > MAX_RISE + 0.01:
			_check(false, "segment %d %s -> %s gap %.2f rise %.2f" % [i, from, here, found.x, found.y])
	_check(worst.x <= MAX_GAP and worst.y <= MAX_RISE + 0.01, "path: worst gap %.2f, worst rise %.2f, length %.0f m, %.0f s at 7 m/s" % [worst.x, worst.y, length, length / 7.0])


## The column starts below the place it is entered from, ends above the landing and is near both.
func _check_wind(index: int, from: Vector3, to: Vector3) -> void:
	var wind: Array = LevelScript.WINDS[index]
	var foot: Vector3 = wind[0]
	var entry := foot
	entry.y = from.y
	var exit := foot
	exit.y = to.y
	var gap_in := _measure(from, entry).x - float(wind[2])
	var gap_out := _measure(to, exit).x - float(wind[2])
	var over: float = wind[1] - to.y
	_check(gap_in <= 2.5 and gap_out <= 2.5 and foot.y <= from.y and over >= 1.0 and over <= 2.0, "wind %d: gap in %.2f, gap out %.2f, %.1f m above the landing" % [index, gap_in, gap_out, over])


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
	for entry in LevelScript.PINES + LevelScript.ROCKS + LevelScript.SNOWMEN + LevelScript.CRYSTALS + [LevelScript.IGLOO]:
		var side: float = 1.4 if entry[1] > 1.4 or entry[1] < 0.0 else entry[1]
		_check(absf(_ground(entry[0] + Vector3(0, 0, side * 0.8 + 0.2), 0.5, 0.5) - entry[0].y) < 0.1 and not _near_path(entry[0], 1.9), "decoration %s on ground, off the path" % entry[0])
	var rock: Array = LevelScript.POUND_ROCK
	_check(rock[1].y > 4.3 and rock[1].y < 5.6, "pound rock %.1f m: more than jump and ledge grab" % rock[1].y)


## Optional ways: dives of at most 6.5 m, a shaft made for wall jumps, a way back from the ledge.
func _check_short_cuts() -> void:
	var floe: Vector3 = LevelScript.ISLAND_TOP.floe
	for pair: Array in [[Vector3(-6.4, 1, -22.9), floe], [floe, Vector3(-22.4, 1.8, -38.5)]]:
		var hop := _measure(pair[0], pair[1])
		_check(hop.x > 7.4 and hop.x <= 8.2 and hop.y < 0.6, "dive over the floe: gap %.2f, rise %.2f" % [hop.x, hop.y])
	var left: Array = LevelScript.SHAFT[0]
	var right: Array = LevelScript.SHAFT[1]
	var width: float = right[0].x - right[1].x * 0.5 - left[0].x - left[1].x * 0.5
	_check(width >= 2.5 and width <= 3.5, "shaft width %.2f" % width)
	var last: Array = LevelScript.WINDS[4]
	var top: Vector3 = left[0] + Vector3.UP * left[1].y
	_check(absf(top.x - left[1].x * 0.5 - last[0].x) - last[2] <= 2.0 and top.y > last[0].y and top.y < last[1] - 4.0, "the shaft leads to the last wind")
	var back: Array = LevelScript.WINDS[5]
	var edge := _measure(back[0] + Vector3.UP * 4.8, Vector3(-15.6, 17, -98))
	_check(back[1] >= 18.0 and back[1] <= 19.0 and edge.x - back[2] <= 3.5, "wind back from the ledge: gap %.2f" % (edge.x - back[2]))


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
