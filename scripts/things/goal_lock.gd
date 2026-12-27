extends StaticBody3D
## The ice bud or storm cloud seals the nest until the boss is beaten this visit.

const HintScript := preload("res://scripts/things/hint.gd")

var opened := false
var _goal: Area3D
var _hint: Area3D
var _shape: CollisionShape3D


func setup(goal: Area3D, mesh: Mesh, text: String) -> void:
	name = "GoalLock"
	position = goal.position
	_goal = goal
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	look.visibility_range_end = 46.0
	add_child(look)
	_hint = HintScript.new()
	_hint.name = "LockHint"
	_hint.size = Vector3(9, 4, 9)
	_hint.text = text
	add_child(_hint)


func _ready() -> void:
	collision_layer = Game.WORLD
	collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = 2.4
	shape.height = 3.5
	_shape = CollisionShape3D.new()
	_shape.shape = shape
	_shape.position.y = shape.height * 0.5
	add_child(_shape)
	_goal.monitoring = false
	_goal.hide()


func open() -> void:
	if opened:
		return
	opened = true
	_hint.queue_free()
	_shape.set_deferred("disabled", true)
	hide()
	_goal.show()
	_goal.set_deferred("monitoring", true)
	Sfx.play(&"gate")
