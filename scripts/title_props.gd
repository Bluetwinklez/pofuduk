extends RefCounted
## Cached low-poly procedural props for the title screen diorama (scripts/title_scene.gd).
## Pieces stay plain surface arrays until they are joined: a mesh that goes to the graphics card
## only to be read back again made the title slow to open.

const Parts := preload("res://scripts/level_parts.gd")
const HubParts := preload("res://scripts/levels/parts_hub.gd")

const BUSH_PALETTES: Array[Array] = [
	[Color(0.20, 0.44, 0.17), Color(0.34, 0.60, 0.23), Color(0.46, 0.71, 0.29)],
	[Color(0.23, 0.48, 0.19), Color(0.38, 0.64, 0.25), Color(0.51, 0.74, 0.32)],
	[Color(0.18, 0.40, 0.18), Color(0.30, 0.54, 0.22), Color(0.42, 0.66, 0.27)],
]

const PASTEL_FLAGS: Array[Color] = [
	Color(0.99, 0.60, 0.66),
	Color(1.00, 0.87, 0.46),
	Color(0.56, 0.82, 0.98),
	Color(0.60, 0.88, 0.68),
	Color(0.80, 0.68, 0.96),
	Color(1.00, 0.74, 0.56),
]

const FLOWER_PALETTES: Array[Array] = [
	[Color(1.0, 0.98, 0.94), Color(1.0, 0.48, 0.64), Color(1.0, 0.84, 0.28)],
	[Color(1.0, 0.52, 0.66), Color(1.0, 0.96, 0.88), Color(0.76, 0.60, 0.98)],
	[Color(1.0, 0.86, 0.30), Color(1.0, 0.58, 0.46), Color(1.0, 0.98, 0.94)],
]

const BALLOON_PALETTES: Array[Array] = [
	[Color(0.96, 0.48, 0.42), Color(1.0, 0.93, 0.80)],
	[Color(0.42, 0.74, 0.96), Color(1.0, 0.82, 0.34)],
	[Color(0.76, 0.58, 0.92), Color(1.0, 0.78, 0.56)],
]

const WOOD := Color(0.58, 0.37, 0.23)
const WOOD_LIGHT := Color(0.74, 0.51, 0.31)
const STONE_WARM := Color(0.75, 0.71, 0.66)
const STONE_MID := Color(0.65, 0.61, 0.57)
const STONE_DARK := Color(0.54, 0.50, 0.47)

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func shape(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	return out


static func faces_shape(faces: HubParts.Faces) -> Array:
	return shape(faces.verts, faces.normals, faces.colors, faces.indices)


static func painted(source: PrimitiveMesh, color: Color) -> Array:
	# Planks, posts and streaks repeat: each shape is worked out once.
	var key: Variant = null
	if source is BoxMesh:
		key = (source as BoxMesh).size
		if not _cache.has(key):
			_cache[key] = source.get_mesh_arrays()
	var from: Array = _cache[key] if key != null else source.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize((from[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	return shape(from[Mesh.ARRAY_VERTEX], from[Mesh.ARRAY_NORMAL], colors, from[Mesh.ARRAY_INDEX])


## A flat convex face that looks up.
static func top(points: PackedVector3Array, color: Color) -> Array:
	var faces := HubParts.Faces.new()
	faces.add(points, Vector3.UP, color)
	return faces_shape(faces)


static func two_sided(points: PackedVector2Array, color: Color, thick: float, tip_alpha := 1.0) -> Array:
	var faces := HubParts.Faces.new()
	for side: float in [1.0, -1.0]:
		var verts := PackedVector3Array()
		var tones := PackedColorArray()
		for point in points:
			verts.append(Vector3(point.x, point.y, thick * 0.5 * side))
			tones.append(Color(color, tip_alpha) if point.y < 0.0 and tip_alpha < 1.0 else color)
		faces.add(verts, Vector3(0, 0, side), color, tones)
	return faces_shape(faces)


## The surfaces of a piece: its own arrays, or those of a mesh, read once for all its copies.
static func surfaces(source: Variant, read: Dictionary) -> Array:
	if source is Array:
		return [source]
	if not read.has(source):
		var mesh: Mesh = source
		read[source] = range(mesh.get_surface_count()).map(func(i: int) -> Array: return mesh.surface_get_arrays(i))
	return read[source]


## Pieces as Parts.merge takes them, in one set of arrays.
static func join(pieces: Array[Array]) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var read := {}
	for piece in pieces:
		var xform: Transform3D = piece[2]
		var turn := Transform3D(xform.basis.inverse().transposed(), Vector3.ZERO)
		# Most pieces are only moved, turned and scaled evenly: their normals need no second pass.
		var size := xform.basis.get_scale()
		var even := is_equal_approx(size.x, size.y) and is_equal_approx(size.x, size.z)
		if even:
			turn.basis = xform.basis.orthonormalized()
		var moved := xform != Transform3D.IDENTITY
		for arrays: Array in surfaces(piece[0], read):
			var first := verts.size()
			verts.append_array(xform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array) if moved else arrays[Mesh.ARRAY_VERTEX])
			var turned: PackedVector3Array = turn * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array) if moved else arrays[Mesh.ARRAY_NORMAL]
			if not even:
				for i in turned.size():
					turned[i] = turned[i].normalized()
			normals.append_array(turned)
			colors.append_array(arrays[Mesh.ARRAY_COLOR])
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if first == 0:
				indices.append_array(order)
				continue
			var at_index := indices.size()
			indices.resize(at_index + order.size())
			for i in order.size():
				indices[at_index + i] = order[i] + first
	return shape(verts, normals, colors, indices)


static func mesh_of(arrays: Array) -> ArrayMesh:
	return Parts._colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX])


static func merge(pieces: Array[Array]) -> ArrayMesh:
	return mesh_of(join(pieces))


## HubParts.hazy without a mesh in between.
static func hazy(source: Variant, haze: Color, amount: float) -> Array:
	var arrays: Array = surfaces(source, {})[0].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var light := Vector3(0.33, 0.72, 0.61)
	for i in colors.size():
		colors[i] = (colors[i] * (0.74 + 0.30 * clampf(normals[i].dot(light), -0.4, 1.0))).lerp(haze, amount)
		colors[i].a = 1.0
	arrays[Mesh.ARRAY_COLOR] = colors
	return arrays


## Two-stepped grey-beige carved stone pedestal with a raised 5-pointed golden star (feet stand at y = 0.22).
static func pedestal() -> Array:
	var key := &"pedestal"
	if _cache.has(key):
		return _cache[key]
	var pieces: Array[Array] = []
	var lower := Parts.cylinder(0.88, 0.94, 0.10, 16)
	lower.cap_bottom = false
	pieces.append([painted(lower, Color(STONE_MID, Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 0.05)])
	var upper := Parts.cylinder(0.72, 0.76, 0.085, 16)
	upper.cap_bottom = false
	pieces.append([painted(upper, Color(STONE_WARM, Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 0.1425)])
	# Subtle stone block seams around both pedestal steps.
	for i in 8:
		var angle := TAU * i / 8.0 + 0.18
		var groove_low := Parts.box(Vector3(0.035, 0.09, 0.04))
		pieces.append([painted(groove_low, Color(STONE_DARK, Parts.MODEL_ALPHA)), &"",
			Parts.at(Vector3(sin(angle) * 0.89, 0.05, cos(angle) * 0.89), Vector3.ONE, Vector3(0, angle, 0))])
		var angle_up := angle + TAU / 16.0
		var groove_up := Parts.box(Vector3(0.032, 0.078, 0.035))
		pieces.append([painted(groove_up, Color(STONE_DARK, Parts.MODEL_ALPHA)), &"",
			Parts.at(Vector3(sin(angle_up) * 0.73, 0.142, cos(angle_up) * 0.73), Vector3.ONE, Vector3(0, angle_up, 0))])
	# Large raised five-pointed golden star so its points show clearly around the animal's feet.
	pieces.append([_golden_star(0.66, 0.34, 0.182, 0.222), &"", Transform3D.IDENTITY])
	var mesh := join(pieces)
	_cache[key] = mesh
	return mesh


static func _golden_star(outer_r: float, inner_r: float, y_base: float, y_top: float) -> Array:
	var faces := HubParts.Faces.new()
	var top_center := Vector3(0, y_top, 0)
	var gold_hi := Color(1.0, 0.87, 0.32, Parts.MODEL_ALPHA)
	var gold_mid := Color(0.98, 0.74, 0.18, Parts.MODEL_ALPHA)
	var gold_edge := Color(0.84, 0.56, 0.12, Parts.MODEL_ALPHA)
	var top_pts := PackedVector3Array()
	var bot_pts := PackedVector3Array()
	for i in 10:
		var angle := TAU * i / 10.0
		var r := outer_r if i % 2 == 0 else inner_r
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		top_pts.append(dir * r * 0.94 + Vector3.UP * y_top)
		bot_pts.append(dir * r + Vector3.UP * y_base)
	for i in 10:
		var next := (i + 1) % 10
		faces.add(PackedVector3Array([top_center, top_pts[next], top_pts[i]]), Vector3.UP,
			gold_hi if i % 2 == 0 else gold_mid)
		var out := (bot_pts[i] + bot_pts[next] - Vector3.UP * 2.0 * y_base).normalized()
		faces.add(PackedVector3Array([bot_pts[i], bot_pts[next], top_pts[next], top_pts[i]]),
			(out + Vector3.UP * 0.35).normalized(), gold_edge)
	return faces_shape(faces)


## Cozy low-poly cottage with cream walls, timber beams, stone chimney and warm thatched roof.
static func thatched_cottage() -> Array:
	var key := &"cottage"
	if _cache.has(key):
		return _cache[key]
	var pieces: Array[Array] = []
	var plinth := Color(0.70, 0.60, 0.53, Parts.MODEL_ALPHA)
	var wall := Color(0.97, 0.92, 0.83, Parts.MODEL_ALPHA)
	var wall_shade := Color(0.90, 0.83, 0.72, Parts.MODEL_ALPHA)
	var beam := Color(0.49, 0.31, 0.20, Parts.MODEL_ALPHA)
	var door := Color(0.55, 0.33, 0.19, Parts.MODEL_ALPHA)
	var glow := Color(1.0, 0.85, 0.46, Parts.MODEL_ALPHA)
	var thatch_hi := Color(0.98, 0.82, 0.38, Parts.MODEL_ALPHA)
	var thatch := Color(0.93, 0.74, 0.29, Parts.MODEL_ALPHA)
	var thatch_deep := Color(0.79, 0.58, 0.20, Parts.MODEL_ALPHA)

	# Foundation & main plaster walls.
	pieces.append([painted(Parts.box(Vector3(2.5, 0.20, 2.2)), plinth), &"", Parts.at(Vector3(0, 0.10, 0))])
	pieces.append([painted(Parts.box(Vector3(2.3, 1.32, 2.0)), wall), &"", Parts.at(Vector3(0, 0.86, 0))])
	pieces.append([painted(Parts.box(Vector3(2.32, 0.16, 2.02)), wall_shade), &"", Parts.at(Vector3(0, 1.44, 0))])

	# Timber corner posts and eaves beam.
	for sx: float in [-1.10, 1.10]:
		for sz: float in [-0.95, 0.95]:
			pieces.append([painted(Parts.box(Vector3(0.16, 1.36, 0.16)), beam), &"", Parts.at(Vector3(sx, 0.86, sz))])
	pieces.append([painted(Parts.box(Vector3(2.42, 0.12, 2.12)), beam), &"", Parts.at(Vector3(0, 1.50, 0))])

	# Front door, doorstep and warm lit windows.
	pieces.append([painted(Parts.box(Vector3(0.56, 0.86, 0.10)), door), &"", Parts.at(Vector3(-0.34, 0.62, 1.00))])
	pieces.append([painted(Parts.box(Vector3(0.68, 0.08, 0.24)), plinth), &"", Parts.at(Vector3(-0.34, 0.14, 1.08))])
	for wx: Vector3 in [Vector3(0.52, 0.86, 1.01), Vector3(-1.16, 0.88, 0.0), Vector3(1.16, 0.88, 0.0)]:
		var side := absf(wx.x) > 1.0
		var frame_size := Vector3(0.08, 0.46, 0.50) if side else Vector3(0.50, 0.46, 0.08)
		var pane_size := Vector3(0.10, 0.32, 0.36) if side else Vector3(0.36, 0.32, 0.10)
		pieces.append([painted(Parts.box(frame_size), beam), &"", Parts.at(wx)])
		pieces.append([painted(Parts.box(pane_size), glow), &"", Parts.at(wx)])

	# Layered thick rounded thatched roof (warm golden straw).
	var eaves := Parts.cylinder(1.32, 1.72, 0.46, 8)
	eaves.cap_bottom = false
	pieces.append([painted(eaves, thatch_deep), &"",
		Parts.at(Vector3(0, 1.66, 0), Vector3(1.06, 1.0, 0.96), Vector3(0, PI / 8.0, 0))])
	var mid_roof := Parts.cylinder(0.62, 1.38, 0.66, 8)
	mid_roof.cap_bottom = false
	pieces.append([painted(mid_roof, thatch), &"",
		Parts.at(Vector3(0, 2.15, 0), Vector3(1.04, 1.0, 0.94), Vector3(0, PI / 8.0, 0))])
	var cap_roof := Parts.cylinder(0.12, 0.66, 0.34, 8)
	cap_roof.cap_bottom = false
	pieces.append([painted(cap_roof, thatch_hi), &"",
		Parts.at(Vector3(0, 2.60, 0), Vector3(1.02, 1.0, 0.92), Vector3(0, PI / 8.0, 0))])
	var ridge := Parts.ball(0.24, 6)
	pieces.append([painted(ridge, thatch_hi), &"", Parts.at(Vector3(0, 2.75, 0), Vector3(1.4, 0.6, 1.0))])

	# Stone chimney.
	pieces.append([painted(Parts.box(Vector3(0.42, 0.85, 0.42)), plinth), &"", Parts.at(Vector3(0.68, 2.48, -0.35))])
	pieces.append([painted(Parts.box(Vector3(0.52, 0.14, 0.52)), Color(0.56, 0.47, 0.42, Parts.MODEL_ALPHA)),
		&"", Parts.at(Vector3(0.68, 2.92, -0.35))])

	var mesh := join(pieces)
	_cache[key] = mesh
	return mesh


## Soft round bush built from overlapping spheres with smooth normals and gentle wind sway.
static func bush(variant: int = 0) -> Array:
	var idx := posmod(variant, BUSH_PALETTES.size())
	var key := "bush_%d" % idx
	if _cache.has(key):
		return _cache[key]
	var pal: Array = BUSH_PALETTES[idx]
	var pieces: Array[Array] = []
	var puffs: Array[Vector4] = [
		Vector4(0.0, 0.42, 0.0, 0.52),
		Vector4(-0.34, 0.30, 0.12, 0.38),
		Vector4(0.34, 0.32, -0.06, 0.38),
		Vector4(0.06, 0.32, 0.32, 0.35),
		Vector4(-0.08, 0.66, -0.04, 0.34),
	]
	for p: Vector4 in puffs:
		var sphere := Parts.ball(p.w, 7)
		pieces.append([painted(sphere, Color.WHITE), &"", Parts.at(Vector3(p.x, p.y, p.z), Vector3(1.06, 0.88, 1.04))])
	var arrays := join(pieces)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = Parts.soft_normals(verts, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 115.0)
	var colors := PackedColorArray()
	colors.resize(verts.size())
	var c_low: Color = pal[0]
	var c_mid: Color = pal[1]
	var c_hi: Color = pal[2]
	for i in verts.size():
		var h := clampf(verts[i].y / 0.96, 0.0, 1.0)
		var lit := clampf(normals[i].y * 0.5 + 0.5, 0.0, 1.0)
		var shade := c_low.lerp(c_mid, smoothstep(0.0, 0.55, h)).lerp(c_hi, smoothstep(0.45, 1.0, h) * lit)
		shade.a = 0.97 - 0.14 * h * h
		colors[i] = shade
	var mesh := shape(verts, normals, colors, arrays[Mesh.ARRAY_INDEX])
	_cache[key] = mesh
	return mesh


## Lush low-poly flower patch with leaves, stems and colorful blossoms.
static func flower_patch(variant: int = 0) -> Array:
	var idx := posmod(variant, FLOWER_PALETTES.size())
	var key := "flowers_%d" % idx
	if _cache.has(key):
		return _cache[key]
	var pal: Array = FLOWER_PALETTES[idx]
	var faces := HubParts.Faces.new()
	var leaf_dark := Color(0.28, 0.58, 0.22, 0.97)
	var leaf_light := Color(0.44, 0.76, 0.28, 0.90)
	for i in 5:
		var ang := TAU * i / 5.0 + 0.3
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var side := Vector3(dir.z, 0.0, -dir.x)
		var tip := dir * 0.30 + Vector3.UP * 0.10
		var leaf := PackedVector3Array([Vector3.UP * 0.02, dir * 0.14 + side * 0.08 + Vector3.UP * 0.06,
			tip, dir * 0.14 - side * 0.08 + Vector3.UP * 0.06])
		faces.add(leaf, Vector3.UP, leaf_light, PackedColorArray([leaf_dark, leaf_dark, leaf_light, leaf_dark]))

	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.22, 0.0),
		Vector3(-0.18, 0.16, 0.12),
		Vector3(0.18, 0.18, 0.08),
		Vector3(-0.08, 0.15, -0.17),
		Vector3(0.14, 0.14, -0.14),
	]
	var center_color := Color(1.0, 0.84, 0.24, 0.86)
	for f in offsets.size():
		var head: Vector3 = offsets[f]
		var petal_col: Color = pal[f % pal.size()]
		petal_col.a = 0.86
		# Thin stem.
		var root := Vector3(head.x * 0.45, 0.0, head.z * 0.45)
		var stem_side := Vector3(0.018, 0.0, 0.0)
		faces.add(PackedVector3Array([root - stem_side, root + stem_side, head + stem_side, head - stem_side]),
			Vector3.BACK, leaf_dark, PackedColorArray([leaf_dark, leaf_dark, leaf_light, leaf_light]))
		faces.add(PackedVector3Array([root - stem_side, root + stem_side, head + stem_side, head - stem_side]),
			Vector3.FORWARD, leaf_dark, PackedColorArray([leaf_dark, leaf_dark, leaf_light, leaf_light]))
		# 5-petal star blossom tilted gently toward the camera.
		var tilt := Basis(Vector3.RIGHT, 0.36) * Basis(Vector3.UP, f * 0.9)
		for p in 5:
			var a0 := TAU * p / 5.0
			var a1 := TAU * (p + 0.55) / 5.0
			var a2 := TAU * (p + 1.0) / 5.0
			var p0 := head + tilt * Vector3(sin(a0) * 0.04, 0.0, cos(a0) * 0.04)
			var p1 := head + tilt * Vector3(sin(a1) * 0.115, 0.012, cos(a1) * 0.115)
			var p2 := head + tilt * Vector3(sin(a2) * 0.04, 0.0, cos(a2) * 0.04)
			var up_n := tilt * Vector3.UP
			faces.add(PackedVector3Array([head, p0, p1, p2]), up_n, petal_col,
				PackedColorArray([center_color, petal_col, petal_col, petal_col]))
	var mesh := faces_shape(faces)
	_cache[key] = mesh
	return mesh


## Stepped stone flight connecting lower and upper terraces.
static func stone_stairs(steps: int, width: float, rise: float, run: float) -> Array:
	var key := "stairs_%d_%.2f_%.2f_%.2f" % [steps, width, rise, run]
	if _cache.has(key):
		return _cache[key]
	var pieces: Array[Array] = []
	var step_h := rise / float(steps)
	var step_d := run / float(steps)
	var tones: Array[Color] = [Color(0.91, 0.80, 0.67, Parts.MODEL_ALPHA), Color(0.86, 0.74, 0.61, Parts.MODEL_ALPHA), Color(0.82, 0.70, 0.58, Parts.MODEL_ALPHA)]
	for i in steps:
		var h := step_h * float(i + 1)
		var z := -step_d * float(i) - step_d * 0.5
		pieces.append([painted(Parts.box(Vector3(width, h, step_d + 0.03)), tones[i % 3]), &"",
			Parts.at(Vector3(0, h * 0.5, z))])
	# Low side cheek walls.
	for sx: float in [-width * 0.5 - 0.08, width * 0.5 + 0.08]:
		for i in steps:
			var h := step_h * float(i + 1) + 0.14
			var z := -step_d * float(i) - step_d * 0.5
			pieces.append([painted(Parts.box(Vector3(0.16, h, step_d + 0.04)), Color(STONE_MID, Parts.MODEL_ALPHA)),
				&"", Parts.at(Vector3(sx, h * 0.5, z))])
	var mesh := join(pieces)
	_cache[key] = mesh
	return mesh


## Arched wooden bridge spanning from `from` to `to` with posts and rails.
static func add_bridge(looks: Array[Array], from: Vector3, to: Vector3, arch: float = 0.42, width: float = 0.86) -> void:
	var span := to - from
	var flat := Vector2(span.x, span.z)
	var turn := atan2(-flat.y, flat.x)
	var count := 9
	for i in count + 1:
		var t := float(i) / float(count)
		var spot := from.lerp(to, t) + Vector3.UP * arch * sin(PI * t)
		var slope_y := (to.y - from.y) / maxf(flat.length(), 0.01)
		var pitch_z := atan(slope_y + PI * arch / maxf(flat.length(), 0.01) * cos(PI * t))
		var tilt := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, pitch_z)
		var plank_col := Color(WOOD_LIGHT if i % 2 == 0 else WOOD_LIGHT.darkened(0.08), Parts.MODEL_ALPHA)
		looks.append([painted(Parts.box(Vector3(0.24, 0.07, width)), plank_col), &"", Transform3D(tilt, spot)])
		for side: float in [-width * 0.5, width * 0.5]:
			var rail := spot + Basis(Vector3.UP, turn) * Vector3(0, 0, side)
			looks.append([painted(Parts.box(Vector3(0.26, 0.07, 0.07)), Color(WOOD, Parts.MODEL_ALPHA)),
				&"", Transform3D(tilt, rail + Vector3.UP * 0.36)])
			looks.append([painted(Parts.box(Vector3(0.26, 0.11, 0.06)), Color(WOOD.darkened(0.12), Parts.MODEL_ALPHA)),
				&"", Transform3D(tilt, rail + Vector3.DOWN * 0.08)])
			if i % 3 == 0:
				looks.append([painted(Parts.box(Vector3(0.11, 0.54, 0.11)), Color(WOOD, Parts.MODEL_ALPHA)),
					&"", Parts.at(rail + Vector3.UP * 0.20, Vector3.ONE, Vector3(0, turn, 0))])


## Wooden fence section with round posts and two rails (runs along +X).
static func fence_section(posts: int = 3, span: float = 1.6) -> Array:
	var key := "fence_%d_%.2f" % [posts, span]
	if _cache.has(key):
		return _cache[key]
	var pieces: Array[Array] = []
	var post_col := Color(0.55, 0.35, 0.21, Parts.MODEL_ALPHA)
	var rail_col := Color(0.68, 0.45, 0.27, Parts.MODEL_ALPHA)
	for i in posts:
		var x := -span * 0.5 + span * float(i) / float(maxi(posts - 1, 1))
		pieces.append([painted(Parts.cylinder(0.055, 0.065, 0.62, 6), post_col), &"", Parts.at(Vector3(x, 0.31, 0))])
		pieces.append([painted(Parts.ball(0.07, 5), rail_col), &"", Parts.at(Vector3(x, 0.63, 0))])
	for y_rail: float in [0.24, 0.47]:
		pieces.append([painted(Parts.box(Vector3(span + 0.06, 0.065, 0.045)), rail_col), &"", Parts.at(Vector3(0, y_rail, 0))])
	var mesh := join(pieces)
	_cache[key] = mesh
	return mesh


## Bunting string of full pastel pennants between two posts, merged into Scenery.
static func add_bunting(looks: Array[Array], from: Vector3, to: Vector3, sag := 0.35, gap := 0.26, post_height := 0.0) -> void:
	if post_height > 0.0:
		var pole_col := Color(WOOD, Parts.MODEL_ALPHA)
		var knob_col := Color(0.95, 0.78, 0.34, Parts.MODEL_ALPHA)
		for pt: Vector3 in [from, to]:
			looks.append([painted(Parts.cylinder(0.05, 0.07, post_height, 6), pole_col), &"",
				Parts.at(pt - Vector3.UP * post_height * 0.5)])
			looks.append([painted(Parts.ball(0.085, 6), knob_col), &"", Parts.at(pt + Vector3.UP * 0.05)])
	var count := maxi(roundi(from.distance_to(to) / gap), 5)
	var turn := atan2(-(to.z - from.z), to.x - from.x)
	var last := from
	var cord_col := Color(0.66, 0.50, 0.34, Parts.MODEL_ALPHA)
	var half_w := clampf(from.distance_to(to) / float(count) * 0.45, 0.11, 0.17)
	for i in range(1, count + 1):
		var t := float(i) / float(count)
		var spot := from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var leg := spot - last
		var half := leg.length() * 0.5
		var slope := asin(clampf(leg.y / maxf(leg.length(), 0.001), -1.0, 1.0))
		looks.append([two_sided(
			PackedVector2Array([Vector2(-half, 0.02), Vector2(half, 0.02), Vector2(half, -0.02), Vector2(-half, -0.02)]),
			cord_col, 0.032), &"",
			Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, slope), (spot + last) * 0.5)])
		var flag_col := Color(PASTEL_FLAGS[(i - 1) % PASTEL_FLAGS.size()], Parts.MODEL_ALPHA)
		looks.append([two_sided(
			PackedVector2Array([Vector2(-half_w, 0.0), Vector2(half_w, 0.0), Vector2(0.0, -0.25)]), flag_col, 0.025, 0.90), &"",
			Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, slope * 0.65), (spot + last) * 0.5)])
		last = spot


## Hanging green vine with small blossoms shaped to hug the inward-sloping cliff wall.
static func vine_cluster() -> Array:
	var key := &"vine"
	if _cache.has(key):
		return _cache[key]
	var faces := HubParts.Faces.new()
	var green := Color(0.32, 0.62, 0.22, 0.97)
	var green_hi := Color(0.42, 0.72, 0.27, 0.95)
	var pink := Color(0.98, 0.54, 0.70, 0.97)
	var gold := Color(1.0, 0.86, 0.34, 0.97)
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.03),
		Vector3(0.14, -0.28, -0.03),
		Vector3(0.30, -0.58, -0.11),
		Vector3(0.44, -0.86, -0.20),
	]
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var side := Vector3(0.032, 0.0, 0.0)
		faces.add(PackedVector3Array([a - side, a + side, b + side, b - side]), Vector3.BACK, green)
		faces.add(PackedVector3Array([a - side, a + side, b + side, b - side]), Vector3.FORWARD, green)
		var leaf_x := -0.16 if i % 2 == 0 else 0.16
		var mid := a.lerp(b, 0.6)
		var tip := mid + Vector3(leaf_x * 1.35, -0.06, -0.02)
		var l1 := mid + Vector3(leaf_x * 0.7, 0.07, 0.01)
		var l2 := mid + Vector3(leaf_x * 0.7, -0.08, -0.01)
		faces.add(PackedVector3Array([mid, l1, tip, l2]), Vector3.BACK, green_hi)
		faces.add(PackedVector3Array([mid, l1, tip, l2]), Vector3.FORWARD, green_hi)
	for c: Vector3 in [pts[1] + Vector3(-0.08, 0.02, 0.025), pts[2] + Vector3(0.09, 0.02, 0.025), pts[3] + Vector3(-0.05, 0.08, 0.025)]:
		for k in 5:
			var a0 := TAU * k / 5.0
			var a1 := TAU * (k + 0.5) / 5.0
			var a2 := TAU * (k + 1.0) / 5.0
			var p0 := c + Vector3(cos(a0) * 0.035, sin(a0) * 0.035, 0.01)
			var p1 := c + Vector3(cos(a1) * 0.09, sin(a1) * 0.09, 0.005)
			var p2 := c + Vector3(cos(a2) * 0.035, sin(a2) * 0.035, 0.01)
			faces.add(PackedVector3Array([c, p0, p1, p2]), Vector3.BACK, pink, PackedColorArray([gold, pink, pink, pink]))
	var mesh := faces_shape(faces)
	_cache[key] = mesh
	return mesh


## Large, soft pillowy cloud cluster shaded from creamy white on top to soft peach-lilac below.
static func soft_cloud(variant: int = 0) -> Array:
	var idx := posmod(variant, 2)
	var key := "cloud_%d" % idx
	if _cache.has(key):
		return _cache[key]
	var pieces: Array[Array] = []
	var layout: Array[Vector4] = [
		Vector4(0.0, 0.15, 0.0, 1.32),
		Vector4(-1.22, -0.05, 0.12, 1.00),
		Vector4(1.26, -0.02, 0.08, 1.05),
		Vector4(-0.60, 0.60, -0.10, 0.88),
		Vector4(0.64, 0.54, -0.08, 0.90),
		Vector4(-2.05, -0.20, 0.16, 0.72),
		Vector4(2.10, -0.16, 0.14, 0.75),
	]
	if idx == 1:
		layout = [
			Vector4(0.0, 0.10, 0.0, 1.18),
			Vector4(-1.02, -0.05, 0.10, 0.90),
			Vector4(1.08, 0.02, 0.06, 0.94),
			Vector4(-0.30, 0.56, -0.08, 0.82),
			Vector4(0.54, 0.44, -0.05, 0.76),
		]
	for p: Vector4 in layout:
		var puff := Parts.ball(p.w, 10)
		pieces.append([painted(puff, Color.WHITE), &"", Parts.at(Vector3(p.x, p.y, p.z), Vector3(1.12, 0.78, 0.92))])
	var arrays := join(pieces)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = Parts.soft_normals(verts, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 135.0)
	var colors := PackedColorArray()
	colors.resize(verts.size())
	var top_col := Color(1.0, 0.99, 0.97, 1.0)
	var bot_col := Color(0.98, 0.89, 0.90, 1.0)
	for i in verts.size():
		var h := clampf((verts[i].y + 0.65) / 1.85, 0.0, 1.0)
		colors[i] = bot_col.lerp(top_col, smoothstep(0.0, 1.0, h))
	var mesh := shape(verts, normals, colors, arrays[Mesh.ARRAY_INDEX])
	_cache[key] = mesh
	return mesh


## Distant striped hot-air balloon with rigging and basket.
static func balloon(variant: int = 0) -> ArrayMesh:
	var idx := posmod(variant, BALLOON_PALETTES.size())
	var key := "balloon_%d" % idx
	if _cache.has(key):
		return _cache[key]
	var pal: Array = BALLOON_PALETTES[idx]
	var col_a: Color = pal[0]
	var col_b: Color = pal[1]
	var faces := HubParts.Faces.new()
	var sides := 8
	var profile: Array[Vector2] = [
		Vector2(0.0, 2.85), Vector2(0.56, 2.66), Vector2(0.98, 2.26),
		Vector2(1.04, 1.72), Vector2(0.84, 1.20), Vector2(0.42, 0.76), Vector2(0.0, 0.68),
	]
	for r in profile.size() - 1:
		var r0 := profile[r].x
		var y0 := profile[r].y
		var r1 := profile[r + 1].x
		var y1 := profile[r + 1].y
		for s in sides:
			var a0 := TAU * float(s) / float(sides)
			var a1 := TAU * float(s + 1) / float(sides)
			var gore := col_a if s % 2 == 0 else col_b
			var tone := gore.lightened(0.06) if r <= 2 else gore.darkened(0.08 * float(r - 2))
			tone.a = 1.0
			var p00 := Vector3(sin(a0) * r0, y0, cos(a0) * r0)
			var p01 := Vector3(sin(a1) * r0, y0, cos(a1) * r0)
			var p11 := Vector3(sin(a1) * r1, y1, cos(a1) * r1)
			var p10 := Vector3(sin(a0) * r1, y1, cos(a0) * r1)
			var mid := (p00 + p01 + p11 + p10) * 0.25 - Vector3(0, 1.8, 0)
			if r0 <= 0.001:
				faces.add(PackedVector3Array([p00, p11, p10]), mid.normalized(), tone)
			elif r1 <= 0.001:
				faces.add(PackedVector3Array([p00, p01, p10]), mid.normalized(), tone)
			else:
				faces.add(PackedVector3Array([p00, p01, p11, p10]), mid.normalized(), tone)

	var pieces: Array[Array] = [[faces_shape(faces), &"", Transform3D.IDENTITY]]
	var basket_col := Color(0.68, 0.46, 0.28, 1.0)
	var rope_col := Color(0.45, 0.31, 0.20, 1.0)
	var basket := Parts.cylinder(0.24, 0.18, 0.32, 6)
	pieces.append([painted(basket, basket_col), &"", Parts.at(Vector3(0, 0.16, 0))])
	for s in 4:
		var ang := TAU * float(s) / 4.0 + PI * 0.25
		var p_rope := Vector3(sin(ang) * 0.24, 0.50, cos(ang) * 0.24)
		pieces.append([painted(Parts.cylinder(0.015, 0.015, 0.44, 4), rope_col), &"", Parts.at(p_rope)])
	var mesh := merge(pieces)
	_cache[key] = mesh
	return mesh


## Delicate drifting dandelion seed (tiny stem + white radiating pappus puff).
static func dandelion_seed() -> ArrayMesh:
	var key := &"dandelion_seed"
	if _cache.has(key):
		return _cache[key]
	var faces := HubParts.Faces.new()
	var seed_col := Color(0.95, 0.88, 0.72, 1.0)
	var fluff_col := Color(1.0, 0.99, 0.97, 1.0)
	var bot := Vector3(0.0, -0.05, 0.0)
	var mid := Vector3(0.0, 0.06, 0.0)
	# Small visible seed body & stem.
	faces.add(PackedVector3Array([bot - Vector3(0.014, 0, 0), bot + Vector3(0.014, 0, 0),
		mid + Vector3(0.008, 0, 0), mid - Vector3(0.008, 0, 0)]), Vector3.BACK, seed_col)
	faces.add(PackedVector3Array([bot - Vector3(0.014, 0, 0), bot + Vector3(0.014, 0, 0),
		mid + Vector3(0.008, 0, 0), mid - Vector3(0.008, 0, 0)]), Vector3.FORWARD, seed_col)
	# 6 radiating white fluff bristles forming a light umbrella.
	for i in 6:
		var ang := TAU * float(i) / 6.0
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		var perp := Vector3(-radial.z, 0.0, radial.x) * 0.012
		var tip := mid + radial * 0.11 + Vector3.UP * 0.075
		var quad := PackedVector3Array([mid - perp, mid + perp, tip + perp * 0.6, tip - perp * 0.6])
		var n := Vector3(radial.x * 0.4, 0.9, radial.z * 0.4).normalized()
		faces.add(quad, n, fluff_col)
		faces.add(quad, -n, fluff_col)
	var mesh := Parts._colored_mesh(faces.verts, faces.normals, faces.colors, faces.indices)
	mesh.surface_set_material(0, HubParts.unshaded(Color.WHITE, true))
	_cache[key] = mesh
	return mesh
