extends Node3D

const Parts := preload("res://scripts/level_parts.gd")
const Rig := preload("res://scripts/camera_rig.gd")
const Cutout := preload("res://scripts/cutout.gd")
const Snow := preload("res://scripts/levels/level_snow.gd")
const Field := preload("res://scripts/things/lantern_field.gd")
const LanternSwitch := preload("res://scripts/things/lantern_switch.gd")

var _errors := 0


func _ready() -> void:
	var saved := Game.save.duplicate(true)
	Game.reset_run()
	Game.save.reduce_motion = true
	Game.save.cam_distance = 1
	Game.state = Game.State.PLAYING
	await _camera_obstacle()
	await _summit_views()
	await _tenth_hit()
	Game.save = saved
	Game._save()
	print("RESULT r16_readability: ", "ok" if _errors == 0 else "%d errors" % _errors)
	get_tree().quit(mini(_errors, 1))


func _camera_obstacle() -> void:
	var world := Node3D.new()
	add_child(world)
	Parts.camera_box(world, Vector3(0, 3, 3), Vector3(12, 7, 1))
	var target := Node3D.new()
	world.add_child(target)
	var rig := Rig.new()
	rig.target = target
	world.add_child(rig)
	await get_tree().physics_frame
	await get_tree().process_frame
	rig._update_view(0.0)
	var from := Vector3(0, 2, 0)
	var to := Vector3(0, 2, 6)
	_check(is_equal_approx(rig._free_fraction(from, to, Game.WORLD), 1.0), "world queries pass through camera scenery")
	# The camera is not pulled in: it keeps its distance and looks through the opening.
	for i in 60:
		await get_tree().process_frame
	_check(rig.camera.global_position.z > 4.0 and Cutout._amount >= 0.9, "play camera keeps its distance and opens the obstacle: %.2f m, opening %.2f" % [rig.camera.global_position.z, Cutout._amount])
	world.free()


func _summit_views() -> void:
	var world := Node3D.new()
	add_child(world)
	var level := Snow.new()
	level.name = "Level"
	world.add_child(level)
	var target := Node3D.new()
	world.add_child(target)
	var rig := Rig.new()
	rig.target = target
	world.add_child(rig)
	await get_tree().physics_frame
	for feet: Vector3 in Snow.SUMMIT_VIEWS:
		target.position = feet + Vector3.UP * 0.1
		target.reset_physics_interpolation()
		rig._on_respawn(target.global_transform)
		rig._update_view(0.0)
		var frame := get_viewport().get_visible_rect().grow(-4.0)
		var light: Vector3 = level.landmark_position
		_check(rig.camera.is_position_in_frustum(light) and frame.has_point(rig.camera.unproject_position(light)),
			"summit light in the play frame from %s" % feet)
	world.free()


func _tenth_hit() -> void:
	var field := Field.new()
	field.setup([[Vector3(-3, 0, 0), Field.AMBER], [Vector3(3, 0, 0), Field.MOON]],
		[[Vector3.ZERO, false], [Vector3(0, 0, 4), false]])
	add_child(field)
	var posts := field.get_node("Looks/Posts") as MultiMeshInstance3D
	var lantern := field.get_node("Lantern0") as LanternSwitch
	for hit_number in range(1, 11):
		field._rest = 0.0
		lantern.hit(null, &"attack")
		_check(posts.multimesh.visible_instance_count == (2 if hit_number < 10 else 1),
			"post count after hit %d" % hit_number)
	await get_tree().process_frame
	_check(lantern.collision_layer == Game.HITTABLE, "released post leaves a hittable light")
	_check(field.get_node("Looks")._post_places[0].origin == Vector3(0, 0, 4), "other post stays in place")
	field._rest = 0.0
	lantern.hit(null, &"attack")
	_check(field.switches == 11 and not field.lit, "the light can still switch the field")
	field.free()


func _check(ok: bool, label: String) -> void:
	print("ok " if ok else "FAIL ", label)
	if not ok:
		_errors += 1
