extends Area3D
## Three amber stones count down to a one-second white plume. On a raft the
## countdown repeats while the deck is docked.

const Parts := preload("res://scripts/levels/parts_palm.gd")
const Motion := preload("res://scripts/motion.gd")
const PERIOD := 4.0
const OPEN_AT := 3.0
const FLIGHT_TIME := 0.85

var raft: AnimatableBody3D
var phase := 0.0
var lifts := 0
var _spent := false
var _stones: Array[MeshInstance3D] = []
var _plume: MeshInstance3D
var _rider: CharacterBody3D
var _target: Vector3
var _flight := 0.0


func _ready() -> void:
	collision_layer = Game.TRIGGER
	collision_mask = Game.PLAYER
	monitorable = false
	var shape := CollisionShape3D.new()
	var mouth := CylinderShape3D.new()
	mouth.radius = 1.22
	mouth.height = 0.52
	shape.shape = mouth
	shape.position.y = 0.12
	add_child(shape)
	_build_visual()
	_show_phase()


func _physics_process(delta: float) -> void:
	if not Game.world_playing() or Game.in_hub or (raft != null and not raft.running):
		return
	_guide(delta)
	var active: bool = raft == null or raft.docked()
	if active:
		phase = fposmod(phase + delta, PERIOD)
	else:
		phase = 0.0
	if phase < OPEN_AT:
		_spent = false
	elif not _spent:
		for body in get_overlapping_bodies():
			if body == Game.player and body is CharacterBody3D and body.velocity.y <= 0.5:
				_spent = true
				lifts += 1
				_rider = body
				_target = global_position + Vector3.FORWARD * 8.5
				_flight = FLIGHT_TIME
				_rider.launch(Vector3.UP * 17.5)
				_guide(delta)
				Sfx.play(&"spring", 0.85)
				break
	_show_phase()


## Aim from the actual takeoff point. Correct for air steering until the
## descent reaches the bank, four metres above the mouth.
func _guide(delta: float) -> void:
	if not is_instance_valid(_rider) or _flight <= 0.0:
		return
	if _flight < FLIGHT_TIME and (_rider.is_on_floor() or _rider.move != _rider.Move.NORMAL):
		_flight = 0.0
		return
	var offset := _target - _rider.global_position
	offset.y = 0.0
	var horizontal := (offset / maxf(delta, _flight)).limit_length(13.0)
	_rider.velocity.x = horizontal.x
	_rider.velocity.z = horizontal.z
	_flight -= delta


func _show_phase() -> void:
	for i in _stones.size():
		_stones[i].visible = phase >= i and phase < OPEN_AT
	_plume.visible = phase >= OPEN_AT
	_plume.position.y = 0.0 if Motion.reduced() else (phase - OPEN_AT) * 1.6


func _build_visual() -> void:
	var rim: Array[Array] = [
		[Parts.tint(Parts.cylinder(1.35, 1.4, 0.08, 12), Color("492f43")), &"", Parts.at(Vector3.UP * 0.04)],
		[Parts.tint(Parts.cylinder(1.13, 1.13, 0.04, 12), Color("ff7137")), &"", Parts.at(Vector3.UP * 0.09)],
	]
	for i in 3:
		var p := Vector3((i - 1) * 0.72, 0.14, 0.75)
		var stone := MeshInstance3D.new()
		stone.mesh = Parts.merge([[Parts.ball(0.22, 5), &"gold", Parts.at(p)]])
		add_child(stone)
		_stones.append(stone)
	var base := MeshInstance3D.new()
	base.mesh = Parts.merge(rim)
	add_child(base)
	var steam: Array[Array] = []
	for i in 4:
		var p := Vector3(0.36 * sin(i * 2.4), 0.45 + i * 0.65, -0.48)
		steam.append([Parts.ball(0.56 - i * 0.07, 6), &"white", Parts.at(p)])
	_plume = MeshInstance3D.new()
	_plume.mesh = Parts.merge(steam)
	add_child(_plume)
