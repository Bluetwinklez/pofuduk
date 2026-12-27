extends Node3D
## Every beetle of every level, alone on its level for two simulated minutes: where it goes, what it
## stands on and what it never touches. Its own probes, not those of things/enemy_roam.gd.
## `-- quick` runs ten seconds per level; `-- meadow snow ...` only these levels (all six take longer
## than one run of the lock script allows: run them in two halves).

const Enemy := preload("res://scripts/things/enemy.gd")
const StandIn := preload("res://tests/b_stand_in.gd")
const Roam := preload("res://scripts/things/enemy_roam.gd")
const SECONDS := 120.0
const CELL := 0.8
## The span is the widest extent along these many directions.
const DIRECTIONS := 8

var _fails := 0


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print(("ok   " if ok else "FAIL ") + text)


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	var args := OS.get_cmdline_user_args()
	var seconds := 10.0 if args.has("quick") else SECONDS
	var asked := Game.LEVELS.filter(func(entry: Dictionary) -> bool: return args.has(entry.id))
	Game.reset_run()
	var ranges: Array[Array] = []
	for entry: Dictionary in (Game.LEVELS if asked.is_empty() else asked):
		await _level(entry, seconds, ranges)
	_report(ranges)
	if asked.is_empty() or args.has("meadow"):
		await _notice_and_place()
	Game.save = saved
	Game._save()
	print("RESULT roam: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _open(entry: Dictionary) -> Node3D:
	Game.save.level = entry.id
	var level: Node3D = load(entry.script).new()
	add_child(level)
	Game.player = null
	return level


func _beetles(level: Node3D) -> Array[Node]:
	return level.get_children().filter(func(node: Node) -> bool: return node.get_script() == Enemy)


## Places a beetle must not be: [from, to, room, name].
func _zones(level: Node3D) -> Array[Array]:
	var zones: Array[Array] = []
	var constants: Dictionary = (level.get_script() as Script).get_script_constant_map()
	zones.append([constants.SPAWN, constants.SPAWN, 2.5, "spawn"])
	for child in level.get_children():
		var kind := String(child.name).rstrip("0123456789")
		if kind in ["Checkpoint", "Cage"]:
			zones.append([child.position, child.position, 2.5, String(child.name)])
		elif kind == "Balls":
			zones.append([child.from, child.to, 1.5, String(child.name)])
		elif kind == "Mover":
			zones.append([child.point_a, child.point_b, 1.5, String(child.name)])
		elif kind == "Spring":
			zones.append([child.position, child.position, 1.0, String(child.name)])
		elif kind == "Thorns":
			var half: Vector2 = child.half
			zones.append([child.position, child.position, minf(half.x, half.y), String(child.name)])
	var ponds: Array = constants.get("PONDS", []).duplicate()
	if constants.has("POND") and (constants.POND as Array).size() == 3:
		ponds.append(constants.POND)
	for pond: Array in ponds:
		zones.append([pond[0], pond[0], minf(pond[1], pond[2]), "water"])
	return zones


func _inside(zone: Array, spot: Vector3) -> bool:
	var a: Vector3 = zone[0]
	var b: Vector3 = zone[1]
	if spot.y < minf(a.y, b.y) - 1.0 or spot.y > maxf(a.y, b.y) + 1.0:
		return false
	var flat := Vector2(spot.x, spot.z)
	return flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, Vector2(a.x, a.z), Vector2(b.x, b.z))) < zone[2]


## "" when the beetle stands on plain ground with nothing solid in its body.
func _fault(spot: Vector3) -> String:
	var space := get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3.ZERO, Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)]:
		var from := spot + offset + Vector3.UP * 0.4
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 1.0, Game.WORLD))
		if hit.is_empty():
			return "edge"
		var body := hit.collider as Node
		if body is AnimatableBody3D or body.has_method("is_solid"):
			return "moving part"
	var shape := SphereShape3D.new()
	shape.radius = 0.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.62)
	query.collision_mask = Game.WORLD
	return "" if space.intersect_shape(query, 1).is_empty() else "wall"


static func _cell(spot: Vector3) -> Vector2i:
	return Vector2i(floori(spot.x / CELL), floori(spot.z / CELL))


func _level(entry: Dictionary, seconds: float, ranges: Array[Array]) -> void:
	var level := _open(entry)
	await _ticks(2)
	var beetles := _beetles(level)
	var zones := _zones(level)
	var seen := {}
	var faults := {}
	for beetle: Node3D in beetles:
		# Where the old straight walk went already is not held against the new one.
		var old: Array[String] = []
		var old_cells := {}
		var length: float = beetle.point_a.distance_to(beetle.point_b)
		for i in int(length / 0.1) + 1:
			var spot: Vector3 = beetle.point_a.move_toward(beetle.point_b, i * 0.1)
			old_cells[_cell(spot)] = true
			for zone in zones:
				if _inside(zone, spot) and not old.has(zone[3]):
					old.append(zone[3])
		if not old.is_empty():
			print("     %s %s: the old walk already crosses %s" % [entry.id, beetle.name, old])
		var low: Array[float] = []
		var high: Array[float] = []
		low.resize(DIRECTIONS)
		high.resize(DIRECTIONS)
		low.fill(INF)
		high.fill(-INF)
		seen[beetle] = {"cells": {}, "old_cells": old_cells, "old": old, "length": length, "low": low, "high": high}
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
		for beetle: Node3D in beetles:
			var at := beetle.global_position
			var info: Dictionary = seen[beetle]
			info.cells[_cell(at)] = true
			for k in DIRECTIONS:
				var along := at.x * cos(PI * k / DIRECTIONS) + at.z * sin(PI * k / DIRECTIONS)
				info.low[k] = minf(info.low[k], along)
				info.high[k] = maxf(info.high[k], along)
			var bad := ""
			if at.y < minf(beetle.point_a.y, beetle.point_b.y) - 0.5:
				bad = "fell"
			elif i > 30:
				bad = _fault(at)
				var home: Array = beetle._home
				var middle: Vector3 = home[0]
				if bad == "" and home[1] > 0.0 and Vector2(at.x - middle.x, at.z - middle.z).length() > home[1] + 0.2:
					bad = "outside its home"
				if bad == "":
					for zone in zones:
						if _inside(zone, at) and not info.old.has(zone[3]):
							bad = zone[3]
			if bad != "" and not faults.has(beetle):
				faults[beetle] = "%s %s: %s at %s after %.1f s" % [entry.id, beetle.name, bad, at, i / 60.0]
	for text: String in faults.values():
		print("     ", text)
	_check(faults.is_empty(), "%s: %d beetles stay on their ground and out of keep-outs for %d s" % [entry.id, beetles.size(), int(seconds)])
	for beetle: Node3D in beetles:
		var info: Dictionary = seen[beetle]
		var span := 0.0
		for k in DIRECTIONS:
			span = maxf(span, info.high[k] - info.low[k])
		var area: float = info.cells.size() * CELL * CELL
		var before: float = info.old_cells.size() * CELL * CELL
		ranges.append([entry.id, String(beetle.name), beetle.spiky, info.length, span, before, area])
		print("     %s %s%s: span %.1f -> %.1f m, area %.1f -> %.1f m2 (%.1fx)" % [entry.id, beetle.name,
				" spiked" if beetle.spiky else "", info.length, span, before, area, area / before])
	level.queue_free()
	await _ticks(3)


static func _median(values: Array) -> float:
	values.sort()
	var half := values.size() / 2
	return values[half] if values.size() % 2 == 1 else (values[half - 1] + values[half]) * 0.5


func _report(ranges: Array[Array]) -> void:
	for spiky: bool in [false, true]:
		var rows := ranges.filter(func(row: Array) -> bool: return row[2] == spiky)
		if rows.is_empty():
			continue
		var names := ["span m", "area m2"]
		for k in 2:
			var before := rows.map(func(row: Array) -> float: return row[3 + k * 2])
			var after := rows.map(func(row: Array) -> float: return row[4 + k * 2])
			print("     %d %s beetles, %s: median %.1f -> %.1f, smallest %.1f -> %.1f" % [rows.size(),
					"spiked" if spiky else "round", names[k], _median(before), _median(after), before.min(), after.min()])
	if not OS.get_cmdline_user_args().has("quick"):
		var small := ranges.filter(func(row: Array) -> bool: return not row[2] and row[6] < row[5] * 3.0)
		_check(small.is_empty(), "every round beetle covers three times its old walk: %s" % [small.map(
				func(row: Array) -> String: return "%s %s" % [row[0], row[1]])])


func _notice_and_place() -> void:
	var level := _open(Game.LEVELS[0])
	await _ticks(60)
	var beetle: Node3D = _beetles(level)[0]
	var space := get_world_3d().direct_space_state
	var clock := Time.get_ticks_usec()
	for i in 1000:
		Roam.clear(space, beetle.global_position, beetle.point_a.y, beetle.point_a.y)
	# A step costs one of these, the choice of a goal at most forty.
	print("     one full probe: %.1f us" % ((Time.get_ticks_usec() - clock) / 1000.0))
	var player := StandIn.new()
	add_child(player)
	player.global_position = beetle.global_position + Vector3(0, 0, 4.0)
	Game.player = player
	var start := beetle.global_position
	await _ticks(2)
	_check(beetle.state == Enemy.State.NOTICE, "a near player is noticed")
	await _ticks(40)
	var to := player.global_position - beetle.global_position
	var ahead := -beetle.global_basis.z
	_check(ahead.dot(Vector3(to.x, 0, to.z).normalized()) > 0.9, "and looked at")
	_check(beetle.global_position.distance_to(start) < 0.3, "but not chased")
	await _ticks(60)
	_check(beetle.state != Enemy.State.NOTICE, "then it goes on")
	Game.player = null
	var spot: Vector3 = beetle.point_a.lerp(beetle.point_b, 0.5) + Vector3.UP * 0.05
	beetle.place(spot, 1.0, Enemy.State.PAUSE)
	_check(beetle.global_position.is_equal_approx(spot) and is_equal_approx(beetle.rotation.y, 1.0)
			and beetle.state == Enemy.State.PAUSE, "place() sets position, heading and state")
	await _ticks(200)
	_check(beetle.global_position.distance_to(spot) > 0.5, "and it walks on from there")
	player.queue_free()
	level.queue_free()
	await _ticks(3)
