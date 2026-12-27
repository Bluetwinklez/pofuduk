extends "res://scripts/things/moving_platform.gd"
## The downstream trip is the ride. The return trip brings the deck back to the landing.

const Motion := preload("res://scripts/motion.gd")

var vent: Area3D


func _ready() -> void:
	pause_time = 5.0
	super()


func _physics_process(delta: float) -> void:
	if not Game.is_playing() or not running:
		return
	# Keep the physical deck and its passengers together, including when the setting changes.
	super(delta * (0.85 if Motion.reduced() else 1.0))


func docked() -> bool:
	return _clock >= travel_time + pause_time and _clock < travel_time + 2.0 * pause_time


func _build_visual() -> Node3D:
	var pieces: Array[Array] = []
	for i in 7:
		var plank := Parts.box(Vector3(0.54, 0.2, 4.0))
		pieces.append([plank, &"wood", Parts.at(Vector3((i - 3) * 0.57, -0.1, 0))])
	for side: float in [-1.0, 1.0]:
		pieces.append([Parts.box(Vector3(0.36, 0.3, 4.0)), &"wood_dark", Parts.at(Vector3(side * 1.8, -0.34, 0))])
		for z: float in [-1.6, 1.6]:
			pieces.append([Parts.box(Vector3(0.36, 0.06, 0.25)), &"gold", Parts.at(Vector3(side * 1.77, 0, z))])
	var look := MeshInstance3D.new()
	look.mesh = Parts.merge(pieces)
	return look
