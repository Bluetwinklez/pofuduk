extends Node
## The ghost of the best run (scripts/things/ghost.gd): recording and playing back, which run is
## kept, damaged files, pause, game speed, the setting, deletion. Uses only the test save.
## With a window also what it costs and how it looks:
## bash tools_g.sh --rendering-driver opengl3_angle --resolution 844x390 --quit-after 20000 res://tests/w_ghost.tscn [-- C:/some/folder]

const Ghost := preload("res://scripts/things/ghost.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const MOVES := ["move_left", "move_right", "move_forward", "move_back", "jump", "attack", "roll"]
const RUN_SECONDS := 9.0

var _fails := 0
var _folder := ""
var _main: Node3D
var _ghost: MeshInstance3D
## Level clock -> where the player was, one entry per frame.
var _track: Array[Array] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 10  # after the ghost
	var args := OS.get_cmdline_user_args()
	_folder = args[0] if args.size() > 0 else ""
	if _folder != "":
		DirAccess.make_dir_recursive_absolute(_folder)
	_ghost = Game.ghost
	var saved := Game.save.duplicate(true)
	var kept := _read_all()
	_check(not _ghost.keep_files, "tests keep no recordings unless they want to")
	_ghost.keep_files = true
	Game.erase_save_files()
	Game.save.merge({"quality": 1, "game_speed": 0, "hat": "", "face": "", "neck": "", "back": "", "character": "fox",
		"level": "meadow", "levels": {}, "ghost": true, "reduce_motion": false, "music": 0.0, "sound": 0.0}, true)
	Game.in_hub = false
	if DisplayServer.get_name() == "headless":
		_test_meshes()
		_test_files()
		await _test_run()
		await _test_not_better()
		await _test_room_best()
		await _test_arena_ghost()
		await _test_pause_and_speed()
		await _test_respawn_and_help()
		await _test_nowhere_else()
		await _test_damaged_in_play()
		await _test_deletion()
	else:
		await _test_cost()
	await _leave()
	Game.in_hub = false
	Game.skip_title = false
	Game.reset_run()
	_ghost.keep_files = false
	Game.erase_save_files()
	Game.save = saved
	Game._unsaved = false
	Game.apply_settings()
	for file: String in kept:
		var out := FileAccess.open(file, FileAccess.WRITE)
		out.store_buffer(kept[file])
		out.close()  # a temporary stays open for a while, its last bytes are not on disk yet
	_check(_read_all() == kept, "the files are as they were")
	print("RESULT w_ghost: ", "ok" if _fails == 0 else "FAIL (%d)" % _fails)
	get_tree().quit(mini(_fails, 1))


func _check(ok: bool, what: String) -> void:
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		_fails += 1


## The test save, its copies and the recordings beside it.
func _read_all() -> Dictionary:
	var out := {}
	# Other test sessions may keep numbered saves in the same directory.
	var save := Game.SAVE_PATH.get_file()
	var recordings := save.get_basename() + "_ghost_"
	for file in DirAccess.get_files_at("user://"):
		if file == save or file.begins_with(save + ".") or file.begins_with(recordings):
			out["user://" + file] = FileAccess.get_file_as_bytes("user://" + file)
	return out


func _process(_delta: float) -> void:
	if Game.is_playing() and is_instance_valid(Game.player):
		_track.append([Game.time, Game.player.get_global_transform_interpolated()])


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _leave() -> void:
	for action: String in MOVES:
		Input.action_release(action)
	if _main:
		_main.queue_free()
		_main = null
		await _frames(3)


func _start(playing := true) -> void:
	await _leave()
	_track.clear()
	Game.skip_title = playing
	_main = load("res://main.tscn").instantiate()
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_main)


## Back and forth on the first island, with jumps, rolls and dives.
func _play(seconds: float) -> void:
	while Game.time < seconds:
		var t: float = Game.time
		for action: String in MOVES:
			Input.action_release(action)
		Input.action_press("move_forward" if fmod(t, 2.0) < 1.0 else "move_back", 0.8)
		Input.action_press("move_left" if fmod(t, 3.0) < 1.5 else "move_right", 0.5)
		if fmod(t, 1.4) < 0.3:
			Input.action_press("jump")
		if (t > 2.5 and t < 2.7) or (t > 5.7 and t < 5.8):  # on the ground a roll, in the air a pound
			Input.action_press("roll")
		if t > 4.35 and t < 4.5:
			Input.action_press("attack")
		await get_tree().process_frame
	for action: String in MOVES:
		Input.action_release(action)


func _place_at(track: Array, time: float) -> Transform3D:
	for i in range(1, track.size()):
		if track[i][0] >= time:
			var span: float = track[i][0] - track[i - 1][0]
			return (track[i - 1][1] as Transform3D).interpolate_with(track[i][1], (time - track[i - 1][0]) / maxf(span, 0.00001))
	return track[-1][1]


func _make_run(count: int, time := 5.0) -> Dictionary:
	var data := PackedByteArray()
	data.resize(count * Ghost.SAMPLE_BYTES)
	for i in count:
		data.encode_s16(i * Ghost.SAMPLE_BYTES, i * 10)
	return {"animal": "penguin", "time": time, "origin": Vector3(1, 2, 3), "data": data}


# --- Without a level ---

func _test_meshes() -> void:
	print("[meshes]")
	for entry in Game.CHARACTERS:
		PlayerModel.build(entry.id).free()  # already there in the game
		var began := Time.get_ticks_usec()
		var made: ArrayMesh = Ghost.mesh_of(entry.id)
		var took := (Time.get_ticks_usec() - began) * 0.001
		var triangles := made.get_faces().size() / 3
		var box := made.get_aabb()
		_check(made.get_surface_count() == 1 and triangles <= Ghost.MAX_TRIANGLES and triangles > 100 and box.size.y > 0.8
				and box.size.y < 1.6, "%s: %d triangles, %.2v, %.0f ms" % [entry.id, triangles, box.size, took])


func _test_files() -> void:
	print("[files]")
	var path: String = Ghost.path_of("meadow")
	var run := _make_run(100)
	_check(Ghost.write_file(path, run) and Ghost.read_file(path) == run, "written and read")
	_check(not FileAccess.file_exists(path + ".tmp"), "no temporary file left")
	var other := _make_run(50, 4.0)
	_check(Ghost.write_file(path, other) and Ghost.read_file(path) == other, "written over the old one")
	_check(Ghost.write_file(path, run, false) and Ghost.read_file(path) == run, "written in place, as on the web")
	var longest := _make_run(Ghost.MAX_SAMPLES)
	longest.wear = {"head": "cap", "face": "glasses", "neck": "bowtie", "back": "cape"}
	_check(Ghost.pack(longest).size() == Ghost.MAX_BYTES and Ghost.unpack(Ghost.pack(longest)) == longest,
			"the longest run has %d bytes, three minutes have %d" % [Ghost.MAX_BYTES, Ghost.pack(_make_run(1800)).size()])
	# A folder where the temporary file has to go: the old recording stays.
	DirAccess.make_dir_absolute(path + ".tmp")
	_check(not Ghost.write_file(path, other) and Ghost.read_file(path) == run, "a failed write leaves the old one")
	DirAccess.remove_absolute(path + ".tmp")
	for damaged: Array in _damaged(run):
		_put(path, damaged[1])
		_check(Ghost.read_file(path).is_empty(), damaged[0])
	DirAccess.remove_absolute(path)
	_check(Ghost.read_file(path).is_empty(), "missing")


func _damaged(run: Dictionary) -> Array[Array]:
	var good: PackedByteArray = Ghost.pack(run)
	var version := good.duplicate()
	version[4] = 3
	var flipped := good.duplicate()
	flipped[200] ^= 4
	var huge := good.duplicate()
	huge.resize(5000000)
	return [["empty", PackedByteArray()], ["ten bytes", good.slice(0, 10)], ["only the head", good.slice(0, Ghost.HEAD_BYTES)],
		["cut off", good.slice(0, good.size() / 2)], ["one byte short", good.slice(0, -1)], ["other version", version],
		["one bit wrong", flipped], ["something else", "{\"bank\": 5}".repeat(50).to_utf8_buffer()], ["huge", huge]]


func _put(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


# --- In the level ---

func _test_run() -> void:
	print("[record and play]")
	await _start()
	_check(not _ghost._shown, "no ghost without a best run")
	await _play(RUN_SECONDS)
	_check(not _ghost.visible, "nor later in that run")
	Game.complete_level()
	var first := _track.duplicate()
	var path: String = Ghost.path_of("meadow")
	var run: Dictionary = Ghost.read_file(path)
	_check(not run.is_empty() and is_equal_approx(run.time, Game.save.best_time) and run.animal == "fox", "new best time: stored")
	if run.is_empty():
		return
	print("      %d samples, %d bytes" % [Ghost._count(run.data), FileAccess.get_file_as_bytes(path).size()])
	var worst := 0.0
	var sum := 0.0
	var turned := 0.0
	var where := ""
	for entry: Array in first:
		var now: Dictionary = Ghost.at_time(run, entry[0])
		var off: float = now.place.distance_to(entry[1].origin)
		if off > worst:
			worst = off
			where = "%.2f s, pose %d" % [entry[0], now.pose]
		sum += off
		turned += absf(angle_difference(now.yaw, entry[1].basis.get_euler().y))
	# A dive or pound changes the speed by up to 24 m/s at once: between two samples that is 0.6 m.
	_check(worst < 0.6 and sum / first.size() < 0.05, "place: %.3f m off at most (%s), %.3f m on average" % [worst, where, sum / first.size()])
	_check(turned / first.size() < 0.1, "facing: %.3f rad off on average" % (turned / first.size()))
	var poses := {}
	for i in Ghost._count(run.data):
		poses[run.data[i * Ghost.SAMPLE_BYTES + 7]] = true
	_check(poses.has(Ghost.Pose.GROUND) and poses.has(Ghost.Pose.AIR) and poses.has(Ghost.Pose.ROLL), "poses: %s" % [poses.keys()])

	# The next run: the player stands still, the ghost runs. Read from the file, as after a new start.
	_ghost.forget()
	await _start()
	_check(_ghost._shown, "a ghost in the next run")
	var seen := 0
	var wrong := 0.0
	var step := 0.0
	var before := Vector3.INF
	while Game.time < RUN_SECONDS - 0.2:
		await get_tree().process_frame
		var middle: Vector3 = _ghost.global_transform * Vector3(0, Ghost.HEIGHT * 0.5, 0)
		var real := _place_at(first, Game.time).origin
		wrong = maxf(wrong, Vector2(middle.x - real.x, middle.z - real.z).length())
		if before != Vector3.INF:
			step = maxf(step, middle.distance_to(before))
		before = middle
		if _ghost.visible and _ghost._strength > 0.5:
			seen += 1
	_check(wrong < 0.3, "in time with the clock: %.3f m off at most" % wrong)
	_check(step < 0.6, "moves smoothly: %.2f m in a frame at most" % step)
	_check(seen > 60, "seen in %d frames" % seen)
	_check(Game.coins == 0 or Game.player.velocity.length() < 8.0, "the player is left alone")
	_check(_ghost.find_children("*", "", true, false).is_empty() and _ghost.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"nothing but a picture without a shadow")
	_check(Ghost.clearness(Vector3.ZERO, Vector3(0.5, 0, 0), Vector3(0, 3, 6)) == 0.0
			and Ghost.clearness(Vector3(0, 1.5, 3), Vector3.ZERO, Vector3(0, 3, 6)) == 0.0
			and Ghost.clearness(Vector3(0, 0, -5), Vector3.ZERO, Vector3(0, 3, 6)) == 1.0,
			"gone near the player and before the camera, there ahead")
	# Setting.
	await _play(RUN_SECONDS - 0.1)
	Game.set_setting("ghost", false)
	await _frames(2)
	_check(not _ghost.visible, "setting off: gone at once")
	Game.save.ghost = true
	Game._load()
	_check(Game.save.ghost == false, "the setting is saved")
	Game.set_setting("ghost", true)
	# After its end it goes.
	await _play(RUN_SECONDS + 1.0)
	_check(not _ghost.visible, "gone after its run")


func _test_not_better() -> void:
	print("[which run is kept]")
	var path: String = Ghost.path_of("meadow")
	var old := FileAccess.get_file_as_bytes(path)
	Game.complete_level()  # the run of the last test, slower
	_check(FileAccess.get_file_as_bytes(path) == old, "a slower run changes nothing")
	await _start()
	await _play(4.0)
	Game.complete_level()
	var run: Dictionary = Ghost.read_file(path)
	_check(not run.is_empty() and run.time < 4.2 and is_equal_approx(run.time, Game.save.best_time), "a faster one replaces it")
	await _start()
	_check(_ghost._shown and is_equal_approx(_ghost._best.time, run.time), "and runs next time")
	# A save that knows another best time, for example from its backup.
	Game.save.levels.meadow.best_time = 3.0
	await _start()
	_check(not _ghost._shown, "a recording of another time is not shown")
	Game.save.levels.meadow.best_time = run.time
	# A clock that leaps, a run that is too long.
	await _start()
	await _play(0.5)
	Game.time = 1.9
	await _frames(3)
	Game.complete_level()
	_check(not FileAccess.file_exists(path), "a best run without a recording: no old ghost either")
	await _start()
	_ghost._data.resize(Ghost.MAX_SAMPLES * Ghost.SAMPLE_BYTES)
	Game.time = Ghost.MAX_SAMPLES * Ghost.STEP
	_ghost._clock = Game.time
	await _frames(10)
	_check(not _ghost._recording and _ghost._data.size() == Ghost.MAX_SAMPLES * Ghost.SAMPLE_BYTES, "the length is limited")


func _test_room_best() -> void:
	await _best_run(5.0)
	var path := Ghost.path_of("meadow")
	var old := FileAccess.get_file_as_bytes(path)
	var solo: float = Game.save.best_time
	_check(not Game.save.levels.meadow.has("ghost_time"), "legacy record uses the personal best")
	await _start()
	Game.room_active = true
	await _play(2.0)
	Game.complete_level()
	Game.room_active = false
	var room_time: float = Game.save.best_time
	Game._load()
	_ghost.forget()
	await _start()
	_check(room_time < solo and is_equal_approx(Game.save.best_time, room_time) and _ghost._shown and
		is_equal_approx(_ghost._best.time, solo) and FileAccess.get_file_as_bytes(path) == old,
		"room record preserves the solo ghost across a save reload")
	await _play(3.0)
	Game.complete_level()
	_ghost.forget()
	await _start()
	_check(is_equal_approx(Game.save.best_time, room_time) and _ghost._shown and _ghost._best.time < solo and
		_ghost._best.time > room_time, "a faster solo run replaces the ghost while the room record stands")


func _test_arena_ghost() -> void:
	var saved := Game.save.duplicate(true)
	for level: String in ["snow", "sky"]:
		Game.save.level = level
		Game.save.levels[level] = {"best_time": 1.0, "done": true}
		Game.save.character = "cat"
		Game.save.coats = {"cat": true}
		var path := Ghost.path_of(level)
		await _start()
		await _frames(3)
		Game.toggle_coat("cat")
		Game.set_character("fox")
		Game.time = 12.0
		Game.complete_level()
		var recorded := Ghost.read_file(path)
		_check(recorded.get("animal") == "cat" and recorded.get("alternate") == true and \
			Game.level_record(level).best_time == 1.0, level + " records the starting coat on its own route")
		_ghost.forget()
		await _start()
		await _frames(3)
		_check(_ghost._shown and _ghost._mesh_coat, level + " replays the recorded coat")
		Game.time = 15.0
		Game.complete_level()
		_check(Ghost.read_file(path) == recorded, level + " ignores a slower arena run")
		Game.brave = true
		await _start()
		_check(not _ghost._shown and not _ghost._recording, level + " hides the ghost in brave mode")
		Game.time = 4.0
		Game.complete_level()
		Game.brave = false
		Game.room_active = true
		await _start()
		_check(not _ghost._shown and not _ghost._recording, level + " hides the ghost in a room")
		Game.time = 3.0
		Game.complete_level()
		Game.room_active = false
		_check(Ghost.read_file(path) == recorded, level + " room and brave runs preserve the arena file")
		await _start()
		_ghost._suspend_run()
		Game.time = 2.0
		Game.complete_level()
		_check(Ghost.read_file(path) == recorded, level + " interrupted run leaves the arena file intact")
		await _start()
		Game.time = 7.0
		Game.complete_level()
		_check(Ghost.read_file(path).get("time") == 7.0, level + " faster solo run replaces the arena file")
		await _start()
		Game.assisted = true
		Game.time = 5.0
		Game.complete_level()
		_check(Ghost.read_file(path).get("time") == 7.0, level + " assisted run leaves the arena file intact")
		Ghost._remove(path)
	await _leave()
	Game.save = saved
	_ghost.forget()


func _best_run(seconds: float, during := Callable()) -> void:
	Game.save.levels = {}
	await _start()
	await _play(seconds * 0.5)
	if during.is_valid():
		during.call()
	await _play(seconds)
	Game.complete_level()


func _test_pause_and_speed() -> void:
	print("[pause and speed]")
	await _best_run(6.0)
	await _start()
	while Game.time < 2.5:
		await get_tree().process_frame
	Game.set_paused(true)
	await _frames(2)
	var place := _ghost.global_transform
	var clock: float = Game.time
	await _frames(40)
	_check(_ghost.global_transform == place and Game.time == clock, "stands still in the pause")
	Game.set_paused(false)
	await _frames(20)
	_check(_ghost.global_transform != place and _ghost._shown and Ghost._count(_ghost._data) > 20, "goes on after it, the recording too")
	Game.set_setting("game_speed", 2)
	var from: float = Game.time
	var frames := 0
	var wrong := 0.0
	while frames < 60:
		await get_tree().process_frame
		frames += 1
		var middle: Vector3 = _ghost.global_transform * Vector3(0, Ghost.HEIGHT * 0.5, 0)
		var now: Dictionary = Ghost.at_time(_ghost._best, Game.time)
		wrong = maxf(wrong, Vector2(middle.x - now.place.x, middle.z - now.place.z).length())
	_check(absf(Game.time - from - 0.7) < 0.05 and wrong < 0.01, "70 %% speed: %.2f s of the clock in 1 s" % (Game.time - from))
	# A slow run counts for the best time, so it counts here.
	Game.save.levels = {}
	await _start()
	await _play(3.0)
	Game.complete_level()
	var run: Dictionary = Ghost.read_file(Ghost.path_of("meadow"))
	_check(not run.is_empty() and absi(Ghost._count(run.data) - 31) <= 1, "recorded at 70 %% speed: %d samples in 3 s" % Ghost._count(run.get("data", PackedByteArray())))
	Game.set_setting("game_speed", 0)


func _test_respawn_and_help() -> void:
	print("[respawn, skipped checkpoint]")
	await _best_run(5.0, func() -> void:
		Game.checkpoint.origin += Vector3(0, 0.5, 2.0)
		Game.fall_out())
	var run: Dictionary = Ghost.read_file(Ghost.path_of("meadow"))
	_check(not run.is_empty() and is_equal_approx(run.time, Game.save.best_time), "a run with a fall counts, as its time does")
	var cuts := 0
	for i in Ghost._count(run.data):
		cuts += int(run.data[i * Ghost.SAMPLE_BYTES + 7] >= Ghost.CUT)
	_check(cuts == 1, "one jump of place")
	var between := 0
	for i in range(0, 5000):
		var now: Dictionary = Ghost.at_time(run, i * 0.001)
		var nearest := INF
		for entry in _track:
			if absf(entry[0] - i * 0.001) < 0.12:
				nearest = minf(nearest, now.place.distance_to(entry[1].origin))
		between += int(nearest > 0.35)
	_check(between == 0, "nothing in between (%d)" % between)
	await _best_run(5.0, func() -> void:
		Game.falls = Game.SKIP_FALLS
		Game.accept_assist())
	_check(Game.assisted and Game.save.best_time == 0.0 and Ghost.read_file(Ghost.path_of("meadow")) == run,
			"a run with a skipped checkpoint keeps best_time and ghost untouched")
	# The next tests need a saved best run again.
	await _best_run(5.0)


func _test_nowhere_else() -> void:
	print("[title, village, other level]")
	await _start(false)
	await _frames(30)
	_check(Game.state == Game.State.TITLE and not _ghost.visible, "not on the title screen")
	Game.start_level()
	await _frames(5)
	_check(_ghost._shown, "but after Play")
	Game.save.level = "snow"
	await _start()
	await _frames(30)
	_check(not _ghost._shown and not _ghost.visible, "not in a level without a best run")
	Game.in_hub = true
	Game.save.level = "meadow"
	await _start()
	await _frames(60)
	_check(Game.is_playing() and not _ghost._shown and not _ghost._recording and not _ghost.visible, "not in the village")
	Game.in_hub = false


func _test_damaged_in_play() -> void:
	print("[damaged file in play]")
	var path: String = Ghost.path_of("meadow")
	var good := FileAccess.get_file_as_bytes(path)
	var record: Dictionary = Game.save.levels.duplicate(true)
	for damaged: Array in _damaged(Ghost.unpack(good)).slice(3, 9):
		_put(path, damaged[1])
		_ghost.forget()
		await _start()
		await _frames(3)
		_check(not _ghost._shown and Game.is_playing() and Game.save.levels == record, "%s: no ghost, the save is unharmed" % damaged[0])
	_put(path, good)


func _test_deletion() -> void:
	print("[deletion]")
	await _start()
	_check(_ghost._shown, "a ghost before it")
	var real := "user://pofuduk_save_ghost_w_test.bin"
	_put(real, PackedByteArray([1]))
	_put(Ghost.path_of("snow"), PackedByteArray([1]))
	_put(Ghost.path_of("snow") + ".tmp", PackedByteArray([1]))
	Game.erase_save_files()
	_check(_read_all().is_empty(), "the save and all recordings are gone")
	_check(FileAccess.file_exists(real), "those of the real save are not touched")
	DirAccess.remove_absolute(real)
	await _frames(3)
	_check(not _ghost.visible, "and the one on screen")
	await _start()
	_check(not _ghost._shown, "it does not come back")


# --- With a window ---

## Draw calls and triangles with and without it, on the way of each level.
func _test_cost() -> void:
	print("[cost and pictures]")
	await _start(false)
	await _frames(20)
	for language: String in ["tr", "en"]:
		Game.set_setting("language", language)
		_main.get_node("Hud")._open_overlay("settings")
		_main.get_node("Hud").settings_view.show_row("ghost")
		await _frames(40)
		await _measure("settings_" + language)
	for level: String in ["forest", "meadow", "snow", "desert", "sky", "lantern", "cave", "palm"]:
		Game.save.level = level
		Game.save.character = {"forest": "rabbit", "meadow": "fox", "snow": "penguin", "desert": "cat", "sky": "frog"}.get(level, "chick")
		Game.save.levels = {}
		await _start()
		await _frames(120)
		# A straight way ahead of the player, over the ground it stands on.
		var ahead: Vector3 = -Game.player.global_basis.z
		var side: Vector3 = Game.player.global_basis.x
		var data := PackedByteArray()
		data.resize(3000 * Ghost.SAMPLE_BYTES)
		for i in 3000:
			var units := ((ahead * 4.6 + side * 1.6) * Ghost.UNITS).round()
			for axis in 3:
				data.encode_s16(i * Ghost.SAMPLE_BYTES + axis * 2, int(units[axis]))
			data[i * Ghost.SAMPLE_BYTES + 6] = posmod(roundi((Game.player.rotation.y - 0.6) / TAU * 256.0), 256)
		_ghost._best = {"animal": Game.save.character, "time": 300.0, "origin": Game.player.global_position, "data": data}
		_ghost._best_level = level
		_ghost._shown = true
		await _frames(60)
		Game.set_paused(true)
		_main.get_node("Hud").visible = false
		await _frames(4)
		var with := await _measure(level)
		_check(_ghost.visible and _ghost._strength > 0.9, "%s: seen" % level)
		_ghost.set_process(false)
		_ghost.visible = false
		await _frames(4)
		var without := await _measure("")
		_ghost.set_process(true)
		var more := with - without
		_check(more.x > 0 and more.x <= Ghost.MAX_TRIANGLES and more.y == 1, "%s: %d triangles and %d draw calls more (%d, %d)" % [level, more.x, more.y, with.x, with.y])
		Game.set_paused(false)


func _measure(picture: String) -> Vector2i:
	await RenderingServer.frame_post_draw
	if picture != "" and _folder != "":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_folder, picture])
	return Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
