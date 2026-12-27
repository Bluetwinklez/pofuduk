extends RefCounted
## Where a roaming beetle may walk. Two kinds of limits:
## hard (asked from the physics world): ground under the whole beetle that is plain, standing level
## geometry, no wall or solid thing, no trigger area (thorns, springs, goal ...);
## soft (lists read from the level): places that no query shows, or that are kept free for fairness.
## A beetle never steps from a good place into a bad one of either kind.

const HintScript := preload("res://scripts/things/hint.gd")
const CoinScript := preload("res://scripts/things/coin.gd")
const CheckpointScript := preload("res://scripts/things/checkpoint.gd")
## For the inner class, which cannot call the outer functions by their bare names.
const Roam := preload("res://scripts/things/enemy_roam.gd")

## Size of the home circle: RADIUS_PER_LINE times the old walk, between the two limits.
const RADIUS_PER_LINE := 0.9
const RADIUS_MIN := 4.0
const RADIUS_MAX := 8.0
## Per level and beetle number: a radius in metres, or "line" to keep the straight walk.
const OVERRIDES := {}

## Half width of the ground and wall probes, a little more than the beetle's body.
const FOOT := 0.65
## Ground farther than this above or below the two old ends is another floor.
const BAND := 0.4
const SAMPLE := 0.4

## Soft keep-out distances from the middle of the beetle.
const SPAWN_ROOM := 2.5
const CAGE_ROOM := 2.5
const FLAG_ROOM := 2.5
const GOAL_ROOM := 2.5
const TREASURE_ROOM := 2.0
const POST_ROOM := 2.5
const MARK_ROOM := 1.5
const LANE_ROOM := 2.0
const MOVER_ROOM := 2.5
const WATER_RIM := 0.5
const META := &"beetle_keep_out"


## The home circle as [middle, radius]; radius 0 = keep the straight line.
static func home(a: Vector3, b: Vector3, spiky: bool, level_id: String, index: int) -> Array:
	var middle := a.lerp(b, 0.5)
	var override: Variant = OVERRIDES.get(level_id, {}).get(index)
	if spiky or override is String:
		return [middle, 0.0]
	if override != null:
		return [middle, float(override)]
	return [middle, clampf(Vector2(b.x - a.x, b.z - a.z).length() * RADIUS_PER_LINE, RADIUS_MIN, RADIUS_MAX)]


## Read once per level, at the first walk, when the whole level stands.
static func keep_out(level: Node) -> Dictionary:
	if level.has_meta(META):
		return level.get_meta(META)
	var lines: Array[Array] = []
	var ponds: Array[Array] = []
	var script := level.get_script() as Script
	var constants: Dictionary = script.get_script_constant_map() if script else {}
	if constants.has("SPAWN"):
		_add(lines, constants.SPAWN, SPAWN_ROOM)
	for entry: Array in constants.get("PONDS", []):
		ponds.append(entry)
	if constants.has("POND") and (constants.POND as Array).size() == 3:
		# Three values are open water; the snow level's two are a frozen pond.
		ponds.append(constants.POND)
	if constants.has("SPINS") and level.get_node_or_null("Spin0") != null and String(script.resource_path).ends_with("level_forest.gd"):
		ponds.append([constants.SPINS[0][0] + Vector3.DOWN * 1.9, 3.4, 2.6])
	for child in level.get_children():
		var node := child as Node3D
		if node == null or node.get_script() == null:
			continue
		match (node.get_script() as Script).resource_path.get_file():
			"cage.gd":
				_add(lines, node.position, CAGE_ROOM)
			"checkpoint.gd":
				_add(lines, node.position, FLAG_ROOM)
			"goal.gd":
				_add(lines, node.position, GOAL_ROOM)
			"treasure.gd":
				_add(lines, node.position, TREASURE_ROOM)
			"ball_lane.gd":
				lines.append([node.from, node.to, LANE_ROOM])
			"moving_platform.gd", "meadow_raft.gd":
				lines.append([node.point_a, node.point_b, MOVER_ROOM])
			"challenges.gd":
				for one: Dictionary in node.list:
					_add(lines, one.post, POST_ROOM)
					for mark: Vector3 in one.get("marks", []):
						_add(lines, mark, MARK_ROOM)
					for drop: Vector3 in one.get("drops", []):
						_add(lines, drop, MARK_ROOM)
	var result := {"lines": lines, "ponds": ponds}
	level.set_meta(META, result)
	return result


static func _add(lines: Array[Array], place: Vector3, room: float) -> void:
	lines.append([place, place, room])


static func kept_out(out: Dictionary, spot: Vector3) -> bool:
	var flat := Vector2(spot.x, spot.z)
	for line: Array in out.lines:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		if spot.y < minf(a.y, b.y) - 2.0 or spot.y > maxf(a.y, b.y) + 2.0:
			continue
		if flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, Vector2(a.x, a.z), Vector2(b.x, b.z))) < line[2]:
			return true
	for pond: Array in out.ponds:
		var middle: Vector3 = pond[0]
		if absf(spot.y - middle.y) < 1.0 and Vector2((spot.x - middle.x) / (pond[1] + WATER_RIM), (spot.z - middle.z) / (pond[2] + WATER_RIM)).length() < 1.0:
			return true
	return false


## Plain standing ground right under this spot, on the floor of the old walk (`low` to `high`).
static func ground(space: PhysicsDirectSpaceState3D, spot: Vector3, low: float, high: float) -> bool:
	var from := Vector3(spot.x, spot.y + 0.4, spot.z)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.75, Game.WORLD))
	if hit.is_empty():
		return false
	var body := hit.collider as Node
	if body is AnimatableBody3D or body.has_method("is_solid") or body.has_method("hit"):
		return false
	var height: float = hit.position.y
	return hit.normal.y > 0.85 and height > low - BAND and height < high + BAND


## Every hard limit at once.
static func clear(space: PhysicsDirectSpaceState3D, spot: Vector3, low: float, high: float) -> bool:
	if not ground(space, spot, low, high):
		return false
	for i in 8:
		var angle := TAU * i / 8.0
		if not ground(space, spot + Vector3(cos(angle), 0, sin(angle)) * FOOT, low, high):
			return false
	var shape := SphereShape3D.new()
	shape.radius = FOOT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.8)
	query.collision_mask = Game.WORLD | Game.HITTABLE
	if not space.intersect_shape(query, 1).is_empty():
		return false
	query.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.4)
	query.collision_mask = Game.TRIGGER
	query.collide_with_bodies = false
	query.collide_with_areas = true
	for found: Dictionary in space.intersect_shape(query, 8):
		var area := found.collider as Node
		# The flag's zone spans the whole way; beetles stay out of a ring round the flag instead.
		if area.name != &"Touch" and area.get_script() not in [HintScript, CoinScript, CheckpointScript]:
			return false
	return true


## Looks along the straight way to `goal`, a few samples a tick (the probes are not free). `spot` ends
## as the farthest point that can be walked, `from` if none. A beetle that already stands in a soft
## keep-out may walk out of it.
class Way:
	var from: Vector3
	var spot: Vector3
	var _way: Vector3
	var _steps: int
	var _next := 1
	var _leaving: bool

	func _init(out: Dictionary, start: Vector3, goal: Vector3) -> void:
		from = start
		spot = start
		_way = Vector3(goal.x - start.x, 0, goal.z - start.z)
		_steps = ceili(_way.length() / SAMPLE)
		_leaving = Roam.kept_out(out, start)

	## True when done.
	func look(space: PhysicsDirectSpaceState3D, out: Dictionary, low: float, high: float, count: int) -> bool:
		for i in count:
			if _next > _steps:
				return true
			var at := from + _way * (float(_next) / _steps)
			_next += 1
			if not Roam.clear(space, at, low, high):
				return true
			if Roam.kept_out(out, at):
				if not _leaving:
					return true
			else:
				_leaving = false
				spot = at
		return _next > _steps
