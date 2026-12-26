extends Node3D
## Golden sun stone on the ground. Stepping, stomping or pounding on it opens its targets for a few
## seconds. The time left is told four ways: lamps go out one by one around the stone and on every
## target, ticks get faster, and the targets tremble before they go. When the player reaches the
## far end (`finish`), the targets stay open for good, so nobody is ever locked out.
## A target has: set_open(value), occupied() -> bool, set_warning(value), lamp_places().

const Parts := preload("res://scripts/level_parts.gd")
const DesertParts := preload("res://scripts/levels/parts_desert.gd")
const RADIUS := 1.15
const RING := 1.62
const LAMPS := 12
const WARN_TIME := 2.0
## The last moment waits while the player is still on a target, so it never drops anybody.
const MERCY := 0.2

signal pressed
signal closed
signal finished

var seconds := 10.0
var targets: Array[Node3D] = []
var finish := Vector3.INF
var time_left := 0.0
var open := false
var done := false
## Smallest time left when the player reached `finish`; INF until then (for the tests).
var spare := INF

var _stone: MeshInstance3D
var _lamps: Array[MultiMesh] = []
var _next_tick := 0.0


## Call before adding to the tree. The targets must be in the tree before the switch.
func setup(pos: Vector3, time: float, opens: Array[Node3D], far_end: Vector3) -> void:
	position = pos
	seconds = time
	targets = opens
	finish = far_end


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_stone = MeshInstance3D.new()
	_stone.mesh = Parts.merge([
		[DesertParts.painted(Parts.cylinder(RADIUS, RADIUS + 0.08, 0.16, 14), Color(1.0, 0.74, 0.18)), &"", Parts.at(Vector3.UP * 0.08)],
		[DesertParts.painted(Parts.cylinder(0.62, 0.62, 0.04, 12), Color(1.0, 0.92, 0.55)), &"", Parts.at(Vector3.UP * 0.17)],
		[DesertParts.painted(Parts.cylinder(0.30, 0.30, 0.04, 8), Color(0.90, 0.32, 0.20)), &"", Parts.at(Vector3.UP * 0.19)],
	])
	_stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_stone)
	# Dark plate below, so the gold and the lamps stand out from the sand.
	var plate := MeshInstance3D.new()
	plate.mesh = Parts.merge([[DesertParts.painted(Parts.cylinder(RING + 0.25, RING + 0.33, 0.06, 16), Color(0.36, 0.20, 0.24)), &"", Parts.at(Vector3.UP * 0.03)]])
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plate)
	var ring: Array[Transform3D] = []
	for i in LAMPS:
		ring.append(Parts.at(Vector3(sin(TAU * i / LAMPS), 0, cos(TAU * i / LAMPS)) * RING + Vector3.UP * 0.1))
	_add_lamps(self, ring)
	for target in targets:
		_add_lamps(target, target.lamp_places())
	_show_lamps()


## Lamps of one place as one MultiMesh; the first ones in the list go out last.
func _add_lamps(parent: Node3D, places: Array[Transform3D]) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = DesertParts.lamp_mesh()
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.name = "Lamps"
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 45.0
	parent.add_child(node)
	_lamps.append(multi)


func _show_lamps() -> void:
	var share := 1.0 if done else (time_left / seconds if open else 0.0)
	for multi in _lamps:
		multi.visible_instance_count = ceili(multi.instance_count * share)


func _on_stone() -> bool:
	if not is_instance_valid(Game.player):
		return false
	var off := Game.player.global_position - global_position
	return absf(off.y) < 0.35 and Vector2(off.x, off.z).length() < RADIUS + 0.25 and Game.player.is_on_floor()


func _physics_process(delta: float) -> void:
	var down := _on_stone()
	_stone.position.y = move_toward(_stone.position.y, -0.11 if down or done else 0.0, delta * 1.2)
	if done:
		return
	if down:
		if not open:
			_open()
		time_left = seconds
		_next_tick = seconds - 1.0
	elif open:
		_count_down(delta)
	_show_lamps()


func _open() -> void:
	open = true
	Sfx.play(&"spring", 0.8, -2.0)
	Sfx.play(&"gate", 1.3, -6.0)
	for target in targets:
		target.set_open(true)
	pressed.emit()


func _count_down(delta: float) -> void:
	time_left -= delta
	if _at_finish():
		_finish()
		return
	if time_left <= MERCY and targets.any(func(target: Node3D) -> bool: return target.occupied()):
		time_left = MERCY
	for target in targets:
		target.set_warning(time_left < WARN_TIME)
	if time_left <= _next_tick and time_left > MERCY:
		var urgent := time_left < 3.0
		Sfx.play(&"click", 1.5 if urgent else 1.1, -4.0)
		_next_tick = time_left - (0.33 if urgent else 1.0)
	if time_left <= 0.0:
		open = false
		time_left = 0.0
		Sfx.play(&"gate", 0.8, -8.0)
		for target in targets:
			target.set_warning(false)
			target.set_open(false)
		closed.emit()


func _at_finish() -> bool:
	if not is_instance_valid(Game.player):
		return false
	if not Game.player.is_on_floor():
		return false
	var off := Game.player.global_position - finish
	var flat := Vector2(off.x, off.z)
	if absf(off.y) < 1.0 and flat.length() < 2.6:
		return true
	# A dive or a long jump can carry the player over the finish: the ground beyond it counts too.
	var way := Vector2(finish.x - global_position.x, finish.z - global_position.z)
	return off.y > -1.0 and off.y < 3.0 and flat.length() < 9.0 and flat.dot(way) >= 0.0


func _finish() -> void:
	done = true
	spare = time_left
	Sfx.play(&"checkpoint", 1.3, -4.0)
	for target in targets:
		target.set_warning(false)
	_show_lamps()
	finished.emit()
