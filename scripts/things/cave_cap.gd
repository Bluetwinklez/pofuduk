extends Area3D
## A low cap launches on contact. Dots show the neutral-input flight to a broad landing.

const Parts := preload("res://scripts/levels/parts_cave.gd")
const UP_SPEED := 15.0
const UP_PULL := 29.5
const DOWN_PULL := 36.0
const COAST_BRAKE := 4.0
const TAKEOFF_HEIGHT := 0.06

var landing := Vector3.ZERO
var resonator: Node3D
var bounces := 0
var _pending: CharacterBody3D
var _spent := false


func _ready() -> void:
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	var form := CylinderShape3D.new()
	form.radius = 0.82
	form.height = 0.42
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position.y = -0.11
	add_child(shape)
	body_entered.connect(_enter)
	body_exited.connect(_exit)
	_build_look()
	set_physics_process(false)


func _flight_time() -> float:
	var rise := UP_SPEED / UP_PULL
	var apex := UP_SPEED * rise * 0.5
	var drop := apex + position.y + TAKEOFF_HEIGHT - landing.y
	return rise + sqrt(2.0 * drop / DOWN_PULL)


func _start_speed(time: float) -> float:
	var distance := Vector2(landing.x - position.x, landing.z - position.z).length()
	return distance / time + COAST_BRAKE * time * 0.5


func _direction() -> Vector3:
	return Vector3(landing.x - position.x, 0, landing.z - position.z).normalized()


func arc_point(fraction: float) -> Vector3:
	var time := _flight_time()
	var t := time * fraction
	var rise := UP_SPEED / UP_PULL
	var up := UP_SPEED * t - UP_PULL * t * t * 0.5
	if t > rise:
		up = UP_SPEED * rise * 0.5 - DOWN_PULL * (t - rise) * (t - rise) * 0.5
	var flat := _start_speed(time) * t - COAST_BRAKE * t * t * 0.5
	return position + Vector3.UP * (TAKEOFF_HEIGHT + up) + _direction() * flat


func _build_look() -> void:
	var pieces := Parts.cap_pieces(Vector3.UP * 0.23, 1.05, 0.25, Parts.AMBER)
	for i in range(1, 13):
		var p := arc_point(i / 12.0) - position + Vector3.UP * 0.16
		pieces.append([Parts.tint(Parts.ball(0.105 if i < 12 else 0.24, 6), Parts.AMBER.lightened(0.24)), &"", Parts.at(p)])
	var look := MeshInstance3D.new()
	look.mesh = Parts.lit_mesh(pieces)
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(look)


func _enter(body: Node3D) -> void:
	if body is CharacterBody3D and body.has_method("launch"):
		_pending = body
		set_physics_process(true)


func _exit(body: Node3D) -> void:
	if body == _pending:
		_pending = null
		_spent = false
		set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_pending):
		set_physics_process(false)
		return
	if _spent or not Game.is_playing() or _pending.velocity.y > 0.5:
		return
	if _pending.global_position.y > global_position.y + 0.18:
		return
	if resonator != null and resonator.remaining < _flight_time() + 0.6:
		return
	_spent = true
	bounces += 1
	_pending.launch(_direction() * _start_speed(_flight_time()) + Vector3.UP * UP_SPEED)
	Sfx.play(&"spring", 0.92)
