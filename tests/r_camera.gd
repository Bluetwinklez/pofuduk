extends Node3D
## Camera: quiet after a drag, inverted axes, double tap, pillars and walls without a jump of the
## picture, landing spot in sight, boss view and hints; then many spots and directions in all
## levels and the village: never in a wall, never nearer than the least distance, animal in view.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 60000 res://tests/r_camera.tscn

const PlayerScript := preload("res://scripts/player.gd")
const Rule := preload("res://tests/camera_rule.gd")
const RigScript := preload("res://scripts/camera_rig.gd")
const HubShot := preload("res://tests/h_hub_shot.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Cutout := preload("res://scripts/cutout.gd")
const LEAST := 0.6

var _fails := 0
var _p: CharacterBody3D
var _rig: Node3D
var _cover := ""
var _rule := Rule.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved := Game.save.duplicate(true)
	for key: String in ["cam_assist", "invert_x", "invert_y", "sensitivity", "shake"]:
		Game.save[key] = Game.SETTING_DEFAULTS[key]
	Game.in_hub = false
	Game.reset_run()
	Game.kill_y = -50.0
	var ground := _box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_make_player()
	Game.start_level()
	await _ticks(60)
	await _drag()
	await _recentre()
	await _obstacles()
	await _landing()
	await _hints()
	ground.free()
	_drop_player()
	for entry: Dictionary in Game.LEVELS + [Game.HUB]:
		await _level(entry)
	Game.in_hub = false
	Game.save = saved
	Game._save()
	print("RESULT r_camera: %s" % ("ok" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", text])


func _ticks(count := 1) -> void:
	for i in count:
		await get_tree().physics_frame


func _make_player() -> void:
	_p = PlayerScript.new()
	add_child(_p)
	_rig = RigScript.new()
	_rig.target = _p
	add_child(_rig)


func _drop_player() -> void:
	_rig.free()
	_p.free()


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.collision_layer = Game.WORLD
	body.position = center
	add_child(body)
	return body


func _place(pos := Vector3.ZERO, ticks := 40) -> void:
	for action: String in ["move_left", "move_right", "move_forward", "move_back", "jump"]:
		Input.action_release(action)
	Game.respawn_requested.emit(Transform3D(Basis.IDENTITY, pos))
	await _ticks(ticks)


func _drag() -> void:
	print("[drag]")
	await _place()
	Game.look_input.emit(Vector2(10, 0))
	var yaw: float = _rig.yaw
	Input.action_press("move_right")
	var ticks := 0
	while absf(angle_difference(yaw, _rig.yaw)) < 0.001 and ticks < 300:
		await _ticks()
		ticks += 1
	_check(absf(ticks / 60.0 - 2.0) < 0.15, "after a drag the camera leaves the direction alone for %.2f s" % (ticks / 60.0))
	var fastest := 0.0
	for i in 60:
		var before: float = _rig.yaw
		await _ticks()
		fastest = maxf(fastest, absf(angle_difference(before, _rig.yaw)) * 60.0)
	_check(fastest < deg_to_rad(75.0), "then follows softly, at most %.0f degrees/s" % rad_to_deg(fastest))
	await _place()
	for key: String in ["invert_x", "invert_y"]:
		Game.save[key] = true
	_rig.yaw = 0.0
	_rig.pitch = -0.3
	Game.look_input.emit(Vector2(100, 40))
	_check(is_equal_approx(_rig.yaw, 0.5) and is_equal_approx(_rig.pitch, -0.1), "inverted axes: %.2f, %.2f" % [_rig.yaw, _rig.pitch])
	for key: String in ["invert_x", "invert_y"]:
		Game.save[key] = false


func _recentre() -> void:
	await _place()
	Game.look_input.emit(Vector2(400, 60))
	Game.recentre_requested.emit()
	var ticks := 0
	var fastest := 0.0
	while absf(angle_difference(_rig.yaw, _p.global_rotation.y)) > 0.05 and ticks < 100:
		var before: float = _rig.yaw
		await _ticks()
		fastest = maxf(fastest, absf(angle_difference(before, _rig.yaw)))
		ticks += 1
	_check(ticks < 30 and ticks > 6, "double tap: behind the player in %.2f s, largest step %.0f degrees" % [ticks / 60.0, rad_to_deg(fastest)])


## Largest movement of the camera in one frame while `run` moves things.
func _jumpiest(ticks: int, run: Callable, hole := false) -> Array:
	var largest := 0.0
	var hidden := 0
	var inside := 0
	for i in ticks:
		var before := _rig.global_position
		run.call(i)
		await _ticks()
		largest = maxf(largest, before.distance_to(_rig.global_position))
		hidden += int(_is_hidden(hole))
		inside += int(_is_inside())
	return [largest, hidden, inside]


## World between the camera and the chest, the top of the head and both sides of the body: a thin
## post before the middle still leaves most of the animal to be seen. With `hole` a covered animal
## counts as seen where the cut-out really shows it.
func _is_hidden(hole := false) -> bool:
	var side := _rig.global_basis.x * 0.3
	for part: Vector3 in [Vector3(0, 0.8, 0), Vector3(0, 1.05, 0), Vector3(0, 0.8, 0) + side, Vector3(0, 0.8, 0) - side]:
		var ray := PhysicsRayQueryParameters3D.create(_p.global_position + part, _rig.global_position, Game.WORLD, [_p.get_rid()])
		ray.hit_from_inside = true
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			return false
		_cover = "%s at %s" % [hit.collider.get_path(), hit.position]
	return not (hole and _hole_shows())


## The cut-out is on and fully open, it sits on the animal's place in the picture, and every mesh
## drawn between the camera and the chest uses the material the hole is cut into. Bars, lanterns,
## crystals and whatever else has its own material still hide the animal.
func _hole_shows() -> bool:
	var world := Parts.vertex_material()
	if Cutout._amount < Rule.OPEN or world.shader not in [Cutout.GRASS_CUT, Cutout.PLAIN_CUT]:
		return false
	var camera: Camera3D = _rig.camera
	var chest: Vector3 = _p.global_position + Vector3.UP * (_rig.BODY_HEIGHT * 0.5)
	var eye := camera.global_position
	if camera.is_position_behind(chest):
		return false
	var at := camera.unproject_position(chest) / camera.get_viewport().get_visible_rect().size
	var centre: Vector2 = world.get_shader_parameter("cut_centre")
	if not Rect2(0, 0, 1, 1).has_point(at) or at.distance_to(centre) > 0.02:
		return false
	for node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var drawn := node as GeometryInstance3D
		if not drawn.is_visible_in_tree() or _p.is_ancestor_of(drawn) or _rig.is_ancestor_of(drawn):
			continue
		# Writing in the air and the faint light shafts (alpha 0.06) hide nobody. The boss walks: he may pass
		# before the animal for a moment.
		if drawn is Label3D or drawn.name == &"Sunshafts" or "/Level/Boss/" in str(drawn.get_path()):
			continue
		var to_local := drawn.global_transform.affine_inverse()
		var a: Vector3 = to_local * chest
		var b: Vector3 = to_local * eye
		if not drawn.get_aabb().intersects_segment(a, b):
			continue
		var mesh_node := drawn as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			_cover += ", and %s is no plain mesh" % drawn.get_path()
			return false  # particles, multimeshes: not known to be cut
		for surface in mesh_node.mesh.get_surface_count():
			var material := mesh_node.material_override if mesh_node.material_override != null else mesh_node.get_active_material(surface)
			# Every material that includes the cut is cut: the world, the gates' lights and curtains.
			if material == world or (material is ShaderMaterial and (material as ShaderMaterial).shader.code.contains("world_cut.gdshaderinc")):
				continue
			var arrays := mesh_node.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
			for i in range(0, order.size() - 2, 3):
				if Geometry3D.segment_intersects_triangle(a, b, points[order[i]], points[order[i + 1]], points[order[i + 2]]) != null:
					_cover += ", and %s is not cut" % drawn.get_path()
					return false
	return true


## In something solid against the rule of camera_rule.gd.
func _is_inside() -> bool:
	return not _rule.allows(_rig, _p, _touches_solid())


func _touches_solid() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = SphereShape3D.new()
	query.shape.radius = 0.12
	query.transform.origin = _rig.global_position
	query.collision_mask = Game.WORLD
	query.exclude = [_p.get_rid()]
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _obstacles() -> void:
	print("[obstacles]")
	await _place()
	# A pillar between camera and player while the view turns past it.
	var pillar := _box(Vector3(0, 5, 3.5), Vector3(0.8, 10, 0.8))
	_rig.yaw = -0.8
	await _ticks(60)
	var got := await _jumpiest(90, func(_i: int) -> void: Game.look_input.emit(Vector2(-3.6, 0)))
	_check(got[2] == 0 and got[0] < 1.4 and got[1] <= 12, "turning past a pillar: largest step %.2f m, hidden %d of 90 frames, in it %d" % got)
	pillar.free()
	# Backwards toward a wall.
	await _place()
	var wall := _box(Vector3(0, 5, 12), Vector3(30, 10, 1))
	Input.action_press("move_back")
	# The wall is opened, not dodged: hidden means hidden through the opening.
	got = await _jumpiest(110, func(_i: int) -> void: Game.look_input.emit(Vector2(0.001, 0)), true)
	Input.action_release("move_back")
	_check(got[2] == 0 and got[1] <= Rule.EASING and got[0] < 0.35, "running back to a wall: largest step %.2f m, hidden %d, in it %d" % got)
	wall.free()
	# A low wall behind: the view goes over it.
	await _place(Vector3.ZERO, 60)
	wall = _box(Vector3(0, 0.75, 1.9), Vector3(30, 2.6, 0.6))
	await _ticks(90)
	_check(_rig._steep > deg_to_rad(10) and _rig.global_rotation.x >= deg_to_rad(-50) and _rig._arm > 4.0 and not _is_hidden(), "low wall: looks over it from %.1f m, arm %.1f m" % [_rig.global_position.y, _rig._arm])
	wall.free()
	await _ticks(120)
	_check(_rig._steep < 0.02 and _rig._arm > 6.3, "and comes back down")
	# A trunk right behind the animal: seen through the hole, and only through the hole.
	await _place()
	var trunk := _box(Vector3(0, 1.2, 0.9), Vector3(0.6, 2.4, 0.6))
	var bark := MeshInstance3D.new()
	bark.mesh = BoxMesh.new()
	bark.mesh.size = Vector3(0.6, 2.4, 0.6)
	bark.material_override = Parts.vertex_material()
	trunk.add_child(bark)
	for i in 40:
		_rig._since_look = 0.0
		await get_tree().process_frame
	var behind: bool = _rig._arm > 3.0 and _is_hidden()
	var shown := not _is_hidden(true)
	bark.material_override = StandardMaterial3D.new()
	var other := _is_hidden(true)
	bark.material_override = Parts.vertex_material()
	var open := Cutout._amount
	Cutout._amount = 0.0
	Cutout.set_quality(false)
	var closed := _is_hidden(true)
	Cutout._amount = open
	_check(behind and shown and other and closed, "trunk behind: camera behind it %s, seen through the hole %s, hidden with another material %s, hidden with the hole off %s" % [behind, shown, other, closed])
	trunk.free()


## Where on the screen (0 top, 1 bottom) the ground under the player is.
func _spot() -> float:
	var ground: Dictionary = _p.ground_below()
	return _rig.camera.unproject_position(ground.position).y / get_viewport().get_visible_rect().size.y if ground else -1.0


func _landing() -> void:
	print("[landing spot]")
	await _place()
	var lowest := 0.0
	var pitch := 0.0
	Input.action_press("jump")
	for i in 45:
		await _ticks()
		lowest = maxf(lowest, _spot())
		pitch = minf(pitch, _rig.global_rotation.x)
	_check(lowest > 0.0 and lowest < 0.92, "ordinary jump: ground under the player at most %.0f %% down the screen, view tips to %.0f degrees" % [lowest * 100.0, rad_to_deg(pitch)])
	await _place(Vector3(0, 7, 0), 1)
	lowest = 0.0
	for i in 40:
		await _ticks()
		if i >= 20:
			lowest = maxf(lowest, _spot())
	_check(lowest < 1.0, "from 7 m up, last third of a second: at most %.0f %%" % (lowest * 100.0))


class FakeBoss extends Node3D:
	var fighting := true
	func is_fighting() -> bool:
		return fighting


func _hints() -> void:
	print("[places]")
	await _place()
	var level := Node3D.new()
	level.name = "Level"
	add_child(level)
	var boss := FakeBoss.new()
	boss.name = "Boss"
	boss.position = Vector3(8, 0, 0)
	level.add_child(boss)
	_rig._since_look = 100.0
	await _ticks(240)
	var to := boss.global_position - _p.global_position
	var off := absf(angle_difference(_rig.yaw, atan2(-to.x, -to.z)))
	_check(off < 0.1 and _rig._arm > 8.0 and _rig.pitch < deg_to_rad(-27.0), "boss fight: faces the boss (%.0f degrees off), %.1f m back, %.0f degrees down" % [rad_to_deg(off), _rig._arm, rad_to_deg(_rig.pitch)])
	boss.fighting = false
	await _ticks(240)
	_check(_rig._arm < 6.8, "normal again after it")
	level.free()
	var place := Node3D.new()
	place.set_meta("camera", {"radius": 5.0, "distance": -2.0})
	place.add_to_group(&"camera_hint")
	add_child(place)
	await _ticks(240)
	_check(_rig._arm < 4.8, "hint: %.1f m" % _rig._arm)
	place.free()


## The spots of the path (and halfway), eight directions each, then a full turn on the spot.
func _level(entry: Dictionary) -> void:
	var id: String = entry.id
	Game.in_hub = id == Game.HUB.id
	if not Game.in_hub:
		Game.save.level = id
	Game.reset_run()
	var script: Script = load(entry.script)
	var level: Node3D = script.new()
	add_child(level)
	level.name = "Level"
	_make_player()
	Game.start_level()
	await _ticks(10)
	_p.set_physics_process(false)
	# Nothing notices the player: a village gate would start its level.
	_p.collision_layer = 0
	var spots: Array[Vector3] = []
	if Game.in_hub:
		for view: Array in HubShot.views():
			spots.append(view[0])
	else:
		var path: Array = script.main_path()
		for i in path.size():
			spots.append(path[i][0])
			if i > 0 and path[i][0].distance_to(path[i - 1][0]) < 12.0:
				spots.append((path[i][0] + path[i - 1][0]) * 0.5)
	# At most 25 of them, evenly.
	var all := spots
	spots = []
	for i in mini(all.size(), 25):
		@warning_ignore("integer_division")
		spots.append(all[i * all.size() / mini(all.size(), 25)])
	var bad: Array[String] = []
	var nearest := 100.0
	var hidden := 0
	var short := 0
	var frames := 0
	var tries := 0
	var skipped := 0
	for spot in spots:
		var ground := _p._ray(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 3.0) as Dictionary
		if ground.is_empty():
			continue
		var feet: Vector3 = ground.position + Vector3.UP * 0.02
		# Spots between two path points can be inside a step or a house, where nobody stands.
		var body := PhysicsShapeQueryParameters3D.new()
		body.shape = CapsuleShape3D.new()
		body.shape.radius = 0.38
		body.shape.height = 1.06
		body.transform.origin = feet + Vector3.UP * 0.6
		body.collision_mask = Game.WORLD
		body.exclude = [_p.get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty():
			skipped += 1
			continue
		_p.global_position = feet
		_p.velocity = Vector3.ZERO
		_p.reset_physics_interpolation()
		for k in 8:
			_rig._on_respawn(Transform3D(Basis(Vector3.UP, TAU * k / 8.0), feet))
			for i in 12:
				_rig._since_look = 0.0
				await get_tree().process_frame
			# The boss pushes; the frozen player then goes through a closed gate.
			if _p.global_position.distance_to(feet) > 0.3:
				_p.global_position = feet
				_p.reset_physics_interpolation()
				continue
			tries += 1
			var gap := _rig.global_position.distance_to(feet + Vector3.UP * 0.6)
			nearest = minf(nearest, gap)
			short += int(_rig._arm < 2.0)
			var walled := _is_inside()
			if walled or _is_hidden(true):
				bad.append("%s dir %d: %.2f m%s%s" % [feet.snapped(Vector3.ONE * 0.1), k, gap, " " + _rule.why if walled else "", " hidden by " + _cover if _is_hidden(true) else ""])
		var streak := 0
		for i in 60:
			Game.look_input.emit(Vector2(TAU / 60.0 / _rig.LOOK_SENSITIVITY, 0))
			await get_tree().process_frame
			frames += 1
			streak = streak + 1 if _is_hidden(true) else 0
			hidden += int(streak > 0)
			var walled := _is_inside()
			if walled or streak > 12:
				bad.append("%s turning: %s" % [feet.snapped(Vector3.ONE * 0.1), _rule.why if walled else "hidden %d frames%s" % [streak, _cover]])
				break
	_check(tries > 40 and bad.is_empty(), "%s: %d views (%d spots skipped), nearest %.2f m, arm under 2 m in %d; turning: hidden %.1f %% of the frames %s" % [id, tries, skipped, nearest, short, hidden * 100.0 / maxi(frames, 1), bad.slice(0, 8)])
	_drop_player()
	level.free()
	await get_tree().process_frame
