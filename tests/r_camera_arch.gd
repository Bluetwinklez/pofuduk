extends Node
## The player runs through every arch and gate with the real camera, in both directions, on the line
## through the middle, off the middle, at a slant and along the route of the level. The gates of the
## village cannot be walked through: there the runner walks away from them, up to them and past behind. In no picture may
## the camera be inside the drawn stone (or wood or ice) of that arch, or cut it open with its near
## plane.
## bash build/g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/r_camera_arch.tscn
## "-- only=meadow" one level ("hub" the village), "-- list" prints every run. All levels in one go take
## longer than the five minutes build/g.sh allows: run them one by one.

const RigScript := preload("res://scripts/camera_rig.gd")
const Rule := preload("res://tests/camera_rule.gd")
const Parts := preload("res://scripts/level_parts.gd")
const SnowDecor := preload("res://scripts/levels/snow_decor.gd")
const Forest := preload("res://scripts/levels/parts_forest.gd")
const Market := preload("res://scripts/levels/village_market.gd")
const LanternModels := preload("res://scripts/levels/lantern_models.gd")
const MOVES := ["move_left", "move_right", "move_forward", "move_back", "jump"]

var _fails := 0
var _only := ""
var _list := false
var _rule := Rule.new()
var _main: Node
var _rig: Node3D
var _p: CharacterBody3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument in OS.get_cmdline_user_args():
		_list = _list or argument == "list"
		if argument.begins_with("only="):
			_only = argument.trim_prefix("only=")
	var path: String = Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_save_arch.json"
	var saved := Game.save.duplicate(true)
	Game.save.merge(Game.SETTING_DEFAULTS, true)
	Game.save.merge({"quality": 1, "character": "chick", "hat": "", "muted": true}, true)
	Game.apply_settings()
	RenderingServer.render_loop_enabled = false
	get_window().size = Vector2i(1688, 780)
	for entry: Dictionary in Game.LEVELS + [Game.HUB]:
		if _only in ["", entry.id]:
			await _level(entry.id)
	_release()
	RigScript.intro_mode = RigScript.Intro.AUTO
	Game.skip_title = false
	Game.in_hub = false
	Game.reset_run()
	Game.save = saved
	Game.apply_settings()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	print("RESULT r_camera_arch: %s" % ("ok" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _release() -> void:
	for action: String in MOVES:
		Input.action_release(action)


## The arches of a level: the drawn triangles in the world, the middle of the passage on the ground,
## the way through, and more lines to walk (the route).
func _arches(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var level: Node = _main.get_node("Level")
	var script := level.get_script() as Script
	var consts := script.get_script_constant_map()
	var gate := level.get_node_or_null(^"Gate") as Node3D
	if gate:
		# Open: the veil and the wall behind it are gone, the two posts stay.
		if not gate.opened:
			gate._open()
		var posts: MeshInstance3D = gate.get("_posts")
		out.append(_arch("gate_posts", posts.mesh, posts.global_transform, gate.global_position, gate.global_basis.z))
	match id:
		"hub":
			# The drawn arches are merged into one mesh of the village: built again from their models.
			for portal: Node3D in level.portals:
				var door: Array = Forest.model_pair("village3_door_" + portal.entry.id)
				var frame := Parts.at(Market.DOOR_OFFSET, Market.DOOR_SCALE)
				var arch := _arch(portal.entry.id, door[0], portal.global_transform * frame, portal.global_position, portal.global_basis.z)
				var front: Vector3 = arch.way
				var side := front.cross(Vector3.UP)
				var foot: Vector3 = arch.foot
				var lines: Array[Array] = []
				for off: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
					lines.append([foot + front * 1.5 + side * off, foot + front * 9.0 + side * off])
				for behind: float in [1.6, 3.0]:
					lines.append([foot - front * behind - side * 7.0, foot - front * behind + side * 7.0])
				arch.lines = lines
				out.append(arch)
		"meadow":
			for i in consts.GATEWAYS.size():
				var entry: Array = consts.GATEWAYS[i]
				var yaw := deg_to_rad(entry[1])
				var arch := _arch("gateway_%d" % i, Parts.model("meadow_arch"), Parts.at(entry[0], Vector3(1.0, 1.0, 0.91), Vector3(0, yaw, 0)), entry[0], Basis(Vector3.UP, yaw).z)
				if i == 1:
					arch.routes = [[Vector3(3, 8.4, -110.5), Vector3(10, 8.4, -113), Vector3(13.6, 8.4, -113), Vector3(21, 9.2, -113)]]
				out.append(arch)
		"desert":
			var seen := 0
			for value: Variant in consts.values():
				if not value is Array:
					continue
				for entry: Variant in value:
					if entry is Array and entry.size() == 4 and entry[0] is String and entry[0] == "arch":
						var place := Parts.at(entry[1], Vector3.ONE * entry[2], Vector3(0, deg_to_rad(entry[3]), 0))
						out.append(_arch("desert_%d" % seen, Parts.model("wc2_desert_arch"), place, entry[1], place.basis.z))
						seen += 1
		"snow":
			for i in consts.ARCHES.size():
				var entry: Array = consts.ARCHES[i]
				var yaw := deg_to_rad(entry[2])
				# The arch the level draws (parts_snow.gd ice_arch); the older model where that one is missing.
				var mesh: ArrayMesh = SnowDecor.model_pair("pass_arch")[0]
				var wide := 5.08
				if mesh == null:
					mesh = Parts.model("snow_arch_wds")
					wide = 4.4
				out.append(_arch("ice_%d" % i, mesh, Parts.at(entry[0], Vector3(entry[1] / wide, 1.0, 1.0), Vector3(0, yaw, 0)), entry[0], Basis(Vector3.UP, yaw).z))
		"forest":
			var dais: Array = consts.DAIS
			var rows: Array[Array] = [[Vector3(0, 0, -10.6), 5.4, 8.6, 0.55], [Vector3(-7, 15.6, -91.6), 4.6, 6.4, 0.55], [dais[0] + Vector3(0, 0, -1.6), 4.4, 6.6, 0.7]]
			for i in rows.size():
				out.append(_roots("root_%d" % i, rows[i][0], rows[i][1], rows[i][2], rows[i][3]))
		"lantern":
			# One gate on the bridge, placed as parts_lantern.gd places it (_bridge_gate).
			var bridge: Array = consts.BRIDGE
			var foot: Vector3 = bridge[0] + Vector3(-bridge[1] * 0.36, 0, 0)
			var mesh: ArrayMesh = LanternModels.model_pair("night_gate")[0]
			out.append(_arch("torii_0", mesh, Parts.at(foot, Vector3.ONE, Vector3(0, PI * 0.5, 0)), foot, Vector3.RIGHT))
	return out


func _arch(label: String, mesh: Mesh, xform: Transform3D, foot: Vector3, way: Vector3) -> Dictionary:
	var faces := PackedVector3Array()
	for point: Vector3 in mesh.get_faces():
		faces.append(xform * point)
	var box := AABB(faces[0], Vector3.ZERO)
	for point in faces:
		box = box.expand(point)
	var solid := TriangleMesh.new()
	solid.create_from_faces(faces)
	return {"label": label, "faces": faces, "solid": solid, "box": box.grow(0.3), "foot": foot, "way": Vector3(way.x, 0, way.z).normalized(), "routes": []}


## The two roots of a forest arch, as parts_forest.gd draws them.
func _roots(label: String, foot: Vector3, wide: float, high: float, thick: float) -> Dictionary:
	var crown := maxf(high, 8.9) if Forest.FOREST_NEW["land"] else high
	var both: Array[Array] = []
	for side: float in [-1.0, 1.0]:
		var line := Forest.bend([foot + Vector3(side * (wide + 0.5), -0.6, 0.3), foot + Vector3(side * wide, crown * 0.45, 0), foot + Vector3(side * wide * 0.55, crown * 0.88, -0.2), foot + Vector3(-side * wide * 0.25, crown * 1.02, 0.15 * side)] as Array[Vector3], 9)
		var sizes := PackedFloat32Array()
		for i in line.size():
			sizes.append(lerpf(thick * 1.25, thick * 0.3, i / float(line.size() - 1)))
		both.append([Forest.tube(line, sizes, 6, Color.WHITE, Forest.FOREST_NEW["land"]), &"", Transform3D.IDENTITY])
	return _arch(label, Parts.merge(both), Transform3D.IDENTITY, foot, Vector3.BACK)


## In the arch against the rule of camera_rule.gd. Only frames with the lens in the arch count here:
## the runner may fall off the island, which the other camera tests judge.
func _broken(arch: Dictionary) -> bool:
	var inside := _inside(arch)
	return not _rule.allows(_rig, _p, inside) and inside


## The near plane cuts the arch, or the camera is deep inside it.
func _inside(arch: Dictionary) -> bool:
	var camera: Camera3D = _rig.camera
	var eye := camera.global_position
	if not (arch.box as AABB).has_point(eye):
		return false
	var size := get_viewport().get_visible_rect().size
	var solid: TriangleMesh = arch.solid
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE, Vector2(0.5, 0.5)]:
		if not solid.intersect_segment(eye, camera.project_position(corner * size, camera.near * 1.05)).is_empty():
			return true
	# Winding number: how often the closed surface wraps around the eye.
	var faces: PackedVector3Array = arch.faces
	var angle := 0.0
	for i in range(0, faces.size(), 3):
		var a := faces[i] - eye
		var b := faces[i + 1] - eye
		var c := faces[i + 2] - eye
		var la := a.length()
		var lb := b.length()
		var lc := c.length()
		angle += 2.0 * atan2(a.dot(b.cross(c)), la * lb * lc + a.dot(b) * lc + b.dot(c) * la + c.dot(a) * lb)
	return absf(angle) > TAU


func _level(id: String) -> void:
	RigScript.intro_mode = RigScript.Intro.OFF
	Game.in_hub = id == Game.HUB.id
	Game.save.level = Game.LEVELS[0].id if Game.in_hub else id
	Game.reset_run()
	Game.skip_title = true
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_rig = _main.get_node("CameraRig")
	_p = _main.get_node("Player")
	await _frames(20)
	for node: Node in _main.get_children():
		if node.get_script() == preload("res://scripts/perf.gd"):
			node.free()
	# Nothing may push the runner off its line or start something.
	for node: Node in _main.get_node("Level").get_children():
		if node.name.begins_with("Enemy") or node.name.begins_with("Thorns") or node.name == &"Boss":
			node.free()
	_p.collision_layer = 0
	# Nothing starts a level or a menu here.
	if Game.in_hub:
		for spot: Area3D in _main.get_node("Level").find_children("*", "Area3D", true, false):
			spot.monitoring = false
	var arches := _arches(id)
	await _frames(5)
	for arch in arches:
		var foot: Vector3 = arch.foot
		var way: Vector3 = arch.way
		var side := way.cross(Vector3.UP)
		var lines: Array[Array] = []
		for off: float in [-1.4, -0.7, 0.0, 0.7, 1.4]:
			lines.append([foot - way * 9.0 + side * off, foot + way * 9.0 + side * off])
		for slant: float in [-3.5, 3.5]:
			lines.append([foot - way * 7.0 - side * slant, foot + side * slant * 0.25, foot + way * 7.0 + side * slant])
		lines.append_array(arch.routes)
		var crossing: bool = not arch.has("lines")
		if not crossing:
			lines = arch.lines
		var total := 0
		var pictures := 0
		var through := 0
		var bad: Array[String] = []
		for i in lines.size():
			for back in 2:
				var line: Array = lines[i].duplicate()
				if back == 1:
					line.reverse()
				for jump in 2:
					var got: Dictionary = await _run(arch, line, jump == 1)
					if not crossing:
						got.through = got.arrived
					total += got.inside
					pictures += got.frames
					through += int(got.through)
					if got.inside > 0:
						bad.append("line %d %s%s: %d" % [i, "back" if back else "there", " jumping" if jump else "", got.inside])
					if _list:
						print("   %s %s line %d back %d jump %d: %s" % [id, arch.label, i, back, jump, got])
		var ok := total == 0 and through > 0
		_fails += int(not ok)
		print("%s  %s %s: lens in the arch against the rule in %d of %d pictures, %d of %d runs went through %s" % ["ok  " if ok else "FAIL", id, arch.label, total, pictures, through, lines.size() * 4, bad.slice(0, 6)])
	_release()
	_main.free()
	await get_tree().process_frame


## Height of the ground under `spot`, NAN where there is none near the height of the arch.
func _ground(spot: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.5, spot + Vector3.DOWN * 3.0, Game.WORLD, [_p.get_rid()])
	var hit := _p.get_world_3d().direct_space_state.intersect_ray(ray)
	return NAN if hit.is_empty() else (hit.position as Vector3).y


## The player is steered along the line with the same actions the keys use.
func _run(arch: Dictionary, line: Array, jumping: bool) -> Dictionary:
	_release()
	var got := {"inside": 0, "frames": 0, "through": false, "arrived": false}
	# The line begins where there is ground: not every arch has nine metres of it on both sides.
	var start: Vector3 = line[0]
	var share := 0.0
	while share < 0.8 and is_nan(_ground((line[0] as Vector3).lerp(line[1], share))):
		share += 0.05
	start = (line[0] as Vector3).lerp(line[1], share)
	var height := _ground(start)
	if is_nan(height):
		return got
	start.y = height + 0.05
	var face: Vector3 = (line[1] as Vector3) - start
	var xform := Transform3D(Basis(Vector3.UP, atan2(-face.x, -face.z)), start)
	_p.global_transform = xform
	_p.velocity = Vector3.ZERO
	_p.reset_physics_interpolation()
	Game.respawn_requested.emit(xform)
	await _frames(40)
	var next := 1
	var fell := start.y - 4.0
	var side_before := signf((start - (arch.foot as Vector3)).dot(arch.way))
	for frame in 420:
		var here := _p.global_position
		var to: Vector3 = (line[next] as Vector3) - here
		to.y = 0.0
		if to.length() < 0.5:
			next += 1
			if next >= line.size():
				got.arrived = true
				break
			continue
		var camera: Camera3D = _rig.camera
		var back := camera.global_basis.z
		back.y = 0.0
		back = back.normalized()
		var right := Vector3.UP.cross(back)
		var wish := to.normalized()
		var stick := Vector2(wish.dot(right), wish.dot(back))
		for pair: Array in [["move_right", stick.x], ["move_left", -stick.x], ["move_back", stick.y], ["move_forward", -stick.y]]:
			if pair[1] > 0.02:
				Input.action_press(pair[0], pair[1])
			else:
				Input.action_release(pair[0])
		if jumping and frame % 50 == 0:
			Input.action_press("jump")
		elif frame % 50 == 20:
			Input.action_release("jump")
		await get_tree().process_frame
		got.frames += 1
		# Inside the arch counts only where the rule of camera_rule.gd is broken.
		var cut := _broken(arch)
		got.inside += int(cut)
		if cut and _list and got.inside % 8 == 1:
			print("      eye %s feet %s from the arch, arm %.2f" % [(camera.global_position - (arch.foot as Vector3)).snapped(Vector3.ONE * 0.01), (_p.global_position - (arch.foot as Vector3)).snapped(Vector3.ONE * 0.01), _rig._arm])
		var now := _p.global_position
		if signf((now - (arch.foot as Vector3)).dot(arch.way)) != side_before and Vector2(now.x - arch.foot.x, now.z - arch.foot.z).length() < 4.0:
			got.through = true
		if now.y < fell:
			break
	_release()
	# The picture stays on for a moment: the camera follows through after the runner has stopped.
	for i in 60:
		await get_tree().process_frame
		got.frames += 1
		got.inside += int(_broken(arch))
	return got
