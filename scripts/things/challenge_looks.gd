extends RefCounted
## Meshes of the challenges: the post with its friendly face and the marks. Few triangles, colours
## in the vertices, nothing casts a shadow.

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")

const WOOD := Color(0.62, 0.42, 0.28)
const WOOD_DARK := Color(0.44, 0.29, 0.22)
const CREAM := Color(1.0, 0.95, 0.80)
const INK := Color(0.14, 0.15, 0.28)
const CHEEK := Color(0.98, 0.62, 0.55)
const STAR := Color(1.0, 0.82, 0.24)
## Colour of the pennant and the rim: not won yet, bronze, silver, gold.
const MEDALS: Array[Color] = [Color(0.27, 0.66, 0.80), Color(0.84, 0.52, 0.30), Color(0.80, 0.86, 0.93), Color(1.0, 0.78, 0.16)]
const HEAD := 1.32  ## height of the middle of the face

static var _posts := {}
static var _marks := {}
static var _mark_material: StandardMaterial3D


## The post, its face looking to +Z, with the colours of the medal that was won.
static func post(medal: int) -> ArrayMesh:
	if _posts.has(medal):
		return _posts[medal]
	var tint := MEDALS[medal]
	var pieces: Array[Array] = []
	_put(pieces, Parts.cylinder(0.24, 0.40, 0.18, 8), WOOD_DARK, Parts.at(Vector3.UP * 0.09))
	_put(pieces, Parts.cylinder(0.085, 0.11, 0.8, 6), WOOD, Parts.at(Vector3.UP * 0.52))
	# The head: a round board with a coloured rim.
	var flat := Vector3(PI / 2, 0, 0)
	_put(pieces, Parts.cylinder(0.44, 0.44, 0.16, 12), tint, Parts.at(Vector3(0, HEAD, 0), Vector3.ONE, flat))
	pieces.append([HubParts.flat_disc(Vector2(0, HEAD), 0.355, CREAM, 0.085, 12), &"", Transform3D.IDENTITY])
	for side: float in [-1.0, 1.0]:
		pieces.append([HubParts.flat_disc(Vector2(0.13 * side, HEAD + 0.05), 0.055, INK, 0.095, 7), &"", Transform3D.IDENTITY])
		pieces.append([HubParts.flat_disc(Vector2(0.22 * side, HEAD - 0.07), 0.05, CHEEK, 0.092, 6), &"", Transform3D.IDENTITY])
	pieces.append([_smile(), &"", Transform3D.IDENTITY])
	pieces.append([_star_mesh(0.27, 0.05, STAR), &"", Parts.at(Vector3(0, HEAD + 0.60, 0))])
	# A pennant on both sides, like two small arms.
	for side: float in [-1.0, 1.0]:
		var points := PackedVector2Array([Vector2(0.10 * side, 0.92), Vector2(0.10 * side, 0.66), Vector2(0.52 * side, 0.70)])
		if side > 0.0:
			points = PackedVector2Array([points[0], points[1], points[2]])
		else:
			points = PackedVector2Array([points[0], points[2], points[1]])
		var colors := PackedColorArray([tint, tint, tint.lightened(0.25)])
		pieces.append([HubParts.face(points, colors, 0.02), &"", Transform3D.IDENTITY])
		pieces.append([HubParts.face(points, colors, 0.02), &"", Parts.at(Vector3.ZERO, Vector3.ONE, Vector3(0, PI, 0))])
	var mesh := Parts.merge(pieces)
	mesh.surface_set_material(0, Parts.vertex_material())
	_posts[medal] = mesh
	return mesh


static func _put(pieces: Array[Array], mesh: Mesh, color: Color, xform: Transform3D) -> void:
	pieces.append([HubParts.painted(mesh, color), &"", xform])


static func _smile() -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 6:
		points.append(Vector2(0, HEAD - 0.06) + Vector2.RIGHT.rotated(-PI * i / 5.0) * Vector2(0.10, 0.10))
		colors.append(INK)
	points.reverse()
	return HubParts.face(points, colors, 0.095)


## What is drawn at a mark. Middle of the thing at the origin; one colour per instance.
static func mark(kind: String) -> Mesh:
	if _marks.has(kind):
		return _marks[kind]
	var pieces: Array[Array] = []
	match kind:
		"ring":
			pieces.append([_ring(0.78, 0.13, 14), &"", Transform3D.IDENTITY])
		"drum":
			_put(pieces, Parts.cylinder(0.50, 0.50, 0.62, 10), Color(0.95, 0.42, 0.36), Transform3D.IDENTITY)
			pieces.append([_top_disc(0.42, 0.32, CREAM), &"", Transform3D.IDENTITY])
		"balloon":
			var ball := Parts.ball(0.56, 8)
			ball.rings = 5
			_put(pieces, ball, Color.WHITE, Parts.at(Vector3.ZERO, Vector3(1, 0.92, 1)))
			_put(pieces, Parts.cylinder(0.0, 0.10, 0.16, 4), Color(0.8, 0.8, 0.8), Parts.at(Vector3.DOWN * 0.56))
		"fly":
			pieces.append([_star_mesh(0.34, 0.22, Color.WHITE), &"", Transform3D.IDENTITY])
		_:
			pieces.append([_star_mesh(0.52, 0.16, Color.WHITE), &"", Transform3D.IDENTITY])
	var mesh := Parts.merge(pieces)
	if _mark_material == null:
		_mark_material = HubParts.unshaded(Color.WHITE, true)
	mesh.surface_set_material(0, _mark_material)
	_marks[kind] = mesh
	return mesh


## A five-pointed star facing +Z and -Z; every second facet is darker, so it reads as cut.
static func _star_mesh(size: float, thick: float, color: Color) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in 10:
		for side: float in [1.0, -1.0]:
			var a := _star_point(i, size)
			var b := _star_point(i + 1, size)
			var tri: Array[Vector3] = [Vector3(0, 0, thick * side), b if side > 0.0 else a, a if side > 0.0 else b]
			var shade := color.darkened(0.16) if i % 2 == 0 else color.lightened(0.12)
			for point in tri:
				indices.append(verts.size())
				verts.append(point)
				normals.append(Vector3(0, 0, side))
				colors.append(shade)
	return HubParts._colored_mesh(verts, normals, colors, indices)


static func _star_point(i: int, size: float) -> Vector3:
	var angle := PI / 2 + TAU * i / 10.0
	return Vector3(cos(angle), sin(angle), 0) * (size if i % 2 == 0 else size * 0.48)


## A flat hoop to run or fly through, seen from both sides.
static func _ring(radius: float, width: float, sides: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in sides:
		var a := Vector3(cos(TAU * i / sides), sin(TAU * i / sides), 0)
		var b := Vector3(cos(TAU * (i + 1) / sides), sin(TAU * (i + 1) / sides), 0)
		var shade := Color.WHITE if i % 2 == 0 else Color(0.80, 0.80, 0.86)
		for side: float in [1.0, -1.0]:
			var from := verts.size()
			for point: Vector3 in [a * (radius - width), a * (radius + width), b * (radius + width), b * (radius - width)]:
				verts.append(point)
				normals.append(Vector3(0, 0, side))
				colors.append(shade)
			indices.append_array(PackedInt32Array([from, from + 2, from + 1, from, from + 3, from + 2]) if side > 0.0
				else PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))
	return HubParts._colored_mesh(verts, normals, colors, indices)


static func _top_disc(radius: float, y: float, color: Color) -> ArrayMesh:
	var points := PackedVector3Array()
	for i in 10:
		points.append(Vector3(sin(TAU * i / 10.0) * radius, y, cos(TAU * i / 10.0) * radius))
	return HubParts._top(points, color)
