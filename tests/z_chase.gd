extends "res://tests/t_bot.gd"
## Escape challenges (tide_run on palm, stone_run on cave): standing still is caught, running the
## bot route wins without getting caught, the follower MeshInstance3D has no body or area and is
## freed on every end, and "reduce motion" does not stop the follower.

const List := preload("res://scripts/things/challenge_list.gd")
const Looks := preload("res://scripts/things/challenge_looks.gd")
const Parts := preload("res://scripts/level_parts.gd")
const HudScript := preload("res://scripts/challenge_hud.gd")

var _node: Node3D
var _ends: Array[String] = []
var _end_clock := 0.0


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.challenges = {}
	Game.save.character = "chick"
	Game.save.reduce_motion = false
	Game.apply_settings()
	Game.respawn_requested.connect(func(_x: Transform3D) -> void: _respawns += 1)
	_check_looks()
	_check(HudScript.TEXTS.get("caught", "") == "Yakalandın! Tekrar dene.", "HUD line for caught")
	for pair: Array in [["palm", "tide_run"], ["cave", "stone_run"]]:
		await _test_level(pair[0], pair[1])
	Game.save = saved
	Game._save()
	Game.apply_settings()
	print("RESULT z_chase: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check_looks() -> void:
	var tide := Looks.tide()
	var stone := Looks.stone()
	var tide_tris: int = tide.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3 if tide.get_surface_count() == 1 else 0
	var stone_tris: int = stone.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3 if stone.get_surface_count() == 1 else 0
	_check(tide.get_surface_count() == 1 and tide.surface_get_material(0) == Parts.vertex_material() and tide_tris > 0 and tide_tris <= 160,
		"tide mesh: %d triangles, vertex material" % tide_tris)
	_check(stone.get_surface_count() == 1 and stone.surface_get_material(0) == Parts.vertex_material() and stone_tris > 0 and stone_tris <= 140,
		"stone mesh: %d triangles, vertex material" % stone_tris)


func _test_level(level_id: String, challenge_id: String) -> void:
	print("[%s %s]" % [level_id, challenge_id])
	Game.save.level = level_id
	Game.reset_run()
	var level_script := ""
	for entry in Game.LEVELS:
		if entry.id == level_id:
			level_script = entry.script
	_level = load(level_script).new()
	add_child(_level)
	_p = PlayerScript.new()
	_p.transform = Game.checkpoint
	add_child(_p)
	await _ticks(20)
	Game.start_level()
	_node = _level.get_node("Challenges")
	_node.ended.connect(func(_i: int, result: String, _stats: Dictionary) -> void:
		_ends.append(result)
		_end_clock = _node.clock)
	var idx := -1
	for i in _node.list.size():
		if _node.list[i].id == challenge_id:
			idx = i
			break
	_check(idx >= 0, "%s found in %s" % [challenge_id, level_id])
	if idx < 0:
		_p.free()
		_level.free()
		await get_tree().physics_frame
		return

	var one: Dictionary = _node.list[idx]
	var head := float(one.chase.head)

	# 1. Standing still is caught between head and head + 1.5 s, player back at post, follower freed.
	await _touch(idx)
	var followers := _followers(_node)
	_check(followers.size() == 1 and _no_physics(followers[0]), "%s: one MeshInstance3D follower with no body or area" % challenge_id)
	var behind := _flat(_p.global_position, (followers[0] as Node3D).global_position).length() if followers.size() == 1 else 0.0
	_check(behind >= 2.0 and behind <= 5.0, "%s: follower starts behind the player, %.1f m away" % [challenge_id, behind])
	var before_respawns := _respawns
	_ends.clear()
	_end_clock = 0.0
	for i in int((head + 2.0) * 60):
		if _node.running < 0:
			break
		await _ticks(1)
	_check(_ends == ["caught"], "%s: standing still ends with caught (%s)" % [challenge_id, _ends])
	_check(_end_clock >= head and _end_clock <= head + 1.5, "%s: caught at %.2f s (expected %.1f..%.1f)" % [challenge_id, _end_clock, head, head + 1.5])
	_check(_respawns == before_respawns + 1 and _p.global_position.distance_to(_node.stand_place(idx).origin) < 0.6, "%s: player back at post" % challenge_id)
	_check(_followers(_node).is_empty(), "%s: follower gone after caught" % challenge_id)

	# 2. Running the bot route wins without being caught, follower freed.
	await _touch(idx)
	_ends.clear()
	var way := 0.0  # what the bot walks, for the slow walker below
	var last := _p.global_position
	for i in 60 * 45:
		if _node.running < 0:
			break
		var target: Vector3 = _node.target()
		_steer(_flat(_p.global_position, target).normalized())
		await _ticks(1)
		way += _flat(last, _p.global_position).length()
		last = _p.global_position
	_release()
	_check(_ends == ["won"], "%s: bot route wins without getting caught (%s)" % [challenge_id, _ends])
	_check(_followers(_node).is_empty(), "%s: follower gone after win" % challenge_id)

	# 3. Slow but steady: at about 90 % of the bronze time the whole way, never caught, bronze won.
	await _put(_node.stand_place(idx).origin)
	await _touch(idx)
	_ends.clear()
	var bronze := float(one.times[2])
	var gone := 0.0
	last = _p.global_position
	for i in int(bronze * 60) + 60:
		if _node.running < 0:
			break
		if gone < way * _node.clock / (bronze * 0.9):
			_steer(_flat(_p.global_position, _node.target()).normalized())
		else:
			_release()
		await _ticks(1)
		gone += _flat(last, _p.global_position).length()
		last = _p.global_position
	_release()
	_check(_ends == ["won"] and _end_clock >= bronze * 0.82 and _end_clock < bronze,
		"%s: a slow steady walker wins, %.1f s of %.0f (%s)" % [challenge_id, _end_clock, bronze, _ends])

	# 4. Follower gone after quit and leaving (unstuck + complete_level).
	await _put(_node.stand_place(idx).origin)
	_ends.clear()
	_node.start(idx)
	await _ticks(10)
	_check(_followers(_node).size() == 1, "%s: follower active before quit" % challenge_id)
	_node.give_up()
	_check(_ends == ["quit"] and _followers(_node).is_empty(), "%s: follower gone after quit" % challenge_id)

	await _put(_node.stand_place(idx).origin)
	_ends.clear()
	_node.start(idx)
	await _ticks(10)
	Game.unstuck()
	_check(_ends == ["left"] and _followers(_node).is_empty(), "%s: follower gone after unstuck" % challenge_id)

	# With "reduce motion" the follower still moves and still catches.
	Game.save.reduce_motion = true
	Game.settings_changed.emit()
	_ends.clear()
	await _touch(idx)
	var start_pos: Vector3 = (_followers(_node)[0] as Node3D).global_position
	var moved := 0.0
	for i in int((head + 2.0) * 60):
		if _node.running < 0:
			break
		var active := _followers(_node)
		if active.size() == 1:
			moved = maxf(moved, (active[0] as Node3D).global_position.distance_to(start_pos))
		await _ticks(1)
	_check(moved > 0.5 and _ends == ["caught"], "%s: follower moves with reduce_motion (%.2f m, %s)" % [challenge_id, moved, _ends])
	_check(_followers(_node).is_empty(), "%s: follower gone after reduce_motion caught" % challenge_id)
	Game.save.reduce_motion = false
	Game.settings_changed.emit()

	# 5. A retry starts the follower from its waiting place again; pause holds it still.
	await _put(_node.stand_place(idx).origin)
	_node.start(idx)
	await _ticks(2)
	var from: Vector3 = one.chase.from
	_check(_followers(_node).size() == 1 and _flat((_followers(_node)[0] as Node3D).global_position, from).length() < 0.1,
		"%s: retry, the follower waits at its place" % challenge_id)
	await _ticks(int((head + 0.3) * 60))
	var held: Vector3 = (_followers(_node)[0] as Node3D).global_position
	var held_clock: float = _node.clock
	Game.state = Game.State.PAUSED
	await _ticks(90)
	_check(_followers(_node).size() == 1 and (_followers(_node)[0] as Node3D).global_position.is_equal_approx(held)
		and is_equal_approx(_node.clock, held_clock), "%s: pause holds the follower" % challenge_id)
	Game.state = Game.State.PLAYING
	_node.give_up()

	# 6. A challenge without a chase gets no follower.
	await _put(_node.stand_place(0).origin)
	_node.start(0)
	await _ticks(5)
	_check(_node.running == 0 and _followers(_node).is_empty(), "%s: no follower in another challenge" % challenge_id)
	_node.give_up()

	# 7. Leaving via complete_level frees the follower.
	await _put(_node.stand_place(idx).origin)
	_ends.clear()
	_node.start(idx)
	await _ticks(10)
	Game.complete_level()
	_check(_ends == ["left"] and _followers(_node).is_empty(), "%s: follower gone after complete_level" % challenge_id)

	_p.free()
	_level.free()
	await get_tree().physics_frame


func _touch(index: int) -> void:
	await _put(_node.stand_place(index).origin)
	for i in 120:
		if _node.running >= 0:
			break
		_steer(_flat(_p.global_position, _node.list[index].post).normalized())
		await _ticks(1)
	_release()


func _followers(node: Node3D) -> Array[Node]:
	return node.get_children().filter(func(child: Node) -> bool: return child is MeshInstance3D)


func _no_physics(node: Node) -> bool:
	return not (node is CollisionObject3D) and node.find_children("*", "CollisionObject3D", true, false).is_empty()
