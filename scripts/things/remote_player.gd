extends MeshInstance3D
## A purely visual guest. Feed it a sample from net_room.gd each rendered frame.

const Ghost := preload("res://scripts/things/ghost.gd")
const Names := preload("res://scripts/net/net_names.gd")
const MAX_TRIANGLES := 700
const TINTS: Array[Color] = [
	Color(1.0, 0.83, 0.33), Color(0.69, 0.76, 1.0), Color(1.0, 0.73, 0.84),
	Color(0.58, 0.88, 0.50), Color(1.0, 0.63, 0.36), Color(0.63, 0.84, 0.96),
	Color(0.75, 0.65, 0.56), Color(0.66, 0.85, 0.38),
]

var _material := ShaderMaterial.new()
var _pitch := 0.0
var _size := 1.0
var _stride := 0.0
var _last_snap := -1


func _init() -> void:
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.shader = Ghost.SHADER
	material_override = _material


## Optional locally baked outfit geometry is in animal coordinates, including its fit.
## Returns false if it had to fall back to the plain animal.
## A four-slot dictionary uses the same fitted visuals as a local ghost.
func set_appearance(animal: int, outfit: Variant = null) -> bool:
	var id := Names.animal_id(animal)
	if id.is_empty():
		return false
	var base: ArrayMesh = Ghost.mesh_of(id, outfit if outfit is Dictionary else {})
	mesh = base
	var tint: Color = Ghost.COAT_TINTS[id] if animal >= Names.FIRST_COAT else TINTS[Names.animal_index(animal)]
	_material.set_shader_parameter("inside", Color(tint, 0.90))
	_material.set_shader_parameter("edge", Color(tint.darkened(0.38), 0.96))
	if outfit == null or outfit is Dictionary:
		return true
	if not outfit is ArrayMesh:
		return false
	var merged: ArrayMesh = _merge_outfit(base, outfit)
	if merged == null:
		return false
	mesh = merged
	return true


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
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch) \
		* Basis.from_scale(Vector3.ONE * _size)
	var middle := Vector3.UP * Ghost.HEIGHT * 0.5
	var tilt := 0.0 if spin else clampf(absf(_pitch), 0.0, 1.0)
	var low := lerpf(Ghost.HEIGHT * 0.5, 0.42, tilt) * _size
	global_transform = Transform3D(turn, point + Vector3.UP * (low + lift) - turn * middle)
	_material.set_shader_parameter("strength", sample.opacity)
	visible = true


static func _merge_outfit(base: ArrayMesh, outfit: ArrayMesh) -> ArrayMesh:
	if outfit.get_surface_count() > MAX_TRIANGLES:
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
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
			if arrays[Mesh.ARRAY_NORMAL] != null:
				normals.append_array(arrays[Mesh.ARRAY_NORMAL])
			else:
				for point: Vector3 in points:
					normals.append(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return merged
