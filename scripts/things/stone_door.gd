extends StaticBody3D
## Stone door in a doorway 4 m wide and 4 m high. It sinks into the ground when its sun stone is
## pressed (sun_switch.gd) and comes up again when the time is over.

const Parts := preload("res://scripts/level_parts.gd")
const SIZE := Vector3(4.0, 4.0, 0.6)
const MOVE_TIME := 0.5

var is_open := false

var _down := 0.0
var _warning := false
var _clock := 0.0
var _look: MeshInstance3D
var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = Game.WORLD
	collision_mask = 0
	var box := BoxShape3D.new()
	box.size = SIZE
	_shape = CollisionShape3D.new()
	_shape.shape = box
	_shape.position.y = SIZE.y * 0.5
	add_child(_shape)
	_look = MeshInstance3D.new()
	_look.mesh = Parts.model("desert_door")
	add_child(_look)


func set_open(value: bool) -> void:
	is_open = value
	_look.show()
	Parts.puff(self, global_position + Vector3.UP * 0.2, Color(0.98, 0.88, 0.66), 10, 3.0)


func set_warning(value: bool) -> void:
	_warning = value


func is_solid() -> bool:
	return not _shape.disabled


func occupied() -> bool:
	if not is_instance_valid(Game.player):
		return false
	var off := to_local(Game.player.global_position)
	return absf(off.x) < SIZE.x * 0.5 + 0.4 and absf(off.z) < 1.1 and absf(off.y) < SIZE.y


## On the two door posts, the lowest ones go out last.
func lamp_places() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in 5:
		for side: float in [-1.0, 1.0]:
			for face: float in [-1.0, 1.0]:
				out.append(Parts.at(Vector3(side * 2.45, 0.6 + i * 0.75, face * 0.62), Vector3.ONE * 1.15))
	return out


func _physics_process(delta: float) -> void:
	_clock += delta
	var goal := 1.0 if is_open else 0.0
	if _down != goal:
		_down = move_toward(_down, goal, delta / MOVE_TIME)
		_look.position.y = -4.2 * smoothstep(0.0, 1.0, _down)
		_shape.disabled = _down > 0.45
		_look.visible = _down < 1.0
	# The sunken door is hidden; its edge peeks out and trembles before it comes back.
	if is_open and _down == 1.0:
		_look.visible = _warning
		_look.position.y = -3.75 + sin(_clock * 34.0) * 0.06
