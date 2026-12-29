extends RefCounted

const Base := preload("res://scripts/level_parts.gd")
var _groups: Dictionary = {}
static var _painted: Dictionary = {}


static func plant(id: String, fallback: ArrayMesh) -> ArrayMesh:
	if _painted.has(id):
		return _painted[id] as ArrayMesh
	var mesh := Base.model("palm_" + id)
	if mesh == null:
		if id not in ["tall", "short"] or fallback == null:
			return fallback
		mesh = fallback
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var bounds := mesh.get_aabb()
	var height := maxf(bounds.size.y, 0.01)
	for i in vertices.size():
		var t := (vertices[i].y - bounds.position.y) / height
		var bend := smoothstep(0.0, 1.0, t)
		if id in ["tall", "short"]:
			bend = smoothstep(0.60, 0.88, t)
		if id == "hibiscus":
			# The imported flower has separate materials for petals, centres and leaves.
			if colors[i].r > colors[i].g * 1.6:
				colors[i] = Color("e23b5a")
			colors[i].a = Base.MODEL_ALPHA
		else:
			colors[i].a = 0.98 - 0.22 * bend
	var painted := Base._colored_mesh(vertices, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])
	_painted[id] = painted
	return painted


func add(mesh: ArrayMesh, pose: Transform3D) -> void:
	if not _groups.has(mesh):
		_groups[mesh] = []
	var poses: Array = _groups[mesh]
	poses.append(pose)


func flush(root: Node3D) -> void:
	for mesh: ArrayMesh in _groups:
		var poses: Array = _groups[mesh]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = mesh
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i, poses[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.visibility_range_end = 85.0
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	_groups.clear()
