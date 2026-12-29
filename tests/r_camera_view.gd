extends Node
## Is the animal on the screen, whole and not too large? In the real game: the first seconds of
## every level and of the village (standing, running at once, with the level intro), the walk to
## every gate and standing before it from all sides, posts beside and behind the animal, and a view
## that is blocked. Each at 30 and at 8 pictures per second, on a wide phone and at the lowest quality.
## bash tools_g.sh --headless --fixed-fps 60 --quit-after 30000 res://tests/r_camera_view.tscn
## With "-- real" the pictures per second are those of the engine (--fixed-fps 8), with "-- shots" and
## a window pictures are saved, with "-- only=gates" one part runs (starts, gates, blocked).

const RigScript := preload("res://scripts/camera_rig.gd")
const HubScript := preload("res://scripts/levels/level_hub.gd")
const PortalScript := preload("res://scripts/things/level_portal.gd")
const PlayerScript := preload("res://scripts/player.gd")
const SCREEN := Vector2(844, 390)
## Largest share of the screen's height the animal may take while it stands, and for how long it may
## take more before the camera has found a better place.
const LARGEST := 0.42
const SETTLE := 2.0
const WIDTH := 0.38
const HEIGHT := 1.1

var _fails := 0
var _main: Node
var _rig: Node3D
var _p: CharacterBody3D
var _ticks_per_picture := 2
var _real := false
var _shots := false
var _only := ""
var _tick := 0
var _delta := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for argument in OS.get_cmdline_user_args():
		_real = _real or argument == "real"
		_shots = _shots or argument == "shots"
		if argument.begins_with("only="):
			_only = argument.trim_prefix("only=")
	# A file of its own: a run that is cut off leaves the save of the other tests alone.
	var path: String = Game.SAVE_PATH
	Game.SAVE_PATH = "user://pofuduk_save_view.json"
	var saved := Game.save.duplicate(true)
	Game.save.merge(Game.SETTING_DEFAULTS, true)
	Game.save.merge({"quality": 0, "character": "chick", "hat": "", "muted": true}, true)
	Game.save.levels = {}
	for entry: Dictionary in Game.LEVELS:
		Game.save.levels[entry.id] = {"best_time": 100.0, "best_friends": 1, "medal": 1, "done": entry.id != "sky", "stars": 1, "treasures": 1}
	Game.apply_settings()
	RenderingServer.render_loop_enabled = not _shots  # drawn only for the pictures: much faster
	if not _shots:
		get_window().size = Vector2i(SCREEN) * 2
	for rate: int in [8] if _real else [30, 8]:
		_ticks_per_picture = 2 if rate == 30 else 8
		print("[%d pictures per second]" % rate)
		if _only in ["", "starts"]:
			await _starts()
		if _only in ["", "gates"]:
			await _gates()
		if _only in ["", "blocked"]:
			await _blocked()
	RigScript.intro_mode = RigScript.Intro.AUTO
	RigScript._intro_shown = ""
	Game.skip_title = false
	Game.in_hub = false
	Game.reset_run()
	Game.save = saved
	Game.apply_settings()
	Game.erase_save_files()
	Game.SAVE_PATH = path
	print("RESULT r_camera_view: %s" % ("ok" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, text: String) -> void:
	if not ok:
		_fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", text])


## One picture: the world runs on, the camera only sees every so many ticks.
func _picture() -> void:
	if _real:
		await get_tree().process_frame
		_delta = get_process_delta_time()
	else:
		for i in _ticks_per_picture:
			await get_tree().process_frame
		_delta = _ticks_per_picture / 60.0
	if is_instance_valid(_rig) and is_instance_valid(_p):
		_rig._process(_delta)


func _wait(seconds: float) -> void:
	var time := 0.0
	while time < seconds:
		await _picture()
		time += _delta


func _open(id: String, intro := false) -> void:
	RigScript.intro_mode = RigScript.Intro.ON if intro else RigScript.Intro.OFF
	RigScript._intro_shown = ""
	Game.in_hub = id == Game.HUB.id
	if not Game.in_hub:
		Game.save.level = id
	Game.skip_title = true
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)
	_rig = _main.get_node("CameraRig")
	_p = _main.get_node("Player")
	_rig.set_process(false)
	# Nothing starts a level or a menu here.
	if Game.in_hub:
		for spot: Area3D in _main.get_node("Level").find_children("*", "Area3D", true, false):
			spot.monitoring = false


func _close() -> void:
	_stop()
	_main.free()
	await get_tree().process_frame


func _stop() -> void:
	for action: String in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(action)


func _push(way: Vector3) -> void:
	var back: Vector3 = _rig.camera.global_basis.z
	back.y = 0.0
	back = back.normalized()
	var right := Vector3.UP.cross(back)
	way = way.normalized()
	var x := way.dot(right)
	var y := way.dot(back)
	_stop()
	Input.action_press("move_right" if x > 0.0 else "move_left", absf(x))
	Input.action_press("move_back" if y > 0.0 else "move_forward", absf(y))


## Rectangle of the whole animal on the screen in shares of it; empty size when behind the camera.
func _frame() -> Rect2:
	var camera: Camera3D = _rig.camera
	var feet := _p.get_global_transform_interpolated().origin
	var size := get_viewport().get_visible_rect().size
	var out := Rect2()
	for i in 8:
		var corner := feet + Vector3(WIDTH if i & 1 else -WIDTH, HEIGHT if i & 2 else 0.0, WIDTH if i & 4 else -WIDTH)
		if camera.is_position_behind(corner):
			return Rect2(-9, -9, 0, 0)
		var spot := camera.unproject_position(corner) / size
		out = Rect2(spot, Vector2.ZERO) if i == 0 else out.expand(spot)
	return out


func _is_whole(frame: Rect2) -> bool:
	return frame.size != Vector2.ZERO and Rect2(0, 0, 1, 1).encloses(frame)


## Watches for `seconds`: [pictures without the whole animal after `grace` seconds, last frame of the
## animal, lowest edge seen, seconds until it was whole].
func _watch(seconds: float, grace := 0.0, each := Callable()) -> Dictionary:
	var time := 0.0
	var out := {"cut": 0, "low": 0.0, "whole_after": 0.0, "large": 0.0}
	while time < seconds:
		if each.is_valid():
			each.call()
		await _picture()
		time += _delta
		if OS.get_cmdline_user_args().has("trace"):
			_tell()
		var frame := _frame()
		if not _is_whole(frame):
			out.whole_after = time
			if time > grace:
				_tell()
			if time > grace:
				out.cut += 1
		out.low = maxf(out.low, frame.end.y)
		out.large = maxf(out.large, frame.size.y)
	out.frame = _frame()
	return out


func _tell() -> void:
	print("      cut: %s feet %s speed %s arm %.1f yaw %.0f to %.0f tight %.2f steep %.0f close %.2f tilt %.0f focus %s move %s" % [_frame(), _p.global_position.snapped(Vector3.ONE * 0.1), _p.velocity.snapped(Vector3.ONE * 0.1), _rig._arm, rad_to_deg(_rig.yaw), rad_to_deg(_rig._swing), _rig._tight_time, rad_to_deg(_rig._steep), _rig._close, rad_to_deg(_rig.rotation.x), (_rig._focus - _p.global_position).snapped(Vector3.ONE * 0.1), _p.move])


func _save_picture(shot: String) -> void:
	if not _shots:
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	get_viewport().get_texture().get_image().save_png("res://build/shots/cam_%s.png" % shot)


func _starts() -> void:
	for entry: Dictionary in Game.LEVELS + [Game.HUB]:
		for way: String in ["stand", "run", "intro", "intro run"]:
			if Game.HUB.id == entry.id and way.begins_with("intro"):
				continue
			var intro := way.begins_with("intro")
			await _open(entry.id, intro)
			var run := way.ends_with("run")
			if run:
				Input.action_press("move_forward")
			# The intro shows the landmark: alone it may take its time, a running player ends it.
			var grace := 0.0 if not intro else (0.75 if run else 2.9)
			var got := await _watch(3.0 if not intro or run else 4.0, grace)
			await _save_picture("%s_%s_%d" % [entry.id, way.replace(" ", "_"), _ticks_per_picture])
			_check(got.cut == 0, "%s, %s: whole animal in the picture (cut in %d pictures, whole after %.2f s), lowest edge %.0f %%, arm %.1f m" % [entry.id, way, got.cut, got.whole_after, got.low * 100.0, _rig._arm])
			await _close()


func _put(feet: Vector3, look: Vector3) -> void:
	Game.respawn_requested.emit(Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.z)), feet))


func _gates() -> void:
	await _open(Game.HUB.id)
	await _wait(0.5)
	var count := Game.LEVELS.size()
	for i in count:
		var id: String = Game.LEVELS[i].id
		var gate: Node3D = _main.get_node("Level").portals[i]
		var ring: Vector3 = gate.spot.global_position
		ring.y = 0.0
		_put(HubScript.SPAWN, Vector3.FORWARD)
		await _wait(0.3)
		# The way there on foot, stopping short of the ring.
		var cut := 0
		var time := 0.0
		while time < 12.0:
			var to := ring - _p.global_position
			to.y = 0.0
			if to.length() < 1.9:
				break
			# Around the fountain.
			var side := -1.0 if ring.x < 0.0 else 1.0
			if _p.global_position.z > 3.0:
				to = Vector3(1.0 * side, 0, 2.7) - _p.global_position
			elif _p.global_position.z > 0.0:
				to = Vector3(4.0 * side, 0, -0.2) - _p.global_position
			elif absf(ring.x) < 7.0 and _p.global_position.z > -3.0:
				to = Vector3(3.6 * side, 0, -3.4) - _p.global_position
			_push(to)
			await _picture()
			time += _delta
			if not _is_whole(_frame()):
				cut += 1
				_tell()
		_stop()
		var got := await _standing()
		await _save_picture("gate_%s_%d" % [id, _ticks_per_picture])
		_check(time < 12.0 and cut == 0 and got.ok, "%s gate: on the way cut in %d pictures of %.1f s, then %s" % [id, cut, time, got.text])
		# Around the ring, looking at its middle, as after turning the view by hand.
		var bad: Array[String] = []
		var largest := 0.0
		# Half of the places at 30, the others at 8 pictures per second; all with "only=gates".
		for k in 10:
			if _only == "" and not _real and k % 2 != int(_ticks_per_picture == 8):
				continue
			var angle := TAU * k / 10.0
			var spot := ring + Vector3(sin(angle), 0, cos(angle)) * 1.8
			if not _is_free(spot):
				continue
			_put(spot, ring - spot)
			_rig._since_look = 100.0  # as long after the last drag
			got = await _standing()
			largest = maxf(largest, got.size)
			if k < 2:
				await _save_picture("ring_%s_%d" % [id, _ticks_per_picture])
			if not got.ok:
				bad.append("%d degrees: %s" % [roundi(rad_to_deg(angle)), got.text])
		_check(bad.is_empty(), "%s gate, around the ring: largest %.0f %% of the height %s" % [id, largest * 100.0, bad])
	await _close()


func _is_free(feet: Vector3) -> bool:
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.4
	body.shape.height = 1.06
	body.transform.origin = feet + Vector3.UP * 0.6
	body.collision_mask = Game.WORLD
	body.exclude = [_p.get_rid()]
	return _p.get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty()


## Standing still: after SETTLE seconds the whole animal is there and not too large.
func _standing() -> Dictionary:
	if OS.get_cmdline_user_args().has("trace"):
		await _watch(SETTLE)
	else:
		await _wait(SETTLE)
	var got := await _watch(0.5)
	var frame: Rect2 = got.frame
	return {"ok": got.cut == 0 and got.large < LARGEST, "size": got.large,
		"text": "%.0f %% of the height, %.0f to %.0f %% down, arm %.1f m, feet %s, yaw %.0f" % [got.large * 100.0, frame.position.y * 100.0, frame.end.y * 100.0, _rig._arm, _p.global_position.snapped(Vector3.ONE * 0.1), rad_to_deg(_rig.yaw)]}


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.collision_layer = Game.WORLD
	body.position = center
	_main.add_child(body)
	return body


## An empty plain: posts and walls behind the animal.
func _blocked() -> void:
	Game.in_hub = false
	Game.reset_run()
	Game.kill_y = -50.0
	_main = Node3D.new()
	add_child(_main)
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_p = PlayerScript.new()
	_main.add_child(_p)
	_rig = RigScript.new()
	_rig.target = _p
	_main.add_child(_rig)
	_rig.set_process(false)
	Game.start_level()
	await _wait(1.0)
	for far: float in [1.2, 3.0, 6.4]:
		var post := _box(Vector3(0, 2, far), Vector3(0.4, 4, 0.4))
		_put(Vector3.ZERO, Vector3.FORWARD)
		await _wait(0.6)
		var least: float = _rig._arm
		_rig._since_look = 100.0
		var got := await _standing()
		var eye: Vector3 = _rig.camera.global_position
		var clear: bool = not _rig._is_covered(_p.global_position + Vector3.UP * 0.8, eye)
		var look := -rad_to_deg(_rig.global_rotation.x)
		_check(least > 5.5 and _rig._arm > 5.5 and got.ok and clear and look <= 30.0, "post %.1f m behind: arm %.1f, later %.1f m, animal %s, turned by %.0f degrees, %.0f down" % [far, least, _rig._arm, "free" if clear else "COVERED", rad_to_deg(absf(_rig.yaw)), look])
		post.free()
	# A wide wall: only another direction helps.
	var wall := _box(Vector3(0, 5, 1.2), Vector3(12, 10, 0.6))
	for look: String in ["assist off", "after a drag", "turns"]:
		_put(Vector3.ZERO, Vector3.FORWARD)
		Game.save.cam_assist = look != "assist off"
		_rig._since_look = 0.0 if look == "after a drag" else 100.0
		var got := await _watch(1.8, 0.4)
		if look == "turns":
			var fastest := [0.0, _rig.yaw]  # degrees/s, yaw of the last picture
			got = await _watch(SETTLE + 0.5, SETTLE, func() -> void:
				fastest[0] = maxf(fastest[0], rad_to_deg(absf(angle_difference(fastest[1], _rig.yaw))) / maxf(_delta, 0.001))
				fastest[1] = _rig.yaw)
			var down := -rad_to_deg(_rig.global_rotation.x)
			_check(got.cut == 0 and got.frame.size.y < LARGEST and _rig._arm > 5.0 and down <= 50.0 and fastest[0] <= 120.0, "wall behind: %.0f %% of the height, arm %.1f m, %.0f down, turned at most %.0f degrees/s" % [got.frame.size.y * 100.0, _rig._arm, down, fastest[0]])
		else:
			_check(_rig.yaw == 0.0 and got.cut == 0 and got.frame.size.y <= 0.45 and _rig._arm >= 3.0, "wall behind, %s: no turning, whole animal all the same (cut in %d pictures), arm %.1f m, %.0f %% of the height" % [look, got.cut, _rig._arm, got.frame.size.y * 100.0])
	Game.save.cam_assist = true
	wall.free()
	# Pictures of 0.4 s real time while the engine only counts an eighth: the intro has to end soon.
	if not _real:
		_rig._landmark = Vector3(0, 30, -90)
		_rig._intro = 1.0
		_rig._intro_wait = RigScript.INTRO_HOLD
		_rig._intro_time = RigScript.INTRO_EASE
		_rig._intro_frames = 0
		var pictures := 0
		while _rig.is_intro_running() and pictures < 200:
			_rig._last_usec = Time.get_ticks_usec() - 400000
			_rig._process(0.05)
			pictures += 1
		_check(pictures <= 12, "level intro at 2.5 pictures per second: over after %d pictures" % pictures)
	await _close()
