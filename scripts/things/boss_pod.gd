extends Node3D
## Seed pod that falls on this spot. The boss marks the spot on the ground first (boss_marks.gd).

const Parts := preload("res://scripts/level_parts.gd")
const ForestParts := preload("res://scripts/levels/parts_forest.gd")
const WARN := 1.1
const FALL := 0.4
const DROP := 13.0
## Who stands with the middle this near is hit; also the size of the mark.
const HIT_RADIUS := 1.35

## Seconds before the mark appears.
var wait := 0.0

var _age := 0.0
var _pod: MeshInstance3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pod = MeshInstance3D.new()
	_pod.mesh = ForestParts.model_mesh("forest_pod")
	_pod.scale = Vector3.ONE * 1.5
	add_child(_pod)
	_pod.hide()


## 0 when the mark appears, 1 when the pod hits.
func progress() -> float:
	return clampf((_age - wait) / (WARN + FALL), 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if not Game.is_playing():
		return
	_age += delta
	var time := _age - wait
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
		if to.y > -1.0 and to.y < 1.6 and Vector2(to.x, to.z).length() < HIT_RADIUS:
			player.take_hit(global_position)
	queue_free()
