extends Node3D
## Crossed roots in an opening of the arena wall. They sink into the ground and come up again.

const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const DEPTH := 2.7
const SIZE := Vector3(5.6, 2.0, 0.9)

var closed := true
## Solid ones stop the player (and the camera); the entrance is only for show, the boss script
## keeps the player inside.
var solid := false

var _look: MeshInstance3D
var _node: CollisionShape3D
var _tween: Tween


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look = MeshInstance3D.new()
	_look.mesh = ForestParts.model_mesh("forest_roots")
	# The camera often looks over the entrance, so its roots stay lower than the player.
	_look.scale.y = 1.0 if solid else 0.4
	add_child(_look)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = Game.WORLD
		body.collision_mask = 0
		var shape := BoxShape3D.new()
		shape.size = SIZE
		_node = CollisionShape3D.new()
		_node.shape = shape
		_node.position.y = SIZE.y * 0.5
		body.add_child(_node)
		add_child(body)
	set_closed(closed, true)


func set_closed(value: bool, at_once := false) -> void:
	if value == closed and not at_once:
		return
	closed = value
	if _node:
		_node.set_deferred("disabled", not closed)
	if _tween:
		_tween.kill()
	_look.show()
	var goal := 0.0 if closed else -DEPTH
	if at_once:
		_look.position.y = goal
		_look.visible = closed
		return
	_tween = create_tween()
	_tween.tween_property(_look, "position:y", goal, 0.5).set_trans(Tween.TRANS_BACK if closed else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if closed else Tween.EASE_IN)
	if not closed:
		_tween.tween_callback(_look.hide)
