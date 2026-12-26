extends Node3D
## Fireworks over the gates, once, when every level is finished. Frees itself.

const Parts := preload("res://scripts/level_parts.gd")
const COLORS: Array[Color] = [Color(1.0, 0.82, 0.28), Color(0.96, 0.40, 0.42), Color(0.36, 0.78, 0.96), Color(0.74, 0.54, 1.0), Color(0.52, 0.90, 0.46)]
const BURSTS := 12
const PAUSE := 0.45
## At most three bursts are in the air at a time, one draw call each.
const EMITTERS := 3

var shots := 0

var _wait := 0.6
var _emitters: Array[CPUParticles3D] = []


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in EMITTERS:
		var burst := CPUParticles3D.new()
		burst.mesh = Parts._puff_mesh()
		burst.emitting = false
		burst.amount = 30
		burst.lifetime = 1.25
		burst.one_shot = true
		burst.explosiveness = 1.0
		burst.spread = 180.0
		burst.initial_velocity_min = 5.0
		burst.initial_velocity_max = 7.0
		burst.damping_min = 2.5
		burst.damping_max = 3.5
		burst.gravity = Vector3(0, -2.4, 0)
		burst.scale_amount_min = 1.2
		burst.scale_amount_max = 2.0
		var fade := Curve.new()
		fade.add_point(Vector2(0, 1))
		fade.add_point(Vector2(0.6, 0.8))
		fade.add_point(Vector2(1, 0))
		burst.scale_amount_curve = fade
		burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(burst)
		_emitters.append(burst)
	Sfx.play(&"win")


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	if shots == BURSTS:
		queue_free()
		return
	var burst := _emitters[shots % EMITTERS]
	var angle := deg_to_rad(-44.0 + 88.0 * fposmod(shots * 0.382, 1.0))
	burst.position = Vector3(sin(angle) * 15.0, 7.6 + 2.2 * fposmod(shots * 0.618, 1.0), -cos(angle) * 15.0)
	burst.color = COLORS[shots % COLORS.size()]
	burst.restart()
	burst.emitting = true
	Sfx.play(&"spring", 0.7 + 0.1 * (shots % 4), -8.0)
	shots += 1
	_wait = PAUSE if shots < BURSTS else 1.6
