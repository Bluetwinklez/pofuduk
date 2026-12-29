extends Node
## bash tools_g.sh --headless --fixed-fps 60 res://tests/r_cutout.tscn

const Cutout := preload("res://scripts/cutout.gd")
const Look := preload("res://scripts/look.gd")
const Parts := preload("res://scripts/level_parts.gd")
const STEP := 1.0 / 60.0

var _fails := 0
var _camera := Camera3D.new()
var _chest := Vector3(1.0, 0.55, -4.0)
var _world: ShaderMaterial


func _check(ok: bool, label: String) -> void:
	print("ok   " if ok else "FAIL ", label)
	if not ok:
		_fails += 1


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.save.reduce_motion = false
	Game.save.quality = 1
	add_child(_camera)
	_camera.make_current()
	var level := Node3D.new()
	add_child(level)
	Look.apply(level, "meadow")
	_world = Parts.vertex_material()
	_cycle(Parts.WORLD_SHADER, Cutout.GRASS_CUT)
	Game.save.quality = 0
	Game.settings_changed.emit()
	_cycle(Parts.PLAIN_SHADER, Cutout.PLAIN_CUT)

	Game.save.reduce_motion = true
	Game.settings_changed.emit()
	Cutout.update(_camera, _chest, true, STEP)
	_check(_world.shader == Cutout.PLAIN_CUT and _amount() == 1.0, "opens at once")
	Game.save.quality = 2
	Game.settings_changed.emit()
	_check(_world.shader == Cutout.GRASS_CUT and _amount() == 1.0, "quality changes while open")
	Cutout.update(_camera, _chest, false, STEP)
	_check(_world.shader == Parts.WORLD_SHADER and _amount() == 0.0, "closes at once")

	Cutout.update(_camera, _chest, true, STEP)
	level.free()
	_check(_world.shader == Parts.WORLD_SHADER and _amount() == 0.0, "clean on leaving")
	level = Node3D.new()
	add_child(level)
	Look.apply(level, "hub")
	_check(Parts.vertex_material() == _world and _world.shader == Parts.WORLD_SHADER
		and _amount() == 0.0 and _world.get_shader_parameter("detail") == Look.DETAILS["hub"],
		"new place, same material, new paint")
	level.free()
	Game.save = saved
	Game.settings_changed.emit()
	Cutout.reset()
	print("RESULT r_cutout: ", "ok" if _fails == 0 else "FAIL")
	get_tree().quit(mini(_fails, 1))


func _amount() -> float:
	return float(_world.get_shader_parameter("cut_amount"))


func _cycle(plain: Shader, cut: Shader) -> void:
	_check(_world.shader == plain and _amount() == 0.0, "plain at rest")
	_world.set_shader_parameter("detail_strength", 0.37)
	var detail: Variant = _world.get_shader_parameter("detail")
	Cutout.update(_camera, _chest, true, STEP)
	_check(_world.shader == cut and _amount() > 0.0 and _amount() < 1.0, "starts to open")
	for i in 11:
		Cutout.update(_camera, _chest, true, STEP)
	_check(_world.shader == cut and _amount() == 1.0, "open within 0.2 s")
	_check(_world.get_shader_parameter("cut_centre") == _camera.unproject_position(_chest) / get_viewport().get_visible_rect().size
		and is_equal_approx(float(_world.get_shader_parameter("cut_depth")), 3.6)
		and is_zero_approx(float(_world.get_shader_parameter("cut_feet"))), "chest and feet")
	_check_paint(detail)
	for i in 24:
		Cutout.update(_camera, _chest, false, STEP)
		_check(_world.shader == (plain if _amount() == 0.0 else cut), "shader follows amount")
	_check(_world.shader == plain and _amount() == 0.0, "closed within 0.4 s")
	_check_paint(detail)


func _check_paint(detail: Variant) -> void:
	_check(is_equal_approx(float(_world.get_shader_parameter("detail_strength")), 0.37)
		and _world.get_shader_parameter("detail") == detail, "paint survives the swap")
