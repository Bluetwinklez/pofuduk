extends Area3D
## Three amber stones count down to a one-second white plume. On a raft the
## countdown starts at the far dock, with time to spare before the return.

const Parts := preload("res://scripts/levels/parts_palm.gd")
const Motion := preload("res://scripts/motion.gd")
const PERIOD := 4.0
const OPEN_AT := 3.0

var raft: AnimatableBody3D
var phase := 0.0
var lifts := 0
var _spent := false
var _stones: Array[MeshInstance3D] = []
var _plume: MeshInstance3D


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
	if not Game.is_playing():
		return
	var active: bool = raft == null or raft.docked()
	if active:
		phase = fposmod(phase + delta, PERIOD)
	else:
		phase = 0.0
	if phase < OPEN_AT:
		_spent = false
	elif not _spent:
		for body in get_overlapping_bodies():
			if body is CharacterBody3D and body.has_method("launch") and body.velocity.y <= 0.5:
				_spent = true
				lifts += 1
				# Slower over a raft: the bank is near, and the rise has to clear it first.
				body.launch(Vector3(0, 17.5, -7.8 if raft == null else -5.0))
				Sfx.play(&"spring", 0.85)
				break
	_show_phase()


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
