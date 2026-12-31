extends Node
## The play camera on open ground, in one level or the village. The animal is walked at 4 m/s round
## every bounded solid thing (footprint up to 7 m, at least 1 m high) at 0.9 m clearance, both ways,
## and along the level route, out and back; the camera helps on its own (no drag). Measured: pitch of
## the view, share of the screen's height the animal takes, how much of the way ahead is in sight,
## camera in a solid, turn speed, metres the camera moves in one frame.
## Only ground that can be walked to from the route or from the things to collect is judged. The way
## ahead is the ground 2, 4 and 6 m on: it ends at a chasm, a step or a wall, and a point that the
## ground itself hides is left out.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 200000 res://tests/r_camera_open.tscn -- only=hub
## "only=<level id>" (default hub), "objects" or "route" only that half, "part=1/3" every third thing
## (the route with part 1), "list" prints every thing, "report" no checks, "rig=<path>" measures
## another rig script. A share limit is judged over the run, so over one part when split; the "SUM"
## lines hold the raw counts to add the parts up.

const RigScript := preload("res://scripts/camera_rig.gd")
const Rule := preload("res://tests/camera_rule.gd")
const SPEED := 4.0
const CLEAR := 0.9  ## metres between the walked line and the thing
const AHEAD: Array[float] = [2.0, 4.0, 6.0]
const EVERY := 3  ## frames between two pictures; steps, turns and solids are looked at in every frame
const SETTLE := 30  ## frames the camera gets after a cut, not judged
const CELL := 0.5  ## grid of the walkable ground
const WALK_STEP := 0.55  ## most height between two neighbouring places one walks between
const JUMP_STEP := 1.6  ## the route may take a step of this size without a cut
const SHOWN := 5  ## worst things named for a share limit

const PITCH_MOST := 50.0
const FIT_LEAST := 95.0  ## % of pictures with the animal 10-45 % of the height
const LARGE_MOST := 2.0  ## % with more than 45 %
const AHEAD_LEAST := 55.0
const BLIND_MOST := 15.0
const TURN_MOST := 120.0  ## degrees/s
const STEP_MOST := 1.8  ## metres
const ROUTE_AHEAD_LEAST := 65.0
const ROUTE_TURN_MOST := 60.0
const ROUTE_STEP_MOST := 0.35

var _main: Node
var _rig: Node3D
var _p: CharacterBody3D
var _only := "hub"
var _list := false
var _report := false
var _do_objects := true
var _do_route := true
var _part := 1
var _parts := 1
var _other_rig := ""
var _ground := {}  ## Vector2i cell -> Array of heights one can walk to
var _fails := 0
var _not_playing := 0
var _in_air := 0
var _rule := Rule.new()


func _ready() -> void:
	_rule.judge_way = false  # has its own limits below, over all pictures
	process_mode = Node.PROCESS_MODE_ALWAYS
	var halves := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			_only = a.trim_prefix("only=")
		if a.begins_with("rig="):
			_other_rig = a.trim_prefix("rig=")
		if a.begins_with("part="):
			var two := a.trim_prefix("part=").split("/")
			_part = int(two[0])
			_parts = maxi(int(two[1]), 1)
		_list = _list or a == "list"
		_report = _report or a == "report"
		halves |= int(a == "objects") | (int(a == "route") << 1)
	if halves != 0:
		_do_objects = halves & 1
		_do_route = halves & 2
	var path: String = Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_save_open.json"
	var saved := Game.save.duplicate(true)
	Game.save.merge(Game.SETTING_DEFAULTS, true)
	Game.save.merge({"quality": 1, "character": "chick", "hat": "", "muted": true}, true)
	Game.apply_settings()
	RenderingServer.render_loop_enabled = false
	get_window().size = Vector2i(1688, 780)
	var known := _only == Game.HUB.id
	for entry: Dictionary in Game.LEVELS:
		known = known or entry.id == _only
	if known:
		var began := Time.get_ticks_msec()
		await _place()
		print("   took %.0f s" % ((Time.get_ticks_msec() - began) * 0.001))
	else:
		_check(false, "no place with the id %s" % _only)
	RigScript.intro_mode = RigScript.Intro.AUTO
	Game.skip_title = false
	Game.in_hub = false
	Game.reset_run()
	Game.save = saved
	Game.apply_settings()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	print("RESULT r_camera_open: %s" % ("ok" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


## `where` is added to a failed line only.
func _check(ok: bool, text: String, where := "") -> void:
	if not ok:
		text += where
	if not ok and not _report:
		_fails += 1
	print("%s  %s" % ["ok  " if ok else ("    " if _report else "FAIL"), text])


func _open() -> void:
	RigScript.intro_mode = RigScript.Intro.OFF
	Game.in_hub = _only == Game.HUB.id
	if not Game.in_hub:
		Game.save.level = _only
	Game.reset_run()
	Game.skip_title = true
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_rig = _main.get_node("CameraRig")
	_p = _main.get_node("Player")
	var level: Node = _main.get_node("Level")
	for spot: Area3D in level.find_children("*", "Area3D", true, false):
		spot.monitoring = false
		# A palm vent asks who stands on it, which is an error once it no longer monitors.
		if spot.get_script() == preload("res://scripts/things/palm_vent.gd"):
			spot.set_physics_process(false)
	for i in 20:
		await get_tree().process_frame
	# A slow run would lower the quality; enemies and thorns would move the animal or the view.
	for node: Node in _main.get_children():
		if node.get_script() == preload("res://scripts/perf.gd"):
			node.free()
	for node: Node in level.get_children():
		if node.name.begins_with("Enemy") or node.name.begins_with("Thorns") or node.name == &"Boss":
			node.free()
	if _other_rig != "":
		var old := _rig
		var rig: Node3D = (load(_other_rig) as Script).new()
		rig.set(&"target", _p)
		old.name = "OldRig"
		rig.name = "CameraRig"
		_main.add_child(rig)
		old.free()
		_main.set(&"_rig", rig)
		_rig = rig
		for i in 5:
			await get_tree().process_frame
	_p.set_physics_process(false)
	_p.collision_layer = 0


func _place() -> void:
	await _open()
	var level: Node = _main.get_node("Level")
	var legs := _legs(level)
	_flood(level, legs)
	var cells := 0
	for key: Vector2i in _ground:
		cells += (_ground[key] as Array).size()
	print("== %s, rig %s: %d places of walkable ground" % [_only, _other_rig if _other_rig != "" else "scripts/camera_rig.gd", cells])
	if _do_objects:
		await _objects(level)
	if _do_route and _part == 1:
		await _route(legs)
	_check(_not_playing == 0, "%s: the game left the playing state in %d frames" % [_only, _not_playing])
	_check(_in_air == 0, "%s: the walked animal counts as in the air in %d frames" % [_only, _in_air])
	_main.free()
	await get_tree().process_frame


# --- Where one walks -----------------------------------------------------------------------------

## The route as [from, to, how the end is reached].
func _legs(level: Node) -> Array[Array]:
	var line: Array[Array] = []
	if Game.in_hub:
		var spawn: Vector3 = (level.get_script() as Script).get_script_constant_map().SPAWN
		line.append([spawn, "walk"])
		for gate: Node3D in level.portals:
			var ring := Vector3(gate.spot.global_position.x, 0, gate.spot.global_position.z)
			line.append_array([[ring * 0.45, "walk"], [ring, "walk"], [ring * 0.45, "walk"]])
		line.append([spawn, "walk"])
	else:
		for point: Array in (level.get_script() as Script).main_path():
			line.append([point[0], point[1]])
	var out: Array[Array] = []
	for i in range(1, line.size()):
		out.append([line[i - 1][0], line[i][0], line[i][1]])
	return out


## All ground that can be walked to, without a jump, from the route and from the things to collect.
func _flood(level: Node, legs: Array[Array]) -> void:
	var seeds: Array[Vector3] = []
	for leg in legs:
		seeds.append(leg[0])
		seeds.append(leg[1])
	for area: Area3D in level.find_children("*", "Area3D", true, false):
		seeds.append(area.global_position)
	var open: Array[Vector3] = []
	for seed_at in seeds:
		var feet := _stand(seed_at, 0.6)
		if feet != Vector3.INF and _keep(feet):
			open.append(feet)
	var at := 0
	while at < open.size() and open.size() < 200000:
		var feet := open[at]
		at += 1
		for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var spot := feet + way * CELL
			var next := _stand(spot, 0.7, 0.7)
			if next == Vector3.INF or absf(next.y - feet.y) > WALK_STEP:
				continue
			if _hit(feet + Vector3.UP * 0.7, next + Vector3.UP * 0.7).is_empty() and _keep(next):
				open.append(next)


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / CELL), roundi(at.z / CELL))


## Notes the place; false when it was already known.
func _keep(feet: Vector3) -> bool:
	var key := _cell(feet)
	if not _ground.has(key):
		_ground[key] = []
	for y: float in _ground[key]:
		if absf(y - feet.y) < 0.6:
			return false
	_ground[key].append(feet.y)
	return true


func _reachable(at: Vector3) -> bool:
	var key := _cell(at)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y: float in _ground.get(key + Vector2i(x, z), []):
				if absf(y - at.y) < 0.45:
					return true
	return false


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, to, Game.WORLD, [_p.get_rid()])
	return _p.get_world_3d().direct_space_state.intersect_ray(ray)


func _is_free(feet: Vector3) -> bool:
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.39
	body.shape.height = 1.04
	body.transform.origin = feet + Vector3.UP * 0.58
	body.collision_mask = Game.WORLD
	body.exclude = [_p.get_rid()]
	return _p.get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty()


## Feet on the ground under `spot`, or INF when nobody can stand there.
func _stand(spot: Vector3, above := 1.2, below := 1.8) -> Vector3:
	var ground := _hit(spot + Vector3.UP * above, spot + Vector3.DOWN * below)
	if ground.is_empty() or (ground.normal as Vector3).y < 0.7:
		return Vector3.INF
	var feet: Vector3 = ground.position + Vector3.UP * 0.02
	return feet if _is_free(feet) else Vector3.INF


# --- The two walks -------------------------------------------------------------------------------

func _objects(level: Node) -> void:
	var things: Array[Array] = []
	for cs: CollisionShape3D in level.find_children("*", "CollisionShape3D", true, false):
		var body := cs.get_parent() as CollisionObject3D
		if cs.shape == null or body == null or not (body.collision_layer & Game.WORLD) or cs.disabled:
			continue
		var box: AABB = cs.global_transform * RigScript._bounds(cs.shape)
		if maxf(box.size.x, box.size.z) > 7.0 or box.size.y < 1.0:
			continue
		things.append([str(_main.get_path_to(cs)), box])
	var total := _blank()
	var measured: Array[Dictionary] = []
	var mine := 0
	for index in things.size():
		if index % _parts != _part - 1:
			continue
		mine += 1
		var box: AABB = things[index][1]
		var got := _blank()
		got.name = "%s size %s at %s" % [things[index][0], _v(box.size), _v(box.get_center())]
		for side: float in [1.0, -1.0]:
			await _walk_ring(_ring(box, side), "clockwise" if side > 0.0 else "anticlockwise", box.position.y, got)
		if got.frames == 0:
			if _list:
				print("   not judged, no walkable ground round it (%d frames): %s" % [got.frames, got.name])
			continue
		measured.append(got)
		_add(total, got)
		if _list:
			print("   %s: %s" % [got.name, _text(got)])
		_thing_fails(got)
	print("== %s objects, part %d/%d: %d of %d things, %d judged, %d without walkable ground; %s" % [_only, _part, _parts, mine, things.size(), measured.size(), mine - measured.size(), _text(total)])
	print("SUM objects %s" % JSON.stringify(_sums(total, measured.size(), mine)))
	_check(not measured.is_empty(), "%s: objects judged: %d" % [_only, measured.size()])
	if measured.is_empty():
		return
	var pictures := float(maxi(total.pictures, 1))
	var ahead := float(maxi(total.ways, 1))
	_check(total.steep == 0, "%s objects: look pitch over %.0f deg in %.1f %% (steepest %.0f), limit 0 %%" % [_only, PITCH_MOST, total.steep * 100.0 / pictures, total.look], total.look_at)
	_share(total.fit * 100.0 / pictures >= FIT_LEAST, "%s objects: animal 10-45 %% of the height in %.1f %%, limit at least %.0f %%" % [_only, total.fit * 100.0 / pictures, FIT_LEAST], measured, func(m: Dictionary) -> float: return 1.0 - m.fit / float(maxi(m.pictures, 1)), "outside 10-45 %")
	_share(total.large * 100.0 / pictures <= LARGE_MOST, "%s objects: animal over 45 %% of the height in %.1f %%, limit %.0f %%" % [_only, total.large * 100.0 / pictures, LARGE_MOST], measured, func(m: Dictionary) -> float: return m.large / float(maxi(m.pictures, 1)), "over 45 %")
	_check(total.off == 0, "%s objects: animal off the screen in %.1f %%, limit 0 %%" % [_only, total.off * 100.0 / pictures], total.off_at)
	_share(total.ahead * 100.0 / ahead >= AHEAD_LEAST, "%s objects: way ahead in sight %.0f %%, limit at least %.0f %%" % [_only, total.ahead * 100.0 / ahead, AHEAD_LEAST], measured, func(m: Dictionary) -> float: return 1.0 - m.ahead / float(maxi(m.ways, 1)), "of the way ahead hidden")
	_share(total.blind * 100.0 / ahead <= BLIND_MOST, "%s objects: none of the way ahead in %.1f %%, limit %.0f %%" % [_only, total.blind * 100.0 / ahead, BLIND_MOST], measured, func(m: Dictionary) -> float: return m.blind / float(maxi(m.ways, 1)), "with no way ahead")
	_check(total.inside == 0, "%s objects: lens in a solid against the rule in %d frames, limit 0" % [_only, total.inside], total.inside_at)
	_check(total.rate <= TURN_MOST, "%s objects: fastest turn %.0f deg/s, limit %.0f" % [_only, total.rate, TURN_MOST], total.rate_at)
	_check(total.step <= STEP_MOST, "%s objects: largest step %.2f m, limit %.1f" % [_only, total.step, STEP_MOST], total.step_at)


## One line for a thing that breaks a limit which holds for every single frame.
func _thing_fails(m: Dictionary) -> void:
	var broken: Array[String] = []
	if m.steep > 0:
		broken.append("look pitch %.0f deg%s" % [m.look, m.look_at])
	if m.off > 0:
		broken.append("off the screen in %d pictures%s" % [m.off, m.off_at])
	if m.inside > 0:
		broken.append("camera in a solid in %d frames%s" % [m.inside, m.inside_at])
	if m.rate > TURN_MOST:
		broken.append("turn %.0f deg/s%s" % [m.rate, m.rate_at])
	if m.step > STEP_MOST:
		broken.append("step %.2f m%s" % [m.step, m.step_at])
	if not broken.is_empty() and not _report:
		print("FAIL  %s: %s" % [m.name, "; ".join(broken)])


## A limit on a share of all pictures: when broken, the things that add most to it are named.
func _share(ok: bool, text: String, measured: Array[Dictionary], bad: Callable, what: String) -> void:
	_check(ok, text)
	if ok or _report:
		return
	var order := measured.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return bad.call(a) * a.pictures > bad.call(b) * b.pictures)
	for m: Dictionary in order.slice(0, SHOWN):
		print("FAIL    %s: %.0f %% %s%s" % [m.name, float(bad.call(m)) * 100.0, what, m.bad_at.get(what, "")])


func _route(legs: Array[Array]) -> void:
	var got := _blank()
	var walked := 0
	var length := 0
	for back in [false, true]:
		var state := {}
		for i in legs.size():
			var index: int = legs.size() - 1 - i if back else i
			var leg: Array = legs[index]
			var from: Vector3 = leg[1] if back else leg[0]
			var to: Vector3 = leg[0] if back else leg[1]
			# In the air or on something that moves: not walked.
			if leg[2] in ["ride", "fly", "land", "wind"]:
				state.clear()
				continue
			got.name = "route leg %d %s %s to %s" % [index, "back" if back else "out", _v(from), _v(to)]
			var count := maxi(ceili(from.distance_to(to) / (SPEED / 60.0)), 1)
			var flat := Vector3(to.x - from.x, 0, to.z - from.z)
			var face := flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
			for k in count:
				var here := from.lerp(to, (k + 1.0) / count)
				length += 1
				var feet := _stand(here)
				if feet == Vector3.INF or (state.has("feet") and absf(feet.y - (state.feet as Vector3).y) > JUMP_STEP):
					state.clear()
					continue
				walked += int(await _frame(feet, face, state, got))
	print("== %s route: %d of %d frames judged; %s" % [_only, walked, length, _text(got)])
	print("SUM route %s" % JSON.stringify(_sums(got, walked, length)))
	_check(got.frames > 0, "%s: route frames judged: %d" % [_only, got.frames])
	var pictures := float(maxi(got.pictures, 1))
	var ahead := float(maxi(got.ways, 1))
	_check(got.steep == 0, "%s route: look pitch over %.0f deg in %.1f %% (steepest %.0f), limit 0 %%" % [_only, PITCH_MOST, got.steep * 100.0 / pictures, got.look], got.look_at)
	_check(got.ahead * 100.0 / ahead >= ROUTE_AHEAD_LEAST, "%s route: way ahead in sight %.0f %%, limit at least %.0f %%" % [_only, got.ahead * 100.0 / ahead, ROUTE_AHEAD_LEAST], got.bad_at.get("of the way ahead hidden", ""))
	_check(got.rate <= ROUTE_TURN_MOST, "%s route: fastest turn %.0f deg/s, limit %.0f" % [_only, got.rate, ROUTE_TURN_MOST], got.rate_at)
	_check(got.step <= ROUTE_STEP_MOST, "%s route: largest step %.2f m, limit %.2f" % [_only, got.step, ROUTE_STEP_MOST], got.step_at)


## A closed line round the box, CLEAR metres off its footprint.
func _ring(box: AABB, side: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var c := box.get_center()
	var hx := box.size.x * 0.5
	var hz := box.size.z * 0.5
	var count := maxi(int((4.0 * (hx + hz) + TAU * CLEAR) / 0.5), 12)
	for i in count + 1:
		var a := TAU * i / count * side
		var d := Vector2(cos(a), sin(a))
		# Where the ray from the middle leaves the rectangle, then CLEAR farther out.
		var t := minf(hx / maxf(absf(d.x), 0.0001), hz / maxf(absf(d.y), 0.0001))
		var edge := d * t
		var out_way := Vector2(signf(d.x) if absf(edge.x) >= hx - 0.001 else 0.0, signf(d.y) if absf(edge.y) >= hz - 0.001 else 0.0).normalized()
		var spot := edge + out_way * CLEAR
		out.append(Vector3(c.x + spot.x, c.y, c.z + spot.y))
	return out


func _walk_ring(line: Array[Vector3], sense: String, base: float, into: Dictionary) -> void:
	var state := {"sense": sense}
	var here := line[0]
	var next := 1
	while next < line.size():
		var to := line[next] - here
		if to.length() < SPEED / 60.0:
			here = line[next]
			next += 1
			continue
		here += to.normalized() * SPEED / 60.0
		# The ground at the foot of the thing, else where the animal walked a moment ago.
		var from_y: float = (state.feet as Vector3).y if state.has("feet") else base
		var feet := _stand(Vector3(here.x, from_y, here.z), 1.0)
		if feet == Vector3.INF or not _reachable(feet) or (state.has("feet") and absf(feet.y - from_y) > WALK_STEP):
			state = {"sense": sense}
			continue
		await _frame(feet, Vector3(to.x, 0, to.z).normalized(), state, into)


## One frame with the animal at `feet`. A state without "feet" cuts the camera there first. True when judged.
func _frame(feet: Vector3, face: Vector3, state: Dictionary, into: Dictionary) -> bool:
	var xform := Transform3D(Basis(Vector3.UP, atan2(-face.x, -face.z)), feet)
	_p.global_transform = xform
	_p.velocity = face * SPEED
	_rig._since_look = 100.0
	if not state.has("feet"):
		_p.reset_physics_interpolation()
		Game.respawn_requested.emit(xform)
		_p.velocity = face * SPEED
		# The camera settles while the animal walks on the spot: a short stretch of ground counts too.
		for i in SETTLE:
			_rig._since_look = 100.0
			await get_tree().process_frame
		state.yaw = _view_yaw()
		state.eye = _rig.camera.global_position
	state.feet = feet
	_rig._since_look = 100.0
	await get_tree().process_frame
	_not_playing += int(not Game.is_playing())
	_in_air += int(not _p.is_on_floor())
	var eye: Vector3 = _rig.camera.global_position
	var yaw := _view_yaw()
	into.frames += 1
	var where := ", animal at %s heading %.0f deg%s" % [_v(feet), fposmod(rad_to_deg(atan2(face.x, -face.z)), 360.0), " (%s)" % state.sense if state.has("sense") else " (%s)" % into.name]
	var rate := absf(rad_to_deg(angle_difference(state.yaw, yaw))) * 60.0
	if rate > into.rate:
		into.rate = rate
		into.rate_at = where
	var moved := (state.eye as Vector3).distance_to(eye)
	if moved > into.step:
		into.step = moved
		into.step_at = where
	state.yaw = yaw
	state.eye = eye
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = SphereShape3D.new()
	query.shape.radius = 0.12
	query.transform.origin = eye
	query.collision_mask = Game.WORLD
	query.exclude = [_p.get_rid()]
	var solid := _p.get_world_3d().direct_space_state.intersect_shape(query, 1)
	if not _rule.allows(_rig, _p, not solid.is_empty()):
		into.inside += 1
		into.inside_at = where + ", %s at %s" % [_rule.why, _v(eye)]
	if into.frames % EVERY == 0:
		_picture(feet, face, eye, where, into)
	return true


## From the right hand of the view, which stays level: the same past straight down.
func _view_yaw() -> float:
	var right: Vector3 = _rig.global_basis.x
	return atan2(-right.z, right.x)


func _picture(feet: Vector3, face: Vector3, eye: Vector3, where: String, into: Dictionary) -> void:
	into.pictures += 1
	# Past straight down (over 90) the view looks back at the way it came.
	var turned: Basis = _rig.global_basis
	var look := rad_to_deg(atan2(turned.z.y, turned.y.y))
	if look > into.look:
		into.look = look
		into.look_at = where
	into.steep += int(look > PITCH_MOST)
	var box := _box_on_screen()
	var h := box.size.y
	if box.size == Vector2.ZERO or not Rect2(0, 0, 1, 1).has_point(box.get_center()):
		into.off += 1
		into.off_at = where
	if box.size != Vector2.ZERO:
		into.hsum += h
		into.sized += 1
		into.fit += int(h >= 0.10 and h <= 0.45)
	if h > 0.45 or box.size == Vector2.ZERO:
		into.large += 1
		into.bad_at["over 45 %"] = where + ", height %.0f %%" % (h * 100.0) if box.size != Vector2.ZERO else where + ", part of the animal behind the camera"
	if h < 0.10 or h > 0.45:
		into.bad_at["outside 10-45 %"] = where + ", height %.0f %%" % (h * 100.0)
	var spots := _way(feet, face)
	var raw := 0
	var seen := 0
	var counted := 0
	var size := get_viewport().get_visible_rect().size
	for spot in spots:
		var shows := false
		if not _rig.camera.is_position_behind(spot):
			var on: Vector2 = _rig.camera.unproject_position(spot) / size
			shows = on.x >= 0.03 and on.x <= 0.97 and on.y >= 0.03 and on.y <= 0.97
		if shows:
			var hit := _hit(eye, spot)
			if not hit.is_empty():
				# The ground of the way itself in front of the point (a crest): nothing to blame.
				if (hit.normal as Vector3).y >= 0.7 and _reachable(hit.position):
					continue
				shows = cam21_clear(eye, spot, hit)
			else:
				raw += 1
		counted += 1
		seen += int(shows)
	if counted == 0:
		return
	into.ways += 1
	into.raw += raw / float(counted)
	into.ahead += seen / float(counted)
	if seen < counted:
		into.bad_at["of the way ahead hidden"] = where + ", %d of %d points in sight" % [seen, counted]
	if seen == 0:
		into.blind += 1
		into.bad_at["with no way ahead"] = where + ", 0 of %d points in sight" % counted


func cam21_clear(eye: Vector3, spot: Vector3, hit: Dictionary) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(eye, spot, Game.WORLD, [_p.get_rid()])
	for i in 3:
		# The shader keeps floors no higher than the feet, so the hole does not open those.
		if (hit.normal as Vector3).y > 0.7 and (hit.position as Vector3).y <= _p.global_position.y + 0.01:
			return false
		if not RigScript.Cutout.opens(_rig.camera, hit.position):
			return false
		ray.exclude += [hit.rid]
		hit = _p.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			return true
	return false


## The points AHEAD metres on that the animal can walk to straight on.
func _way(feet: Vector3, face: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var at := feet
	var far := 0.0
	for goal in AHEAD:
		while far < goal - 0.001:
			far += 0.5
			var next := at + face * 0.5
			var ground := _hit(next + Vector3.UP * 0.7, next + Vector3.DOWN * 0.7)
			if ground.is_empty() or (ground.normal as Vector3).y < 0.7:
				return out
			next = ground.position
			if absf(next.y - at.y) > WALK_STEP or not _hit(at + Vector3.UP * 0.6, next + Vector3.UP * 0.6).is_empty():
				return out
			at = next
		out.append(at + Vector3.UP * 0.6)
	return out


## Box of the whole animal on the screen in shares of it; empty size when behind the camera.
func _box_on_screen() -> Rect2:
	var camera: Camera3D = _rig.camera
	var feet := _p.global_position
	var size := get_viewport().get_visible_rect().size
	var out := Rect2()
	for i in 10:
		var corner := feet
		if i == 8:
			corner += Vector3.UP * 1.1
		elif i < 8:
			corner += Vector3(cos(TAU * i / 8.0) * 0.38, 0.55, sin(TAU * i / 8.0) * 0.38)
		if camera.is_position_behind(corner):
			return Rect2(-9, -9, 0, 0)
		var spot := camera.unproject_position(corner) / size
		out = Rect2(spot, Vector2.ZERO) if i == 0 else out.expand(spot)
	return out


# --- Numbers -------------------------------------------------------------------------------------

func _blank() -> Dictionary:
	return {"name": "", "frames": 0, "pictures": 0, "sized": 0, "ways": 0, "steep": 0, "fit": 0, "large": 0, "off": 0, "hsum": 0.0, "raw": 0.0, "ahead": 0.0, "blind": 0, "inside": 0, "look": 0.0, "rate": 0.0, "step": 0.0, "look_at": "", "rate_at": "", "step_at": "", "off_at": "", "inside_at": "", "bad_at": {}}


## Adds `more` to `into`; a worst value takes the name of its thing with it.
func _add(into: Dictionary, more: Dictionary) -> void:
	for key: String in ["frames", "pictures", "sized", "ways", "steep", "fit", "large", "off", "hsum", "raw", "ahead", "blind", "inside"]:
		into[key] += more[key]
	for key: String in ["look", "rate", "step"]:
		if more[key] > into[key]:
			into[key] = more[key]
			into[key + "_at"] = ", %s%s" % [more.name, more[key + "_at"]]
	for key: String in ["off", "inside"]:
		if more[key] > 0:
			into[key + "_at"] = ", %s%s" % [more.name, more[key + "_at"]]


func _sums(m: Dictionary, judged: int, of: int) -> Dictionary:
	var out := {"place": _only, "part": _part, "judged": judged, "of": of}
	for key: String in ["frames", "pictures", "sized", "ways", "steep", "fit", "large", "off", "hsum", "raw", "ahead", "blind", "inside", "look", "rate", "step"]:
		out[key] = snappedf(m[key], 0.01)
	return out


func _text(m: Dictionary) -> String:
	var all := float(maxi(m.pictures, 1))
	var ways := float(maxi(m.ways, 1))
	return "%d pictures, steeper than %.0f deg %.1f %% (most %.0f), animal 10-45 %% of the height in %.1f %% (mean %.0f %%, over 45 %%: %.1f %%, off screen %.1f %%), way ahead in sight raw %.1f %% with the hole %.1f %% (none of it %.1f %%), in a solid %d, fastest turn %.0f deg/s, largest step %.2f m" % [m.pictures, PITCH_MOST, m.steep * 100.0 / all, m.look, m.fit * 100.0 / all, m.hsum * 100.0 / maxi(m.sized, 1), m.large * 100.0 / all, m.off * 100.0 / all, m.raw * 100.0 / ways, m.ahead * 100.0 / ways, m.blind * 100.0 / ways, m.inside, m.rate, m.step]


func _v(at: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [at.x, at.y, at.z]
