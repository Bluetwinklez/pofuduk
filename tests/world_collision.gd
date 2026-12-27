extends Node
## Compare the authored initial collision and route data, before physics or gameplay advances.

const BASELINE_DIR := "res://tests/data"
const Parts := preload("res://scripts/level_parts.gd")
const SCHEMA := 1
const ROUTE_METHODS := ["main_path", "shortcut"]
const ROUTE_FIELDS := {
	"enemy": ["point_a", "point_b", "spiky"],
	"moving_platform": ["point_a", "point_b", "travel_time", "pause_time", "running"],
	"meadow_raft": ["point_a", "point_b", "travel_time", "pause_time", "running"],
	"spin_caps": ["arm", "count", "turn_time", "phase"],
	"sail_wheel": ["period"],
	"ball_lane": ["from", "to", "speed", "period", "phase", "bursts"],
	"boss": ["center", "arena_radius"],
	"boss_snow": ["center", "arena_radius"],
	"boss_sky": ["center", "arena_radius"],
	"lantern_field": ["lit", "platforms", "lanterns"],
	"cave_resonator": ["duration", "steps"],
	"cave_cap": ["landing"],
	"palm_raft": ["point_a", "point_b", "travel_time", "pause_time", "running"],
	"checkpoint": ["order"],
	"cage": ["friend_index"],
	"treasure": ["index", "ghost"],
	"coin": ["_index"],
	"level_portal": ["index"],
}

var _fails: int = 0


func _ready() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var write := args.has("--write-baseline")
	args.erase("--write-baseline")
	var entries: Array[Dictionary] = []
	entries.assign(Game.LEVELS)
	entries.append(Game.HUB)
	for id: String in args:
		if not entries.any(func(entry: Dictionary) -> bool: return entry.id == id):
			_fail("unknown argument: " + id)
	if write and _fails == 0:
		var status := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASELINE_DIR))
		if status != OK:
			_fail("cannot create baseline directory: " + error_string(status))
	if _fails != 0:
		_finish()
		return

	var saved: Dictionary = Game.save.duplicate(true)
	var was_in_hub: bool = Game.in_hub
	var was_brave: bool = Game.brave
	Game.save = Game._fresh.duplicate(true)
	Game.save.muted = true
	Game.brave = false
	for entry in entries:
		var id: String = entry.id
		if args.is_empty() or args.has(id):
			_check_place(entry, write)
	Game.in_hub = was_in_hub
	Game.brave = was_brave
	Game.save = saved
	Game._save()
	Game.apply_settings()
	_finish()


func _check_place(entry: Dictionary, write: bool) -> void:
	var id: String = entry.id
	Game.in_hub = id == Game.HUB.id
	Game.save.level = Game.LEVELS[0].id if Game.in_hub else id
	Game.reset_run()
	Game.friends_needed = 0
	var script := load(entry.script) as Script
	if script == null or not script.can_instantiate():
		_fail("cannot load " + id)
		return
	var level: Node3D = script.new()
	add_child(level)
	var rows: Array[String] = []
	var old_fails := _fails
	_collect(level, "", rows)
	rows.sort()
	var metadata: Dictionary = {
		"schema": SCHEMA, "place": id, "spawn": _transform(Game.checkpoint),
		"kill_y": Game.kill_y, "friends_needed": Game.friends_needed,
	}
	for method: String in ROUTE_METHODS:
		if level.has_method(method):
			metadata[method] = _value(level.call(method))
	level.free()
	if _fails != old_fails:
		return
	if rows.is_empty():
		_fail(id + " built no collision or route records")
		return
	var content := "{\"scene\": %s,\n\"records\": [\n%s\n]}\n" % [_json(metadata), ",\n".join(rows)]
	var filename := "%s/collision_%s.json" % [BASELINE_DIR, id]
	if write:
		var file := FileAccess.open(filename, FileAccess.WRITE)
		if file == null:
			_fail("cannot write " + filename)
			return
		file.store_string(content)
		var status := file.get_error()
		file.close()
		if status != OK:
			_fail("writing " + filename + ": " + error_string(status))
			return
	elif not FileAccess.file_exists(filename):
		_fail("missing " + filename + " (record from the unchanged world with --write-baseline)")
		return
	else:
		var expected := FileAccess.get_file_as_string(filename).replace("\r\n", "\n")
		if expected != content:
			_show_difference(id, expected, content)
			return
	print("ok   %s: %d records %s" % [id, rows.size(), "written" if write else "matched"])


func _collect(node: Node, parent: String, rows: Array[String]) -> void:
	var script := node.get_script() as Script
	var source: String = script.resource_path if script != null else ""
	var label: String = node.get_class() if String(node.name).begins_with("@") else String(node.name)
	var location := parent + "/" + label if not parent.is_empty() else "."
	var kind := source.get_file().get_basename()
	var data: Dictionary = {}
	if ROUTE_FIELDS.has(kind):
		for field: String in ROUTE_FIELDS[kind]:
			data[field] = _value(node.get(field))
		if node is Node3D:
			data["transform"] = _transform((node as Node3D).global_transform)
	if node is CollisionObject3D:
		var body := node as CollisionObject3D
		# Camera scenery is outside the player collision snapshot. Check its isolation here.
		if (body.collision_layer & Parts.CAMERA_OBSTACLE_LAYER) != 0:
			if not body is StaticBody3D or body.collision_layer != Parts.CAMERA_OBSTACLE_LAYER or body.collision_mask != 0:
				_fail("camera obstacle can affect gameplay: " + location)
			for child in node.get_children():
				_collect(child, location, rows)
			return
		var shapes: Array[Array] = []
		for owner in body.get_shape_owners():
			var transform := _transform(body.shape_owner_get_transform(owner))
			var disabled := body.is_shape_owner_disabled(owner)
			for index in body.shape_owner_get_shape_count(owner):
				var shape := body.shape_owner_get_shape(owner, index)
				shapes.append([transform, disabled, shape.margin if shape != null else null, _shape(shape)])
		data.merge({
			"kind": body.get_class(), "transform": _transform(body.global_transform),
			"layer": body.collision_layer, "mask": body.collision_mask,
			"priority": body.collision_priority, "ice": body.is_in_group("ice"), "shapes": shapes,
		}, true)
		if body is Area3D:
			var area := body as Area3D
			data["monitor"] = [area.monitoring, area.monitorable]
	if not data.is_empty():
		data["at"] = location
		data["script"] = source
		rows.append(_json(data))
	for child in node.get_children():
		_collect(child, location, rows)


func _shape(shape: Shape3D) -> Array:
	if shape is BoxShape3D:
		return ["box", _value((shape as BoxShape3D).size)]
	if shape is SphereShape3D:
		return ["sphere", (shape as SphereShape3D).radius]
	if shape is CylinderShape3D:
		var cylinder := shape as CylinderShape3D
		return ["cylinder", cylinder.radius, cylinder.height]
	if shape is CapsuleShape3D:
		var capsule := shape as CapsuleShape3D
		return ["capsule", capsule.radius, capsule.height]
	if shape is ConvexPolygonShape3D:
		return ["convex", _value((shape as ConvexPolygonShape3D).points)]
	if shape is ConcavePolygonShape3D:
		var concave := shape as ConcavePolygonShape3D
		return ["concave", concave.backface_collision, _value(concave.get_faces())]
	_fail("unsupported collision shape: " + (shape.get_class() if shape != null else "null"))
	return []


func _transform(t: Transform3D) -> Array:
	return [_value(t.origin), _value(t.basis.x), _value(t.basis.y), _value(t.basis.z)]


func _value(v: Variant) -> Variant:
	if v is Vector3:
		var p: Vector3 = v
		return [p.x, p.y, p.z]
	if v is Vector2:
		var p: Vector2 = v
		return [p.x, p.y]
	if v is StringName:
		return String(v)
	if v is Array or v is PackedVector3Array:
		var values: Array = []
		for element: Variant in v:
			values.append(_value(element))
		return values
	return v


func _json(value: Variant) -> String:
	return JSON.stringify(value, "", true, true)


func _show_difference(place: String, before: String, after: String) -> void:
	var old := before.split("\n")
	var current := after.split("\n")
	var line := 0
	while line < mini(old.size(), current.size()) and old[line] == current[line]:
		line += 1
	_fail("%s baseline differs at line %d" % [place, line + 1])
	print("  before: ", old[line] if line < old.size() else "<end>")
	print("  after:  ", current[line] if line < current.size() else "<end>")


func _fail(message: String) -> void:
	_fails += 1
	print("FAIL ", message)


func _finish() -> void:
	print("RESULT world_collision: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))
