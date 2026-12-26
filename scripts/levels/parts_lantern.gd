extends "res://scripts/levels/parts_sky.gd"
## Builds one section of the lantern valley: floating gardens of blue-green moss at night, with pale
## stones along the way, a light rim all around, stone bridges, paper lanterns and pines.
## Merging, collision and the far version come from the parts this file extends.

const MOSS := Color(0.17, 0.44, 0.38)
const MOSS_LIGHT := Color(0.28, 0.57, 0.42)
const MOSS_DEEP := Color(0.14, 0.35, 0.40)
const EDGE_STONE := Color(0.80, 0.77, 0.98)
const EDGE_LOW := Color(0.50, 0.44, 0.78)
const STEP := Color(0.94, 0.84, 0.70)
const STEP_COOL := Color(0.78, 0.76, 0.88)
const CRAG_HIGH := Color(0.39, 0.33, 0.66)
const CRAG_MID := Color(0.30, 0.25, 0.56)
const CRAG_LOW := Color(0.22, 0.19, 0.46)
const MASONRY := Color(0.58, 0.53, 0.82)
const MASONRY_LOW := Color(0.40, 0.35, 0.64)
const MASONRY_LIGHT := Color(0.84, 0.84, 0.98)
const LACQUER := Color(0.86, 0.28, 0.32)
const LACQUER_LOW := Color(0.62, 0.18, 0.34)
const TIMBER := Color(0.44, 0.25, 0.34)
const NEEDLE := Color(0.14, 0.42, 0.40)
const NEEDLE_LIGHT := Color(0.30, 0.64, 0.50)
const BLOSSOM := Color(0.92, 0.42, 0.68)
const BLOSSOM_LIGHT := Color(0.99, 0.62, 0.82)
## Underside of an island from the rim down: [depth, share of the outline, colour]. The rock below the
## rim has half as many corners (_rock) and starts behind it, so there is no crack between them.
const RIM_BANDS: Array[Array] = [[0.0, 1.03, EDGE_STONE], [0.44, 1.03, EDGE_STONE], [1.1, 0.985, EDGE_LOW]]
const ROCK_BANDS: Array[Array] = [[0.9, 0.96, CRAG_HIGH], [3.4, 0.84, CRAG_HIGH], [6.0, 0.58, CRAG_MID], [9.0, 0.30, CRAG_LOW], [11.5, 0.03, CRAG_LOW]]
static var _blossom: Mesh
const FAR_NIGHT_BANDS: Array[Array] = [[0.0, 1.03, EDGE_STONE], [0.6, 1.0, EDGE_STONE], [3.4, 0.84, CRAG_HIGH], [11.5, 0.03, CRAG_LOW]]


## The blossom tree with deeper pink petals than the model has; the trunk keeps its colour.
static func _deep_blossom() -> Mesh:
	if _blossom == null:
		var from := model("lantern_blossom").surface_get_arrays(0)
		var colors: PackedColorArray = from[Mesh.ARRAY_COLOR]
		for i in colors.size():
			if colors[i].r > 0.65:
				colors[i] = Color(colors[i].r, colors[i].g * 0.72, colors[i].b * 0.90, colors[i].a)
		_blossom = _colored_mesh(from[Mesh.ARRAY_VERTEX], from[Mesh.ARRAY_NORMAL], colors, from[Mesh.ARRAY_INDEX])
	return _blossom


func island(top: Vector3, rx: float, rz: float, _foot := 0.0) -> void:
	var edge := outline(top, rx, rz)
	var points := PackedVector3Array()
	var hull := PackedVector3Array()
	for spot in edge:
		points.append(Vector3(spot.x, 0, spot.y))
		points.append(Vector3(spot.x, -11.5, spot.y))
		hull.append(Vector3(spot.x, 0, spot.y))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape(shape, top)
	_look(_moss_cap(top, rx, rz, edge), &"", Transform3D.IDENTITY)
	_look(_keel(top, edge, RIM_BANDS), &"", Transform3D.IDENTITY)
	_look(_rock(top, edge, ROCK_BANDS), &"", Transform3D.IDENTITY)
	_far_pieces.append([_rock(top, edge, FAR_NIGHT_BANDS), &"", Transform3D.IDENTITY])
	_far_pieces.append([_fan(hull, MOSS), &"", at(top)])
	_tone = CRAG_HIGH
	_cast(cylinder(0.94, 0.88, 1.9, SIDES), at(top + Vector3.DOWN * 1.05, Vector3(rx, 1, rz)))
	_tone = MASONRY


## As _keel, with every second corner of the outline only.
static func _rock(top: Vector3, edge: PackedVector2Array, bands: Array[Array]) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var sides := edge.size() / 2
	for k in range(1, bands.size()):
		for i in sides:
			var corners: Array[Vector3] = []
			for spot: Array in [[k - 1, i], [k - 1, i + 1], [k, i + 1], [k, i]]:
				var band: Array = bands[spot[0]]
				var corner: int = spot[1] % sides * 2
				var flat: Vector2 = edge[corner] * band[1]
				if band[0] > 2.0:
					flat *= 1.0 + 0.07 * sin(corner * 2.1 + top.x + spot[0])
				corners.append(top + Vector3(flat.x, -band[0], flat.y))
			var normal := (corners[2] - corners[0]).cross(corners[1] - corners[3]).normalized()
			if normal.dot(Vector3(corners[0].x - top.x, 0, corners[0].z - top.z)) < 0.0:
				normal = -normal
			var tone := 0.05 * sin(i * 3.1 + k)
			var color: Color = bands[k][2]
			color = color.lightened(tone) if tone > 0.0 else color.darkened(-tone)
			var start := verts.size()
			for corner in corners:
				verts.append(corner)
				normals.append(normal)
				colors.append(color)
			indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
	return _colored_mesh(verts, normals, colors, indices)


## Moss with a bright band of set stones along the edge, so that every edge can be seen at night.
func _moss_cap(top: Vector3, rx: float, rz: float, edge: PackedVector2Array) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 23
	noise.frequency = 0.11
	var short := minf(rx, rz)
	var reaches := PackedFloat32Array()
	var rings := clampi(ceili(maxf(rx, rz) / 3.0), 1, 5)
	for k in range(1, rings + 1):
		reaches.append((1.0 - 0.42 / short) * k / rings)
	var verts := PackedVector3Array([top])
	var colors := PackedColorArray([_sand_color(noise, top, top, 0.0)])
	var indices := PackedInt32Array()
	for reach in reaches:
		for spot in edge:
			var point := top + Vector3(spot.x, 0, spot.y) * reach
			verts.append(point)
			colors.append(_sand_color(noise, point, top, reach))
	var count := edge.size()
	for i in count:
		var next := (i + 1) % count
		indices.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for k in range(1, rings):
			var inner := 1 + (k - 1) * count
			var outer := 1 + k * count
			indices.append_array(PackedInt32Array([inner + i, outer + next, outer + i, inner + i, inner + next, outer + next]))
	# The stone rim: a ring of its own with a hard edge to the moss.
	for i in count:
		var start := verts.size()
		var tone := EDGE_STONE if i % 2 else EDGE_STONE.darkened(0.07)
		for spot: Vector2 in [edge[i] * reaches[-1], edge[(i + 1) % count] * reaches[-1], edge[(i + 1) % count] * 1.03, edge[i] * 1.03]:
			verts.append(top + Vector3(spot.x, 0.0, spot.y))
			colors.append(Color(tone, MODEL_ALPHA))
		indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	return _colored_mesh(verts, normals, colors, indices)


func _sand_color(noise: FastNoiseLite, point: Vector3, _top: Vector3, _reach: float) -> Color:
	var patch := noise.get_noise_2d(point.x * 0.9, point.z * 0.9)
	var color := MOSS.lerp(MOSS_DEEP, smoothstep(0.08, 0.32, patch) * 0.7)
	return color.lerp(MOSS_LIGHT, smoothstep(0.08, 0.32, -patch) * 0.8)


## Bright flat stones along the route, larger and smaller ones in turn.
func pave(top: Vector3, rx: float, rz: float, keep_clear: Array[Vector3]) -> void:
	var index := 0
	var flat := cylinder(0.96, 1.0, 0.06, 8)
	flat.cap_bottom = false
	for leg in route:
		if absf(leg[0].y - top.y) > 0.1 or absf(leg[1].y - top.y) > 0.1:
			continue
		var length := leg[0].distance_to(leg[1])
		var ahead := (leg[1] - leg[0]).normalized()
		var side := ahead.cross(Vector3.UP)
		for i in int(length / 1.4):
			index += 1
			var spot: Vector3 = leg[0] + ahead * (0.7 + i * 1.4) + side * (0.22 * sin(index * 2.4))
			if table_reach(spot, top, rx, rz) > 0.90 or keep_clear.any(func(pos: Vector3) -> bool: return pos.distance_to(spot) < 1.1):
				continue
			var wide := 1.0 + 0.16 * sin(index * 1.7)
			_look(painted(flat, Color(STEP if index % 3 else STEP_COOL, MODEL_ALPHA)), &"", at(spot, Vector3(wide * 0.86, 1, 0.60), Vector3(0, atan2(ahead.x, ahead.z) + PI / 8 + 0.1 * sin(index * 5.1), 0)))


## Stone bridge to walk on along X with low walls. `top` is the middle of the top.
func rampart(top: Vector3, length: float, width: float) -> void:
	var size := Vector3(length, 1.2, width)
	solid_box(top + Vector3.DOWN * 0.6, size)
	paint(box(size), MASONRY_LOW, at(top + Vector3.DOWN * 0.6))
	paint(box(Vector3(length + 0.1, 0.24, width + 0.2)), MASONRY_LIGHT, at(top + Vector3.DOWN * 0.14))
	paint(box(Vector3(length - 0.2, 0.05, width - 1.0)), Color(MASONRY, MODEL_ALPHA), at(top + Vector3.UP * 0.005))
	_cast(box(size - Vector3.ONE * 0.05), at(top + Vector3.DOWN * 0.6))
	for i in int(length / 1.6):
		var x := -length * 0.5 + 0.8 + i * 1.6
		paint(box(Vector3(1.1, 0.02, width - 1.5)), Color(STEP if i % 2 else STEP_COOL, MODEL_ALPHA), at(top + Vector3(x, 0.03, 0)))
	for side: float in [-1.0, 1.0]:
		var rail := top + Vector3(0, 0.2, side * (width * 0.5 - 0.2))
		solid_box(rail, Vector3(length, 0.4, 0.4))
		paint(box(Vector3(length, 0.4, 0.4)), MASONRY, at(rail))
		paint(box(Vector3(length + 0.1, 0.12, 0.5)), MASONRY_LIGHT, at(rail + Vector3.UP * 0.22))
	# Round arches under the bridge, on two feet that end in rock.
	for i in 2:
		var foot := top + Vector3((i * 2 - 1) * length * 0.30, -1.2, 0)
		paint(cylinder(1.7, 1.2, 2.0, 10), MASONRY_LOW, at(foot + Vector3.DOWN * 1.0))
		paint(cylinder(1.2, 0.1, 6.5, 10), CRAG_MID, at(foot + Vector3.DOWN * 5.2))


## Climbable block of masonry with a flat top.
func keep_block(foot: Vector3, size: Vector3) -> void:
	stone(foot, size, MASONRY)
	paint(box(Vector3(size.x + 0.16, 0.5, size.z + 0.16)), MASONRY_LOW, at(foot + Vector3.UP * 0.25))
	paint(box(Vector3(size.x + 0.2, 0.3, size.z + 0.2)), MASONRY_LIGHT, at(foot + Vector3.UP * (size.y - 0.14)))
	paint(box(Vector3(size.x + 0.08, 0.24, size.z + 0.08)), LACQUER, at(foot + Vector3.UP * (size.y - 0.7)))


func thing(kind: String, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var place := at(foot, Vector3.ONE * size, Vector3(0, yaw, 0))
	_look(_deep_blossom() if kind == "blossom" else model("lantern_" + ("bell" if kind == "bells" else kind)), &"", place)
	match kind:
		"pine":
			solid_prism(foot + Vector3.UP * 4.4 * size, 0.42 * size, 0.42 * size, 4.4 * size)
			_tone = NEEDLE
			for pad: Vector4 in [Vector4(-0.75, 2.1, -0.1, 1.0), Vector4(1.25, 2.9, 0.15, 0.95), Vector4(0.1, 4.0, -0.1, 0.9)]:
				_cast(cylinder(pad.w * 0.6, pad.w, 0.4, 7), place * at(Vector3(pad.x, pad.y, pad.z)))
		"blossom":
			solid_prism(foot + Vector3.UP * 3.6 * size, 0.42 * size, 0.42 * size, 3.6 * size)
			_tone = BLOSSOM
			_cast(ball(1.0, 7), place * at(Vector3(0, 3.0, 0), Vector3(1.7, 0.75, 1.0)))
			_tone = BLOSSOM_LIGHT
			_cast(ball(1.0, 6), place * at(Vector3(0, 3.7, -0.2), Vector3(1.0, 0.8, 1.0)))
		"stone":
			solid_prism(foot + Vector3.UP * 1.65 * size, 0.42 * size, 0.42 * size, 1.65 * size)
			_tone = MASONRY
			_cast(cylinder(0.2, 0.4, 1.3, 6), place * at(Vector3.UP * 0.65))
			_cast(cylinder(0.15, 0.6, 0.35, 6), place * at(Vector3.UP * 1.42))
	_tone = MASONRY
