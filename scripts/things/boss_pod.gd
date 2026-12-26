extends Node3D
## Seed pod that falls on this spot. A shadow with a bright rim grows on the ground first.

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const WARN := 1.1
const FALL := 0.4
const DROP := 13.0
const RADIUS := 1.15

## Seconds before the shadow appears.
var wait := 0.0

var _age := 0.0
var _shadow: MeshInstance3D
var _pod: MeshInstance3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shadow = MeshInstance3D.new()
	_shadow.mesh = ForestParts.join([] as Array[Array], [
		[ForestParts.painted(Parts.cylinder(RADIUS, RADIUS, 0.02, 20), Color(1.0, 0.45, 0.2)), &"", Parts.at(Vector3.UP * 0.03)],
		[ForestParts.painted(Parts.cylinder(RADIUS * 0.82, RADIUS * 0.82, 0.02, 20), Color(0.28, 0.12, 0.30)), &"", Parts.at(Vector3.UP * 0.05)],
	] as Array[Array])
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)
	_pod = MeshInstance3D.new()
	_pod.mesh = ForestParts.model_mesh("forest_pod")
	_pod.scale = Vector3.ONE * 1.5
	add_child(_pod)
	_pod.hide()
	_shadow.hide()


func _physics_process(delta: float) -> void:
	_age += delta
	var time := _age - wait
	if time < 0.0:
		return
	_shadow.show()
	var grown := clampf(time / WARN, 0.0, 1.0)
	_shadow.scale = Vector3(1, 1, 1) * lerpf(0.35, 1.0, grown) * Vector3(1, 0, 1) + Vector3.UP
	if time < WARN:
		return
	var fallen := (time - WARN) / FALL
	_pod.show()
	_pod.position.y = 0.8 + DROP * maxf(1.0 - fallen, 0.0)
	_pod.rotation.y = time * 5.0
	if fallen >= 1.0:
		_burst()


func _burst() -> void:
	set_physics_process(false)
	Sfx.play(&"land", 0.8)
	Parts.puff(get_parent(), global_position + Vector3.UP * 0.5, Color(0.98, 0.6, 0.25), 10, 4.0)
	var player := Game.player
	if is_instance_valid(player):
		var to := player.global_position - global_position
		if to.y > -1.0 and to.y < 1.6 and Vector2(to.x, to.z).length() < RADIUS + 0.2:
			player.take_hit(global_position)
	queue_free()
