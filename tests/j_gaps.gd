extends Node3D
## Jump audit. Finds every place that the real player can reach with a plain running jump, so that
## a gap made for a raft, a bridge, a wind column or a dive is not crossed by accident.
##
## How: all mechanics are taken out of the level (rafts, plates, winds, slabs, caps, springs); a grid
## of rays finds the ground and splits it into patches that can be walked without a jump; then many
## players at once jump off every rim in 16 directions: at the edge, late (coyote time) and with a
## dive. Landings and caught ledges tell which patch leads to which.
## "room" is the other question: full stick and a held jump on every jump of the main path, how much
## ground is left behind the landing.
##
## A run is cut off after 5 minutes, so do one level and one kind at a time:
## ... --quit-after 900000 res://tests/j_gaps.tscn -- meadow plain
## (or: meadow dive; meadow room; bench = numbers only)
## Only "plain" can fail: WATCH, guarded cages and GUARDED treasures must not be reached. A jump that
## is late (coyote time) and just catches the ledge counts as skill.

const PlayerScript := preload("res://scripts/player.gd")
const LEVELS := {
	"meadow": "res://scripts/level.gd", "snow": "res://scripts/levels/level_snow.gd",
	"forest": "res://scripts/levels/level_forest.gd", "desert": "res://scripts/levels/level_desert.gd",
	"sky": "res://scripts/levels/level_sky.gd", "lantern": "res://scripts/levels/level_lantern.gd",
	"cave": "res://scripts/levels/level_cave.gd",
	"palm": "res://scripts/levels/level_palm.gd",
}
## In the sky the pads and the windmills are left out as well: what moves is not audited.
## Taken out before the search. Gates, doors, cages and crates stay.
const MECHANICS := ["Mover", "Plate", "Wind", "Slab", "Bounce", "Spin", "Spring", "Enemy", "Boss", "Thorns", "Lane", "Balls", "Checkpoint", "Goal", "Treasure", "Coins", "Hint", "Grow", "Switch", "Pad", "Wheel", "Lanterns", "Resonator", "CaveCap", "Raft"]
const MOVES := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]
const CELL := 0.5
const CROWD := 160
const JUMP_TICK := 3
const LATE_TICK := 9
const DIVE_AFTER := 22
const MAX_DROP := 8.0
## Pairs that a plain jump must not join: a point of the main path (index), an island or a place.
const WATCH := {
	"meadow": [[28, 31], ["loft", "pillar_a"], ["pillar_a", "pillar_b"], ["pillar_b", "foot"]],
	"snow": [[27, 29], ["shelf", "floe"], ["floe", "camp"]],
	"forest": [[10, 11], [13, 14]],
	"desert": [[8, 9], [17, 19], [24, 26], [35, 36], [Vector3(51, 7.6, -91), Vector3(65, 7.6, -91)]],
	"sky": [],
	"palm": [[Vector3(0, 1.2, -15), Vector3(0, 0, -57)], [Vector3(-16, 4, -109), Vector3(-16, 8, -154)]],
	"cave": [[Vector3(0, 0, -52), Vector3(0, 1, -68)], [Vector3(80, 2, -94), Vector3(80, 2.6, -115)]],
	"lantern": [["terrace", "garden"], ["terrace", "shelf"], ["garden", "islet_a"], ["islet_a", "islet_b"], ["islet_b", "orchard"], ["orchard", "islet_c"], ["islet_c", "yard"],
		["court", "perch"], ["court", "islet_d"], ["islet_d", "islet_e"], ["islet_e", "top"], ["top", "back"]],
}
## Treasures that need more than plain jumps (index).
const GUARDED := {"meadow": [2], "snow": [], "forest": [1], "desert": [2], "sky": [],
	"lantern": [0, 1, 2], "cave": [], "palm": []}


## The real player without its looks, so that many can jump at once.
class Jumper extends "res://scripts/player.gd":
	func _animate(_delta: float) -> void:
		pass

	func _update_shadow() -> void:
		pass

	func _puff(_power: float) -> void:
		pass


var _fails := 0
var _level: Node3D
var _script: GDScript
var _crowd: Array[CharacterBody3D] = []
var _cells := {}  ## Vector3i(x, z, layer) -> [position, patch]
var _columns := {}  ## Vector2i -> Array of cell keys
var _patches: Array[Dictionary] = []


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var args := OS.get_cmdline_user_args()
	Game.reset_run()
	if args.has("bench"):
		await _bench()
	else:
		for id: String in LEVELS:
			if args.is_empty() or args.has(id):
				await _audit(id)
	Game.save = saved
	Game._save()
	print("RESULT gaps: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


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


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Game.WORLD))


func _make_crowd(count: int) -> void:
	for i in count:
		var one: CharacterBody3D = Jumper.new()
		one.position = Vector3(0, 500, 0)
		add_child(one)
		one.set_physics_process(false)
		_crowd.append(one)
	Game.player = null  # so the level keeps the fall height set here
	Game.kill_y = -100000.0


# --- Bench: what the moves can cross -------------------------------------------------------------

func _bench() -> void:
	var gaps := range(40, 116, 2)
	_make_crowd(gaps.size())
	for rise: float in [1.5, 1.0, 0.5, 0.0, -0.5, -1.0, -2.0, -3.0]:
		var blocks: Array[Node] = []
		for i in gaps.size():
			for entry: Array in [[-10.0, 0.0], [10.0 + gaps[i] * 0.1, rise]]:
				var body := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				shape.shape = BoxShape3D.new()
				shape.shape.size = Vector3(20, 4, 3)
				body.add_child(shape)
				body.position = Vector3(entry[0], entry[1] - 2.0, i * 6.0)
				add_child(body)
				blocks.append(body)
		await _ticks(2)
		var line := "rise %4.1f:" % rise
		for mode: String in ["edge", "late", "dive", "late dive"]:
			var starts: Array[Vector3] = []
			for i in gaps.size():
				starts.append(Vector3(-0.6, 0.02, i * 6.0))
			var ends := await _leap(starts, Vector3.RIGHT, mode, [])
			var feet := 0.0
			var ledge := 0.0
			for i in gaps.size():
				if ends[i] is Array and ends[i][0].x > 1.0:
					ledge = maxf(ledge, gaps[i] * 0.1)
					if not ends[i][1]:
						feet = maxf(feet, gaps[i] * 0.1)
			line += "  %s %.1f (ledge %.1f)" % [mode, feet, ledge]
		print(line)
		for body in blocks:
			body.queue_free()
		await _ticks(2)


# --- The leap ------------------------------------------------------------------------------------

## Everybody runs along `dir` from a place 0.6 m before the edge and jumps. Returns for each
## [place, caught a ledge] or null.
func _leap(starts: Array[Vector3], dir: Vector3, mode: String, lows: Array) -> Array:
	var ends := []
	ends.resize(starts.size())
	_release()
	await _ticks(2)
	for i in starts.size():
		var one := _crowd[i]
		one._respawn(Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), starts[i]))
		one.velocity = dir * 7.0
		one.set_physics_process(true)
	Game.state = Game.State.PLAYING
	_steer(dir)
	var jump_at := LATE_TICK if mode.begins_with("late") else JUMP_TICK
	var left := starts.size()
	for tick in 150:
		if tick == jump_at:
			Input.action_press("jump")
		if mode.ends_with("dive"):
			if tick == jump_at + DIVE_AFTER:
				Input.action_press("attack")
			elif tick == jump_at + DIVE_AFTER + 3:
				Input.action_release("attack")
		await _ticks(1)
		if tick < jump_at + 4:
			continue
		for i in starts.size():
			var one := _crowd[i]
			if not one.is_physics_processing():
				continue
			var hanging: bool = one.move == PlayerScript.Move.LEDGE
			if one.is_on_floor():
				ends[i] = [one.global_position, false]
			elif hanging:
				ends[i] = [one._ledge_body.global_transform * one._ledge_top, true]
			elif one.global_position.y > (starts[i].y - MAX_DROP if lows.is_empty() else lows[i]):
				continue
			one.set_physics_process(false)
			left -= 1
		if left <= 0:
			break
	for i in starts.size():
		_crowd[i].set_physics_process(false)
		_crowd[i].global_position = Vector3(i * 3.0, 500, 0)
	_release()
	return ends


# --- One level -----------------------------------------------------------------------------------

func _audit(id: String) -> void:
	print("=== ", id)
	Game.save.level = id
	Game.reset_run()
	_script = load(LEVELS[id])
	_level = _script.new()
	add_child(_level)
	_make_crowd(CROWD)
	Game.state = Game.State.PLAYING
	await _ticks(4)
	Game.kill_y = -100000.0
	var coins := PackedVector3Array()
	for coin: Node3D in _level.get_node("Coins").get_children():
		coins.append(coin.global_position)
	if OS.get_cmdline_user_args().has("room"):
		await _measure_room()
		return
	for child in _level.get_children():
		if MECHANICS.has(String(child.name).rstrip("0123456789")):
			child.queue_free()
	await _ticks(3)
	_find_ground()
	_name_patches()
	_check_coins(coins)
	var ways := {}
	if not OS.get_cmdline_user_args().has("dive"):
		await _search(["edge", "late"], ways, 0)
	if not OS.get_cmdline_user_args().has("plain"):
		await _search(["dive"], ways, 1)
	_report(id, ways)
	for one in _crowd:
		one.queue_free()
	_crowd.clear()
	_cells.clear()
	_origin_cache = Vector3.INF
	_columns.clear()
	_patches.clear()
	_level.queue_free()
	await _ticks(3)


func _find_ground() -> void:
	var box := AABB(_script.main_path()[0][0], Vector3.ZERO)
	for stop: Array in _script.main_path():
		box = box.expand(stop[0])
	for cage: Variant in _script.CAGES:
		box = box.expand(cage[0] if cage is Array else cage)
	for pos: Vector3 in _script.TREASURES:
		box = box.expand(pos)
	box = box.grow(16.0)
	var ball := PhysicsShapeQueryParameters3D.new()
	ball.shape = SphereShape3D.new()
	ball.shape.radius = 0.3
	ball.collision_mask = Game.WORLD
	var space := get_world_3d().direct_space_state
	for ix in int(box.size.x / CELL):
		for iz in int(box.size.z / CELL):
			var spot := Vector3(box.position.x + ix * CELL, box.end.y + 6.0, box.position.z + iz * CELL)
			for layer in 6:
				var hit := _hit(spot, Vector3(spot.x, box.position.y - 4.0, spot.z))
				if hit.is_empty():
					break
				spot.y = hit.position.y - 0.6
				if hit.normal.y < 0.75:
					continue
				ball.transform.origin = hit.position + Vector3.UP * 0.75
				if not space.intersect_shape(ball, 1).is_empty():
					continue
				var key := Vector3i(ix, iz, layer)
				_cells[key] = [hit.position, -1]
				_columns.get_or_add(Vector2i(ix, iz), []).append(key)
	for key: Vector3i in _cells:
		if _cells[key][1] >= 0:
			continue
		var index := _patches.size()
		var todo: Array[Vector3i] = [key]
		_cells[key][1] = index
		var size := 0
		while not todo.is_empty():
			var at: Vector3i = todo.pop_back()
			size += 1
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next = _walk(at, step)
				if next != null and _cells[next][1] < 0:
					_cells[next][1] = index
					todo.append(next)
		_patches.append({"size": size, "at": _cells[key][0], "path": [], "names": []})


## The neighbour cell if it can be reached on foot.
func _walk(at: Vector3i, step: Vector2i) -> Variant:
	var from: Vector3 = _cells[at][0]
	for key: Vector3i in _columns.get(Vector2i(at.x, at.y) + step, []):
		var to: Vector3 = _cells[key][0]
		if absf(to.y - from.y) < 0.36:
			if _hit(from + Vector3.UP * 0.55, to + Vector3.UP * 0.55).is_empty():
				return key
	return null


func _patch_at(pos: Vector3, reach := 1.0) -> int:
	var best := -1
	var near := reach
	for key: Vector3i in _cells:
		var cell: Vector3 = _cells[key][0]
		if absf(cell.y - pos.y) < 0.5 and absf(cell.x - pos.x) < near and absf(cell.z - pos.z) < near:
			near = maxf(Vector2(cell.x - pos.x, cell.z - pos.z).length(), 0.01)
			best = _cells[key][1]
	return best


func _name_patches() -> void:
	var path: Array = _script.main_path()
	for i in path.size():
		var patch := _patch_at(path[i][0])
		if patch >= 0:
			_patches[patch].path.append(i)
	for i in _script.TREASURES.size():
		var patch := _patch_at(_script.TREASURES[i])
		if patch >= 0:
			_patches[patch].names.append("treasure %d" % i)
	for i in _script.CAGES.size():
		var cage: Variant = _script.CAGES[i]
		var patch := _patch_at(cage[0] if cage is Array else cage, 2.0)
		var detail: String = cage[2] if cage is Array else ""
		if patch >= 0:
			_patches[patch].names.append("cage %d%s" % [i + 1, " (%s)" % detail if detail != "" else ""])
	var islands: Dictionary = _script.get_script_constant_map().get("ISLANDS", {})
	for key: String in islands:
		var land: Array = islands[key]
		var middle: Vector3 = land[0] if land[0] is Vector3 else Vector3(land[1][0][0], land[0], land[1][0][1])
		var patch := _patch_at(middle, 1.6)
		if patch >= 0:
			_patches[patch].names.append(key)
	print("ground: %d cells, %d patches" % [_cells.size(), _patches.size()])


## Coins that hang over a drop but come to a player who stands on safe ground.
func _check_coins(coins: PackedVector3Array) -> void:
	for pos in coins:
		var below := false
		var near := INF
		for key: Vector3i in _cells:
			var cell: Vector3 = _cells[key][0]
			if absf(cell.x - pos.x) < 2.0 and absf(cell.z - pos.z) < 2.0 and absf(cell.y - pos.y) < 2.4:
				if _patches[_cells[key][1]].size < 3:
					continue
				if Vector2(cell.x - pos.x, cell.z - pos.z).length() < 0.4 and cell.y < pos.y:
					below = true
					break
				near = minf(near, (cell + Vector3.UP * 0.55).distance_to(pos))
		if not below and near < 1.75:
			print("  coin over a drop, %.2f m from a player on the ground: %s" % [near, pos])


# --- Room behind the landings ---------------------------------------------------------------------

func _measure_room() -> void:
	for child in _level.get_children():
		if String(child.name).rstrip("0123456789") in ["Enemy", "Boss", "Thorns", "Balls", "Wind", "Bounce", "Spin", "Spring", "Mover"]:
			child.queue_free()
	await _ticks(3)
	var path: Array = _script.main_path()
	var starts: Array[Vector3] = []
	var legs: Array[int] = []
	var dirs: Array[Vector3] = []
	for i in range(1, path.size()):
		var from: Vector3 = path[i - 1][0]
		var to: Vector3 = path[i][0]
		var dir := (to - from).slide(Vector3.UP)
		if path[i][1] != "walk" or _hit(from + Vector3.UP * 0.5, from + Vector3.DOWN * 0.5).is_empty() or _hit(to + Vector3.UP * 0.5, to + Vector3.DOWN * 0.5).is_empty():
			continue
		var edge := _edge(from, dir.normalized(), dir.length())
		if edge < 0.0:
			continue
		var spot := from + dir.normalized() * (edge - 0.6)
		var ground := _hit(spot + Vector3.UP, spot + Vector3.DOWN * 1.5)
		starts.append((ground.position if not ground.is_empty() else spot) + Vector3.UP * 0.03)
		legs.append(i)
		dirs.append(dir.normalized())
	for k in legs.size():
		var one: Array[Vector3] = [starts[k]]
		var end = (await _leap(one, dirs[k], "edge", []))[0]
		var text := "missed"
		if end != null:
			var room := _edge(end[0], dirs[k], 8.0)
			text = "%.1f m far, room %s%s" % [(end[0] - starts[k]).slide(Vector3.UP).length(), "8+" if room < 0.0 else "%.1f" % room, " (ledge)" if end[1] else ""]
		print("  leg %d %s -> %s: %s" % [legs[k], path[legs[k] - 1][0], path[legs[k]][0], text])


# --- The search ----------------------------------------------------------------------------------

func _search(modes: Array, ways: Dictionary, slot: int) -> void:
	var count := 0
	var first := 0
	for text in OS.get_cmdline_user_args():
		if text.begins_with("from"):
			first = int(text)
	for turn in range(first, 16):
		if Time.get_ticks_msec() > 270000:
			print("OUT OF TIME: go on with from%d" % turn)
			break
		var angle := TAU * turn / 16.0
		var dir := Vector3(sin(angle), 0, cos(angle))
		var starts: Array[Vector3] = []
		var homes: Array[int] = []
		var lows: Array[float] = []
		for key: Vector3i in _cells:
			var from: Vector3 = _cells[key][0]
			var patch: int = _cells[key][1]
			if _patches[patch].size < 3 or key.x % 2 == 1 or key.y % 2 == 1:
				continue
			var low := _lowest_ahead(key, dir, patch)
			if low == INF:
				continue
			# The rim: within one cell along `dir` the ground ends or something stands in the way.
			var edge := _edge(from, dir, 0.75)
			if edge < 0.0:
				continue
			starts.append(from + dir * (edge - 0.6) + Vector3.UP * 0.03)
			homes.append(patch)
			lows.append(low - 2.0)
		for mode: String in modes:
			var at := 0
			while at < starts.size():
				var group: Array[Vector3] = starts.slice(at, at + CROWD)
				var ends := await _leap(group, dir, mode, lows.slice(at, at + CROWD))
				for i in group.size():
					if ends[i] != null:
						_note(ways, homes[at + i], group[i], ends[i], mode, slot)
				at += CROWD
				count += group.size()
		if OS.get_cmdline_user_args().has("time"):
			print("direction %d: %d leaps, %.1f s" % [turn, count, Time.get_ticks_msec() / 1000.0])
	print("%d leaps (%s)" % [count, ", ".join(modes)])


## The lowest other ground within reach of a jump and a dive in this direction, INF when there is none.
func _lowest_ahead(key: Vector3i, dir: Vector3, patch: int) -> float:
	var low := INF
	var from: Vector3 = _cells[key][0]
	var side := Vector3(-dir.z, 0, dir.x)
	for i in range(1, 13):
		for k in range(-1, 2):
			var off := (dir * i + side * k * 0.7) / CELL
			for other: Vector3i in _columns.get(Vector2i(key.x + roundi(off.x), key.y + roundi(off.z)), []):
				var rise: float = _cells[other][0].y - from.y
				if _cells[other][1] != patch and rise < 4.0 and rise > -MAX_DROP and _patches[_cells[other][1]].size > 2:
					low = minf(low, _cells[other][0].y)
	return low


func _edge(from: Vector3, dir: Vector3, reach: float) -> float:
	var y := from.y
	var t := 0.05
	while t <= reach:
		var spot := from + dir * t
		spot.y = y
		var hit := _hit(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 0.45)
		if hit.is_empty() or hit.position.y > y + 0.36:
			return t
		if not _hit(spot + Vector3.UP * 0.5, spot + Vector3.UP * 0.5 + dir * 0.4).is_empty():
			return t
		y = hit.position.y
		t += 0.1
	return -1.0


func _note(ways: Dictionary, home: int, from: Vector3, end: Array, mode: String, slot: int) -> void:
	var land := -1
	var cell := Vector2i(roundi((end[0].x - _origin().x) / CELL), roundi((end[0].z - _origin().z) / CELL))
	var near := 1.1
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			for key: Vector3i in _columns.get(cell + Vector2i(dx, dz), []):
				var pos: Vector3 = _cells[key][0]
				var away := Vector2(pos.x - end[0].x, pos.z - end[0].z).length()
				if absf(pos.y - end[0].y) < 0.6 and away < near:
					near = away
					land = _cells[key][1]
	if land < 0 or land == home:
		return
	var key := Vector2i(home, land)
	if not ways.has(key):
		ways[key] = [{}, {}]
	var kind := mode + (" ledge" if end[1] else "")
	if not ways[key][slot].has(kind):
		ways[key][slot][kind] = [0, from, end[0]]
	ways[key][slot][kind][0] += 1


var _origin_cache := Vector3.INF


func _origin() -> Vector3:
	if _origin_cache != Vector3.INF:
		return _origin_cache
	var first: Vector3i = _cells.keys()[0]
	var pos: Vector3 = _cells[first][0]
	_origin_cache = Vector3(pos.x - first.x * CELL, 0, pos.z - first.y * CELL)
	return _origin_cache


func _label(patch: int) -> String:
	var info: Dictionary = _patches[patch]
	var text := "#%d" % patch
	if not info.path.is_empty():
		text += " path %d..%d" % [info.path.min(), info.path.max()]
	if not info.names.is_empty():
		text += " [%s]" % ", ".join(info.names)
	return text + ("" if not info.names.is_empty() or not info.path.is_empty() else " at (%.0f, %.1f, %.0f) size %d" % [info.at.x, info.at.y, info.at.z, info.size])


func _describe(kinds: Dictionary) -> String:
	var texts: Array[String] = []
	for kind: String in kinds:
		var one: Array = kinds[kind]
		texts.append("%s x%d (%.1f, %.1f, %.1f)>(%.1f, %.1f, %.1f)" % [kind, one[0], one[1].x, one[1].y, one[1].z, one[2].x, one[2].y, one[2].z])
	return "; ".join(texts)


## A way forward that leaves out a leg which is not "walk", or another patch of the path.
func _report(id: String, ways: Dictionary) -> void:
	var path: Array = _script.main_path()
	for slot in 2:
		print("-- ", ["plain jump", "only with a dive"][slot])
		for key: Vector2i in ways:
			var kinds: Dictionary = ways[key][slot]
			if kinds.is_empty() or (slot == 1 and not ways[key][0].is_empty()):
				continue
			var a: Dictionary = _patches[key.x]
			var b: Dictionary = _patches[key.y]
			var kind := ""
			if b.path.is_empty() and b.names.is_empty():
				continue
			if a.path.is_empty() or b.path.is_empty():
				# Small things such as crates and tree tops matter only on the way to a named place.
				if a.names.is_empty() and a.path.is_empty() and not b.path.is_empty():
					continue
				kind = "side"
			elif b.path.min() > a.path.max():
				var first: int = a.path.max()
				var last: int = b.path.min()
				if last > first + 1:
					kind = "SKIP"
				elif path[last][1] != "walk":
					kind = "SKIP"
				else:
					continue
			else:
				continue
			print("  %s %s -> %s: %s" % [kind, _label(key.x), _label(key.y), _describe(kinds)])
	if not OS.get_cmdline_user_args().has("dive"):
		_guard(id, ways)


## True for a way that needs no more than a jump at the edge or a late one that lands on the feet.
func _is_plain(ways: Dictionary, key: Vector2i) -> bool:
	return ways.has(key) and (ways[key][0].has("edge") or ways[key][0].has("edge ledge") or ways[key][0].has("late"))


func _find(place: Variant) -> int:
	if place is int:
		return _patch_at(_script.main_path()[place][0], 1.6)
	if place is String:
		var land: Array = _script.ISLANDS[place]
		return _patch_at(land[0] if land[0] is Vector3 else Vector3(land[1][0][0], land[0], land[1][0][1]), 1.6)
	return _patch_at(place, 1.6)


func _guard(id: String, ways: Dictionary) -> void:
	for pair: Array in WATCH[id]:
		var a := _find(pair[0])
		var b := _find(pair[1])
		var ok := a >= 0 and b >= 0 and not _is_plain(ways, Vector2i(a, b))
		print("  watch %s -> %s: %s" % [pair[0], pair[1], "ok" if ok else "FAIL (%s, %s)" % [a, b]])
		_fails += 0 if ok else 1
	# How every patch is reached from the main path over side patches, by plain jumps only.
	var came := {}
	var todo: Array[int] = []
	for i in _patches.size():
		if not _patches[i].path.is_empty():
			came[i] = -1
			todo.append(i)
	while not todo.is_empty():
		var at: int = todo.pop_front()
		for key: Vector2i in ways:
			if key.x == at and not came.has(key.y) and _is_plain(ways, key):
				came[key.y] = at
				todo.append(key.y)
	var goals := {}
	for i in _script.CAGES.size():
		var cage: Variant = _script.CAGES[i]
		if cage is Array and cage[2] in ["dive", "pound jump", "wall jump"]:
			goals["cage %d (%s)" % [i + 1, cage[2]]] = cage[0]
	for i: int in GUARDED[id]:
		goals["treasure %d" % i] = _script.TREASURES[i]
	for text: String in goals:
		var patch := _patch_at(goals[text], 2.0)
		var chain := ""
		var at: int = patch
		while came.get(at, -1) >= 0:
			var kinds: Dictionary = ways[Vector2i(came[at], at)][0]
			chain = "\n      %s -> %s: %s" % [_label(came[at]), _label(at), _describe(kinds)] + chain
			at = came[at]
		var ok := patch >= 0 and not came.has(patch)
		print("  guarded %s: %s%s" % [text, "ok" if ok else "FAIL", chain])
		_fails += 0 if ok else 1
