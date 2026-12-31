extends Node
## The camera right next to things: the animal with its back to walls, crates, trunks, corners, under
## low roofs and in narrow passages, on a plain course and in all levels and the village, with the
## view turned all round. Measured every frame: metres to the middle of the body, camera inside
## something, share of the screen's height the animal takes, how much of it scenery covers and how
## far the camera moves in one frame.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/r_camera_wall.tscn
## "-- only=meadow" one place (also "course"), "-- list" prints every pose, "-- report" no checks,
## "-- shots=folder" with a window saves a picture of every pose instead of measuring.

const RigScript := preload("res://scripts/camera_rig.gd")
const PlayerScript := preload("res://scripts/player.gd")
const CrateScript := preload("res://scripts/things/crate.gd")
const HubShot := preload("res://tests/h_hub_shot.gd")
const Rule := preload("res://tests/camera_rule.gd")

const WIDTH := 0.38
const HEIGHT := 1.1
const NEAREST := 1.0  ## metres from the middle of the body the camera has to keep
const LARGE := 0.55  ## share of the screen's height that is too much
const LARGE_FRAMES := 0.01  ## share of all pictures that may be larger all the same
const STEP := 1.8  ## metres in one picture while the view turns 4 degrees
const ANGLE := 25.0  ## degrees in one picture
const PER_KIND := 2  ## poses of one kind in one level
const TURN := 4.0  ## degrees of drag in one picture

var _fails := 0
var _only := ""
var _list := false
var _report := false
var _folder := ""
var _main: Node
var _rig: Node3D
var _p: CharacterBody3D
var _meshes: Array = []  ## [world box, inverse transform, TriangleMesh]
var _total := {}
var _seen := ""  ## the drawn thing last crossed
var _seen_at := Vector3.ZERO
var _cut_by := {}
var _rule := Rule.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument in OS.get_cmdline_user_args():
		_list = _list or argument == "list"
		_report = _report or argument == "report"
		if argument.begins_with("only="):
			_only = argument.trim_prefix("only=")
		if argument.begins_with("shots="):
			_folder = argument.trim_prefix("shots=")
	var path: String = Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_save_wall.json"
	var saved := Game.save.duplicate(true)
	Game.save.merge(Game.SETTING_DEFAULTS, true)
	Game.save.merge({"quality": 1, "character": "chick", "hat": "", "muted": true}, true)
	Game.apply_settings()
	if _folder.is_empty():
		RenderingServer.render_loop_enabled = false
		get_window().size = Vector2i(1688, 780)
	else:
		DirAccess.make_dir_recursive_absolute(_folder)
	_total = _blank()
	if _only in ["", "course"]:
		await _course()
	for entry: Dictionary in Game.LEVELS + [Game.HUB]:
		if _only in ["", entry.id]:
			await _level(entry.id)
	if _folder.is_empty():
		_print("all", _total)
	RigScript.intro_mode = RigScript.Intro.AUTO
	Game.skip_title = false
	Game.in_hub = false
	Game.reset_run()
	Game.save = saved
	Game.apply_settings()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	print("RESULT r_camera_wall: %s" % ("ok" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, text: String) -> void:
	if not ok and not _report:
		_fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", text])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _open(id: String) -> void:
	RigScript.intro_mode = RigScript.Intro.OFF
	Game.in_hub = id == Game.HUB.id
	if not Game.in_hub:
		Game.save.level = Game.LEVELS[0].id if id == "course" else id
	Game.reset_run()
	Game.skip_title = true
	if id == "course":
		_main = Node3D.new()
		_main.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(_main)
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-55, 40, 0)
		_main.add_child(light)
		Game.kill_y = -50.0
		_box(Vector3(0, -0.5, 0), Vector3(400, 1, 60), Color(0.45, 0.6, 0.4))
		_p = PlayerScript.new()
		_main.add_child(_p)
		_rig = RigScript.new()
		_rig.target = _p
		_main.add_child(_rig)
		Game.start_level()
	else:
		_main = load("res://main.tscn").instantiate()
		_main.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(_main)
		_rig = _main.get_node("CameraRig")
		_p = _main.get_node("Player")
		# Nothing starts a level or a menu here.
		if Game.in_hub:
			for spot: Area3D in _main.get_node("Level").find_children("*", "Area3D", true, false):
				spot.monitoring = false
	await _frames(20)
	# The pictures keep their quality: a slow run would lower it and switch the silhouette off.
	for node: Node in _main.get_children():
		if node.get_script() == preload("res://scripts/perf.gd"):
			node.free()
	_p.set_physics_process(false)
	_p.collision_layer = 0


func _close() -> void:
	_meshes.clear()
	_main.free()
	await get_tree().process_frame


func _box(center: Vector3, size: Vector3, color := Color(0.6, 0.45, 0.35)) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.collision_layer = Game.WORLD
	body.position = center
	var look := MeshInstance3D.new()
	look.mesh = BoxMesh.new()
	look.mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	look.material_override = material
	body.add_child(look)
	_main.add_child(body)
	return body


## Everything the player could be shown behind or inside of; the player and the sky are not.
func _collect() -> void:
	var made := {}
	_meshes.clear()
	for node: MeshInstance3D in _main.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null or _p.is_ancestor_of(node) or not node.is_visible_in_tree() or node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var box := node.global_transform * node.mesh.get_aabb()
		if box.size.x > 250.0 or node.name == &"LandingRing":
			continue
		if not made.has(node.mesh):
			made[node.mesh] = node.mesh.generate_triangle_mesh()
		if made[node.mesh]:
			_meshes.append([box, node.global_transform.affine_inverse(), made[node.mesh], str(_main.get_path_to(node))])


## A drawn thing crosses the line from `from` to `to`.
func _drawn(from: Vector3, to: Vector3) -> bool:
	for entry: Array in _meshes:
		if (entry[0] as AABB).grow(0.01).intersects_segment(from, to) == null:
			continue
		var back: Transform3D = entry[1]
		var crossed := (entry[2] as TriangleMesh).intersect_segment(back * from, back * to)
		if not crossed.is_empty():
			_seen = entry[3]
			_seen_at = back.affine_inverse() * (crossed.position as Vector3)
			return true
	return false


## The picture is cut open: something within the near plane. 1 = a solid thing (a collision shape),
## which may not happen; 2 = only a drawn thing without collision, which the camera cannot feel
## (ledges and crowns of scenery): counted and printed with its name, no check.
func _inside() -> int:
	var camera: Camera3D = _rig.camera
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = SphereShape3D.new()
	query.shape.radius = 0.12
	query.transform.origin = camera.global_position
	query.collision_mask = Game.WORLD
	query.exclude = [_p.get_rid()]
	if not _p.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		_cut_by["a shape"] = _cut_by.get("a shape", 0) + 1
		return 1
	var size := get_viewport().get_visible_rect().size
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE, Vector2(0.5, 0.5)]:
		if _drawn(camera.global_position, camera.project_position(corner * size, camera.near * 1.05)):
			_cut_by[_seen] = _cut_by.get(_seen, 0) + 1
			return 2
	return 0


## Share of five points of the animal with scenery before them.
func _covered() -> float:
	var feet := _p.global_position
	var side := _rig.global_basis.x * 0.25
	var hidden := 0
	for part: Vector3 in [Vector3(0, 0.3, 0), Vector3(0, 0.65, 0), Vector3(0, 1.0, 0), Vector3(0, 0.65, 0) + side, Vector3(0, 0.65, 0) - side]:
		hidden += int(_drawn(feet + part, _rig.camera.global_position))
	return hidden / 5.0


## Box of the whole animal on the screen in shares of it; empty size when behind the camera.
func _frame() -> Rect2:
	var camera: Camera3D = _rig.camera
	var feet := _p.global_position
	var size := get_viewport().get_visible_rect().size
	var out := Rect2()
	for i in 10:
		var corner := feet
		if i == 8:
			corner += Vector3.UP * HEIGHT
		elif i < 8:
			corner += Vector3(cos(TAU * i / 8.0) * WIDTH, 0.55, sin(TAU * i / 8.0) * WIDTH)
		if camera.is_position_behind(corner):
			return Rect2(-9, -9, 0, 0)
		var spot := camera.unproject_position(corner) / size
		out = Rect2(spot, Vector2.ZERO) if i == 0 else out.expand(spot)
	return out


func _blank() -> Dictionary:
	return {"frames": 0, "poses": 0, "near": 100.0, "close": 0, "inside": 0, "decor": 0, "large": 0, "height": 0.0, "sum": 0.0, "area": 0.0, "off": 0, "hidden": 0, "step": 0.0, "angle": 0.0}


func _measure(into: Dictionary, before: Transform3D, jumps: bool) -> void:
	var eye: Vector3 = _rig.camera.global_position
	var gap := eye.distance_to(_p.global_position + Vector3.UP * 0.55)
	var frame := _frame()
	into.frames += 1
	into.near = minf(into.near, gap)
	into.close += int(gap < NEAREST)
	var cut := _inside()
	# A lens inside a solid counts only where the rule of camera_rule.gd is broken.
	var broken := not _rule.allows(_rig, _p, cut == 1)
	into.inside += int(broken)
	if broken and _list:
		print("      %s" % _rule.why)
	into.decor += int(cut == 2)
	var height := frame.size.y
	into.height = maxf(into.height, height)
	into.sum += height
	into.area = maxf(into.area, frame.intersection(Rect2(0, 0, 1, 1)).get_area())
	into.large += int(height > LARGE or frame.size == Vector2.ZERO)
	into.off += int(frame.size == Vector2.ZERO or not Rect2(0, 0, 1, 1).has_point(frame.get_center()))
	into.hidden += int(_covered() >= 0.8)
	if jumps:
		var now: Transform3D = _rig.camera.global_transform
		into.step = maxf(into.step, before.origin.distance_to(now.origin))
		if _list and before.origin.distance_to(now.origin) > STEP:
			print("      jump %.2f m: yaw %.0f arm %.1f length %.1f steep %.0f swing %.0f" % [before.origin.distance_to(now.origin), rad_to_deg(_rig.yaw), _rig._arm, _rig.get(&"_length") if _rig.get(&"_length") != null else 0.0, rad_to_deg(_rig.get(&"_steep") if _rig.get(&"_steep") != null else 0.0), rad_to_deg(_rig._swing)])
		into.angle = maxf(into.angle, rad_to_deg(before.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion())))


func _add(into: Dictionary, more: Dictionary) -> void:
	for key: String in more:
		if key == "near":
			into[key] = minf(into[key], more[key])
		elif key in ["height", "area", "step", "angle"]:
			into[key] = maxf(into[key], more[key])
		else:
			into[key] += more[key]


func _text(m: Dictionary) -> String:
	var all := maxi(m.frames, 1)
	return "nearest %.2f m, under %.1f m %.1f %%, inside solid %.1f %%, inside scenery %.1f %%, height mean %.0f %% most %.0f %%, over %.0f %% in %.1f %%, area most %.0f %%, off screen %.1f %%, covered %.1f %%, step %.2f m, turn %.1f deg" % [m.near, NEAREST, m.close * 100.0 / all, m.inside * 100.0 / all, m.decor * 100.0 / all, m.sum * 100.0 / all, m.height * 100.0, LARGE * 100.0, m.large * 100.0 / all, m.area * 100.0, m.off * 100.0 / all, m.hidden * 100.0 / all, m.step, m.angle]


func _print(where: String, m: Dictionary) -> void:
	print("== %s: %d poses, %d pictures: %s" % [where, m.poses, m.frames, _text(m)])
	_check(m.inside == 0, "%s: lens in a solid against the rule in %d pictures" % [where, m.inside])
	_check(m.large <= m.frames * LARGE_FRAMES, "%s: animal too large in %d pictures, most %.0f %%" % [where, m.large, m.height * 100.0])
	_check(m.off == 0, "%s: off the screen in %d pictures" % [where, m.off])
	_check(m.step <= STEP and m.angle <= ANGLE, "%s: most in one picture %.2f m and %.1f degrees" % [where, m.step, m.angle])


func _put(feet: Vector3, face: Vector3) -> void:
	var xform := Transform3D(Basis(Vector3.UP, atan2(-face.x, -face.z)), feet)
	_p.global_transform = xform
	_p.velocity = Vector3.ZERO
	_p.reset_physics_interpolation()
	Game.respawn_requested.emit(xform)
	_p.velocity = Vector3.ZERO


## One pose: the view behind the animal, then all round, then left alone with the help on.
func _pose(pose: Dictionary) -> Dictionary:
	var got := _blank()
	got.poses = 1
	_put(pose.feet, pose.face)
	for i in 90:
		_rig._since_look = 0.0
		await get_tree().process_frame
		if i >= 20:
			_measure(got, _rig.camera.global_transform, false)
	for i in int(360.0 / TURN):
		var before: Transform3D = _rig.camera.global_transform
		Game.look_input.emit(Vector2(deg_to_rad(TURN) / _rig.LOOK_SENSITIVITY, 0))
		await get_tree().process_frame
		_measure(got, before, true)
	_rig._since_look = 100.0
	var steepest := 0.0
	for i in 150:
		var before: Transform3D = _rig.camera.global_transform
		await get_tree().process_frame
		_measure(got, before, true)
		steepest = maxf(steepest, -rad_to_deg(_rig.global_rotation.x))
	# Beside a single thing the helping camera never looks down steeply.
	if pose.kind in ["crate", "trunk", "low_wall"]:
		_check(steepest <= 50.0, "%s at %s: at most %.0f degrees down with the help on" % [pose.kind, (pose.feet as Vector3).snapped(Vector3.ONE * 0.1), steepest])
	if _list:
		print("   %s %s: %s %s" % [pose.kind, (pose.feet as Vector3).snapped(Vector3.ONE * 0.1), _text(got), _cut_by])
	_cut_by.clear()
	return got


func _run(where: String, poses: Array[Dictionary]) -> void:
	_collect()
	var sum := _blank()
	var count := {}
	for pose in poses:
		# With "shots" only the pictures: the view behind the animal in every pose.
		if not _folder.is_empty():
			count[pose.kind] = count.get(pose.kind, 0) + 1
			await _picture("%s_%s_%d" % [where, pose.kind, count[pose.kind]], pose)
			continue
		var got := await _pose(pose)
		_add(sum, got)
		count[pose.kind] = count.get(pose.kind, 0) + 1
	print("   %s" % [count])
	if not _folder.is_empty():
		return
	_print(where, sum)
	_add(_total, sum)


## The view behind the animal as the player first gets it: the help has had no time to turn it.
func _picture(shot: String, pose: Dictionary) -> void:
	_put(pose.feet, pose.face)
	for i in 90:
		_rig._since_look = 0.0
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_folder + "/%s.png" % shot)
	var by := {}
	var body: Vector3 = pose.feet + Vector3.UP * 0.55
	if _drawn(body, _rig.camera.global_position):
		by["drawn %s at %s" % [_seen, _seen_at.snapped(Vector3.ONE * 0.01)]] = true
	var hit := _hit(body, _rig.camera.global_position)
	if not hit.is_empty():
		by["shape %s at %s" % [(hit.collider as Node).get_path(), (hit.position as Vector3).snapped(Vector3.ONE * 0.01)]] = true
	print("      cover %s: %s camera %s" % [by.keys(), shot, _rig.camera.global_position.snapped(Vector3.ONE * 0.01)])
	print("      picture %s feet %s arm %.2f: %.2f m, height %.0f %%" % [shot, (pose.feet as Vector3).snapped(Vector3.ONE * 0.1), _rig._arm, _rig.camera.global_position.distance_to(pose.feet + Vector3.UP * 0.55), _frame().size.y * 100.0])


## A plain floor with one of everything, far apart.
func _course() -> void:
	await _open("course")
	var poses: Array[Dictionary] = []
	var back := Vector3.BACK
	var face := Vector3.FORWARD
	# The animal stands at (x, 0, 0) and looks to -z; what is behind it is at +z.
	_box(Vector3(-150, 2.5, 0.92), Vector3(8, 5, 1))
	poses.append({"kind": "wall", "feet": Vector3(-150, 0, 0), "face": face})
	_box(Vector3(-120, 2.5, 0.92), Vector3(8, 5, 1))
	_box(Vector3(-120.95, 2.5, -3), Vector3(1, 5, 7))
	poses.append({"kind": "corner", "feet": Vector3(-120, 0, 0), "face": face})
	_box(Vector3(-90, 2.5, 0.92), Vector3(4, 5, 1))
	for side: float in [-1.3, 1.3]:
		_box(Vector3(-90 + side, 2.5, -3), Vector3(1, 5, 7))
	poses.append({"kind": "passage", "feet": Vector3(-90, 0, 0), "face": face})
	_box(Vector3(-60, 1.5, 0.92), Vector3(6, 3, 1))
	_box(Vector3(-60, 2.4, -1), Vector3(6, 0.4, 5))
	poses.append({"kind": "roof", "feet": Vector3(-60, 0, 0), "face": face})
	_box(Vector3(-30, 1.5, 0.92), Vector3(5, 3, 1))
	for side: float in [-1.3, 1.3]:
		_box(Vector3(-30 + side, 1.5, -1), Vector3(1, 3, 5))
	_box(Vector3(-30, 2.4, -1), Vector3(5, 0.4, 5))
	poses.append({"kind": "roofed_passage", "feet": Vector3(-30, 0, 0), "face": face})
	for i in 2:
		var crate := CrateScript.new()
		crate.position = Vector3(0, i, 0.92)
		_main.add_child(crate)
	poses.append({"kind": "crate", "feet": Vector3(0, 0, 0), "face": face})
	_box(Vector3(30, 2.5, 0.82), Vector3(0.8, 5, 0.8))
	poses.append({"kind": "trunk", "feet": Vector3(30, 0, 0), "face": face})
	_box(Vector3(60, 0.6, 0.92), Vector3(4, 1.2, 1))
	poses.append({"kind": "low_wall", "feet": Vector3(60, 0, 0), "face": face})
	_box(Vector3(90, 2.5, 0.92), Vector3(8, 5, 1))
	poses.append({"kind": "facing_wall", "feet": Vector3(90, 0, 0), "face": back})
	await _frames(10)
	await _run("course", poses)
	await _close()


## Real places: from the spots of the path to everything near, back against it.
func _level(id: String) -> void:
	await _open(id)
	var spots: Array[Vector3] = []
	if Game.in_hub:
		for view: Array in HubShot.views():
			spots.append(view[0])
		var level: Node = _main.get_node("Level")
		for gate: Node3D in level.portals:
			spots.append(Vector3(gate.spot.global_position.x, 0, gate.spot.global_position.z))
		spots.append_array([Vector3(0, 0, 3.2), Vector3(0, 0, -3.2), Vector3(3.2, 0, 0)])
	else:
		for point: Array in (_main.get_node("Level").get_script() as Script).main_path():
			spots.append(point[0])
	await _run(id, _find(spots))
	await _close()


func _is_free(feet: Vector3) -> bool:
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.39
	body.shape.height = 1.04
	body.transform.origin = feet + Vector3.UP * 0.58
	body.collision_mask = Game.WORLD
	body.exclude = [_p.get_rid()]
	return _p.get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty()


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, to, Game.WORLD, [_p.get_rid()])
	return _p.get_world_3d().direct_space_state.intersect_ray(ray)


func _find(spots: Array[Vector3]) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var count := {}
	for spot in spots:
		var ground := _hit(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 3.0)
		if ground.is_empty():
			continue
		var from: Vector3 = ground.position + Vector3.UP * 0.55
		for k in 16:
			var way := Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0))
			var hit := _hit(from, from + way * 5.0)
			if hit.is_empty() or absf(hit.normal.y) > 0.3:
				continue
			var out := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
			var feet: Vector3 = hit.position + out * 0.43 - Vector3.UP * 0.55
			var under := _hit(feet + Vector3.UP * 0.3, feet + Vector3.DOWN * 0.4)
			if under.is_empty():
				continue
			feet = under.position + Vector3.UP * 0.02
			if not _is_free(feet):
				continue
			var kind := _kind(feet, out, hit)
			if count.get(kind, 0) >= PER_KIND:
				continue
			var near := false
			for other in found:
				near = near or (other.feet as Vector3).distance_to(feet) < (2.0 if other.kind == kind else 0.8)
			if near:
				continue
			count[kind] = count.get(kind, 0) + 1
			found.append({"kind": kind, "feet": feet, "face": out})
	return found


func _kind(feet: Vector3, out: Vector3, hit: Dictionary) -> String:
	var chest := feet + Vector3.UP * 0.7
	var side := out.cross(Vector3.UP)
	var left := not _hit(chest, chest + side * 1.3).is_empty()
	var right := not _hit(chest, chest - side * 1.3).is_empty()
	var roofed := not _hit(feet + Vector3.UP * 1.1, feet + Vector3.UP * 3.6).is_empty()
	var collider: Object = hit.collider
	if roofed:
		return "roofed_passage" if left and right else "roof"
	if left and right:
		return "passage"
	if left or right:
		return "corner"
	if collider.get_script() == CrateScript:
		return "crate"
	# Nothing half a metre to either side of the point that was hit: a trunk or a post.
	var at: Vector3 = hit.position
	at.y = chest.y
	if _hit(at + side * 0.7 + out * 0.5, at + side * 0.7 - out * 0.6).is_empty() and _hit(at - side * 0.7 + out * 0.5, at - side * 0.7 - out * 0.6).is_empty():
		return "trunk"
	if _hit(feet + Vector3.UP * 1.6, feet + Vector3.UP * 1.6 - out * 1.0).is_empty():
		return "low_wall"
	return "wall"
