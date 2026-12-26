extends Area3D
## Bouncy pad that throws the player.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")

var launch_velocity := Vector3(0, 17, 0)

var _look: MeshInstance3D
var _ready_at := 0


func _ready() -> void:
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var node := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.8
	shape.height = 0.5
	node.shape = shape
	node.position.y = 0.25
	add_child(node)
	_look = _build_visual()
	add_child(_look)
	body_entered.connect(_on_body_entered)


func _build_visual() -> MeshInstance3D:
	var look := MeshInstance3D.new()
	look.mesh = Parts.model("spring")
	if look.mesh:
		return look
	look.mesh = Parts.merge([
		[Parts.cylinder(0.5, 0.6, 0.25, 10), &"white", Parts.at(Vector3.UP * 0.125)],
		[Parts.cylinder(0.85, 0.75, 0.2, 14), &"red", Parts.at(Vector3.UP * 0.35)],
	])
	return look


func _on_body_entered(body: Node3D) -> void:
	if not body.has_method("launch") or Time.get_ticks_msec() < _ready_at:
		return
	_ready_at = Time.get_ticks_msec() + 200
	body.launch(launch_velocity)
	Sfx.play(&"spring")
	Fx.bounce(self, global_position + Vector3.UP * 0.4)
	_look.scale = Vector3(1.3, 0.35, 1.3)
	var tween := create_tween()
	tween.tween_property(_look, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
