extends StaticBody3D
## One attackable resonator owns one set of temporary steps. Dim edge cues remain visible.

const Parts := preload("res://scripts/levels/parts_cave.gd")

class EchoFloor extends StaticBody3D:
	func is_solid() -> bool:
		return collision_layer & Game.WORLD != 0


var steps: Array[Array] = []
var duration := 14.0
var remaining := 0.0
var strikes := 0
var _floor: StaticBody3D
var _lit: MeshInstance3D
var _clock: Label3D
var _far_clock: Label3D
var _shown := -1


func _ready() -> void:
	collision_layer = Game.HITTABLE
	collision_mask = 0
	var trigger := CollisionShape3D.new()
	var crystal_shape := CylinderShape3D.new()
	crystal_shape.radius = 0.68
	crystal_shape.height = 1.9
	trigger.shape = crystal_shape
	trigger.position.y = 0.90
	add_child(trigger)
	_add_glow("Resonator", [[Parts.crystal(Vector3.ZERO, 0.50, 1.85, Parts.VIOLET, Vector3(0.22, 0, 0)), &"", Transform3D.IDENTITY]])

	_floor = EchoFloor.new()
	_floor.name = "EchoFloor"
	_floor.collision_layer = 0
	_floor.collision_mask = 0
	add_child(_floor)
	var bright: Array[Array] = []
	var cues: Array[Array] = []
	for step in steps:
		var top: Vector3 = step[0] - position
		var size: Vector2 = step[1]
		var block := Vector3(size.x, 0.40, size.y)
		var center := top - Vector3.UP * 0.2
		var shape := BoxShape3D.new()
		shape.size = block
		var floor_shape := CollisionShape3D.new()
		floor_shape.shape = shape
		floor_shape.position = center
		_floor.add_child(floor_shape)
		bright.append([Parts.tint(Parts.box(block), Parts.CYAN.darkened(0.18)), &"", Parts.at(center)])
		bright.append([Parts.tint(Parts.box(Vector3(size.x - 0.28, 0.025, size.y - 0.28)), Parts.CYAN.lightened(0.36)), &"", Parts.at(top)])
		for side: float in [-1.0, 1.0]:
			var p := top + Vector3(side * (size.x * 0.5 - 0.17), 0.045, 0)
			cues.append([Parts.tint(Parts.box(Vector3(0.08, 0.06, size.y - 0.15)), Color("797fbd")), &"", Parts.at(p)])
	_add_glow("DormantEdges", cues)
	_lit = _add_glow("LitSteps", bright)
	_lit.hide()
	_clock = _make_clock("Countdown", Vector3.UP * 2.6)
	if steps.size() > 1:
		var last: Vector3 = steps.back()[0]
		_far_clock = _make_clock("LandingCountdown", last - position + Vector3.UP * 2.15)
	_update_clock()
	set_physics_process(false)
	Game.respawn_requested.connect(_on_respawn)


func _make_clock(node_name: String, spot: Vector3) -> Label3D:
	var label := Label3D.new()
	label.name = node_name
	label.position = spot
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 64
	label.outline_size = 16
	label.pixel_size = 0.009
	add_child(label)
	return label


func _add_glow(node_name: String, pieces: Array[Array]) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = Parts.lit_mesh(pieces)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = 48.0
	add_child(instance)
	return instance


func hit(_from: Node3D, _kind: StringName) -> void:
	if not Game.is_playing():
		return
	remaining = duration
	strikes += 1
	_floor.set_deferred("collision_layer", Game.WORLD)
	_lit.show()
	_update_clock()
	set_physics_process(true)
	Sfx.play(&"checkpoint", 1.45, -7.0)


func _physics_process(delta: float) -> void:
	if not Game.is_playing():
		return
	remaining = maxf(remaining - delta, 0.0)
	if remaining == 0.0:
		_close()
	else:
		_update_clock()


func _on_respawn(_xform: Transform3D) -> void:
	_close()


func _close() -> void:
	remaining = 0.0
	_floor.set_deferred("collision_layer", 0)
	_lit.hide()
	_update_clock()
	set_physics_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_shown = -1
		_update_clock()


func _update_clock() -> void:
	var seconds := ceili(remaining)
	if seconds == _shown:
		return
	_shown = seconds
	_clock.text = tr("%d sn") % seconds if seconds > 0 else tr("Kristale vur")
	if _far_clock != null:
		_far_clock.visible = seconds > 0
		_far_clock.text = _clock.text if seconds > 0 else ""
