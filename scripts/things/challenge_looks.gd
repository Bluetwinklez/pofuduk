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
static var _tide: ArrayMesh
static var _stone: ArrayMesh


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


## A rolling wave 3 m wide that comes towards -Z: a low back of water, a round crest of foam that rolls over
## a shaded hollow, and a scalloped apron of foam on the sand (144 triangles).
static func tide() -> ArrayMesh:
	if _tide != null:
		return _tide
	const STATIONS := 12
	# From the thin water behind to the foam in front: z, y, colour.
	var profile := [
		[1.05, 0.01, Color(0.80, 0.91, 0.83)],
		[0.62, 0.13, Color(0.40, 0.77, 0.77)],
		[0.18, 0.36, Color(0.36, 0.79, 0.83)],
		[-0.20, 0.59, Color(0.90, 0.98, 0.97)],
		[-0.60, 0.52, Color(1.0, 1.0, 0.98)],
		[-0.58, 0.24, Color(0.60, 0.87, 0.88)],
		[-0.98, 0.02, Color(1.0, 1.0, 0.96)],
	]
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var rows := profile.size()
	for i in STATIONS + 1:
		var u := 2.0 * i / STATIONS - 1.0  # -1 .. 1 across
		var full := maxf(0.05, 1.0 - u * u * u * u)
		var lump := 1.0 if i % 2 == 0 else -1.0
		for k in rows:
			var p: Array = profile[k]
			# The crest is bumpy, the foam in front runs out in tongues, the ends hang back.
			var rise := full * (1.0 + 0.08 * lump if k in [3, 4] else 1.0)
			var reach := 0.10 * lump if k in [4, 6] else 0.0
			verts.append(Vector3(u * 1.5, float(p[1]) * rise, (float(p[0]) - reach) * (0.4 + 0.6 * full) + 0.45 * u * u))
			var tone: Color = p[2]
			if lump < 0.0 and k in [2, 3]:
				tone = tone.darkened(0.08)  # streaks of water running up into the foam
			colors.append(Color(tone.r, tone.g, tone.b, Parts.MODEL_ALPHA))
	for i in STATIONS:
		for p in rows - 1:
			var here := i * rows + p
			var side := here + rows
			indices.append_array(PackedInt32Array([here, here + 1, side, side, here + 1, side + 1]))
	_tide = Parts._colored_mesh(verts, _smooth_normals(verts, indices), colors, indices)
	return _tide


## A boulder about 0.9 m across with flat, uneven faces (80 triangles).
static func stone() -> ArrayMesh:
	if _stone != null:
		return _stone
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var dirs: Array[Vector3] = []
	for v: Vector3 in [
			Vector3(-1, phi, 0), Vector3(1, phi, 0), Vector3(-1, -phi, 0), Vector3(1, -phi, 0),
			Vector3(0, -1, phi), Vector3(0, 1, phi), Vector3(0, -1, -phi), Vector3(0, 1, -phi),
			Vector3(phi, 0, -1), Vector3(phi, 0, 1), Vector3(-phi, 0, -1), Vector3(-phi, 0, 1)]:
		dirs.append(v.normalized())
	var mids := {}
	var faces: Array[Array] = []
	for f: Array in [
			[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
			[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
			[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
			[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]:
		var ab := _mid_dir(dirs, mids, int(f[0]), int(f[1]))
		var bc := _mid_dir(dirs, mids, int(f[1]), int(f[2]))
		var ca := _mid_dir(dirs, mids, int(f[2]), int(f[0]))
		faces.append([int(f[0]), ab, ca])
		faces.append([int(f[1]), bc, ab])
		faces.append([int(f[2]), ca, bc])
		faces.append([ab, bc, ca])
	var points: Array[Vector3] = []
	for n in dirs:
		var bump := 0.055 * sin(n.x * 4.7 + n.y * 3.1) + 0.04 * cos(n.z * 5.3 - n.x * 2.9) + 0.025 * sin(n.y * 9.0 + n.z * 7.0)
		points.append(n * (0.44 + bump))
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for k in faces.size():
		var base := verts.size()
		for corner: int in faces[k]:
			verts.append(points[corner])
		_add_outward_tri(verts, indices, base, base + 1, base + 2, Vector3.ZERO)
		var normal := (verts[base + 2] - verts[base]).cross(verts[base + 1] - verts[base])
		if normal.dot(verts[base]) < 0.0:
			normal = -normal
		# Warm grey against the blue of the cave, every face a little different.
		var tone := Color(0.50, 0.41, 0.36).lerp(Color(0.73, 0.62, 0.50), fposmod(sin(k * 12.9898) * 43.758, 1.0))
		for i in 3:
			normals.append(normal.normalized())
			colors.append(Color(tone.r, tone.g, tone.b, Parts.MODEL_ALPHA))
	_stone = Parts._colored_mesh(verts, normals, colors, indices)
	return _stone


static func _mid_dir(dirs: Array[Vector3], mids: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if mids.has(key):
		return mids[key]
	var idx := dirs.size()
	dirs.append((dirs[a] + dirs[b]).normalized())
	mids[key] = idx
	return idx


static func _add_outward_tri(verts: PackedVector3Array, indices: PackedInt32Array, a: int, b: int, c: int, center: Vector3) -> void:
	var mid := (verts[a] + verts[b] + verts[c]) / 3.0 - center
	var normal := (verts[c] - verts[a]).cross(verts[b] - verts[a])
	if normal.dot(mid) >= 0.0:
		indices.append_array(PackedInt32Array([a, b, c]))
	else:
		indices.append_array(PackedInt32Array([a, c, b]))


static func _smooth_normals(verts: PackedVector3Array, indices: PackedInt32Array) -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i + 1]
		var c := indices[i + 2]
		var normal := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		normals[a] += normal
		normals[b] += normal
		normals[c] += normal
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.UP
	return normals
