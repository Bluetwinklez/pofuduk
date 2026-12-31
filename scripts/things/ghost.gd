extends MeshInstance3D
## The ghost: a see-through copy of the animal that runs the player's own best run of a level.
## Child of the Game autoload, which makes it. It records every run (place, facing and a simple pose
## RATE times per second of the level clock) and keeps the recording when Game says that the run is
## a new solo best time for the route. In the next run of that level
## it follows the level clock, and so stops in the pause and slows down with the game speed.
## It is only a picture: no body, no shadow, no sound. One draw call, at most MAX_TRIANGLES.
##
## A recording has a file of its own per level next to the save, see path_of(). A file that is
## missing, damaged, too big or of another version is the same as no ghost. Routes with a new
## boss keep their own ghost times alongside the older level records. The save is never touched.

const SHADER := preload("res://shaders/ghost.gdshader")
const PlayerModel := preload("res://scripts/player_model.gd")
const BOSS_ROUTES: Array[String] = ["snow", "sky"]

const RATE := 10
const STEP := 1.0 / RATE
## A longer run is not recorded: 15 minutes, 72 KB.
const MAX_SAMPLES := 15 * 60 * RATE
## The file: MAGIC, VERSION, RATE, number of samples (u16), time of the run (f64), the animal's id
## (ANIMAL_BYTES), first place (3 x f32), MD5 of everything after itself and before itself; then per
## sample x, y, z from the first place (s16, in UNITS per metre), facing (u8) and pose (u8).
## Version 2 adds four outfit bytes between the first place and the checksum.
## Version 3 uses the final reserved animal byte for the alternate-colour flag.
const MAGIC := 0x4F484750  # "PGHO"
const VERSION := 2
const COAT_VERSION := 3
const PLAIN_VERSION := 1
const WEAR_BYTES := 4
const ANIMAL_BYTES := 16
const HEAD_BYTES := 44
const HASH_BYTES := 16
const SAMPLE_BYTES := 8
const MAX_BYTES := HEAD_BYTES + WEAR_BYTES + HASH_BYTES + MAX_SAMPLES * SAMPLE_BYTES
const UNITS := 64.0

enum Pose { GROUND, AIR, ROLL, FLAT, POUND, HANG, STRIKE, HURT }
const POSE_BITS := 7
## Set on a sample that the player reached by a jump of place (respawn): nothing in between.
const CUT := 128
const CUT_DISTANCE := 5.0
## The clock never moves this far in one frame: such a run is not a real one.
const MAX_LEAP := 1.0

const MAX_TRIANGLES := 240
## Size of the cells in which the points of an animal become one, see mesh_of().
const CELLS := {"chick": 0.206, "cat": 0.2592, "rabbit": 0.2403, "frog": 0.1905, "fox": 0.24, "penguin": 0.206,
	"raccoon": 0.21, "crocodile": 0.22}
const COAT_TINTS := {"chick": Color("ffad7d"), "cat": Color("777bb8"), "rabbit": Color("fc96b5"),
	"frog": Color("66a8f5"), "fox": Color("dfedff"), "penguin": Color("aaaab9")}
## Ears are thin: smaller cells, or they would be gone.
const EAR_CELL := 0.55
const HEIGHT := 1.1
## Nearer than this to the line from the camera to the player it is gone, farther it is all there.
const NEAR := 1.3
const FULL := 3.6
const FADE_SECONDS := 0.4
## At the start it is drawn unseen for a moment, so that its shader is ready.
const WARM_SECONDS := 0.5

static var _meshes := {}

## Tests of other things leave no recordings behind.
var keep_files := not Game._is_test_run()

var _material := ShaderMaterial.new()
var _strength := 0.0
# The run that is recorded. _clock is the level clock of the last frame.
var _recording := false
var _solo_run := false
var _clock := 0.0
var _origin := Vector3.ZERO
var _data := PackedByteArray()
var _last_place := Vector3.ZERO
var _last_yaw := 0.0
var _jumped := false
# The run that is shown: {animal, time, origin, data}, empty = none. _best_level: whose it is.
var _best := {}
var _best_level := ""
var _shown := false
var _pitch := 0.0
var _stride := 0.0
var _recorded_wear: Dictionary = {}
var _recorded_animal := ""
var _recorded_coat := false
var _mesh_wear: Dictionary = {}
var _mesh_coat := false
var _size := 1.0


func _ready() -> void:
	name = "Ghost"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_material.shader = SHADER
	material_override = _material
	visible = false
	Game.state_changed.connect(_on_state_changed)
	Game.level_completed.connect(_on_level_completed)
	Game.respawn_requested.connect(func(_xform: Transform3D) -> void: _jumped = true)


func _on_state_changed(state: int) -> void:
	# Back from the pause the clock is not at the start.
	if state == Game.State.PLAYING and Game.time <= 0.0:
		_begin()


func _begin() -> void:
	_suspend_run()
	if Game.room_active or Game.brave or Game.in_hub or not is_instance_valid(Game.player) or not Game.player.is_inside_tree():
		return
	_solo_run = true
	# Only the real player has moves to record.
	_recording = "move" in Game.player
	_recorded_wear = Game.worn()
	_recorded_animal = Game.character_id()
	_recorded_coat = Game.has_coat(_recorded_animal)
	_clock = 0.0
	_data = PackedByteArray()
	_jumped = false
	var place: Transform3D = Game.player.global_transform
	_origin = place.origin
	_last_place = _origin
	_last_yaw = place.basis.get_euler().y
	_add_sample(_last_place, _last_yaw, Pose.GROUND)
	_pitch = 0.0
	_stride = 0.0
	_size = 1.0
	_strength = 0.0
	_shown = _find_best(Game.level_id())


func _suspend_run() -> void:
	_solo_run = false
	_recording = false
	_shown = false
	visible = false


func _process(_delta: float) -> void:
	if Game.room_active or Game.brave or Game.in_hub:
		_suspend_run()
		return
	if Game.state == Game.State.PAUSED and visible and Game.setting("ghost") and is_instance_valid(Game.player):
		return  # it stands still, like everything else
	# While a level restarts, the old player is out of the tree for a moment.
	var playing: bool = Game.is_playing() and is_instance_valid(Game.player) and Game.player.is_inside_tree()
	if not playing:
		visible = false
		return
	var passed: float = Game.time - _clock
	if _recording:
		_record(passed)
	_clock = Game.time
	if _shown and Game.setting("ghost"):
		_show(maxf(passed, 0.0))
	else:
		visible = false


# --- Recording ---

func _record(passed: float) -> void:
	var place: Transform3D = Game.player.get_global_transform_interpolated()
	var yaw := place.basis.get_euler().y
	if passed < 0.0 or passed > MAX_LEAP:
		_recording = false
		return
	var next: float = _count(_data) * STEP
	if _jumped:
		_last_place = place.origin
		_last_yaw = yaw
	while next <= Game.time and _recording:
		var share := 1.0 if passed <= 0.0 else clampf((next - _clock) / passed, 0.0, 1.0)
		_add_sample(_last_place.lerp(place.origin, share), lerp_angle(_last_yaw, yaw, share), _pose_of(Game.player))
		next += STEP
	_last_place = place.origin
	_last_yaw = yaw


func _add_sample(place: Vector3, yaw: float, pose: int) -> void:
	var at := _data.size()
	var units := ((place - _origin) * UNITS).round()
	if _count(_data) >= MAX_SAMPLES or maxf(absf(units.x), maxf(absf(units.y), absf(units.z))) > 32767.0:
		_recording = false
		return
	if _jumped or (at > 0 and place.distance_to(_place(_origin, _data, _count(_data) - 1)) > CUT_DISTANCE):
		pose |= CUT
	_jumped = false
	_data.resize(at + SAMPLE_BYTES)
	for axis in 3:
		_data.encode_s16(at + axis * 2, int(units[axis]))
	_data[at + 6] = posmod(roundi(yaw / TAU * 256.0), 256)
	_data[at + 7] = pose


static func _pose_of(player: Node3D) -> int:
	var moves: Dictionary = player.Move
	match player.move:
		moves.ROLL: return Pose.ROLL
		moves.DIVE, moves.SLIDE: return Pose.FLAT
		moves.POUND_HANG, moves.POUND_FALL, moves.POUND_LAND: return Pose.POUND
		moves.LEDGE, moves.CLIMB: return Pose.HANG
		moves.ATTACK: return Pose.STRIKE
		moves.HURT: return Pose.HURT
	return Pose.AIR if player.is_airborne() else Pose.GROUND


func _on_level_completed(stats: Dictionary) -> void:
	var level: String = Game.level_id()
	if not _solo_run or Game.room_active or Game.brave or stats.get("brave", false) \
			or stats.get("assisted", false):
		_suspend_run()
		return
	_solo_run = false
	if level in BOSS_ROUTES:
		# The arena file is the clock for this route, even when an older route was faster.
		if not _recording or (_find_best(level) and _best.time <= float(stats.time)):
			_recording = false
			return
	elif not stats.get("new_ghost", stats.get("new_best", false)):
		_recording = false
		return
	if _recording and is_instance_valid(Game.player) and Game.player.is_inside_tree():
		var place: Transform3D = Game.player.global_transform
		_add_sample(place.origin, place.basis.get_euler().y, _pose_of(Game.player))
	else:
		_recording = false
	if level in BOSS_ROUTES and not _recording:
		return
	_best = {}
	_best_level = level
	if _recording and _count(_data) >= 2:
		_best = {"animal": _recorded_animal, "time": float(stats.time), "origin": _origin, "data": _data,
			"wear": _recorded_wear}
		if _recorded_coat:
			_best["alternate"] = true
	_recording = false
	if not keep_files:
		return
	# The old one, if there is one, is not the best run any more.
	if level in BOSS_ROUTES:
		if not _best.is_empty() and not write_file(path_of(level), _best):
			forget()
	elif _best.is_empty() or not write_file(path_of(level), _best):
		_remove(path_of(level))


# --- Files ---

static func path_of(level: String) -> String:
	var route := level + "_arena" if level in BOSS_ROUTES else level
	return "%s_ghost_%s.bin" % [Game.SAVE_PATH.get_basename(), route]


## Removes the recordings of all levels. For Game.erase_save_files().
func erase_files() -> void:
	forget()
	_suspend_run()
	var start: String = path_of("").trim_suffix(".bin")
	for file in DirAccess.get_files_at(start.get_base_dir()):
		if file.begins_with(start.get_file()):
			_remove(start.get_base_dir().path_join(file))


## The next run reads the file again.
func forget() -> void:
	_best = {}
	_best_level = ""


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Whether there is a recording of the best time on the present route.
func _find_best(level: String) -> bool:
	if level in BOSS_ROUTES:
		if _best_level != level or _best.is_empty():
			_best = read_file(path_of(level))
			_best_level = level
		return not _best.is_empty()
	var record: Dictionary = Game.level_record(level)
	var time: float = record.get("ghost_time", record.best_time)
	if time <= 0.0:
		return false
	if _best_level != level or _best.is_empty() or absf(_best.time - time) > 0.01:
		_best = read_file(path_of(level))
		_best_level = level
	return not _best.is_empty() and absf(_best.time - time) <= 0.01


## Written next to the old file, read back and only then put in its place. On the web in place, as
## the save, see Game._write_save(): there a half written file is found out by its checksum.
static func write_file(path: String, run: Dictionary, by_rename := not OS.has_feature("web")) -> bool:
	var bytes := pack(run)
	var target := path + ".tmp" if by_rename else path
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_buffer(bytes)
	file.flush()
	file.close()
	if not stored or read_file(target).is_empty():
		_remove(target)
		return false
	return not by_rename or DirAccess.rename_absolute(target, path) == OK


## The recording in a file, {} when there is none that can be used.
static func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_BYTES:
		return {}
	return unpack(file.get_buffer(file.get_length()))


static func pack(run: Dictionary) -> PackedByteArray:
	var data: PackedByteArray = run.data
	var head := PackedByteArray()
	var wear: Dictionary = run.get("wear", {})
	var alternate: bool = run.get("alternate", false) and COAT_TINTS.has(run.animal)
	var with_wear := alternate or not wear.is_empty()
	head.resize(HEAD_BYTES + WEAR_BYTES if with_wear else HEAD_BYTES)
	head.encode_u32(0, MAGIC)
	head[4] = COAT_VERSION if alternate else (VERSION if with_wear else PLAIN_VERSION)
	if with_wear:
		for i: int in Game.WEAR_SLOTS.size():
			var slot: String = Game.WEAR_SLOTS[i]
			head[HEAD_BYTES + i] = Game.wear_number(slot, wear.get(slot, ""))
	head[5] = RATE
	head.encode_u16(6, _count(data))
	head.encode_double(8, run.time)
	var animal: PackedByteArray = (run.animal as String).to_ascii_buffer()
	for i in mini(animal.size(), ANIMAL_BYTES - int(alternate)):
		head[16 + i] = animal[i]
	if alternate:
		head[16 + ANIMAL_BYTES - 1] = 1
	for axis in 3:
		head.encode_float(32 + axis * 4, run.origin[axis])
	return head + _checksum(head + data) + data


static func unpack(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < HEAD_BYTES + HASH_BYTES or bytes.size() > MAX_BYTES or bytes.decode_u32(0) != MAGIC \
			or bytes[4] not in [PLAIN_VERSION, VERSION, COAT_VERSION] or bytes[5] != RATE:
		return {}
	var head_size: int = HEAD_BYTES if bytes[4] == PLAIN_VERSION else HEAD_BYTES + WEAR_BYTES
	var start: int = head_size + HASH_BYTES
	if bytes.size() < start:
		return {}
	var data: PackedByteArray = bytes.slice(start)
	var head: PackedByteArray = bytes.slice(0, head_size)
	if data.size() != bytes.decode_u16(6) * SAMPLE_BYTES or _count(data) < 2 \
			or _checksum(head + data) != bytes.slice(head_size, start):
		return {}
	var origin := Vector3(bytes.decode_float(32), bytes.decode_float(36), bytes.decode_float(40))
	var time: float = bytes.decode_double(8)
	if not origin.is_finite() or not is_finite(time):
		return {}
	var alternate: bool = bytes[4] == COAT_VERSION
	var run: Dictionary = {"animal": bytes.slice(16, 16 + ANIMAL_BYTES - int(alternate)).get_string_from_ascii(),
		"time": time, "origin": origin, "data": data}
	if alternate:
		if bytes[16 + ANIMAL_BYTES - 1] != 1 or not COAT_TINTS.has(run.animal):
			return {}
		run["alternate"] = true
	if bytes[4] != PLAIN_VERSION:
		var wear: Dictionary = {}
		for i: int in Game.WEAR_SLOTS.size():
			var slot: String = Game.WEAR_SLOTS[i]
			wear[slot] = Game.wear_from_number(slot, head[HEAD_BYTES + i])
		run["wear"] = wear
	return run


static func _checksum(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(bytes)
	return context.finish()


static func _count(data: PackedByteArray) -> int:
	@warning_ignore("integer_division")
	return data.size() / SAMPLE_BYTES


static func _place(origin: Vector3, data: PackedByteArray, i: int) -> Vector3:
	var at := i * SAMPLE_BYTES
	return origin + Vector3(data.decode_s16(at), data.decode_s16(at + 2), data.decode_s16(at + 4)) / UNITS


# --- Playing ---

## Where a recorded run is at a time of the level clock: {place, yaw, pose, speed (over the ground),
## rise, cut (seconds since the last jump of place)}.
static func at_time(run: Dictionary, time: float) -> Dictionary:
	var data: PackedByteArray = run.data
	var last := _count(data) - 1
	var from := clampf(time / STEP, 0.0, last)
	var i := mini(int(from), last - 1)
	var share := from - i
	var next_cut := data[(i + 1) * SAMPLE_BYTES + 7] >= CUT
	if next_cut and share < 1.0:
		share = 0.0
	var a := _place(run.origin, data, i)
	var b := _place(run.origin, data, i + 1)
	var place := b if share >= 1.0 else a
	if share > 0.0 and share < 1.0:
		# A curve through the points around, but never below or far above the two it lies between.
		var before := a if i == 0 or data[i * SAMPLE_BYTES + 7] >= CUT else _place(run.origin, data, i - 1)
		var after := b if i + 2 > last or data[(i + 2) * SAMPLE_BYTES + 7] >= CUT else _place(run.origin, data, i + 2)
		place = a.cubic_interpolate(b, before, after, share)
		place.y = clampf(place.y, minf(a.y, b.y), maxf(a.y, b.y) + 0.06)
	var way := Vector3.ZERO if next_cut else (b - a) * RATE
	var cut := 1000.0
	for back in 8:
		if i - back >= 0 and data[(i - back) * SAMPLE_BYTES + 7] >= CUT:
			cut = (back + share) * STEP
			break
	return {
		"place": place,
		"yaw": lerp_angle(data[i * SAMPLE_BYTES + 6] * TAU / 256.0, data[(i + 1) * SAMPLE_BYTES + 6] * TAU / 256.0, share),
		"pose": data[(i + 1 if share >= 0.5 else i) * SAMPLE_BYTES + 7] & POSE_BITS,
		"speed": Vector2(way.x, way.z).length(), "rise": way.y, "cut": cut,
	}


## How much of it may be seen: nothing near the player or between the camera and the player.
static func clearness(place: Vector3, player: Vector3, eye: Vector3) -> float:
	var near := Geometry3D.get_closest_point_to_segment(place, player, eye)
	return smoothstep(NEAR, FULL, near.distance_to(place))


func _show(passed: float) -> void:
	var now := at_time(_best, _clock)
	var calm: bool = Game.setting("reduce_motion")
	var pitch := 0.0
	var size := 1.0
	var lift := 0.0
	var spin := false
	match now.pose:
		Pose.GROUND:
			var running := clampf(now.speed / 7.0, 0.0, 1.0)
			_stride += now.speed * passed * 2.0
			pitch = -0.16 * running
			lift = 0.0 if calm else absf(sin(_stride)) * 0.1 * running
		Pose.AIR:
			pitch = clampf(-now.rise * 0.015, -0.15, 0.2)
		Pose.ROLL:
			size = 0.62
			spin = not calm
		Pose.FLAT:
			pitch = -1.3
			size = 0.9
		Pose.POUND:
			size = 0.85
		Pose.HANG:
			pitch = 0.12
		Pose.STRIKE:
			pitch = -0.5
		Pose.HURT:
			pitch = 0.5
	var follow := 1.0 - exp(-16.0 * passed)
	if spin:
		_pitch = wrapf(_pitch - TAU * 2.6 * passed, -PI, PI)
	else:
		_pitch = lerp_angle(_pitch, pitch, follow)
	_size = lerpf(_size, size, follow)
	var wear: Dictionary = _best.get("wear", {})
	var alternate: bool = _best.get("alternate", false)
	var changed_animal: bool = mesh == null or get_meta(&"animal", "") != _best.animal
	if changed_animal or _mesh_coat != alternate:
		var tint := Color(0.86, 0.96, 1.0, 0.5)
		if alternate:
			var coat: Color = COAT_TINTS.get(_best.animal, tint)
			tint = tint.lerp(Color(coat, tint.a), 0.64)
		_material.set_shader_parameter("inside", tint)
		_mesh_coat = alternate
	if changed_animal or _mesh_wear != wear:
		mesh = mesh_of(_best.animal, wear)
		set_meta(&"animal", _best.animal)
		_mesh_wear = wear
	# Turned about its middle; the feet are at the recorded place when it stands.
	var turn := Basis(Vector3.UP, now.yaw) * Basis(Vector3.RIGHT, _pitch) * Basis.from_scale(Vector3.ONE * _size)
	var middle := Vector3.UP * HEIGHT * 0.5
	var low := lerpf(HEIGHT * 0.5, 0.42, 0.0 if spin else clampf(absf(_pitch), 0.0, 1.0)) * _size
	global_transform = Transform3D(turn, now.place + Vector3.UP * (low + lift) - turn * middle)

	var player: Vector3 = Game.player.get_global_transform_interpolated().origin
	var camera := get_viewport().get_camera_3d()
	var eye := camera.get_global_transform_interpolated().origin if camera else player
	var clear := clearness(now.place, player, eye)
	# At a respawn and at the end of its run it goes, it does not vanish.
	clear = minf(clear, clampf(now.cut / FADE_SECONDS, 0.0, 1.0))
	clear *= 1.0 - clampf((_clock - _best.time) / FADE_SECONDS, 0.0, 1.0)
	_strength = move_toward(_strength, clear, passed / FADE_SECONDS) if clear > _strength else clear
	_material.set_shader_parameter("strength", _strength)
	visible = _strength > 0.01 or _clock < WARM_SECONDS


# --- Mesh ---

## A copy of the animal with few triangles, one surface: points close together become one.
static func mesh_of(animal: String, wear: Dictionary = {}, colored_limit: int = 0) -> ArrayMesh:
	var dressed: bool = wear.values().any(func(id: Variant) -> bool: return id is String and not id.is_empty())
	if colored_limit == 0 and not dressed and _meshes.has(animal):
		return _meshes[animal]
	var parts := _parts_of(animal, wear, colored_limit > 0)
	var cell: float = CELLS.get(animal, 0.14)
	var limit := colored_limit if colored_limit > 0 else MAX_TRIANGLES
	var made: Array = _simplified(parts, cell)
	while made[Mesh.ARRAY_INDEX].size() > limit * 3:
		cell *= 1.08
		made = _simplified(parts, cell)
	var simple := _mesh_from(made)
	if colored_limit == 0 and not dressed:
		_meshes[animal] = simple
	return simple


## The pieces of a dressed animal as plain arrays, the input of _simplified().
static func _parts_of(animal: String, wear: Dictionary, colored: bool, alternate := false) -> Array[Array]:
	var dressed: bool = wear.values().any(func(id: Variant) -> bool: return id is String and not id.is_empty())
	var model: Node3D = PlayerModel.build(animal, wear, "", false, false, alternate)
	var parts: Array[Array] = []
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.name == &"Lids" or (dressed and not part.visible):
			continue
		var fit: Transform3D = part.transform
		if part.get_parent() != model:
			var parent: Node3D = part.get_parent()
			fit = parent.transform * fit
		var is_wear: bool = part.name in [&"Hat", &"Blades", &"Acc", &"NeckWear"]
		var share: float = 0.34 if is_wear else (EAR_CELL if part.name.begins_with("Ear") else 1.0)
		for surface: int in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = fit * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var order := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				order = arrays[Mesh.ARRAY_INDEX]
			if order.is_empty():
				order = PackedInt32Array(range(points.size()))
			var colors := PackedColorArray()
			if colored:
				if arrays[Mesh.ARRAY_COLOR] != null:
					colors = arrays[Mesh.ARRAY_COLOR]
				else:
					var material := part.get_active_material(surface) as BaseMaterial3D
					colors.resize(points.size())
					colors.fill(material.albedo_color if material != null else Color.WHITE)
			parts.append([points, order, share, is_wear, colors])
	model.free()
	return parts


static func _mesh_from(made: Array) -> ArrayMesh:
	var simple := ArrayMesh.new()
	simple.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	return simple


static func _simplified(parts: Array[Array], cell: float) -> Array:
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	var shares := PackedInt32Array()  # how many points became one
	var colors := PackedColorArray()
	for part in parts:
		var numbers := {}  # cell -> number of its point
		var known := {}
		var became := PackedInt32Array()
		var size: float = cell * part[2]
		var source: PackedVector3Array = part[0]
		var paint: PackedColorArray = part[4]
		for index: int in source.size():
			var at: Vector3 = source[index]
			var key := Vector3i((at / size).round())
			var number: int = numbers.get(key, -1)
			if number < 0:
				number = points.size()
				numbers[key] = number
				points.append(Vector3.ZERO)
				shares.append(0)
				if not paint.is_empty():
					colors.append(Color(0, 0, 0, 0))
			points[number] += at
			if not paint.is_empty():
				colors[number] += paint[index]
			shares[number] += 1
			became.append(number)
		var corners: PackedInt32Array = part[1]
		var first: int = order.size()
		for i in range(0, corners.size(), 3):
			var a := became[corners[i]]
			var b := became[corners[i + 1]]
			var c := became[corners[i + 2]]
			if a == b or b == c or a == c:
				continue
			# The same triangle always starts at its lowest number.
			var face := Vector3i(a, b, c)
			if b < a and b < c:
				face = Vector3i(b, c, a)
			elif c < a and c < b:
				face = Vector3i(c, a, b)
			if not known.has(face):
				known[face] = true
				order.append(a)
				order.append(b)
				order.append(c)
		if bool(part[3]) and order.size() == first:
			# Very thin pieces can collapse into a line on the coarse animal grid.
			var before := points.size()
			_keep_wear_face(source, corners, points, shares, order)
			if not paint.is_empty():
				for index: int in range(before, points.size()):
					colors.append(paint[0])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in points.size():
		points[i] /= shares[i]
		if not colors.is_empty():
			colors[i] /= float(shares[i])
	for i in range(0, order.size(), 3):
		var a := points[order[i]]
		var out := (points[order[i + 2]] - a).cross(points[order[i + 1]] - a)
		for k in 3:
			normals[order[i + k]] += out
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = order
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	return arrays


static func _keep_wear_face(source: PackedVector3Array, corners: PackedInt32Array,
		points: PackedVector3Array, shares: PackedInt32Array, order: PackedInt32Array) -> void:
	var best: int = 0
	var area: float = 0.0
	for i: int in range(0, corners.size(), 3):
		var at: Vector3 = source[corners[i]]
		var size_sq: float = (source[corners[i + 1]] - at).cross(source[corners[i + 2]] - at).length_squared()
		if size_sq > area:
			best = i
			area = size_sq
	if area > 0.0:
		for i: int in range(best, best + 3):
			order.append(points.size())
			points.append(source[corners[i]])
			shares.append(1)
