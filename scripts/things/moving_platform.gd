extends AnimatableBody3D
## Moves back and forth between two points, easing in and out, with a pause at each end.

const Parts := preload("res://scripts/level_parts.gd")
const SIZE := Vector3(4, 0.5, 4)

## Centre of the top surface at each end.
var point_a := Vector3.ZERO
var point_b := Vector3.ZERO
var travel_time := 3.0
var pause_time := 1.2
## Set to false to hold the platform where it is.
var running := true

var _clock := 0.0


## Call before adding to the tree.
func setup(a: Vector3, b: Vector3, seconds: float) -> void:
	point_a = a
	point_b = b
	travel_time = seconds
	position = a


func _ready() -> void:
	collision_layer = Game.WORLD
	collision_mask = 0
	sync_to_physics = true
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = SIZE
	node.shape = shape
	node.position.y = -SIZE.y * 0.5
	add_child(node)
	add_child(_build_visual())


func _build_visual() -> Node3D:
	var look := MeshInstance3D.new()
	look.mesh = Parts.merge([
		[Parts.box(Vector3(SIZE.x, 0.2, SIZE.z)), &"teal", Parts.at(Vector3.DOWN * 0.1)],
		[Parts.box(Vector3(SIZE.x - 0.3, 0.3, SIZE.z - 0.3)), &"wood_dark", Parts.at(Vector3.DOWN * 0.35)],
	])
	return look


func _physics_process(delta: float) -> void:
	if not running:
		return
	_clock = fposmod(_clock + delta, cycle_time())
	position = point_a.lerp(point_b, progress(_clock))


func cycle_time() -> float:
	return 2.0 * (travel_time + pause_time)


## 0 at point_a, 1 at point_b. The cycle: pause at A, move, pause at B, move back.
func progress(clock: float) -> float:
	var half := travel_time + pause_time
	var amount := smoothstep(0.0, 1.0, (fmod(clock, half) - pause_time) / travel_time)
	return amount if clock < half else 1.0 - amount
