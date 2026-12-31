extends "res://tests/r_camera_wall.gd"

const Coins := preload("res://scripts/things/coin_field.gd")
const Cutout := preload("res://scripts/cutout.gd")
const PLACES := {
	"meadow": {"roof": Vector3(-10.5, 0, 2.5), "mill": Vector3(-11, 2.4, -43.2)},
	"hub": {"house": Vector3(-2.7, 0, 13.8), "houses": Vector3(8.9, 0, 10.6), "trunk": Vector3(5, 0, -14.9)},
	"snow": {"cabin": Vector3(-18.2, 1.8, -53.4), "igloo": Vector3(-21, 1.8, -47.9)},
	"desert": {"tent": Vector3(-7.3, 0, 7.6)},
	"forest": {"log": Vector3(-6.3, 0, -8)}
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam21_lens.radius = 0.13
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("only="):
			_only = arg.trim_prefix("only=")
		if arg.begins_with("shots="):
			_folder = arg.trim_prefix("shots=")
	RenderingServer.render_loop_enabled = not _folder.is_empty()
	if _folder.is_empty():
		get_window().size = Vector2i(1688, 780)
	else:
		DirAccess.make_dir_recursive_absolute(_folder)
	var saved := Game.save.duplicate(true)
	var path: String = Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_save_fade.json"
	Game.save.merge(Game.SETTING_DEFAULTS, true)
	Game.save.merge({"quality": 1, "character": "chick", "hat": "", "muted": true}, true)
	Game.apply_settings()
	_check(Coins.cam21_fade(0.8) == 0.0 and Coins.cam21_fade(1.8) == 1.0, "coin distance")
	var mesh := Coins.coin_mesh()
	_check(mesh.get_surface_count() == 1 and mesh.surface_get_material(0) is ShaderMaterial, "coin surface and material")
	for id: String in PLACES:
		if _only != "" and _only != id:
			continue
		await _open(id)
		for tag: String in PLACES[id]:
			await cam21_pose(tag, PLACES[id][tag])
		await _close()
	Game.skip_title = false
	Game.in_hub = false
	Game.reset_run()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	Game.save = saved
	Game.apply_settings()
	print("RESULT r_camera_fade: ", "ok" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(mini(_fails, 1))


var cam21_lens := SphereShape3D.new()


func cam21_visible(point: Vector3) -> bool:
	var camera: Camera3D = _rig.camera
	if camera.is_position_behind(point) or not get_viewport().get_visible_rect().has_point(camera.unproject_position(point)):
		return false
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point, Game.WORLD, [_p.get_rid()])
	for i in 4:
		var hit := _p.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or (hit.position as Vector3).distance_to(point) < 0.05:
			return true
		var floor_kept: bool = (hit.normal as Vector3).y > 0.7 and (hit.position as Vector3).y <= _p.global_position.y + 0.01
		if i == 3 or floor_kept or not Cutout.opens(camera, hit.position):
			return false
		ray.exclude += [hit.rid]
	return false


func cam21_check(label: String) -> void:
	var frame := _frame()
	var eye: Vector3 = _rig.camera.global_position
	var arm := eye.distance_to(_p.global_position + Vector3.UP * RigScript.FOCUS_HEIGHT)
	var pitch := -rad_to_deg(_rig.global_rotation.x)
	var feet := cam21_visible(_p.global_position + Vector3.UP * 0.02)
	var ahead := cam21_visible(_rig.cam21_ahead)
	var solid: bool = not _rule.allows(_rig, _p, _rig._touches(eye, cam21_lens) != 0)
	# Left out: a landing point under the solid the animal was lifted into; nothing can land there.
	var under := _hit(_p.global_position + Vector3.UP * 0.02, _rig.cam21_ahead + Vector3.UP * 0.05)
	ahead = ahead or (label.ends_with("jump") and not under.is_empty())
	if arm < 2.2 or frame.size.y < 0.10 or frame.size.y > 0.45 or pitch > 50.0 or not feet or not ahead or solid:
		_check(false, "%s arm %.2f height %.1f pitch %.1f feet %s ahead %s solid %s" % [label, arm, frame.size.y * 100, pitch, feet, ahead, solid])


func cam21_place(spot: Vector3, face: Vector3) -> Vector3:
	for i in 25:
		var at := spot + face * (i * 0.2)
		var hit := _hit(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.6)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
			continue
		var feet: Vector3 = hit.position + Vector3.UP * 0.02
		if _is_free(feet):
			return feet
	return Vector3.INF


func cam21_pose(tag: String, spot: Vector3) -> void:
	var ring := _p.get_node("LandingRing") as Node3D
	ring.set_physics_process(false)
	var before := _fails
	for side in 8:
		var face := Vector3.FORWARD.rotated(Vector3.UP, side * TAU / 8.0)
		var label := "%s side %d" % [tag, side]
		var start := cam21_place(spot, face)
		if start == Vector3.INF:
			# Left out: there is no ground to stand on this way.
			print("   left out, no ground: " + label)
			continue
		ring.visible = false
		_put(start, face)
		_rig._since_look = 100.0
		await _frames(45)
		cam21_check(label + " standing")
		if _folder != "" and side == 0 and tag in ["roof", "house", "trunk", "cabin"]:
			await cam21_shot(tag)
		_p.global_position = start + Vector3.UP * 1.7
		_p.reset_physics_interpolation()
		_p.velocity = Vector3.UP * 3.0
		ring.global_position = start + Vector3.UP * 0.05
		ring.visible = true
		await _frames(20)
		cam21_check(label + " jump")
		if _folder != "" and side == 0 and tag == "roof":
			await cam21_shot("jump")
		ring.visible = false
		_put(start, face)
		_p.velocity = face * 4.0
		_rig._since_look = 100.0
		await _frames(30)
		var step := 0.0
		for i in 45:
			var eye: Vector3 = _rig.camera.global_position
			_p.global_position = start + face * (i + 1) / 15.0
			_p.reset_physics_interpolation()
			await get_tree().process_frame
			step = maxf(step, eye.distance_to(_rig.camera.global_position))
		if step > 0.35:
			_check(false, "%s walk %.3f m" % [label, step])
	print("== %s 8 sides, %d failures" % [tag, _fails - before])


func cam21_shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_folder + "/" + tag + ".png")
	if tag == "house":
		var near_coin := MeshInstance3D.new()
		near_coin.mesh = Coins.coin_mesh()
		_rig.camera.add_child(near_coin)
		near_coin.position = Vector3(0.45, 0.05, -1.2)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_folder + "/coin.png")
		near_coin.free()
