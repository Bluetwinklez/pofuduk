extends MeshInstance3D
## A purely visual guest. Feed it a sample from net_room.gd each rendered frame.

const Ghost := preload("res://scripts/things/ghost.gd")
const Names := preload("res://scripts/net/net_names.gd")
const PlayerModel := preload("res://scripts/player_model.gd")
const SHADER := preload("res://shaders/room_guest.gdshader")
const MAX_TRIANGLES := 700
const CACHE_SIZE := 12
static var _outfits: Dictionary[String, ArrayMesh] = {}

var _material := ShaderMaterial.new()
var _pitch := 0.0
var _size := 1.0
var _stride := 0.0
var _last_snap := -1
var _triangles := 0
var _emote := -1
var _emote_until := 0
var _parts: Array[Array] = []
var _cell := 0.0
var _warmed := 0


func _init() -> void:
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.shader = SHADER
	material_override = _material


## Optional locally baked outfit geometry is in animal coordinates, including its fit.
## Returns false if an extra mesh did not fit. Unknown appearances use the chick.
## A four-slot dictionary uses the same fitted visuals as a local ghost.
func set_appearance(animal: int, outfit: Variant = null) -> bool:
	var wear: Dictionary = outfit if outfit is Dictionary else {}
	while not prepare_step(animal, wear):
		pass
	var base: ArrayMesh = mesh
	if outfit == null or outfit is Dictionary:
		return true
	if not outfit is ArrayMesh:
		return false
	var merged: ArrayMesh = _merge_outfit(base, outfit)
	if merged == null:
		return false
	mesh = merged
	_triangles = floori(merged.surface_get_array_index_len(0) / 3.0)
	return true


## One slice of the work for a new outfit, so that no frame has all of it: first the pieces of
## the animal, then one try of the simplification per call. True when the mesh is there.
func prepare_step(animal: int, wear: Dictionary) -> bool:
	animal = Names.known_appearance(animal)
	var id := Names.animal_id(animal)
	var alternate := animal >= Names.FIRST_COAT
	var key := str(animal)
	for slot: String in Game.WEAR_SLOTS:
		key += "|" + str(wear.get(slot, ""))
	if not _outfits.has(key):
		# The meshes of pieces never seen before are made one per call; PlayerModel keeps them.
		while _warmed <= Game.WEAR_SLOTS.size():
			var slot: String = Game.WEAR_SLOTS[_warmed - 1] if _warmed > 0 else ""
			_warmed += 1
			var piece := str(wear.get(slot, ""))
			if slot.is_empty() or not piece.is_empty():
				PlayerModel.build(id, {} if slot.is_empty() else {slot: piece}, "", false, false, alternate).free()
				return false
		if _parts.is_empty():
			_parts = Ghost._parts_of(id, wear, true, alternate)
			_cell = Ghost.CELLS.get(id, 0.14)
			return false
		var made: Array = Ghost._simplified(_parts, _cell)
		if made[Mesh.ARRAY_INDEX].size() > MAX_TRIANGLES * 3:
			_cell *= 1.08
			return false
		if _outfits.size() >= CACHE_SIZE:
			_outfits.erase(_outfits.keys()[0])
		_outfits[key] = Ghost._mesh_from(made)
	_parts.clear()
	_warmed = 0
	_wear_mesh(id, _outfits[key])
	return true


func _wear_mesh(id: String, base: ArrayMesh) -> void:
	mesh = base
	_triangles = floori(base.surface_get_array_index_len(0) / 3.0)
	var face: Dictionary = PlayerModel.FACES[id]
	_material.set_shader_parameter("eye_at", face.at)
	_material.set_shader_parameter("lid", face.lid)


func triangle_cost() -> int:
	return _triangles


func emote(id: int) -> void:
	if id in range(8):
		_emote = id
		_emote_until = Time.get_ticks_msec() + 1500


## P14 supplies the scene's remaining draw/triangle budget through allowed.
func present(sample: Dictionary, elapsed: float, calm: bool, allowed: bool = true) -> void:
	if not allowed or mesh == null or sample.is_empty() or not is_inside_tree() or sample.opacity <= 0.01:
		visible = false
		_last_snap = -1
		return
	var step := clampf(elapsed, 0.0, 0.1)
	var pitch := 0.0
	var size := 1.0
	var lift := 0.0
	var spin := false
	var snapped: bool = sample.snap_ms != _last_snap
	if snapped:
		_stride = 0.0
		_last_snap = sample.snap_ms
	# Same pose IDs and whole-body motion as the best-run ghost.
	match sample.pose:
		Ghost.Pose.GROUND:
			var running := clampf(sample.speed / 7.0, 0.0, 1.0)
			_stride = fposmod(_stride + sample.speed * step * 2.0, TAU)
			pitch = -0.16 * running
			lift = 0.0 if calm else absf(sin(_stride)) * 0.1 * running
		Ghost.Pose.AIR:
			pitch = clampf(-sample.rise * 0.015, -0.15, 0.2)
		Ghost.Pose.ROLL:
			size = 0.62
			spin = not calm
		Ghost.Pose.FLAT:
			pitch = -1.3
			size = 0.9
		Ghost.Pose.POUND:
			size = 0.85
		Ghost.Pose.HANG:
			pitch = 0.12
		Ghost.Pose.STRIKE:
			pitch = -0.5
		Ghost.Pose.HURT:
			pitch = 0.5
	var follow := 1.0 if snapped else 1.0 - exp(-16.0 * step)
	if spin and not snapped:
		_pitch = wrapf(_pitch - TAU * 2.6 * step, -PI, PI)
	else:
		_pitch = lerp_angle(_pitch, pitch, follow)
	_size = lerpf(_size, size, follow)
	var point: Vector3 = sample.place
	var yaw: float = sample.yaw
	var tilt_z := 0.0
	var face_emote := -1
	if bool(Game.setting("room_emotes")) and Time.get_ticks_msec() < _emote_until:
		if _emote >= 6:
			face_emote = _emote
		var share := 1.0 - float(_emote_until - Time.get_ticks_msec()) / 1500.0
		var accent := sin(share * PI)
		if calm:
			tilt_z = 0.14 * accent
		else:
			match _emote:
				0: tilt_z = sin(share * TAU * 3.0) * 0.25 * accent
				1: lift += absf(sin(share * TAU * 2.0)) * 0.35
				2: yaw += share * TAU
				3: lift -= 0.24 * accent
				4: yaw += sin(share * TAU * 3.0) * 0.45 * accent
				5: lift += sin(share * PI) * 0.42
				6: tilt_z = -0.22 * accent
				7: tilt_z = 0.22 * accent
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch) \
		* Basis(Vector3.BACK, tilt_z) * Basis.from_scale(Vector3.ONE * _size)
	var middle := Vector3.UP * Ghost.HEIGHT * 0.5
	var tilt := 0.0 if spin else clampf(absf(_pitch), 0.0, 1.0)
	var low := lerpf(Ghost.HEIGHT * 0.5, 0.42, tilt) * _size
	global_transform = Transform3D(turn, point + Vector3.UP * (low + lift) - turn * middle)
	_material.set_shader_parameter("strength", sample.opacity)
	_material.set_shader_parameter("face_emote", face_emote)
	visible = true


static func _merge_outfit(base: ArrayMesh, outfit: ArrayMesh) -> ArrayMesh:
	if outfit.get_surface_count() > MAX_TRIANGLES:
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: ArrayMesh in [base, outfit]:
		for surface: int in part.get_surface_count():
			if part.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				return null
			var arrays := part.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var order := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				order = arrays[Mesh.ARRAY_INDEX]
			var count := points.size() if order.is_empty() else order.size()
			if count % 3 != 0 or indices.size() + count > MAX_TRIANGLES * 3:
				return null
			var offset := vertices.size()
			if order.is_empty():
				for i: int in points.size():
					indices.append(offset + i)
			else:
				for index: int in order:
					indices.append(offset + index)
			vertices.append_array(points)
			if arrays[Mesh.ARRAY_COLOR] != null:
				colors.append_array(arrays[Mesh.ARRAY_COLOR])
			else:
				for i: int in points.size():
					colors.append(Color.WHITE)
			if arrays[Mesh.ARRAY_NORMAL] != null:
				normals.append_array(arrays[Mesh.ARRAY_NORMAL])
			else:
				for point: Vector3 in points:
					normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return merged
