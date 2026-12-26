extends AnimatableBody3D
## Stone bridge or step that rises out of the depth when its sun stone is pressed (sun_switch.gd).
## The node stands at the middle of the top face, in the raised position. While it is down it is
## not solid, so a player who falls is not caught below.

const Parts := preload("res://scripts/level_parts.gd")
const DesertParts := preload("res://scripts/levels/parts_desert.gd")
const SUNK := 3.4
const RISE_TIME := 0.55
const SINK_TIME := 0.8

## x is the width, z the length; the way goes along z.
var size := Vector3(3.4, 0.6, 9.0)
var is_open := false

var _home := Vector3.ZERO
var _lift := 0.0
var _warning := false
var _clock := 0.0
var _look: MeshInstance3D
var _shape: CollisionShape3D


func setup(top: Vector3, slab: Vector3, yaw := 0.0) -> void:
	_home = top
	size = slab
	position = top + Vector3.DOWN * SUNK
	rotation_degrees.y = yaw


func _ready() -> void:
	collision_layer = Game.WORLD
	collision_mask = 0
	sync_to_physics = true
	var box := BoxShape3D.new()
	box.size = size
	_shape = CollisionShape3D.new()
	_shape.shape = box
	_shape.position.y = -size.y * 0.5
	_shape.disabled = true
	add_child(_shape)
	_look = MeshInstance3D.new()
	_look.mesh = DesertParts.slab_mesh(size)
	add_child(_look)
	var shadows: Array[Array] = [[Parts.box(size - Vector3.ONE * 0.06), &"", Parts.at(Vector3.DOWN * size.y * 0.5)]]
	Parts.use_shadow_proxy(self, _look, shadows)


func set_open(value: bool) -> void:
	is_open = value
	if value:
		_shape.set_deferred(&"disabled", false)
		Parts.puff(get_parent(), _home + Vector3.DOWN * 0.5, Color(0.98, 0.88, 0.66), 8, 3.0)


func set_warning(value: bool) -> void:
	_warning = value


func is_solid() -> bool:
	return is_open


func occupied() -> bool:
	if not is_instance_valid(Game.player):
		return false
	var off := to_local(Game.player.global_position)
	return absf(off.x) < size.x * 0.5 + 0.4 and absf(off.z) < size.z * 0.5 + 0.4 and off.y > -0.5 and off.y < 3.0


## Along both long edges, the far end first: the near lamps go out first.
func lamp_places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var rows := maxi(int(size.z / 1.4), 2)
	for i in rows:
		for side: float in [-1.0, 1.0]:
			out.append(Parts.at(Vector3(side * (size.x * 0.5 - 0.16), 0.1, lerpf(-size.z * 0.5 + 0.35, size.z * 0.5 - 0.35, i / float(rows - 1)))))
	return out


func _physics_process(delta: float) -> void:
	_clock += delta
	var goal := 1.0 if is_open else 0.0
	if _lift != goal:
		_lift = move_toward(_lift, goal, delta / (RISE_TIME if is_open else SINK_TIME))
		position = _home + Vector3.DOWN * SUNK * (1.0 - smoothstep(0.0, 1.0, _lift))
		if _lift == 0.0:
			_shape.disabled = true
	_look.rotation.z = sin(_clock * 40.0) * 0.012 if _warning else 0.0
