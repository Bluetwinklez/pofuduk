extends RefCounted
## One morph on the existing surface. Each moving piece displaces only its own vertices.

const RATES := {"raincloud": 6.8, "balloons": 2.6, "wings": 7.2, "butterfly": 8.6,
	"beewings": 12.0, "starcape": 4.1, "cape": 4.1}
const TRAVELLER_RATES := {
	"forest_hood": 3.6, "rune_hood": 3.1,
	"trail_wrap": 3.9, "survey_tie": 4.3, "star_pendant": 3.6,
	"forest_pack": 3.0, "survey_satchel": 3.4, "tool_pack": 3.7, "ridge_pack": 2.7, "scroll_pack": 3.2,
}


static func prepare(node: MeshInstance3D, id: String, base_count: int, layered: bool,
		layer_id: String = "", layer_fit: Transform3D = Transform3D.IDENTITY) -> void:
	var animate_base: bool = (RATES.has(id) and (id != "cape" or layered)) or TRAVELLER_RATES.has(id)
	var animate_layer: bool = layered and TRAVELLER_RATES.has(layer_id)
	if not animate_base and not animate_layer:
		return
	var arrays: Array = node.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	points = points.duplicate()
	normals = normals.duplicate()
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i: int in (base_count if animate_base else 0):
		var at: Vector3 = points[i]
		if TRAVELLER_RATES.has(id):
			points[i] = at + _traveller_offset(id, at)
			continue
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
	if animate_layer:
		var inverse: Transform3D = layer_fit.affine_inverse()
		for i: int in range(base_count, points.size()):
			var local: Vector3 = inverse * points[i]
			points[i] += layer_fit.basis * _traveller_offset(layer_id, local)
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
	var rate: float = RATES.get(id, TRAVELLER_RATES.get(id, TRAVELLER_RATES.get(layer_id, 0.0)))
	node.set_meta(&"wear_rate", rate)
	if TRAVELLER_RATES.has(id) or animate_layer:
		node.set_meta(&"wear_still_when_reduced", true)


static func _traveller_offset(id: String, at: Vector3) -> Vector3:
	match id:
		"forest_hood":
			return Vector3(0.024, -0.012, 0.021) * smoothstep(0.39, 0.55, at.y)
		"rune_hood":
			return Vector3(-0.027, -0.029, 0.024) * smoothstep(0.44, 0.66, at.y)
		"trail_wrap", "survey_tie":
			return Vector3(0.017, 0.014, -0.029) * smoothstep(0.09, 0.20, -at.y)
		"star_pendant":
			return Vector3(0.025, 0.008, -0.011) * smoothstep(0.065, 0.18, -at.y)
		_:
			return Vector3(0.009, 0.018, 0.015) * smoothstep(0.26, 0.47, at.z)
