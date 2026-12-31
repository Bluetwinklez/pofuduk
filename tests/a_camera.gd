extends Node3D

const Cutout := preload("res://scripts/cutout.gd")
## Camera rig test: godot --headless --path . res://tests/a_camera.tscn

const PlayerScript := preload("res://scripts/player.gd")
const RigScript := preload("res://scripts/camera_rig.gd")

var failed := 0
var p: CharacterBody3D
var rig: Node3D


func _ready() -> void:
	Game.reset_run()
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	p = PlayerScript.new()
	add_child(p)
	rig = RigScript.new()
	rig.target = p
	add_child(rig)
	await _seconds(1.0)
	var cam := get_viewport().get_camera_3d()
	var to_cam := (cam.global_position - p.global_position).normalized()
	_check("title: camera in front of the face", to_cam.dot(-p.global_basis.z) > 0.7, to_cam)
	var on_screen := cam.unproject_position(p.global_position + Vector3.UP * 0.55) / get_viewport().get_visible_rect().size
	_check("title: animal in the middle", on_screen.distance_to(Vector2(0.5, 0.5)) < 0.08, on_screen)
	Game.start_level()
	await _seconds(1.5)
	to_cam = cam.global_position - p.global_position
	_check("play: camera behind", to_cam.normalized().dot(p.global_basis.z) > 0.8 and absf(to_cam.length() - 6.9) < 0.8, to_cam)

	Game.look_input.emit(Vector2(100, 0))
	_check("drag right turns right", is_equal_approx(rig.yaw, -0.5), rig.yaw)
	Game.look_input.emit(Vector2(0, 5000))
	_check("pitch clamped down", is_equal_approx(rig.pitch, rig.PITCH_MIN), rig.pitch)
	Game.look_input.emit(Vector2(0, -5000))
	await _seconds(0.5)
	_check("pitch clamped up, camera above the floor", is_equal_approx(rig.pitch, rig.PITCH_MAX) and cam.global_position.y > 0.2, [rig.pitch, cam.global_position.y])

	# Movement follows the camera: forward goes where the camera looks.
	Game.look_input.emit(Vector2(-PI / 2.0 / rig.LOOK_SENSITIVITY + 100, 0))
	Input.action_press("move_forward")
	await _seconds(0.5)
	var ahead := -cam.global_basis.z
	ahead.y = 0.0
	_check("forward is camera-relative", p.velocity.normalized().dot(ahead.normalized()) > 0.99, p.velocity)
	Input.action_release("move_forward")

	# Auto-turn: move right for a while; quiet at first, then the camera swings behind.
	Game.look_input.emit(Vector2(1, 0))
	var before: float = rig.yaw
	Input.action_press("move_right")
	await _seconds(1.5)
	_check("no auto turn within 2 s", absf(angle_difference(before, rig.yaw)) < 0.01, rig.yaw - before)
	await _seconds(1.5)
	_check("auto turn after 2 s", angle_difference(before, rig.yaw) < -0.3, angle_difference(before, rig.yaw))
	Input.action_release("move_right")

	# A wall behind the player pulls the camera in.
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, Vector3.ZERO))
	await _seconds(0.3)
	_check("respawn cuts behind the player", cam.global_position.distance_to(p.global_position) < 8.0 and absf(rig.yaw) < 0.01, cam.global_position)
	var wall := _box(Vector3(0, 5, 3.0), Vector3(20, 10, 1))
	await _seconds(0.3)
	_check("wall does not pull the camera in, it is opened instead", cam.global_position.z > 5.5 and Cutout._amount >= 0.9, [cam.global_position, Cutout._amount])
	wall.queue_free()
	await _seconds(2.0)
	_check("camera eases back out", cam.global_position.z > 5.5, cam.global_position)

	# Jump: the view moves much less than the player.
	Input.action_press("jump")
	var player_top := 0.0
	var focus_top := 0.0
	for i in 50:
		await get_tree().physics_frame
		player_top = maxf(player_top, p.global_position.y)
		focus_top = maxf(focus_top, rig._focus.y)
	Input.action_release("jump")
	_check("vertical lag on jumps", focus_top < player_top * 0.65, [player_top, focus_top])

	Game.shake.emit(1.0)
	await _seconds(0.2)
	_check("shake moves the camera", cam.position.length() > 0.0, cam.position)
	await _seconds(1.0)
	_check("shake ends at rest", cam.position == Vector3.ZERO and cam.rotation == Vector3.ZERO, cam.position)

	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(720, 1280)]:
		get_window().content_scale_size = size
		get_window().size = size
		await _seconds(0.1)
		var view := get_viewport().get_visible_rect().size
		var across := rad_to_deg(2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * view.x / view.y))
		_check("fov at %s" % size, across > 50.0 and cam.fov < 90.0, [view, cam.fov, across])

	Game.set_paused(true)
	for i in 5:
		await get_tree().process_frame
	Game.set_paused(false)
	await _seconds(0.1)
	rig.target = null
	await _seconds(0.1)
	print("a_camera: ", "ALL OK" if failed == 0 else "%d FAILED" % failed)
	get_tree().quit(mini(failed, 1))


func _check(label: String, ok: bool, got: Variant) -> void:
	if not ok:
		failed += 1
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", label, got])


func _seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = center
	add_child(body)
	return body
