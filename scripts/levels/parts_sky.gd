extends "res://scripts/levels/parts_desert.gd"
## Builds one section of the cloud castle: floating islands of pale rock with a lilac stone court on
## top and clouds around their feet, castle walls, windmill towers and the Sculta props sky_*.
## Merging, collision and the far version come from the parts this file extends.

const Shapes := preload("res://scripts/levels/parts_meadow.gd")
const COURT := Color(0.70, 0.64, 0.82)
const COURT_LIGHT := Color(0.80, 0.75, 0.88)
const COURT_DEEP := Color(0.62, 0.55, 0.77)
const RIM := Color(0.92, 0.80, 0.66)
const RIM_LOW := Color(0.78, 0.66, 0.76)
const TILE := Color(0.92, 0.82, 0.69)
const WALL := Color(0.86, 0.74, 0.70)
const WALL_LOW := Color(0.68, 0.56, 0.68)
const WALL_LIGHT := Color(0.92, 0.84, 0.77)
const CLIFF_HIGH := Color(0.80, 0.68, 0.78)
const CLIFF_MID := Color(0.66, 0.56, 0.74)
const CLIFF_LOW := Color(0.52, 0.46, 0.68)
const ROOF := Color(0.90, 0.40, 0.42)
## Windmills and what belongs to them.
const MILL := Color(0.85, 0.50, 0.44)
const MILL_LOW := Color(0.70, 0.33, 0.36)
const FLAG := Color(0.93, 0.42, 0.50)
const LEAF := Color(0.30, 0.62, 0.50)
const LEAF_LOW := Color(0.16, 0.44, 0.44)
const GOLD := Color(1.0, 0.76, 0.22)
const CLOUD := Color(0.95, 0.92, 0.97)
## Underside of an island from the rim down: [depth, share of the outline, colour].
const BANDS: Array[Array] = [
	[0.2, 1.0, RIM], [0.75, 1.0, RIM], [0.8, 0.975, RIM_LOW], [1.5, 0.965, CLIFF_HIGH], [3.2, 0.86, CLIFF_HIGH],
	[5.6, 0.62, CLIFF_MID], [8.6, 0.32, CLIFF_LOW], [11.0, 0.03, CLIFF_LOW],
]
const FAR_BANDS: Array[Array] = [[0.0, 1.0, RIM], [0.8, 1.0, RIM], [3.2, 0.86, CLIFF_HIGH], [11.0, 0.03, CLIFF_LOW]]

const CLOUD_LOW := Color(0.72, 0.62, 0.86)

## What the far stand-in of the next shadow shape is painted with.
var _tone := WALL
var _tones: Array[Color] = []
static var _banner: Mesh


## The same mesh with colours from `low` at its foot to `high` at its top, without ground detail.
static func shaded(source: Mesh, low: Color, high: Color) -> ArrayMesh:
	var from := source.surface_get_arrays(0)
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var bounds := source.get_aabb()
	var colors := PackedColorArray()
	for point in points:
		colors.append(Color(low.lerp(high, (point.y - bounds.position.y) / bounds.size.y), MODEL_ALPHA))
	return _colored_mesh(points, from[Mesh.ARRAY_NORMAL], colors, from[Mesh.ARRAY_INDEX])


func _cast(mesh: Mesh, xform: Transform3D) -> void:
	super(mesh, xform)
	_tones.append(_tone)


## As in the desert, but the plain shapes keep the colours of what they stand for.
func finish_far(near_range: float) -> void:
	for i in _shadows.size():
		_far_pieces.append([painted(_shadows[i][0], _tones[i]), &"", _shadows[i][2]])
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = merge(_far_pieces)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = near_range
	finish()
	(_root.get_node("Looks") as GeometryInstance3D).visibility_range_end = near_range
	_root.add_child(far)


# --- Ground -------------------------------------------------------------------------------------

## Floating island; same outline and collision as the tables of rock of the desert.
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
	_look(_sand_cap(top, rx, rz, edge), &"", Transform3D.IDENTITY)
	_look(_keel(top, edge, BANDS), &"", Transform3D.IDENTITY)
	_far_pieces.append([_keel(top, edge, FAR_BANDS), &"", Transform3D.IDENTITY])
	_far_pieces.append([_fan(hull, COURT), &"", at(top)])
	_tone = CLIFF_HIGH
	_cast(cylinder(0.94, 0.88, 1.9, SIDES), at(top + Vector3.DOWN * 1.05, Vector3(rx, 1, rz)))
	_tone = WALL
	# Clouds hang around the foot of the rock, below everything that can be walked on.
	var puff_mesh := shaded(ball(1.0, 6), CLOUD_LOW, CLOUD)
	var count := clampi(int((rx + rz) * 0.6), 5, 14)
	for i in count:
		var angle := TAU * i / count + top.x
		var size := minf(rx, rz) * (0.30 + 0.08 * sin(i * 2.3))
		var spot := Vector3(sin(angle) * rx * 0.86, -3.4 - 0.7 * sin(i * 1.9) - size * 0.4, cos(angle) * rz * 0.86)
		var place := at(top + spot, Vector3(size * 1.35, size * 0.72, size * 1.35))
		_look(puff_mesh, &"", place)
		_far_pieces.append([puff_mesh, &"", place])


## Underside of an island: a rim of set stones, then rock that runs to a point.
static func _keel(top: Vector3, edge: PackedVector2Array, bands: Array[Array]) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for k in range(1, bands.size()):
		for i in EDGE:
			var corners: Array[Vector3] = []
			for spot: Array in [[k - 1, i], [k - 1, i + 1], [k, i + 1], [k, i]]:
				var band: Array = bands[spot[0]]
				var flat: Vector2 = edge[spot[1] % EDGE] * band[1]
				if band[0] > 2.0:
					flat *= 1.0 + 0.07 * sin(spot[1] % EDGE * 2.1 + top.x + spot[0])
				corners.append(top + Vector3(flat.x, -band[0], flat.y))
			var normal := (corners[2] - corners[0]).cross(corners[1] - corners[3]).normalized()
			if normal.dot(Vector3(corners[0].x - top.x, 0, corners[0].z - top.z)) < 0.0:
				normal = -normal
			var start := verts.size()
			var tone := 0.05 * sin(i * 1.7 + k)
			var color: Color = bands[k][2]
			color = color.lightened(tone) if tone > 0.0 else color.darkened(-tone)
			for corner in corners:
				verts.append(corner)
				normals.append(normal)
				colors.append(color)
			indices.append_array(PackedInt32Array([start, start + 1, start + 2, start, start + 2, start + 3]))
	return _colored_mesh(verts, normals, colors, indices)


func _sand_color(noise: FastNoiseLite, point: Vector3, top: Vector3, reach: float) -> Color:
	var patch := noise.get_noise_2d(point.x * 0.9, point.z * 0.9)
	var color := COURT.lerp(COURT_DEEP, smoothstep(0.08, 0.32, patch) * 0.7)
	color = color.lerp(COURT_LIGHT, smoothstep(0.08, 0.32, -patch) * 0.8)
	return color.lerp(RIM, smoothstep(0.88, 1.0, reach) * 0.55)


## Way of warm tiles along the route.
func pave(top: Vector3, rx: float, rz: float, keep_clear: Array[Vector3]) -> void:
	var slabs := Shapes.Facets.new()
	var index := 0
	for leg in route:
		if absf(leg[0].y - top.y) > 0.1 or absf(leg[1].y - top.y) > 0.1:
			continue
		var length := leg[0].distance_to(leg[1])
		var ahead := (leg[1] - leg[0]).normalized()
		for i in int(length / 1.5):
			index += 1
			var spot: Vector3 = leg[0] + ahead * (0.75 + i * 1.5)
			if table_reach(spot, top, rx, rz) > 0.93 or keep_clear.any(func(pos: Vector3) -> bool: return pos.distance_to(spot) < 2.0):
				continue
			# Two slabs of cut stone in a row, the joint now left, now right.
			var side := ahead.cross(Vector3.UP)
			var joint := 0.5 * sin(index * 2.4)
			for half: float in [-1.0, 1.0]:
				var outer := half * (1.75 + 0.2 * sin(index * 1.7 + half))
				if table_reach(spot + side * outer, top, rx, rz) > 0.95:
					outer = half * 1.0
				_slab(slabs, spot, side, ahead, joint + half * 0.05, outer, TILE.lightened(0.10 + 0.10 * sin(index * 2.9 + half * 1.4)))
	if not slabs.verts.is_empty():
		_look(_colored_mesh(slabs.verts, slabs.normals, slabs.colors, PackedInt32Array(range(slabs.verts.size()))), &"", Transform3D.IDENTITY)


## One flat stone with a bevelled edge between two distances to the side, 1.4 m long.
static func _slab(facets: Shapes.Facets, middle: Vector3, side: Vector3, ahead: Vector3, inner: float, outer: float, color: Color) -> void:
	var foot := PackedVector3Array()
	var cap := PackedVector3Array()
	var heart := middle + side * (inner + outer) * 0.5
	for corner: Vector2 in [Vector2(inner, -0.7), Vector2(outer, -0.62), Vector2(outer, 0.64), Vector2(inner, 0.7)]:
		var spot := middle + side * corner.x + ahead * corner.y
		foot.append(spot + Vector3.DOWN * 0.03)
		cap.append(spot.move_toward(heart, 0.09) + Vector3.UP * 0.035)
	facets.quad(cap[0], cap[1], cap[2], cap[3], Vector3.UP, Color(color, MODEL_ALPHA))
	for i in 4:
		var next := (i + 1) % 4
		facets.quad(foot[i], foot[next], cap[next], cap[i], (foot[i] + foot[next]) * 0.5 - heart + Vector3.UP * 0.2, Color(color.darkened(0.16), MODEL_ALPHA))


## Climbable tower block with battlement bands. The top is flat.
func keep_block(foot: Vector3, size: Vector3) -> void:
	stone(foot, size, WALL)
	paint(box(Vector3(size.x + 0.16, 0.5, size.z + 0.16)), WALL_LOW, at(foot + Vector3.UP * 0.25))
	paint(box(Vector3(size.x + 0.14, 0.34, size.z + 0.14)), WALL_LIGHT, at(foot + Vector3.UP * (size.y - 0.16)))
	paint(box(Vector3(size.x + 0.08, 0.3, size.z + 0.08)), FLAG, at(foot + Vector3.UP * (size.y - 0.85)))
	for face in 4:
		var turn := Basis(Vector3.UP, face * PI / 2)
		var out := (size.z if face % 2 == 0 else size.x) * 0.5
		for row in int(size.y / 2.2):
			paint(box(Vector3(0.5, 0.9, 0.06)), WALL_LOW, Transform3D(turn, foot + turn * Vector3(0, 1.6 + row * 2.2, out + 0.01)))


## Long wall to walk on along X, with low battlements at both sides. `top` is the middle of the top.
func rampart(top: Vector3, length: float, width: float) -> void:
	var size := Vector3(length, 1.6, width)
	solid_box(top + Vector3.DOWN * 0.8, size)
	paint(box(size), WALL, at(top + Vector3.DOWN * 0.8))
	paint(box(Vector3(length + 0.1, 0.3, width + 0.2)), WALL_LIGHT, at(top + Vector3.DOWN * 1.5))
	paint(box(Vector3(length - 0.2, 0.05, width - 1.0)), TILE, at(top + Vector3.UP * 0.005))
	_cast(box(size - Vector3.ONE * 0.05), at(top + Vector3.DOWN * 0.8))
	for side: float in [-1.0, 1.0]:
		var rail := top + Vector3(0, 0.2, side * (width * 0.5 - 0.2))
		solid_box(rail, Vector3(length, 0.4, 0.4))
		paint(box(Vector3(length, 0.4, 0.4)), WALL, at(rail))
		for i in int(length / 1.7):
			var x := -length * 0.5 + 0.85 + i * 1.7
			paint(box(Vector3(0.9, 0.5, 0.46)), WALL_LIGHT, at(rail + Vector3(x, 0.42, 0)))
	# Round feet that end in small clouds.
	for i in 3:
		var foot := top + Vector3((i - 1) * length * 0.36, -1.6, 0)
		paint(cylinder(1.5, 1.1, 4.0, 10), WALL_LOW, at(foot + Vector3.DOWN * 2.0))
		for k in 3:
			_look(shaded(ball(1.0, 7), CLOUD_LOW, CLOUD), &"", at(foot + Vector3((k - 1) * 1.5, -4.2, 0.5 * (k % 2)), Vector3(1.8, 1.1, 1.8)))


## Tower of a windmill (sail_wheel.gd) beside its hub. The flat top can be stood on.
func mill_tower(hub: Vector3, top_y: float) -> void:
	var foot := Vector3(hub.x - 4.6, top_y, hub.z)
	var high := top_y - (hub.y - 7.0)
	solid_prism(foot, 2.1, 2.1, high)
	paint(cylinder(2.1, 2.5, high, 12), MILL, at(foot + Vector3.DOWN * high * 0.5))
	paint(cylinder(2.35, 2.35, 0.5, 12), WALL_LIGHT, at(foot + Vector3.DOWN * 0.27))
	paint(cylinder(2.3, 2.3, 0.4, 12), GOLD, at(foot + Vector3.DOWN * 1.0))
	_tone = MILL
	_cast(cylinder(2.0, 2.0, high, 8), at(foot + Vector3.DOWN * (high * 0.5 + 0.1)))
	_tone = WALL
	# Axle to the hub.
	paint(cylinder(0.32, 0.32, 1.9, 8), WALL_LOW, at(hub + Vector3(-2.5, 0, 0), Vector3.ONE, Vector3(0, 0, PI / 2)))
	for i in 6:
		var angle := TAU * i / 6.0
		_look(shaded(ball(1.0, 7), CLOUD_LOW, CLOUD), &"", at(Vector3(foot.x + sin(angle) * 1.9, hub.y - 7.2, foot.z + cos(angle) * 1.9), Vector3(1.9, 1.25, 1.9)))


# --- Moving things ------------------------------------------------------------------------------

## Cloud pad (cloud_pad.gd) of radius 1, the top at y = 0.
static func pad_mesh() -> ArrayMesh:
	var puff_mesh := shaded(ball(1.0, 8), CLOUD_LOW, CLOUD)
	var pieces: Array[Array] = [
		[painted(cylinder(0.86, 0.94, 0.12, 14), Color(CLOUD, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.06)],
		[painted(cylinder(0.52, 0.52, 0.12, 14), Color(0.52, 0.76, 0.98, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.045)],
		[painted(cylinder(0.36, 0.36, 0.12, 14), Color(CLOUD, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.03)],
		[puff_mesh, &"", at(Vector3(0, -0.62, 0), Vector3(0.72, 0.5, 0.72))],
	]
	for i in 8:
		var angle := TAU * i / 8.0
		pieces.append([puff_mesh, &"", at(Vector3(sin(angle) * 0.80, -0.40, cos(angle) * 0.80), Vector3(0.36, 0.40 + 0.06 * (i % 2), 0.36))])
	return merge(pieces)


## Golden ring that is lit while a jump would be a high one.
static func pad_ring() -> Mesh:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.56
	ring.outer_radius = 0.84
	ring.rings = 20
	ring.ring_segments = 4
	ring.material = unshaded(Color(1.0, 0.80, 0.16))
	return ring


## Floor of a windmill basket, the top at y = 0, with the arm that reaches to its sail.
static func basket_mesh(size: Vector3, sail_x: float) -> ArrayMesh:
	var pieces: Array[Array] = [
		[painted(box(Vector3(size.x, 0.18, size.z)), WALL_LIGHT), &"", at(Vector3.DOWN * 0.09)],
		[painted(box(Vector3(size.x - 0.16, 0.16, size.z - 0.16)), MILL), &"", at(Vector3.DOWN * 0.24)],
		[painted(box(Vector3(size.x - 0.9, 0.04, size.z - 0.9)), TILE), &"", at(Vector3.UP * 0.005)],
		[painted(box(Vector3(absf(sail_x) + 0.2, 0.2, 0.3)), GOLD), &"", at(Vector3(sail_x * 0.5, -0.3, 0))],
	]
	return merge(pieces)


## Four sails around the hub in the plane of Y and Z.
static func sail_mesh(reach: float) -> ArrayMesh:
	var pieces: Array[Array] = [[painted(cylinder(0.75, 0.75, 0.5, 12), GOLD), &"", at(Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2))]]
	for i in 4:
		var turn := Transform3D(Basis(Vector3.RIGHT, i * PI / 2), Vector3.ZERO)
		pieces.append([painted(box(Vector3(0.22, 0.26, reach + 0.2)), MILL_LOW), &"", turn * at(Vector3(0, 0, reach * 0.5))])
		pieces.append([painted(box(Vector3(0.08, 1.5, reach - 1.8)), WALL_LIGHT), &"", turn * at(Vector3(0, 0.85, reach * 0.5 + 0.3))])
		pieces.append([painted(box(Vector3(0.10, 0.34, reach - 1.8)), ROOF), &"", turn * at(Vector3(0, 1.4, reach * 0.5 + 0.3))])
	return merge(pieces)


# The banner model is blue; here its cloth is pink like the evening.
static func _pink_banner() -> Mesh:
	if not _banner:
		var arrays := model("sky_banner").surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			if colors[i].b > colors[i].r + 0.12:
				colors[i] = Color(FLAG.lerp(MILL_LOW, 0.5 - colors[i].v * 0.5), colors[i].a)
		_banner = _colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])
	return _banner


# --- Props --------------------------------------------------------------------------------------

func thing(kind: String, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var place := at(foot, Vector3.ONE * size, Vector3(0, yaw, 0))
	if kind == "hedge":
		stone(foot, Vector3(3.0, 0.9, 0.9) * size, Color(0.28, 0.58, 0.52), yaw)
		paint(box(Vector3(3.1, 0.2, 1.0)), Color(0.42, 0.72, 0.60), place * at(Vector3.UP * 0.86))
		return
	if kind == "tree":
		# Clipped castle tree in a stone tub.
		_look(painted(cylinder(0.52, 0.42, 0.5, 8), Color(RIM, MODEL_ALPHA)), &"", place * at(Vector3.UP * 0.25))
		_look(painted(cylinder(0.09, 0.09, 1.7, 5), Color(0.55, 0.38, 0.32, MODEL_ALPHA)), &"", place * at(Vector3.UP * 1.2))
		_look(shaded(ball(1.0, 10), LEAF_LOW, LEAF), &"", place * at(Vector3.UP * 1.25, Vector3(0.72, 0.61, 0.72)))
		_look(shaded(ball(1.0, 9), LEAF, LEAF.lightened(0.25)), &"", place * at(Vector3.UP * 2.12, Vector3(0.48, 0.43, 0.48)))
	else:
		_look(_pink_banner() if kind == "banner" else model("sky_" + kind), &"", place)
	match kind:
		"turret":
			solid_prism(foot + Vector3.UP * 4.0 * size, 1.05 * size, 1.05 * size, 4.0 * size)
			_cast(cylinder(0.85, 0.9, 3.0, 8), place * at(Vector3.UP * 1.5))
			_tone = ROOF
			_cast(cylinder(0.05, 1.2, 1.5, 8), place * at(Vector3.UP * 3.8))
		"tree":
			solid_box(foot + Vector3.UP * 1.2 * size, Vector3(0.9, 2.4, 0.9) * size)
			_tone = LEAF
			_cast(ball(0.6, 7), place * at(Vector3.UP * 1.25))
			_cast(ball(0.4, 6), place * at(Vector3.UP * 2.1))
			_tone = WALL
			_cast(cylinder(0.45, 0.38, 0.5, 6), place * at(Vector3.UP * 0.25))
		"banner":
			_cast(cylinder(0.06, 0.06, 3.5, 4), place * at(Vector3.UP * 1.75))
			_tone = FLAG
			_cast(box(Vector3(1.4, 0.9, 0.05)), place * at(Vector3(0.75, 2.85, 0)))
	_tone = WALL
