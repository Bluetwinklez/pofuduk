extends Area3D
## One collectable coin: only the pickup zone. coin_field.gd draws it.

var _field: Node3D
var _index := 0


func setup(field: Node3D, index: int, shape: Shape3D) -> void:
	_field = field
	_index = index
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	var node := CollisionShape3D.new()
	node.shape = shape
	add_child(node)
	body_entered.connect(_on_body_entered)


func _on_body_entered(_body: Node3D) -> void:
	if is_queued_for_deletion():
		return
	Game.add_coins(1)
	_field.on_collected(_index, global_position)
	queue_free()
