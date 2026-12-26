extends Area3D
## Invisible zone that shows a short message once.

var text := ""
var size := Vector3(6, 4, 3)
var shown := false


func _ready() -> void:
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.position.y = size.y * 0.5
	add_child(node)
	body_entered.connect(func(_body: Node3D) -> void: _show())
	# The player already stands in the first zone while the title screen is up.
	Game.state_changed.connect(_on_state_changed)


func _on_state_changed(_state: int) -> void:
	if has_overlapping_bodies():
		_show()


func _show() -> void:
	if shown or not Game.is_playing():
		return
	shown = true
	Game.toast.emit(text)
