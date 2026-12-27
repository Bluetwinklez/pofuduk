extends RefCounted
## One morph on the existing surface. Only the primary piece receives the displacement.

const RATES := {"raincloud": 6.8, "balloons": 2.6, "wings": 7.2, "butterfly": 8.6,
	"beewings": 12.0, "starcape": 4.1, "cape": 4.1}


static func prepare(node: MeshInstance3D, id: String, base_count: int, layered: bool) -> void:
	if not RATES.has(id) or (id == "cape" and not layered):
		return
	var arrays: Array = node.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	points = points.duplicate()
	normals = normals.duplicate()
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i: int in base_count:
		var at: Vector3 = points[i]
		match id:
			"raincloud":
				if colors[i].b - colors[i].r > 0.25:
					points[i].y -= 0.038
			"balloons":
				var reach: float = smoothstep(-0.11, 0.64, at.y)
				points[i] += Vector3(0.069, 0.024, 0.034) * reach
			"cape", "starcape":
				points[i].z += 0.041 * smoothstep(0.05, 0.42, -at.y)
			_:
				var side: float = signf(at.x)
				var turn := Basis(Vector3.UP, side * 0.27 * smoothstep(0.09, 0.48, absf(at.x)))
				var hinge := Vector3(0.09 * side, 0, 0.32)
				points[i] = hinge + turn * (at - hinge)
				normals[i] = turn * normals[i]
	var target: Array = []
	target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX] = points
	target[Mesh.ARRAY_NORMAL] = normals
	var targets: Array[Array] = [target]
	var mesh := ArrayMesh.new()
	# The shape holds places, not offsets: in the default relative mode the piece would grow instead.
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape(&"WearMotion")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, targets)
	mesh.surface_set_material(0, node.mesh.surface_get_material(0))
	node.mesh = mesh
	node.extra_cull_margin = 0.12
	node.set_meta(&"wear_rate", RATES[id])
