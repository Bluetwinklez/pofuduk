extends StaticBody3D
## The ice bud or storm cloud seals the nest until the boss is beaten this visit.

const HintScript := preload("res://scripts/things/hint.gd")

var opened := false
var _goal: Area3D
var _hint: Area3D
var _shape: CollisionShape3D
var _mesh: Mesh


func setup(goal: Area3D, mesh: Mesh, text: String) -> void:
	name = "GoalLock"
	position = goal.position
	_goal = goal
	_mesh = mesh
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
	# As wide as it is drawn on every side: a round drum stopped the animal short of the cloud.
	var shape := ConvexPolygonShape3D.new()
	shape.points = _mesh.get_faces()
	_shape = CollisionShape3D.new()
	_shape.shape = shape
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
