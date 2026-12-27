extends "res://scripts/levels/parts_desert.gd"
## Builds one section of the cloud castle: floating islands of pale rock with a lilac stone court on
## top and clouds around their feet, castle walls, windmill towers and court scenery.
## Merging, collision and the far version come from the parts this file extends.

const Shapes := preload("res://scripts/levels/parts_meadow.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const SKY_NEW := {
	"land": Style.V2["sky"], "castle": true, "court": true, "machines": true, "clouds": true,
}
static var SKY_STYLE: Dictionary = _sky_style()
const CREAM := Color("efdcba")
const LILAC := Color("c6aedc")
const BLUSH := Color("ed9999")
const BLUE_GLASS := Color("53b9ec")
const PAD_BLUE := Color("4992ca")
const RIDE_GOLD := Color("ffcf75")
const CLOUD_SHADE := Color("cfafe0")
const CLOUD_WHITE := Color("f9dde9")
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
const DISTANT_BANDS: Array[Array] = [
	[0.0, 1.0, CREAM], [0.55, 0.98, CREAM], [4.3, 0.65, CLIFF_HIGH], [10.1, 0.02, CLIFF_LOW],
]

const CLOUD_LOW := Color(0.72, 0.62, 0.86)

## Offsets from each court centre, in metres. Flowers, inlaid stars, tower grass, then an
## optional rim sample for a cloud pair under the coping. The shelf and perch are kept clear.
const SKY_COURT_DECOR := {
	"start": [
		[Vector2(-4.6, 5.3), Vector2(4.7, 6), Vector2(5.4, -2.4), Vector2(-5.2, -3.7)],
		[Vector2(-3.8, -0.1), Vector2(3.6, 1.2)], [Vector2(-7.1, -6), Vector2(7, -6)], 7],
	"terrace": [
		[Vector2(4.2, 2.4), Vector2(-4.2, 3.6), Vector2(-4.8, -2.4)],
		[Vector2(3.1, -0.4), Vector2(-3.1, -1.7)], [Vector2(-5.9, -3.5)], 28],
	"garden": [
		[Vector2(-4.3, 3), Vector2(4, 3.4), Vector2(5.5, -2.9), Vector2(1.3, -5)],
		[Vector2(-2.8, 1.8), Vector2(6.5, 2.6)], [Vector2(-4.55, -4.1)], 31],
	"bailey": [
		[Vector2(-4.6, 3.7), Vector2(4.3, 5.7), Vector2(-3, -6.6)],
		[Vector2(-4.4, 2.3), Vector2(3.3, 0.8)], [Vector2(-7.3, -5.9), Vector2(7.3, -5.9)], 24],
	"millyard": [
		[Vector2(-4, 3.3), Vector2(4.3, 4.8), Vector2(-4, -4.5)],
		[Vector2(3.4, 2.5), Vector2(3.4, -3.5)], [Vector2(5.9, 5.4)], -1],
	"yard": [
		[Vector2(-3.3, 2.05), Vector2(4.4, 2.25), Vector2(-4.2, -4), Vector2(4.25, -3.8)],
		[Vector2(-3, -0.2), Vector2(3.35, -2.5)], [Vector2(-4.75, -2.4)], 29],
	"bell": [
		[Vector2(3.7, 3.2), Vector2(3, -1.2)], [Vector2(2.4, 1.25)], [Vector2(4.65, -2.6)], -1],
	"top": [
		[Vector2(-9, 10.4), Vector2(9, 10.4), Vector2(-10.5, 5.4), Vector2(10.5, 4),
			Vector2(-13.2, -5), Vector2(10.5, -2.5)],
		[Vector2(-5.2, 11), Vector2(5.2, 11), Vector2(8.7, -2.8)],
		[Vector2(-12.4, 12.4), Vector2(12.4, 12.4)], 6],
}

## The row of the place with the shapes of its islands: rounded rocks that run to a point, coping
## flush with the edge and raised paving.
static func _sky_style() -> Dictionary:
	var style: Dictionary = Style.ROWS["sky"].duplicate()
	style.merge({"rounded_cliff": true, "cliff_keel": 4.1, "coping_kerbs": true, "raised_path": true})
	return style


## What the far stand-in of the next shadow shape is painted with.
var _tone := WALL
var _tones: Array[Color] = []
## Approach to raised pads, projected onto the court for colour only.
var sky_pad_approaches: Array[PackedVector3Array] = []
## Keep the distant cliffs cheap when the castle and its storm court share a view.
var compact_court_lod := false
static var _banner: Mesh
static var _watch_towers: Dictionary = {}
static var _planter_hedge: Mesh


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
	if SKY_NEW["land"]:
		var rim := PackedVector2Array()
		for spot in edge:
			rim.append(spot + Vector2(top.x, top.z))
		var cliff := LandKit.cliff(rim, top.y, SKY_STYLE)
		var coping := LandKit.kerbs(rim, top.y, SKY_STYLE)
		var rounded := cliff.get_surface_count() > 0
		_look(cliff if rounded else _keel(top, edge, BANDS), &"", Transform3D.IDENTITY)
		_look(coping, &"", Transform3D.IDENTITY)
		_look(_court_cap(top, rx, rz, edge), &"", Transform3D.IDENTITY)
		if compact_court_lod:
			_far_pieces.append([_keel(top, edge, DISTANT_BANDS), &"", Transform3D.IDENTITY])
		else:
			_far_pieces.append([cliff if rounded else _keel(top, edge, DISTANT_BANDS), &"", Transform3D.IDENTITY])
		if rounded and not compact_court_lod:
			_far_pieces.append([coping, &"", Transform3D.IDENTITY])
	else:
		_look(_sand_cap(top, rx, rz, edge), &"", Transform3D.IDENTITY)
		_look(_keel(top, edge, BANDS), &"", Transform3D.IDENTITY)
		_far_pieces.append([_keel(top, edge, FAR_BANDS), &"", Transform3D.IDENTITY])
	_far_pieces.append([_fan(hull, SKY_STYLE.ground if SKY_NEW["land"] else COURT), &"", at(top)])
	_tone = CLIFF_HIGH
	_cast(cylinder(0.94, 0.88, 1.9, SIDES), at(top + Vector3.DOWN * 1.05, Vector3(rx, 1, rz)))
	_tone = WALL
	# Clouds hang around the foot of the rock, below everything that can be walked on.
	if SKY_NEW["clouds"]:
		_cloud_foot(top, rx, rz)
		return
	var puff_mesh := shaded(ball(1.0, 6), CLOUD_LOW, CLOUD)
	var count := clampi(int((rx + rz) * 0.6), 5, 14)
	for i in count:
		var angle := TAU * i / count + top.x
		var size := minf(rx, rz) * (0.30 + 0.08 * sin(i * 2.3))
		var spot := Vector3(sin(angle) * rx * 0.86, -3.4 - 0.7 * sin(i * 1.9) - size * 0.4, cos(angle) * rz * 0.86)
		var place := at(top + spot, Vector3(size * 1.35, size * 0.72, size * 1.35))
		_look(puff_mesh, &"", place)
		_far_pieces.append([puff_mesh, &"", place])


func _cloud_foot(top: Vector3, rx: float, rz: float) -> void:
	var puff_mesh := shaded(ball(1.0, 12), CLOUD_SHADE, CLOUD_WHITE)
	var far_puff := shaded(ball(1.0, 6), CLOUD_SHADE, CLOUD_WHITE)
	var count := 2 if minf(rx, rz) < 4.0 else 3
	for i in count:
		var angle := 1.02 + i * 1.87 + sin(top.z) * 0.25
		var size := clampf(minf(rx, rz) * (0.24 + 0.032 * sin(i * 2.3)), 0.84, 3.0)
		var spot := Vector3(sin(angle) * rx * 0.76, -3.9 - size * 0.35 + sin(i * 2.05) * 0.65, cos(angle) * rz * 0.76)
		var scale := Vector3(1.18, 0.69, 1.03) * size
		var place := at(top + spot, scale, Vector3(0, -angle, 0))
		_look(puff_mesh, &"", place)
		if i < 2:
			_far_pieces.append([far_puff, &"", place])


func _court_cap(top: Vector3, rx: float, rz: float, edge: PackedVector2Array) -> ArrayMesh:
	var rings := clampi(ceili(maxf(rx, rz) / 3.8), 2, 5) + 1
	var wear_width := minf(1.8 / minf(rx, rz), 0.33)
	var legs: Array[PackedVector3Array] = []
	for leg: PackedVector3Array in route + sky_pad_approaches:
		if absf(leg[0].y - top.y) <= 0.1 and absf(leg[1].y - top.y) <= 1.2:
			legs.append(leg)
	var points := PackedVector3Array([top])
	var colors := PackedColorArray([_court_color(top, 0.0, legs)])
	var indices := PackedInt32Array()
	for ring in range(1, rings + 1):
		var share := (1.0 - wear_width) * ring / float(rings - 1) if ring < rings else 1.0
		var wear := smoothstep(1.0 - wear_width, 1.0, share)
		for offset in edge:
			var spot := top + Vector3(offset.x, 0, offset.y) * share
			points.append(spot)
			colors.append(_court_color(spot, wear, legs))
	for i in EDGE:
		var next := (i + 1) % EDGE
		indices.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for ring in range(1, rings):
			var inner := 1 + (ring - 1) * EDGE
			var outer := inner + EDGE
			indices.append_array(PackedInt32Array([inner + i, outer + next, outer + i, inner + i, inner + next, outer + next]))
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	return _colored_mesh(points, normals, colors, indices)


func _court_legs(top: Vector3, rx: float, rz: float) -> Array[PackedVector3Array]:
	var legs: Array[PackedVector3Array] = []
	for leg in route:
		if absf(leg[0].y - top.y) > 0.1 or absf(leg[1].y - top.y) > 0.1:
			continue
		if table_reach(leg[0], top, rx, rz) <= 1.0 and table_reach(leg[1], top, rx, rz) <= 1.0:
			legs.append(leg)
	return legs


static func _court_color(spot: Vector3, wear: float, legs: Array[PackedVector3Array]) -> Color:
	var ground := Color("b6a0d9").lerp(Color("9880bd"), wear)
	var here := Vector2(spot.x, spot.z)
	var nearest := INF
	for leg in legs:
		var a := Vector2(leg[0].x, leg[0].z)
		var b := Vector2(leg[1].x, leg[1].z)
		nearest = minf(nearest, here.distance_to(Geometry2D.get_closest_point_to_segment(here, a, b)))
	var wash := 1.0 - smoothstep(0.75, 3.25, nearest)
	# The shared shader interpolates the detail mask from the vertices. Keep the route quiet under coins.
	return Color(ground.lerp(Color("e4b2bb"), wash * lerpf(0.87, 0.55, wear)), MODEL_ALPHA if wash > 0.72 else 1.0)


func sky_decorate_court(key: String, top: Vector3, rx: float, rz: float) -> void:
	if not SKY_NEW["land"] or not SKY_COURT_DECOR.has(key):
		return
	var decor: Array = SKY_COURT_DECOR[key]
	var out := Shapes.Facets.new()
	var flower_colors := PackedColorArray([Color("f4cf76").srgb_to_linear(),
		Color("fff2e4").srgb_to_linear(), Color("ea8b9d").srgb_to_linear()])
	var turn := top.x + top.z
	for offset: Vector2 in decor[0]:
		var foot := top + Vector3(offset.x, 0, offset.y)
		_sky_court_leaves(out, foot, turn, 1.0)
		for i in flower_colors.size():
			var along := Vector3(sin(turn + i * TAU / 3.0), 0, cos(turn + i * TAU / 3.0))
			var bloom := foot + along * (0.23 + 0.075 * i) + Vector3.UP * (0.18 + 0.045 * i)
			_sky_court_bloom(out, bloom, foot.y, flower_colors[i], turn + i, 0.135 + 0.02 * i)
		turn += 2.4
	for offset: Vector2 in decor[1]:
		_sky_court_star(out, top + Vector3(offset.x, 0, offset.y), turn)
		turn += 1.2
	for offset: Vector2 in decor[2]:
		var foot := top + Vector3(offset.x, 0, offset.y)
		_sky_court_leaves(out, foot, turn, 0.9)
		_sky_court_leaves(out, foot + Vector3(0.24, 0, 0.10), turn + 1.4, 0.68)
	# As with baked linear GLB colours, the section shader expects sRGB vertex input.
	for i in out.colors.size():
		out.colors[i] = Color(out.colors[i].linear_to_srgb(), MODEL_ALPHA)
	_look(_colored_mesh(out.verts, out.normals, out.colors, PackedInt32Array(range(out.verts.size()))),
		&"", Transform3D.IDENTITY)
	var rim_sample: int = decor[3]
	if rim_sample >= 0:
		var edge := outline(top, rx, rz)
		var offset := Vector3(edge[rim_sample].x, 0, edge[rim_sample].y)
		var along := Vector3.UP.cross(offset.normalized())
		var puff := _sky_court_cloud()
		for i in 2:
			var foot := top + offset - offset.normalized() * 0.74 + along * (i * 1.13)
			foot.y -= 1.38 + 0.22 * i
			_look(puff, &"", at(foot, Vector3(0.94, 0.56, 0.91) * (1.0 - 0.23 * i)))


static func _sky_court_cloud() -> ArrayMesh:
	var arrays := ball(1.0, 6).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	var low := CLOUD_SHADE.srgb_to_linear()
	var high := CLOUD_WHITE.srgb_to_linear()
	for point in points:
		var tone := low.lerp(high, point.y * 0.5 + 0.5)
		colors.append(Color(tone.linear_to_srgb(), MODEL_ALPHA))
	return _colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


static func _sky_court_leaves(out: Shapes.Facets, foot: Vector3, turn: float, size: float) -> void:
	var root := Color("648d70").srgb_to_linear()
	var tip := Color("a9c67a").srgb_to_linear()
	for i in 5:
		var angle := turn + i * 2.4
		var along := Vector3(sin(angle), 0, cos(angle)) * size
		var wide := Vector3.UP.cross(along) * 0.075
		var start := foot + along * (0.035 * i)
		var bend := start + along * 0.10 + Vector3.UP * (0.12 * size)
		var end := start + along * (0.20 + i * 0.02) + Vector3.UP * ((0.23 - 0.024 * i) * size)
		out.tri(start - wide, start + wide, bend, Vector3.UP, root, root, root.lerp(tip, 0.5))
		out.tri(start - wide, bend, end, Vector3.UP, root, tip, tip)


static func _sky_court_bloom(out: Shapes.Facets, center: Vector3, floor_y: float, petal: Color, turn: float, radius: float) -> void:
	var pollen := Color("dca457").srgb_to_linear()
	var rim := PackedVector3Array()
	var heart := PackedVector3Array()
	for i in 10:
		var angle := turn + TAU * i / 10.0
		var ray := Vector3(sin(angle), 0, cos(angle))
		rim.append(center + ray * radius * (1.0 if i % 2 == 0 else 0.57) + Vector3.UP * 0.024)
		heart.append(center + ray * radius * 0.26)
	for i in 10:
		var next := (i + 1) % 10
		out.quad(heart[i], rim[i], rim[next], heart[next], Vector3.UP, petal)
		out.tri(center, heart[i], heart[next], Vector3.UP, pollen, pollen, pollen)
	# Two crossed ribbons keep the little flowers attached to the bed in low views.
	var soil := Vector3(center.x, floor_y, center.z)
	var leaf := Color("789568").srgb_to_linear()
	for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		out.quad(soil - side * 0.022, soil + side * 0.022, center + side * 0.014,
			center - side * 0.014, side.cross(Vector3.UP), leaf)
		out.quad(soil + side * 0.022, soil - side * 0.022, center - side * 0.014,
			center + side * 0.014, Vector3.UP.cross(side), leaf)


static func _sky_court_star(out: Shapes.Facets, foot: Vector3, turn: float) -> void:
	var stone := Color("c9b1dc").srgb_to_linear()
	var inlay := Color("ead2dc").srgb_to_linear()
	var base := foot + Vector3.UP * 0.012
	var crest := foot + Vector3.UP * 0.021
	for i in 10:
		var angle := turn + TAU * i / 10.0
		var from := Vector3(sin(angle), 0, cos(angle))
		var to := Vector3(sin(angle + TAU / 10.0), 0, cos(angle + TAU / 10.0))
		out.tri(base, base + from * 0.56, base + to * 0.56, Vector3.UP, stone, stone, stone)
		var outer := 0.44 if i % 2 == 0 else 0.20
		out.tri(crest, crest + from * outer, crest + to * (0.64 - outer), Vector3.UP, inlay, inlay, inlay)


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
	if SKY_NEW["land"]:
		_court_paving(top, rx, rz)
		return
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


func _court_paving(top: Vector3, rx: float, rz: float) -> void:
	var run := PackedVector3Array()
	for leg in _court_legs(top, rx, rz):
		if not run.is_empty() and not run[-1].is_equal_approx(leg[0]):
			_look(LandKit.path_stones(run, SKY_STYLE), &"", Transform3D.IDENTITY)
			run.clear()
		if run.is_empty():
			run.append(leg[0])
		run.append(leg[1])
	if run.size() > 1:
		_look(LandKit.path_stones(run, SKY_STYLE), &"", Transform3D.IDENTITY)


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
	if SKY_NEW["court"]:
		stone(foot, size, Color(Color("d7bde0"), MODEL_ALPHA))
		paint(box(Vector3(size.x + 0.08, 0.36, size.z + 0.08)), Color(CREAM, MODEL_ALPHA), at(foot + Vector3.UP * (size.y - 0.18)))
		paint(box(Vector3(size.x + 0.06, 0.35, size.z + 0.06)), Color(CREAM.darkened(0.10), MODEL_ALPHA), at(foot + Vector3.UP * 0.175))
		paint(box(Vector3(size.x + 0.035, 0.14, size.z + 0.035)), Color(Color("dd9aaa"), MODEL_ALPHA),
			at(foot + Vector3.UP * (size.y - 0.57)))
		for side in 2:
			var turn := Basis(Vector3.UP, side * PI * 0.5)
			var depth := size.z if side == 0 else size.x
			_look(_arch_slit(depth * 0.5 + 0.012, 0.37, 1.3), &"",
				Transform3D(turn, foot + Vector3.UP * (size.y - 3.6)))
		return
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
	paint(box(size), LILAC if SKY_NEW["land"] else WALL, at(top + Vector3.DOWN * 0.8))
	paint(box(Vector3(length + 0.1, 0.3, width + 0.2)), CREAM if SKY_NEW["land"] else WALL_LIGHT, at(top + Vector3.DOWN * 1.5))
	var walk_top := top + Vector3.UP * (0.005 if not SKY_NEW["land"] else -0.020)
	paint(box(Vector3(length - 0.03, 0.05, width - 0.76)), Color(BLUSH, MODEL_ALPHA) if SKY_NEW["land"] else TILE, at(walk_top))
	if SKY_NEW["land"]:
		var ends := PackedVector3Array([top + Vector3.LEFT * (length * 0.5 - 0.30), top + Vector3.RIGHT * (length * 0.5 - 0.30)])
		var paving := SKY_STYLE.duplicate()
		paving["path_min_sides"] = 8
		paving["path_slab"] = Vector2(1.45, 1.85)
		paving["path_relief"] = 0.055
		_look(LandKit.path_stones(ends, paving), &"", Transform3D.IDENTITY)
	_cast(box(size - Vector3.ONE * 0.05), at(top + Vector3.DOWN * 0.8))
	for side: float in [-1.0, 1.0]:
		var rail := top + Vector3(0, 0.2, side * (width * 0.5 - 0.2))
		solid_box(rail, Vector3(length, 0.4, 0.4))
		if SKY_NEW["land"]:
			paint(box(Vector3(length, 0.22, 0.4)), Color(LILAC, MODEL_ALPHA), at(rail + Vector3.DOWN * 0.09))
			paint(box(Vector3(length, 0.18, 0.07)), Color(LILAC, MODEL_ALPHA),
				at(rail + Vector3(0, 0.11, side * 0.165)))
			var count := roundi(length / 1.7)
			for i in count:
				var x := length * ((i + 0.5) / count - 0.5)
				paint(box(Vector3(0.82, 0.40, 0.402)), Color(CREAM, MODEL_ALPHA), at(rail + Vector3.RIGHT * x))
		else:
			paint(box(Vector3(length, 0.4, 0.4)), WALL, at(rail))
			for i in int(length / 1.7):
				var x := -length * 0.5 + 0.85 + i * 1.7
				paint(box(Vector3(0.9, 0.5, 0.46)), WALL_LIGHT, at(rail + Vector3(x, 0.42, 0)))
	# Round feet that end in small clouds.
	for i in 3:
		var foot := top + Vector3((i - 1) * length * 0.36, -1.6, 0)
		paint(cylinder(1.5, 1.1, 4.0, 10), WALL_LOW, at(foot + Vector3.DOWN * 2.0))
		if SKY_NEW["clouds"]:
			_look(shaded(ball(1.0, 8), CLOUD_SHADE, CLOUD_WHITE), &"", at(foot + Vector3(0.4, -4.2, 1.45), Vector3(2.0, 1.19, 1.63)))
			continue
		for k in 3:
			_look(shaded(ball(1.0, 7), CLOUD_LOW, CLOUD), &"", at(foot + Vector3((k - 1) * 1.5, -4.2, 0.5 * (k % 2)), Vector3(1.8, 1.1, 1.8)))


## Tower of a windmill (sail_wheel.gd) beside its hub. The flat top can be stood on.
func mill_tower(hub: Vector3, top_y: float) -> void:
	var foot := Vector3(hub.x - 4.6, top_y, hub.z)
	var high := top_y - (hub.y - 7.0)
	solid_prism(foot, 2.1, 2.1, high)
	if SKY_NEW["machines"]:
		_look(_mill_drum(high), &"", at(foot))
	else:
		paint(cylinder(2.1, 2.5, high, 12), MILL, at(foot + Vector3.DOWN * high * 0.5))
		paint(cylinder(2.35, 2.35, 0.5, 12), WALL_LIGHT, at(foot + Vector3.DOWN * 0.27))
		paint(cylinder(2.3, 2.3, 0.4, 12), GOLD, at(foot + Vector3.DOWN * 1.0))
	_tone = MILL
	_cast(cylinder(2.0, 2.0, high, 8), at(foot + Vector3.DOWN * (high * 0.5 + 0.1)))
	_tone = WALL
	# Axle to the hub.
	paint(cylinder(0.32, 0.32, 1.9, 8), WALL_LOW, at(hub + Vector3(-2.5, 0, 0), Vector3.ONE, Vector3(0, 0, PI / 2)))
	var count := 3 if SKY_NEW["clouds"] else 6
	var puff_mesh := shaded(ball(1.0, 7), CLOUD_SHADE, CLOUD_WHITE) if SKY_NEW["clouds"] else shaded(ball(1.0, 7), CLOUD_LOW, CLOUD)
	for i in count:
		var angle := TAU * i / count
		_look(puff_mesh, &"", at(Vector3(foot.x + sin(angle) * 1.9, hub.y - 7.2, foot.z + cos(angle) * 1.9), Vector3(1.9, 1.25, 1.9)))


## The playable roof is one cream disc. Gold below it picks out the landing edge.
static func _mill_drum(height: float) -> ArrayMesh:
	var pieces: Array[Array] = [
		[_sky_mill_masonry(height), &"", at(Vector3.DOWN * height * 0.5)],
		[far_shaft(2.16, 2.13, 0.27, 16, Color(CREAM, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.135)],
		[far_shaft(2.13, 2.10, 0.18, 16, Color(CREAM.darkened(0.1), MODEL_ALPHA), false), &"", at(Vector3.DOWN * 0.36)],
	]
	# A thin inlay marks the deck without a raised railing.
	pieces.append([far_shaft(1.62, 1.62, 0.02, 14, Color(CREAM, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.008)])
	# The collar runs behind the sails and reads as tower masonry in a close side view.
	pieces.append([far_shaft(2.12, 2.12, 0.24, 16, Color(Color("edb1b0"), MODEL_ALPHA), false), &"",
		at(Vector3.DOWN * 1.63)])
	var window := _arch_slit(2.124, 0.22, 0.86, 2.1)
	for side in 2:
		pieces.append([window, &"", at(Vector3.DOWN * (height * 0.36 + side * height * 0.18),
			Vector3.ONE, Vector3(0, PI * 0.38 * side, 0))])
	return merge(pieces)


static func _sky_mill_masonry(height: float) -> ArrayMesh:
	var arrays := cylinder(2.1, 2.1, height, 16).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	var low := Color("bc9ac8").srgb_to_linear()
	var high := Color("e6c9da").srgb_to_linear()
	var fill := Color("f5dce8").srgb_to_linear()
	for i in points.size():
		# The east face borders the wheel lane and lies in shade in the last approach.
		var side_fill := smoothstep(-0.1, 0.90, normals[i].x) * 0.68
		var tone := low.lerp(high, points[i].y / height + 0.5).lerp(fill, side_fill)
		colors.append(Color(tone.linear_to_srgb(), MODEL_ALPHA))
	return _colored_mesh(points, normals, colors, arrays[Mesh.ARRAY_INDEX])


# --- Moving things ------------------------------------------------------------------------------

## Cloud pad (cloud_pad.gd) of radius 1, the top at y = 0.
static func pad_mesh() -> ArrayMesh:
	if SKY_NEW["machines"]:
		var dome := shaded(ball(1.0, 7), CLOUD_SHADE, CLOUD_WHITE)
		var ride: Array[Array] = [
			[painted(cylinder(1.0, 0.83, 0.30, 16), Color(PAD_BLUE, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.15)],
			[far_shaft(0.90, 0.90, 0.05, 16, Color(CREAM, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.023)],
			[far_shaft(0.73, 0.73, 0.05, 16, Color(BLUE_GLASS, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.02)],
			[far_shaft(0.31, 0.31, 0.05, 12, Color(CREAM, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.016)],
		]
		for i in 5:
			var angle := TAU * i / 5.0
			ride.append([dome, &"", at(Vector3(sin(angle) * 0.49, -0.49, cos(angle) * 0.49),
				Vector3(0.51, 0.31 - 0.04 * (i % 2), 0.51))])
		return merge(ride)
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
	if SKY_NEW["machines"]:
		var ride: Array[Array] = [
			[painted(box(size), Color(PAD_BLUE, MODEL_ALPHA)), &"", at(Vector3.DOWN * size.y * 0.5)],
			[painted(box(Vector3(size.x - 0.24, 0.06, size.z - 0.24)), Color(RIDE_GOLD, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.027)],
			[painted(box(Vector3(size.x - 0.53, 0.06, size.z - 0.53)), Color(CREAM, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.024)],
			[painted(box(Vector3(absf(sail_x) - size.x * 0.5 + 0.1, 0.12, 0.19)), Color(RIDE_GOLD, MODEL_ALPHA)), &"",
				at(Vector3((sail_x - size.x * 0.5) * 0.5, -size.y + 0.02, 0))],
		]
		return merge(ride)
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
		if SKY_NEW["machines"]:
			pieces.append([painted(box(Vector3(0.16, 0.21, reach + 0.2)), Color(MILL_LOW, MODEL_ALPHA)), &"",
				turn * at(Vector3(-0.08, 0, reach * 0.5))])
			pieces.append([painted(box(Vector3(0.10, 0.62, reach - 1.6)), Color(BLUSH, MODEL_ALPHA)), &"",
				turn * at(Vector3(-0.28, 0.35, reach * 0.5 + 0.35))])
			continue
		pieces.append([painted(box(Vector3(0.22, 0.26, reach + 0.2)), MILL_LOW), &"", turn * at(Vector3(0, 0, reach * 0.5))])
		pieces.append([painted(box(Vector3(0.08, 1.5, reach - 1.8)), WALL_LIGHT), &"", turn * at(Vector3(0, 0.85, reach * 0.5 + 0.3))])
		pieces.append([painted(box(Vector3(0.10, 0.34, reach - 1.8)), ROOF), &"", turn * at(Vector3(0, 1.4, reach * 0.5 + 0.3))])
	return merge(pieces)


## Break lines are inlaid on the existing square deck. Its visual moves with the plate.
static func court_plate(size: float, thickness: float) -> ArrayMesh:
	var piece := painted(box(Vector3(size, thickness, size)), Color(LILAC, MODEL_ALPHA))
	var panels := Shapes.Facets.new()
	var half := size * 0.5
	var edge := PackedVector3Array([
		Vector3(-half, 0.004, -half), Vector3(half, 0.004, -half),
		Vector3(half, 0.004, half), Vector3(-half, 0.004, half),
	])
	panels.quad(edge[0], edge[1], edge[2], edge[3], Vector3.UP, Color(CREAM, MODEL_ALPHA))
	var faults: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(-0.48, -0.27), Vector2(-0.22, -0.17), Vector2(-0.04, 0.06),
			Vector2(0.13, -0.03), Vector2(0.31, 0.20), Vector2(0.48, 0.26)]),
		PackedVector2Array([Vector2(-0.04, 0.06), Vector2(-0.16, 0.23), Vector2(-0.10, 0.38)]),
	]
	for fault in faults:
		for i in fault.size() - 1:
			var a := fault[i] * size
			var b := fault[i + 1] * size
			var side := (b - a).orthogonal().normalized() * 0.037
			panels.quad(Vector3(a.x - side.x, 0.008, a.y - side.y), Vector3(b.x - side.x, 0.008, b.y - side.y),
				Vector3(b.x + side.x, 0.008, b.y + side.y), Vector3(a.x + side.x, 0.008, a.y + side.y),
				Vector3.UP, Color(Color("8c6899"), MODEL_ALPHA))
	var deck := _colored_mesh(panels.verts, panels.normals, panels.colors, PackedInt32Array(range(panels.verts.size())))
	return merge([[piece, &"", at(Vector3.DOWN * thickness * 0.5)], [deck, &"", Transform3D.IDENTITY]])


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
		if SKY_NEW["court"]:
			var bounds := Vector3(3.0, 0.9, 0.9)
			solid_box(foot + Vector3.UP * bounds.y * size * 0.5, bounds * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(box(bounds * size - Vector3.ONE * 0.05), at(foot + Vector3.UP * bounds.y * size * 0.5, Vector3.ONE, Vector3(0, yaw, 0)))
			paint(box(Vector3(2.9, 0.34, 0.82)), Color(LILAC, MODEL_ALPHA), place * at(Vector3.UP * 0.17))
			paint(box(Vector3(3.0, 0.12, 0.9)), Color(CREAM, MODEL_ALPHA), place * at(Vector3.UP * 0.39))
			_look(_hedge_crown(), &"", place)
		else:
			stone(foot, Vector3(3.0, 0.9, 0.9) * size, Color(0.28, 0.58, 0.52), yaw)
			paint(box(Vector3(3.1, 0.2, 1.0)), Color(0.42, 0.72, 0.60), place * at(Vector3.UP * 0.86))
		return
	if SKY_NEW["court"]:
		match kind:
			"tree":
				_potted_tree(place)
			"turret":
				var coral := sin(foot.x + foot.z) > 0.2
				_look(_watch_tower(coral), &"", place)
			"banner":
				var standard := model("sky_court_standard")
				_look(standard if standard != null else _pink_banner(), &"", place)
	elif kind == "tree":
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
			_cast(cylinder(0.85, 0.9, 4.05, 8), place * at(Vector3.UP * 2.025))
			_tone = ROOF if not SKY_NEW["court"] or sin(foot.x + foot.z) > 0.2 else PAD_BLUE
			_cast(cylinder(0.05, 1.12, 1.5, 8), place * at(Vector3.UP * 4.8))
		"tree":
			solid_box(foot + Vector3.UP * 1.2 * size, Vector3(0.9, 2.4, 0.9) * size)
			_tone = LEAF
			if SKY_NEW["court"]:
				_cast(ball(0.65, 7), place * at(Vector3.UP * 1.67, Vector3(1, 1.13, 1)))
			else:
				_cast(ball(0.6, 7), place * at(Vector3.UP * 1.25))
				_cast(ball(0.4, 6), place * at(Vector3.UP * 2.1))
			_tone = WALL
			_cast(cylinder(0.45, 0.38, 0.5, 6), place * at(Vector3.UP * 0.25))
		"banner":
			_cast(cylinder(0.06, 0.06, 3.5, 4), place * at(Vector3.UP * 1.75))
			_tone = FLAG
			_cast(box(Vector3(1.4, 0.9, 0.05)), place * at(Vector3(0.75, 2.85, 0)))
	_tone = WALL


static func _watch_tower(coral: bool) -> Mesh:
	if _watch_towers.has(coral):
		return _watch_towers[coral]
	var roof := Color("ca617c") if coral else Color("5083c5")
	var band := Color("e7a2b1") if coral else Color("ffe6cc")
	var pieces: Array[Array] = [
		[shaded(cylinder(1.05, 1.05, 4.0, 16), Color("cbb0d6"), Color("ead7e2")), &"", at(Vector3.UP * 2.0)],
		[far_shaft(1.057, 1.14, 0.29, 16, Color(LILAC, MODEL_ALPHA), false), &"", at(Vector3.UP * 0.145)],
		[far_shaft(1.073, 1.08, 0.16, 16, Color(band, MODEL_ALPHA), false), &"", at(Vector3.UP * 3.50)],
		[far_shaft(1.16, 1.06, 0.21, 16, Color(CREAM, MODEL_ALPHA), false), &"", at(Vector3.UP * 3.895)],
		[far_shaft(1.24, 1.18, 0.13, 16, Color(roof.darkened(0.12), MODEL_ALPHA), false), &"", at(Vector3.UP * 4.036)],
		[far_shaft(0.06, 1.24, 1.58, 16, Color(roof, MODEL_ALPHA), false), &"", at(Vector3.UP * 4.89)],
		[painted(ball(0.12, 6), Color(RIDE_GOLD, MODEL_ALPHA)), &"", at(Vector3.UP * 5.72)],
		[_arch_slit(1.069, 0.15, 0.52, 1.05), &"", at(Vector3.UP * 2.21)],
	]
	var tower := merge(pieces)
	_watch_towers[coral] = tower
	return tower


static func _arch_slit(front: float, half: float, rise: float, radius := 0.0) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for layer in 2:
		var border := layer == 0
		var width := half if border else half * 0.72
		var base := 0.0 if border else width * 0.42
		var depth := front + 0.008 * layer
		var arch := PackedVector3Array([Vector3(-width, base, depth), Vector3(width, base, depth)])
		for i in 7:
			var angle := PI * i / 6.0
			arch.append(Vector3(cos(angle) * width, rise + sin(angle) * width, depth))
		var first := points.size()
		for point in arch:
			if radius > 0.0:
				point.z -= radius - sqrt(radius * radius - point.x * point.x)
			points.append(point)
			normals.append(Vector3.BACK)
			var tint := Color("967184") if border else Color("e8a76d").lerp(Color("ffdfa3"), point.y / (rise + half))
			colors.append(Color(tint, MODEL_ALPHA))
		for i in range(1, arch.size() - 1):
			order.append_array(PackedInt32Array([first, first + i + 1, first + i]))
	return _colored_mesh(points, normals, colors, order)


static func _hedge_crown() -> Mesh:
	if _planter_hedge:
		return _planter_hedge
	var rim := PackedVector2Array([
		Vector2(-1.34, -0.445), Vector2(1.34, -0.445), Vector2(1.49, -0.29), Vector2(1.49, 0.29),
		Vector2(1.34, 0.445), Vector2(-1.34, 0.445), Vector2(-1.49, 0.29), Vector2(-1.49, -0.29),
	])
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for row in 3:
		for spot in rim:
			var spread := Vector2(0.94, 0.80) if row == 2 else Vector2.ONE
			points.append(Vector3(spot.x * spread.x, [0.44, 0.70, 0.90][row], spot.y * spread.y))
			var straight := Vector3(clampf(spot.x * 4.0, -1.0, 1.0), 0, clampf(spot.y * 4.0, -1.0, 1.0))
			normals.append((straight + Vector3.UP * 2.1).normalized() if row == 2 else straight.normalized())
			colors.append(Color(Color("497f50").lerp(Color("93c264"), row * 0.5), MODEL_ALPHA))
	for i in 8:
		var next := (i + 1) % 8
		for row in 2:
			var a := row * 8 + i
			var b := row * 8 + next
			order.append_array(PackedInt32Array([a, b, a + 8, b, b + 8, a + 8]))
	for i in range(1, 7):
		order.append_array(PackedInt32Array([16, 16 + i, 17 + i]))
	_planter_hedge = _colored_mesh(points, normals, colors, order)
	return _planter_hedge


func _potted_tree(place: Transform3D) -> void:
	_look(painted(cylinder(0.55, 0.41, 0.58, 8), Color(LILAC, MODEL_ALPHA)), &"", place * at(Vector3.UP * 0.29))
	_look(painted(cylinder(0.58, 0.55, 0.13, 8), Color(CREAM, MODEL_ALPHA)), &"", place * at(Vector3.UP * 0.54))
	_look(painted(cylinder(0.22, 0.27, 0.62, 5), Color(Color("936f62"), MODEL_ALPHA)), &"", place * at(Vector3.UP * 0.85))
	_look(_sway_crown(), &"", place * at(Vector3.UP * 1.66, Vector3(0.70, 0.74, 0.69)))


static func _sway_crown() -> ArrayMesh:
	var source := ball(1.0, 12)
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	for point in points:
		var height := (point.y + 1.0) * 0.5
		var tint := Color("3a6e4c").lerp(Color("8cc45e"), height)
		colors.append(Color(tint, lerpf(0.97, 0.70, height)))
	return _colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])
