extends Area3D
## Flag that saves the respawn point. The node's -Z is the way forward.

const Parts := preload("res://scripts/level_parts.gd")
const Fx := preload("res://scripts/fx.gd")
const Haptics := preload("res://scripts/haptics.gd")
const GROUP := &"checkpoints"
const FLAG_SIDE := Vector3(2.2, 0, 0)

## Later checkpoints have a higher order; walking back to an earlier one changes nothing.
var order := 0
var used := false

var _flag: MeshInstance3D


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(9, 4, 2.5)
	node.shape = shape
	node.position.y = 2.0
	add_child(node)
	_build_visual()
	body_entered.connect(_on_body_entered)


func _build_visual() -> void:
	var pole := MeshInstance3D.new()
	pole.mesh = Parts.model("flag_pole")
	if pole.mesh == null:
		pole.mesh = Parts.merge([
			[Parts.cylinder(0.07, 0.07, 2.6, 6), &"white", Parts.at(Vector3.UP * 1.3)],
			[Parts.cylinder(0.45, 0.6, 0.2, 10), &"stone", Parts.at(Vector3.UP * 0.1)],
		])
	pole.position = FLAG_SIDE
	add_child(pole)
	_flag = MeshInstance3D.new()
	_flag.mesh = Parts.model("flag")
	if _flag.mesh == null:
		_flag.mesh = Parts.box(Vector3(1.1, 0.65, 0.06))
	_flag.material_override = Parts.material(&"stone")
	_flag.position = FLAG_SIDE + Vector3(0.6, 0.6, 0)
	add_child(_flag)


## The cloth waves a little around its middle.
func _process(_delta: float) -> void:
	_flag.rotation.y = sin(Time.get_ticks_msec() / 260.0 + order) * 0.12


func _on_body_entered(_body: Node3D) -> void:
	if used:
		return
	used = true
	_raise_flag()
	for other in get_tree().get_nodes_in_group(GROUP):
		if other.used and other.order > order:
			return
	Game.set_checkpoint(Transform3D(global_basis.orthonormalized(), global_position + Vector3.UP * 0.1))
	Game.toast.emit("Kayıt noktası")
	Sfx.play(&"checkpoint")
	Haptics.tap(&"checkpoint")


func _raise_flag() -> void:
	_flag.material_override = Parts.material(&"gold")
	Fx.checkpoint(self, global_position + global_basis * (FLAG_SIDE + Vector3.UP * 2.2))
	var tween := create_tween()
	tween.tween_property(_flag, "position:y", 2.25, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
