extends Area3D
## Patch of thorns: hurts while the player stands in it.

const Parts := preload("res://scripts/level_parts.gd")

## Half width and half depth of the patch.
var half := Vector2(1.5, 1.0)

var _touching: Node3D


func _ready() -> void:
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(half.x * 2.0 - 0.3, 0.5, half.y * 2.0 - 0.3)
	node.shape = shape
	node.position.y = 0.25
	add_child(node)
	add_child(_build_visual())
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_physics_process(false)


func _build_visual() -> MeshInstance3D:
	var pieces: Array[Array] = []
	var spike := Parts.cylinder(0.0, 0.16, 0.7, 5)
	var columns := int(half.x * 2.0 / 0.55)
	var rows := int(half.y * 2.0 / 0.55)
	for i in columns:
		for j in rows:
			var spot := Vector3(-half.x + (i + 0.5) * 2.0 * half.x / columns, 0.3, -half.y + (j + 0.5) * 2.0 * half.y / rows)
			pieces.append([spike, &"thorn", Parts.at(spot, Vector3.ONE, Vector3(sin(i * 3.1 + j) * 0.3, 0, cos(j * 2.3 + i) * 0.3))])
	var look := MeshInstance3D.new()
	look.mesh = Parts.merge(pieces)
	return look


func _physics_process(_delta: float) -> void:
	if is_instance_valid(_touching):
		_touching.take_hit(global_position)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("take_hit"):
		_touching = body
		set_physics_process(true)
		body.take_hit(global_position)


func _on_body_exited(body: Node3D) -> void:
	if body == _touching:
		_touching = null
		set_physics_process(false)
