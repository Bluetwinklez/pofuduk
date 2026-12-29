extends RefCounted
## Static scenery is baked into the section's single painted surface.
const Parts := preload("res://scripts/level_parts.gd")
const Batches := preload("res://scripts/levels/parts_forest.gd")
## The models' near-white marble and pale shade, toned to warm cream and blue-violet.
const WARM := Color(0.89, 0.85, 0.76)
const VIOLET := Color(0.88, 0.85, 0.96)
const MARBLE := Color("ddd1b9")
const ROYAL := Color("2f56b8")
const SHADE := Color("a9bedc")
const GOLD := Color("e8b53a")
const REVEAL := Color("666ba3")

static var _models: Dictionary = {}


static func model(id: String) -> ArrayMesh:
	if not _models.has(id):
		var path := "res://models/noon_%s.glb" % id
		var mesh: ArrayMesh = null
		if ResourceLoader.exists(path):
			if id == "mill":
				# The original shaft is a landing. Leave out the cone and finial.
				mesh = _mill_body()
			else:
				mesh = Parts.model("noon_" + id)
		if mesh == null or mesh.get_surface_count() == 0:
			mesh = _fallback(id)
		# Clouds stay white: they are whiter than any ground to stand on.
		if not id.begins_with("cloud"):
			mesh = _toned(mesh)
		if id == "gate":
			mesh = _dressed_gate(mesh)
		_models[id] = mesh
	return _models[id]


static func _toned(source: ArrayMesh) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			var color := colors[i]
			# The models carry baked shade, so tones are multiplied and not replaced.
			if color.r >= 0.8 and absf(color.b - color.r) < 0.1:
				colors[i] = color * WARM
			elif color.r > 0.6 and color.b > color.r and color.b - color.r < 0.2:
				colors[i] = color * VIOLET
		arrays[Mesh.ARRAY_COLOR] = colors
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
	return mesh


## Readable form for the gate: shaded reveals, a gold line round the pointed arch, slit windows,
## a blue coping and a small blue cone on each buttress.
static func _dressed_gate(gate: ArrayMesh) -> ArrayMesh:
	var pieces: Array[Array] = [[gate, &"", Transform3D.IDENTITY]]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var half: Array[Vector2] = [Vector2(2.69, 0.92), Vector2(2.69, 3.4), Vector2(2.34, 4.45),
		Vector2(1.45, 5.39), Vector2(0.0, 5.97)]
	for side: float in [-1.0, 1.0]:
		for i in half.size() - 1:
			var a := Vector2(half[i].x * side, half[i].y)
			var b := Vector2(half[i + 1].x * side, half[i + 1].y)
			var inward := (b - a).orthogonal().normalized()
			if inward.dot(Vector2(0, 3) - a) < 0.0:
				inward = -inward
			var lift := Vector3(inward.x, inward.y, 0) * 0.025
			_face(points, normals, colors, [Vector3(a.x, a.y, -0.72) + lift, Vector3(b.x, b.y, -0.72) + lift,
				Vector3(b.x, b.y, 0.72) + lift, Vector3(a.x, a.y, 0.72) + lift], Vector3(inward.x, inward.y, 0), REVEAL)
			var out_a := a - inward * 0.3
			var out_b := b - inward * 0.3
			for front: float in [-1.0, 1.0]:
				var z := front * 0.725
				_face(points, normals, colors, [Vector3(a.x, a.y, z), Vector3(b.x, b.y, z),
					Vector3(out_b.x, out_b.y, z), Vector3(out_a.x, out_a.y, z)], Vector3(0, 0, front), GOLD)
		for front: float in [-1.0, 1.0]:
			var z := front * 0.725
			var x := side * 1.85
			_face(points, normals, colors, [Vector3(x - 0.27, 7.0, z), Vector3(x + 0.27, 7.0, z),
				Vector3(x + 0.27, 7.85, z), Vector3(x, 8.2, z), Vector3(x - 0.27, 7.85, z)], Vector3(0, 0, front), Color("2b3f78"))
		var post := Vector3(side * 3.85, 9.0, 0)
		pieces.append([Batches.painted(Parts.cylinder(0.04, 0.92, 2.3, 8), Color(ROYAL, Parts.MODEL_ALPHA)),
			&"", Parts.at(post + Vector3.UP * 1.45)])
		pieces.append([Batches.painted(Parts.cylinder(0.98, 0.98, 0.3, 8), Color(GOLD, Parts.MODEL_ALPHA)),
			&"", Parts.at(post + Vector3.UP * 0.22)])
		pieces.append([Batches.painted(Parts.ball(0.2, 4), Color(GOLD, Parts.MODEL_ALPHA)),
			&"", Parts.at(post + Vector3.UP * 2.66)])
	pieces.append(_block(Vector3(6.6, 0.34, 1.76), Vector3.UP * 9.12, ROYAL))
	pieces.append(_block(Vector3(6.4, 0.16, 1.62), Vector3.UP * 6.45, GOLD))
	var order := PackedInt32Array(range(points.size()))
	var trim := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = order
	trim.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	trim.surface_set_material(0, Parts.vertex_material())
	pieces.append([trim, &"", Transform3D.IDENTITY])
	return Parts.merge(pieces)


## A flat convex face, wound so that it shows towards `normal`.
static func _face(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		corners: Array, normal: Vector3, color: Color) -> void:
	for i in range(1, corners.size() - 1):
		var a: Vector3 = corners[0]
		var b: Vector3 = corners[i]
		var c: Vector3 = corners[i + 1]
		if (c - a).cross(b - a).dot(normal) < 0.0:
			var swap := b
			b = c
			c = swap
		for point: Vector3 in [a, b, c]:
			points.append(point)
			normals.append(normal)
			colors.append(Color(color, Parts.MODEL_ALPHA))


static func _mill_body() -> ArrayMesh:
	var nodes := Batches.model_nodes("noon_mill")
	if not nodes.has("hub") or not nodes.has("shaft"):
		return null
	var pieces: Array[Array] = []
	for name: String in ["foot", "shaft", "door", "windows", "hub", "band"]:
		if not nodes.has(name):
			continue
		var pair: Array = nodes[name]
		for surface: Mesh in pair:
			if surface != null:
				pieces.append([surface, &"", Transform3D.IDENTITY])
	return Parts.merge(pieces)


static func _fallback(id: String) -> ArrayMesh:
	var pieces: Array[Array] = []
	match id:
		"gate":
			for side: float in [-1.0, 1.0]:
				pieces.append(_block(Vector3(2.2, 9, 1.4), Vector3(side * 3.8, 4.5, 0), MARBLE))
			pieces.append(_block(Vector3(10, 3, 1.4), Vector3.UP * 7.5, MARBLE))
		"mill", "tower":
			pieces.append([Batches.painted(Parts.cylinder(1.6, 2, 9, 10), Color(MARBLE, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP * 4.5)])
			if id == "mill":
				pieces.append(_block(Vector3(0.8, 0.8, 1.4), Vector3(0, 8.2, 1.75), Color("e8b53a")))
		"keep":
			pieces.append(_block(Vector3(15.6, 9, 11.2), Vector3.UP * 4.5, MARBLE))
			for i in 3:
				var height := 16.0 if i == 1 else 10.0 + i
				var foot := Vector3((i - 1) * 5, 0, 0)
				pieces.append(_block(Vector3(3.6, height, 3.6), foot + Vector3.UP * height * 0.5, MARBLE))
				pieces.append([model("roof_a"), &"", Parts.at(foot + Vector3.UP * height)])
		"roof_a", "roof_b", "roof_c":
			pieces.append([Batches.painted(Parts.cylinder(0.1, 2.2, 5, 10), Color(ROYAL, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP * 2.5)])
		"bridge":
			pieces.append(_block(Vector3(4, 0.9, 0.5), Vector3.UP * 0.45, MARBLE))
		"topiary":
			pieces.append(_block(Vector3(2.24, 0.5, 1.12), Vector3.UP * 0.25, MARBLE))
			pieces.append([Batches.painted(Parts.cylinder(0.18, 0.55, 2.1, 8), Color(Color("4fa06a"), Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP * 1.55)])
		"banner":
			pieces.append(_block(Vector3(1.6, 3.8, 0.14), Vector3.UP * 1.9, ROYAL))
		_:
			var size := Vector3(14, 4, 7.8) if id == "cloud_a" else Vector3(9, 3, 4.8)
			if id == "cloud_c":
				size = Vector3(5, 2, 3.8)
			pieces.append([Batches.painted(Parts.cylinder(1, 0.85, 1, 10), Color(SHADE, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP * 0.5, Vector3(size.x * 0.5, 1, size.z * 0.5))])
			pieces.append([Batches.painted(Parts.ball(1, 8), Color(Color.WHITE, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3.UP, Vector3(size.x * 0.5, size.y - 1, size.z * 0.5))])
	return Parts.merge(pieces)


static func _block(size: Vector3, center: Vector3, color: Color) -> Array:
	return [Batches.painted(Parts.box(size), Color(color, Parts.MODEL_ALPHA)), &"", Parts.at(center)]
