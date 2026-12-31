extends Node
## What looks solid is solid, what looks open is open: in one place, what is drawn is compared with
## what stops the player. From every metre of walkable ground near the ways, eight directions:
## walk-in = a drawn thing thicker than 0.35 m at 0.6 and 1.0 m up, and a body (r 0.38) gets more
## than 0.35 m into it; ghost = a WORLD stop with nothing drawn within 0.35 m and ground behind.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/z_solid.tscn -- only=cave
## only=<meadow|snow|cave|desert|forest|lantern|palm|sky|hub>, "all=1" prints every failure.

const Parts := preload("res://scripts/level_parts.gd")

const DRAWN := 1 << 19  ## test-only bodies of the drawn surfaces
const LEAVES := 1 << 18  ## drawn plants, which may be walked through
const REACH := 6.0
const NEAR := 14.0  ## metres from the ways that are judged
const BODY := 0.38
const SLACK := 0.35
const HEIGHTS: Array[float] = [0.25, 0.6, 1.0]
const LOW := 0.6

## What is left out, one reason each.
const EXEMPT: Array[String] = [
	"green-dominant or wind-blown vertex colour: leaves, grass and flowers are walked through",
	"lower than 0.6 m: a walk-in needs the drawing at both 0.6 and 1.0 m",
	"see-through and water materials, waterfall curtains: water sheets and light",
	"round the gate: its blocker above 7 m or over air is not drawn",
	"trigger volumes: areas are never asked",
	"rafts, platforms and other moving things, enemies, coins, villagers and the goal, which ends the level on touch",
	"cages, crates and root gates: their boxes are the whole thing, the gaps are between bars, slats and roots",
	"the back and ends of a cave wall: the drawn rock is a shell seen from the room only",
]
const MOVING: Array[String] = ["moving_platform", "meadow_raft", "palm_raft", "palm_vent", "rising_slab",
	"spin_caps", "sail_wheel", "ball_lane", "crumble_plate", "enemy", "enemy_roam", "boss", "boss_base",
	"boss_snow", "boss_sky", "boss_ring", "boss_marks", "boss_pod", "boss_prize", "coin", "coin_field",
	"coin_loot", "village_coins", "villagers", "treasure", "ghost", "blob_shadows", "hub_fireworks",
	"cloud_pad", "wind_column", "goal", "cage", "crate", "root_gate"]

# The same two-metre cells as the ghost report, restricted to the named bodies.
# Five stops at the flat footing under the uneven snow bed, one on the convex tent roof.
const ACCEPTED_GHOSTS := [
	"ghost SnowCamp/Ground/Solid -15 0 -21",
	"ghost SnowCamp/Ground/Solid -20 0 -21",
	"ghost SnowCamp/Ground/Solid -20 0 -20",
	"ghost SnowCamp/Ground/Solid -20 0 -22",
	"ghost SnowCamp/Ground/Solid -20 0 -23",
	"ghost Tent/Solid -7 1 3",
]

var _only := "cave"
var _all := false
var _level: Node3D
var _space: PhysicsDirectSpaceState3D
var _gate: Node3D
var _found := {}  ## key -> line


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			_only = a.trim_prefix("only=")
		_all = _all or a == "all=1"
	var began := Time.get_ticks_msec()
	var entry: Dictionary = {}
	for row: Dictionary in Game.LEVELS + [Game.HUB]:
		if row.id == _only:
			entry = row
	if entry.is_empty():
		print("FAIL no place with the id " + _only)
		get_tree().quit(1)
		return
	var saved: Dictionary = Game.save.duplicate(true)
	var path: String = Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_save_solid.json"
	Game.save = Game._fresh.duplicate(true)
	Game.save.muted = true
	Game.in_hub = _only == Game.HUB.id
	if not Game.in_hub:
		Game.save.level = _only
	Game.brave = false
	Game.reset_run()
	_level = (load(entry.script) as Script).new()
	add_child(_level)
	for i in 4:
		await get_tree().physics_frame
	_gate = _level.get_node_or_null(^"Gate")
	var moving: Array[RID] = []
	_leave_moving(_level, moving)
	var drawn := Node3D.new()
	add_child(drawn)
	_draw_bodies(_level, drawn, {})
	for i in 2:
		await get_tree().physics_frame
	_space = _level.get_world_3d().direct_space_state
	var samples := _samples(moving)
	_judge(samples, moving)
	drawn.free()
	var lines := _found.values()
	lines.sort()
	for i in lines.size():
		if i < 60 or _all:
			print(lines[i])
	for reason in EXEMPT:
		print("exempt: " + reason)
	print("%d places of ground, %.0f s" % [samples.size(), (Time.get_ticks_msec() - began) * 0.001])
	Game.save = saved
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.in_hub = false
	print("RESULT z_solid %s: %d failures" % [_only, _found.size()])
	get_tree().quit(mini(_found.size(), 1))


func _moves(node: Node) -> bool:
	var script := node.get_script() as Script
	if node is AnimatableBody3D or node is CharacterBody3D or node is RigidBody3D:
		return true
	# The mill's wheel turns without a script of its own.
	return node.name == &"Sails" or (script != null and script.resource_path.get_file().get_basename() in MOVING)


func _leave_moving(node: Node, out: Array[RID]) -> void:
	if _moves(node):
		for body: Node in node.find_children("*", "CollisionObject3D", true, false) + [node]:
			if body is CollisionObject3D:
				out.append((body as CollisionObject3D).get_rid())
		return
	for child in node.get_children():
		_leave_moving(child, out)


## One test-only body per drawn mesh; `shapes` keeps the shapes of the meshes drawn many times.
## What a moving thing draws counts for what stops there, not as a thing to walk into.
func _draw_bodies(node: Node, parent: Node3D, shapes: Dictionary, moving := false) -> void:
	moving = moving or _moves(node)
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		if instance.mesh != null and instance.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			_add_drawn(parent, _shapes(instance.mesh, instance.material_override, instance), instance.global_transform, instance, moving)
	elif node is MultiMeshInstance3D:
		var many := node as MultiMeshInstance3D
		var batch := many.multimesh
		if batch != null and batch.mesh != null:
			if not shapes.has(batch):
				shapes[batch] = _shapes(batch.mesh, many.material_override, null)
			var count := batch.instance_count if batch.visible_instance_count < 0 else batch.visible_instance_count
			# The headless renderer returns identity for every instance.
			var places: Array = batch.get_meta(&"places", [])
			for i in count:
				var pose: Transform3D = places[i] if i < places.size() else batch.get_instance_transform(i)
				# The hidden half of a switching platform has zero scale.
				if pose.basis.determinant() != 0.0:
					_add_drawn(parent, shapes[batch], many.global_transform * pose, many, moving)
	for child in node.get_children():
		_draw_bodies(child, parent, shapes, moving)


## [solid shape or null, leaf shape or null] of the opaque surfaces of a mesh.
func _shapes(mesh: Mesh, override: Material, instance: MeshInstance3D) -> Array:
	var solid := PackedVector3Array()
	var leaves := PackedVector3Array()
	for surface in mesh.get_surface_count():
		var material := override
		if material == null and instance != null:
			material = instance.get_active_material(surface)
		if material == null:
			material = mesh.surface_get_material(surface)
		if material is BaseMaterial3D and (material as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		if material is ShaderMaterial:
			var shader := (material as ShaderMaterial).shader
			if shader != Parts.WORLD_SHADER and shader != Parts.PLAIN_SHADER:
				continue
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors := PackedColorArray()
		if arrays[Mesh.ARRAY_COLOR] != null:
			colors = arrays[Mesh.ARRAY_COLOR]
		var order := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			order = arrays[Mesh.ARRAY_INDEX]
		if order.is_empty():
			order = PackedInt32Array(range(points.size()))
		for i in range(0, order.size(), 3):
			var leaf := false
			if not colors.is_empty():
				var color := colors[order[i]]
				leaf = color.a < 0.969 or (color.g > color.r * 1.12 and color.g > color.b * 1.12)
			for k in 3:
				if leaf:
					leaves.append(points[order[i + k]])
				else:
					solid.append(points[order[i + k]])
	var out := [null, null]
	for i in 2:
		var faces := solid if i == 0 else leaves
		if faces.is_empty():
			continue
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		out[i] = shape
	return out


func _add_drawn(parent: Node3D, shapes: Array, place: Transform3D, source: Node, moving: bool) -> void:
	for i in 2:
		if shapes[i] == null:
			continue
		var body := StaticBody3D.new()
		body.collision_layer = DRAWN if i == 0 and not moving else LEAVES
		body.collision_mask = 0
		body.set_meta(&"of", String(_level.get_path_to(source)))
		var node := CollisionShape3D.new()
		node.shape = shapes[i]
		body.add_child(node)
		parent.add_child(body)
		body.global_transform = place


## The ways, the flags, the cages and the things to collect, as lines on the ground.
func _lines() -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	if _level.has_method("main_path"):
		var path: Array = _level.call("main_path")
		for i in range(1, path.size()):
			lines.append(PackedVector3Array([path[i - 1][0], path[i][0]]))
	if _level.has_method("shortcut"):
		var short: Array = _level.call("shortcut")
		for i in range(1, short.size()):
			lines.append(PackedVector3Array([short[i - 1], short[i]]))
	for child in _level.get_children():
		var script := child.get_script() as Script
		var kind := "" if script == null else script.resource_path.get_file().get_basename()
		if kind in ["checkpoint", "cage", "treasure", "gate", "level_portal", "hub_spot"]:
			var at := (child as Node3D).global_position
			lines.append(PackedVector3Array([at, at]))
	if lines.is_empty() or Game.in_hub:
		var start := Game.checkpoint.origin
		for spot: Area3D in _level.find_children("*", "Area3D", true, false):
			lines.append(PackedVector3Array([start, spot.global_position]))
		lines.append(PackedVector3Array([start, start]))
	return lines


func _ray(from: Vector3, to: Vector3, mask: int, leave: Array[RID] = []) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, to, mask, leave)
	ray.hit_back_faces = true
	ray.hit_from_inside = false
	return _space.intersect_ray(ray)


func _samples(moving: Array[RID]) -> Array[Vector3]:
	var cells := {}  ## Vector3i(x, height, z) -> place
	var tried := {}
	for line in _lines():
		var a := line[0]
		var b := line[1]
		var low := minf(a.y, b.y)
		var high := maxf(a.y, b.y)
		var flat_a := Vector2(a.x, a.z)
		var flat_b := Vector2(b.x, b.z)
		for x in range(floori(minf(a.x, b.x) - NEAR), ceili(maxf(a.x, b.x) + NEAR) + 1):
			for z in range(floori(minf(a.z, b.z) - NEAR), ceili(maxf(a.z, b.z) + NEAR) + 1):
				var flat := Vector2(x, z)
				if flat.distance_to(Geometry2D.get_closest_point_to_segment(flat, flat_a, flat_b)) > NEAR:
					continue
				var key := Vector4i(x, z, roundi(low), roundi(high))
				if tried.has(key):
					continue
				tried[key] = true
				var top := high + 1.5
				for layer in 3:
					var hit := _ray(Vector3(x, top, z), Vector3(x, low - 2.5, z), Game.WORLD, moving)
					if hit.is_empty():
						break
					var at: Vector3 = hit.position
					if (hit.normal as Vector3).y >= 0.7:
						cells[Vector3i(x, roundi(at.y * 2.0), z)] = at
					top = at.y - 0.6
	var ball := SphereShape3D.new()
	# The body fits at every sample: a sweep passes over whatever it starts inside.
	ball.radius = BODY
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = Game.WORLD
	query.exclude = moving
	var out: Array[Vector3] = []
	for at: Vector3 in cells.values():
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.62)
		if _space.intersect_shape(query, 1).is_empty():
			out.append(at)
	return out


func _judge(samples: Array[Vector3], moving: Array[RID]) -> void:
	var ball := SphereShape3D.new()
	ball.radius = BODY
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = ball
	body.collision_mask = Game.WORLD
	body.exclude = moving
	var probe := SphereShape3D.new()
	probe.radius = SLACK
	var near := PhysicsShapeQueryParameters3D.new()
	near.shape = probe
	near.collision_mask = DRAWN | LEAVES
	for feet in samples:
		for turn in 8:
			var way := Vector3(sin(TAU * turn / 8.0), 0, cos(TAU * turn / 8.0))
			_walk_in(feet, way, body, moving)
			_ghost(feet, way, near, moving)


func _walk_in(feet: Vector3, way: Vector3, body: PhysicsShapeQueryParameters3D, moving: Array[RID]) -> void:
	var from := feet + Vector3.UP * HEIGHTS[1]
	var hit := _ray(from, from + way * REACH, DRAWN | LEAVES)
	if hit.is_empty() or (hit.collider as CollisionObject3D).collision_layer == LEAVES:
		return
	var there := from.distance_to(hit.position)
	var high := feet + Vector3.UP * HEIGHTS[2]
	var over := _ray(high, high + way * REACH, DRAWN)
	if over.is_empty() or absf(high.distance_to(over.position) - there) > 0.5:
		return
	# How far a body gets along this line.
	var long := there + 1.2
	body.transform = Transform3D(Basis.IDENTITY, from)
	body.motion = way * long
	var gets := _space.cast_motion(body)[0] * long
	if gets + BODY <= there + SLACK + 0.03:
		return
	# Thick enough to be a thing and not a sheet.
	var thick := false
	var at: Vector3 = hit.position
	var last: Vector3 = at + way * 0.02
	for i in 6:
		var next := _ray(last, at + way * 3.0, DRAWN)
		if next.is_empty():
			break
		if at.distance_to(next.position) > SLACK:
			thick = true
			break
		last = (next.position as Vector3) + way * 0.02
	if not thick:
		return
	# A post or a picket is thinner than that however many stand behind one another: a thing this
	# thick is also met SLACK to one side of the line or the other.
	var across := Vector3(way.z, 0, -way.x) * (SLACK + 0.01)
	var wide := false
	for side: float in [-1.0, 1.0]:
		var beside := _ray(from + across * side, from + across * side + way * REACH, DRAWN)
		wide = wide or (not beside.is_empty() and absf((from + across * side).distance_to(beside.position) - there) < 0.5)
	if not wide:
		return
	# The animal has to be able to walk up to it.
	var along := 0.5
	while along < there - BODY:
		var spot := feet + way * along
		var ground := _ray(spot + Vector3.UP * 0.5, spot + Vector3.DOWN * 0.5, Game.WORLD, moving)
		if ground.is_empty():
			return
		along += 0.5
	var node := String((hit.collider as Node).get_meta(&"of"))
	var deep := minf(gets + BODY - there, long)
	var key := "in %s %d %d %d" % [node, roundi(at.x / 2.0), roundi(at.y / 2.0), roundi(at.z / 2.0)]
	if not _found.has(key):
		_found[key] = "FAIL walk-in (%.2f, %.2f, %.2f) from (%.1f, %.1f) %s: %.2f m in" % [
			at.x, at.y, at.z, feet.x, feet.z, node, deep]


func _ghost(feet: Vector3, way: Vector3, near: PhysicsShapeQueryParameters3D, moving: Array[RID]) -> void:
	var from := feet + Vector3.UP * HEIGHTS[1]
	var hit := _ray(from, from + way * REACH, Game.WORLD, moving)
	if hit.is_empty():
		return
	var at: Vector3 = hit.position
	near.transform = Transform3D(Basis.IDENTITY, at)
	if not _space.intersect_shape(near, 1).is_empty():
		return
	var behind := at + way * 0.6
	var ground := _ray(behind + Vector3.UP * 0.5, behind + Vector3.DOWN * 1.5, Game.WORLD, moving)
	var walkable: bool = not ground.is_empty() and (ground.normal as Vector3).y >= 0.7
	var node := String(_level.get_path_to(hit.collider))
	if _gate != null and (hit.collider as Node).get_parent() == _gate:
		var under := _ray(Vector3(at.x, feet.y + 0.5, at.z), Vector3(at.x, feet.y - 1.5, at.z), Game.WORLD, [(hit.collider as CollisionObject3D).get_rid()])
		walkable = not under.is_empty()
	var body := hit.collider as CollisionObject3D
	var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as Node3D
	if shape.has_meta(&"kind") and shape.get_meta(&"kind") == &"wall" and (hit.normal as Vector3).dot(shape.global_basis.z) < 0.6:
		return
	if not walkable:
		return
	var key := "ghost %s %d %d %d" % [node, roundi(at.x / 2.0), roundi(at.y / 2.0), roundi(at.z / 2.0)]
	if key in ACCEPTED_GHOSTS:
		return
	if not _found.has(key):
		var drawn := _ray(at, at + way * REACH, DRAWN | LEAVES)
		var short := "nothing drawn behind" if drawn.is_empty() else "%.2f m short of the drawing" % at.distance_to(drawn.position)
		_found[key] = "FAIL ghost (%.2f, %.2f, %.2f) from (%.1f, %.1f) %s: %s" % [at.x, at.y, at.z, feet.x, feet.z, node, short]
