extends "res://scripts/levels/parts_sky.gd"
## One merged section of the lantern valley, with its existing solids and shadow proxy.

const Kit := preload("res://scripts/levels/land_kit.gd")
const PALETTE: Dictionary = Style.ROWS["lantern"]
## How this place uses the land kit, on top of its row of colours.
const LAND := {
	"rounded_cliff": true, "cliff_graded": true, "cliff_open_top": true,
	"cliff_rock_width": Vector2(4.9, 8.2), "cliff_bulge": Vector2(0.09, 0.23), "cliff_overhang": 0.94,
	"kerb_group_spacing": 3.0, "flush_kerbs": true, "kerb_width": 0.32,
	"raised_path": true, "path_slab": Vector2(0.86, 1.44), "path_relief": 0.035,
}
const LANTERN_NEW := {
	"land": Style.V2["lantern"],
	"stones": true,
	"bridge": true,
	"torii": true,
	"pagoda": true,
	"trees": true,
	"flowers": true,
	"stone_lanterns": true,
	"lamp_wash": true,
	"switch_posts": true,
	"switch_pads": true,
	"switch_paper": true,
	"far": true,
}

var ground_lamps := PackedVector3Array()
var garden_way := PackedVector2Array()
var paper_lights: Array[Array] = []
var _island_shadows := PackedInt32Array()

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
	if LANTERN_NEW["land"]:
		_garden_land(top, rx, rz, edge)
		_island_shadows.append(_shadows.size())
	else:
		_look(_moss_cap(top, rx, rz, edge), &"", Transform3D.IDENTITY)
		_look(_keel(top, edge, RIM_BANDS), &"", Transform3D.IDENTITY)
		_look(_rock(top, edge, ROCK_BANDS), &"", Transform3D.IDENTITY)
		_far_pieces.append([_rock(top, edge, FAR_NIGHT_BANDS), &"", Transform3D.IDENTITY])
		_far_pieces.append([_fan(hull, MOSS), &"", at(top)])
	_tone = CRAG_HIGH
	var shadow_sides: int = 8 if LANTERN_NEW["land"] else SIDES
	_cast(cylinder(0.94, 0.88, 1.9, shadow_sides), at(top + Vector3.DOWN * 1.05, Vector3(rx, 1, rz)))
	_tone = MASONRY


func finish_far(near_range: float) -> void:
	for i in _shadows.size():
		if i not in _island_shadows:
			_far_pieces.append([painted(_shadows[i][0], _tones[i]), &"", _shadows[i][2]])
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = merge(_far_pieces)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.visibility_range_begin = near_range
	finish()
	var near := _root.get_node("Looks") as MeshInstance3D
	var bounds := near.mesh.get_aabb().merge(far.mesh.get_aabb())
	near.custom_aabb = bounds
	far.custom_aabb = bounds
	near.visibility_range_end = near_range
	_root.add_child(far)


static func _land_style(top: Vector3) -> Dictionary:
	var style: Dictionary = PALETTE.duplicate()
	style.merge(LAND, true)
	style.seed = int(style.seed) + roundi(top.x * 13.0 - top.z * 17.0)
	return style


func _garden_land(top: Vector3, rx: float, rz: float, edge: PackedVector2Array) -> void:
	# No grass lip: from the walking edge it would cross the flush kerbs as a broken green line.
	var style := _land_style(top)
	var small: bool = minf(rx, rz) < 4.0
	if small:
		var radius := minf(rx, rz)
		style.depth = Vector2(radius * 1.55, radius * 1.40)
		style.cliff_limit = radius * 1.55
		style.rock = (style.rock as Color).lerp(style.rock_base, 0.24)
	var rim := PackedVector2Array()
	for point in edge:
		rim.append(point + Vector2(top.x, top.z))
	var depth: Vector2 = style.depth
	var cliff_depth := minf(depth.x + depth.y, float(style.get("cliff_limit", INF)))
	var cliff: ArrayMesh = Kit.cliff(rim, top.y, style)
	if cliff.get_surface_count() == 0:
		var fallback_bands: Array[Array] = [
			[0.0, 1.0, style.rock], [0.9, 0.99, style.rock],
			[cliff_depth * 0.36, 0.92, style.rock], [cliff_depth, 0.30, style.rock_base],
		]
		cliff = _rock(top, edge, fallback_bands, false, 1)
	var rings := ceili(maxf(rx, rz) / 4.0) + (1 if small else 2)
	var cap := _garden_cap(top, edge, style, rings)
	_look(cap, &"", Transform3D.IDENTITY)
	_look(cliff, &"", Transform3D.IDENTITY)
	_look(Kit.kerbs(rim, top.y, style), &"", Transform3D.IDENTITY)
	var coast := PackedVector2Array()
	var turf := PackedVector3Array()
	for i in range(0, edge.size(), 3):
		turf.append(Vector3(edge[i].x, 0, edge[i].y))
		coast.append(edge[i])
	var bands: Array[Array] = [
		[0.0, 1.0, style.kerb_color], [0.37, 1.0, style.kerb_color],
		[cliff_depth * 0.22, 0.90, style.rock], [cliff_depth, 0.30, style.rock_base],
	]
	_far_pieces.append([_rock(top, coast, bands, true, 1), &"", Transform3D.IDENTITY])
	_far_pieces.append([_fan(turf, style.ground), &"", at(top)])


func _garden_cap(top: Vector3, edge: PackedVector2Array, style: Dictionary, rings: int) -> ArrayMesh:
	var verts := PackedVector3Array([top])
	var colors := PackedColorArray([_garden_tone(top, Vector2.ZERO, 0.0, style)])
	var order := PackedInt32Array()
	var count: int = edge.size()
	for row in rings:
		for point in edge:
			var reach := (float(row + 1) / (rings - 1)) * (1.0 - 0.49 / point.length())
			if row == rings - 1:
				reach = 1.0
			var offset := point * reach
			var world := top + Vector3(offset.x, 0, offset.y)
			colors.append(_garden_tone(world, offset, reach, style))
			if row == rings - 1:
				world.y -= 0.019
			verts.append(world)
	for i in count:
		var next := (i + 1) % count
		var first := 1 + i
		var second := 1 + next
		order.append_array(PackedInt32Array([0, second, first]))
		for row in rings - 1:
			var inner_a := first + row * count
			var inner_b := second + row * count
			order.append_array(PackedInt32Array([inner_a, inner_b + count, inner_a + count, inner_a, inner_b, inner_b + count]))
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	return _colored_mesh(verts, normals, colors, order)


static func garden_way_distance(point: Vector2, way: PackedVector2Array) -> float:
	var distance := INF
	for i in range(1, way.size()):
		var closest := Geometry2D.get_closest_point_to_segment(point, way[i - 1], way[i])
		distance = minf(distance, point.distance_to(closest))
	return distance


func _garden_tone(world: Vector3, offset: Vector2, reach: float, style: Dictionary) -> Color:
	var ground: Color = style.ground
	var shade: Color = style.ground_shade
	var wave := 0.63 * sin(world.x * 0.48 + world.z * 0.23) + 0.37 * cos(world.z * 0.55 - world.x * 0.25)
	var moss := Color("4f916a").lerp(ground, smoothstep(-0.75, 0.73, wave))
	var wear := 1.0 - smoothstep(0.25, 2.9, garden_way_distance(offset, garden_way))
	var rim := smoothstep(0.74, 1.0, reach)
	var color := moss.lerp(Color("83a276"), 0.73 * wear)
	color = color.lerp(shade, rim * (0.69 - 0.24 * wear))
	return _lamp_wash(world, color)


func _lamp_wash(point: Vector3, color: Color) -> Color:
	if not LANTERN_NEW["lamp_wash"]:
		return color
	var weight := 0.0
	for lamp in ground_lamps:
		weight = maxf(weight, 1.0 - smoothstep(0.20, 2.75, point.distance_to(lamp)))
	return color.lerp(Color(0.73, 0.55, 0.23, color.a), weight * 0.40)


## Little details in the ground and night-light batches, below the paving stones' visual scale.
func garden_detail(kind: String, foot: Vector3, angle: float, size: float, index: int) -> void:
	var pose := at(foot, Vector3.ONE * size, Vector3(0, angle, 0))
	match kind:
		"petal":
			var shape := PackedVector3Array([
				Vector3(-0.08, 0.010, -0.01), Vector3(0.015, 0.026, -0.053),
				Vector3(0.094, 0.014, 0.016), Vector3(0.003, 0.008, 0.049),
			])
			var colors := PackedColorArray([Color("ae6c94"), Color("d389ad"), Color("b6739a"), Color("9f658d")])
			for i in colors.size():
				colors[i].a = MODEL_ALPHA
			var normals := PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
			_look(_colored_mesh(shape, normals, colors, PackedInt32Array([0, 1, 2, 0, 2, 3])), &"", pose)
		"stone":
			var pebble := cylinder(0.071, 0.115, 0.074, 5)
			pebble.cap_bottom = false
			var tinted := shaded(pebble, Color("514b70"), Color("8986a2") if index == 0 else Color("747f90"))
			_look(tinted, &"", pose * at(Vector3.UP * 0.035, Vector3(1.2, 1.0, 0.82)))
		"tuft":
			_look(_garden_tuft(), &"", pose)
		"mushroom":
			var stem := cylinder(0.024, 0.035, 0.16, 5)
			stem.cap_bottom = false
			stem.cap_top = false
			_look(shaded(stem, Color("626285"), Color("a1aeaa")), &"", pose * at(Vector3.UP * 0.08))
			var cap := shaded(ball(0.115, 5), Color("64837e"), Color("b4d5b5"))
			var arrays := cap.surface_get_arrays(0)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i in colors.size():
				colors[i].a = 1.0
			var glow := _colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])
			paper_lights.append([glow, &"", pose * at(Vector3.UP * 0.177, Vector3(1.0, 0.42, 0.87))])


static func _garden_tuft() -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
		var side := out.cross(Vector3.UP)
		var middle := out * 0.07 + Vector3.UP * (0.15 + 0.025 * i)
		var start := points.size()
		points.append_array(PackedVector3Array([
			out * 0.015, middle + side * 0.038, out * 0.18 + Vector3.UP * (0.20 + 0.03 * i),
			middle - side * 0.038,
		]))
		normals.append_array(PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]))
		colors.append_array(PackedColorArray([
			Color("316653"), Color("51836a"), Color("72a387"), Color("497860"),
		]))
		indices.append_array(PackedInt32Array([
			start, start + 1, start + 2, start, start + 2, start + 3,
			start, start + 2, start + 1, start, start + 3, start + 2,
		]))
	for i in colors.size():
		colors[i].a = MODEL_ALPHA
	return _colored_mesh(points, normals, colors, indices)


## The distant silhouette uses the same palette with fewer corners than the walking edge.
static func _rock(top: Vector3, edge: PackedVector2Array, bands: Array[Array], plain := false, stride := 2) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var sides: int = edge.size() / stride
	for k in range(1, bands.size()):
		for i in sides:
			var corners: Array[Vector3] = []
			for spot: Array in [[k - 1, i], [k - 1, i + 1], [k, i + 1], [k, i]]:
				var band: Array = bands[spot[0]]
				var corner: int = spot[1] % sides * stride
				var flat: Vector2 = edge[corner] * band[1]
				if band[0] > 2.0:
					flat *= 1.0 + 0.07 * sin(corner * 2.1 + top.x + spot[0])
				corners.append(top + Vector3(flat.x, -band[0], flat.y))
			var normal := (corners[2] - corners[0]).cross(corners[1] - corners[3]).normalized()
			if normal.dot(Vector3(corners[0].x - top.x, 0, corners[0].z - top.z)) < 0.0:
				normal = -normal
			var tone := 0.05 * sin(i * 3.1 + k)
			var start := verts.size()
			for corner_index in corners.size():
				var corner := corners[corner_index]
				var row := k - 1 if LANTERN_NEW["land"] and corner_index < 2 else k
				var color: Color = bands[row][2]
				color = color.lightened(tone) if tone > 0.0 else color.darkened(-tone)
				verts.append(corner)
				normals.append(normal)
				colors.append(Color(color, MODEL_ALPHA) if plain and k != 2 else color)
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
func pave_route(top: Vector3, rx: float, rz: float, keep_clear: Array[Vector3], way: PackedVector2Array) -> void:
	if LANTERN_NEW["stones"]:
		_pave_way(top, way)
		return
	var index := 0
	var flat := cylinder(0.96, 1.0, 0.06, 8)
	flat.cap_bottom = false
	for leg: PackedVector3Array in route:
		if absf(leg[0].y - top.y) > 0.1 or absf(leg[1].y - top.y) > 0.1:
			continue
		var length: float = leg[0].distance_to(leg[1])
		var ahead: Vector3 = (leg[1] - leg[0]).normalized()
		var side := ahead.cross(Vector3.UP)
		for i in int(length / 1.4):
			index += 1
			var spot: Vector3 = leg[0] + ahead * (0.7 + i * 1.4) + side * (0.22 * sin(index * 2.4))
			if table_reach(spot, top, rx, rz) > 0.90 or keep_clear.any(func(pos: Vector3) -> bool: return pos.distance_to(spot) < 1.1):
				continue
			var wide := 1.0 + 0.16 * sin(index * 1.7)
			_look(painted(flat, Color(STEP if index % 3 else STEP_COOL, MODEL_ALPHA)), &"", at(spot, Vector3(wide * 0.86, 1, 0.60), Vector3(0, atan2(ahead.x, ahead.z) + PI / 8 + 0.1 * sin(index * 5.1), 0)))


func _pave_way(top: Vector3, way: PackedVector2Array) -> void:
	var style := _land_style(top)
	var run := PackedVector3Array()
	var length := 0.0
	for i in way.size():
		run.append(top + Vector3(way[i].x, 0.0, way[i].y))
		if i > 0:
			length += way[i - 1].distance_to(way[i])
	var count := clampi(roundi(length / 2.0), 5, 8)
	var step := length / count
	style.path_count = count
	style.path_slab = Vector2(minf(0.92, step * 0.58), minf(1.62, step * 0.84))
	_look(Kit.path_stones(run, style), &"", Transform3D.IDENTITY)


## Stone bridge to walk on along X with low walls. `top` is the middle of the top.
func rampart(top: Vector3, length: float, width: float) -> void:
	var size := Vector3(length, 1.2, width)
	solid_box(top + Vector3.DOWN * 0.6, size)
	var slab_tone := Color(MASONRY_LOW, MODEL_ALPHA) if LANTERN_NEW["bridge"] else MASONRY_LOW
	paint(box(size), slab_tone, at(top + Vector3.DOWN * 0.6))
	_cast(box(size - Vector3.ONE * 0.05), at(top + Vector3.DOWN * 0.6))
	if LANTERN_NEW["bridge"]:
		var style: Dictionary = PALETTE.duplicate()
		style.deck_ropes = false
		style.deck_plank_step = 1.8
		var end := Vector3.RIGHT * length * 0.5
		var deck := Kit.deck(top - end + Vector3.UP * 0.012, top + end + Vector3.UP * 0.012, width - 0.8, 0, style)
		var arrays := deck.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in points.size():
			colors[i] = _lamp_wash(points[i], colors[i])
		_look(_colored_mesh(points, arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX]), &"", Transform3D.IDENTITY)
	else:
		paint(box(Vector3(length + 0.1, 0.24, width + 0.2)), MASONRY_LIGHT, at(top + Vector3.DOWN * 0.14))
		paint(box(Vector3(length - 0.2, 0.05, width - 1.0)), Color(MASONRY, MODEL_ALPHA), at(top + Vector3.UP * 0.005))
		for i in int(length / 1.6):
			var x := -length * 0.5 + 0.8 + i * 1.6
			paint(box(Vector3(1.1, 0.02, width - 1.5)), Color(STEP if i % 2 else STEP_COOL, MODEL_ALPHA), at(top + Vector3(x, 0.03, 0)))
	for side: float in [-1.0, 1.0]:
		var rail := top + Vector3(0, 0.2, side * (width * 0.5 - 0.2))
		solid_box(rail, Vector3(length, 0.4, 0.4))
		if LANTERN_NEW["bridge"]:
			_bridge_rail(rail, length)
		else:
			paint(box(Vector3(length, 0.4, 0.4)), MASONRY, at(rail))
			paint(box(Vector3(length + 0.1, 0.12, 0.5)), MASONRY_LIGHT, at(rail + Vector3.UP * 0.22))
	var torii: ArrayMesh = model("lantern_torii") if LANTERN_NEW["torii"] else null
	for i in 2:
		var foot := top + Vector3((i * 2 - 1) * length * 0.30, -1.2, 0)
		if torii:
			var gate_foot := top + Vector3((i * 2 - 1) * length * 0.385, 0.40, 0)
			var place := at(gate_foot, Vector3(1.77, 1.80, 1.0), Vector3(0, PI * 0.5, 0))
			_look(torii, &"", place)
			# The gate has no collision for the player, only the camera has to stay out of it.
			camera_mesh(_root, torii, place)
			paint(cylinder(1.58, 0.16, 7.6, 7), Color(CRAG_MID, MODEL_ALPHA), at(foot + Vector3.DOWN * 3.79))
		else:
			paint(cylinder(1.7, 1.2, 2.0, 10), MASONRY_LOW, at(foot + Vector3.DOWN * 1.0))
			paint(cylinder(1.2, 0.1, 6.5, 10), CRAG_MID, at(foot + Vector3.DOWN * 5.2))


func _bridge_rail(rail: Vector3, length: float) -> void:
	paint(box(Vector3(length, 0.28, 0.40)), Color(LACQUER_LOW, MODEL_ALPHA), at(rail + Vector3.DOWN * 0.06))
	paint(box(Vector3(length, 0.12, 0.40)), Color(LACQUER.lightened(0.1), MODEL_ALPHA), at(rail + Vector3.UP * 0.14))
	var post := shaded(box(Vector3(0.36, 0.42, 0.42)), LACQUER_LOW, Color("de9264"))
	for i in 5:
		var along := lerpf(-length * 0.5 + 0.21, length * 0.5 - 0.21, float(i) / 4.0)
		_look(post, &"", at(rail + Vector3(along, 0.015, 0)))


## Climbable block of masonry with a flat top.
func keep_block(foot: Vector3, size: Vector3) -> void:
	stone(foot, size, MASONRY)
	paint(box(Vector3(size.x + 0.16, 0.5, size.z + 0.16)), MASONRY_LOW, at(foot + Vector3.UP * 0.25))
	paint(box(Vector3(size.x + 0.2, 0.3, size.z + 0.2)), MASONRY_LIGHT, at(foot + Vector3.UP * (size.y - 0.14)))
	paint(box(Vector3(size.x + 0.08, 0.24, size.z + 0.08)), LACQUER, at(foot + Vector3.UP * (size.y - 0.7)))


func thing(kind: String, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var place := at(foot, Vector3.ONE * size, Vector3(0, yaw, 0))
	var authored: ArrayMesh = null
	var paper: ArrayMesh = null
	if kind in ["pine", "blossom"] and LANTERN_NEW["trees"]:
		authored = model("lantern_" + kind + "_v2")
	elif kind == "bells" and LANTERN_NEW["flowers"]:
		authored = model("lantern_flowers")
	elif kind == "stone" and LANTERN_NEW["stone_lanterns"]:
		paper = model("lantern_stone_paper")
		if paper:
			authored = model("lantern_stone_v2")
	if authored:
		_look(authored, &"", place)
		if paper:
			paper_lights.append([paper, &"", place])
	else:
		_look(_deep_blossom() if kind == "blossom" else model("lantern_" + ("bell" if kind == "bells" else kind)), &"", place)
	match kind:
		"pine":
			solid_prism(foot + Vector3.UP * 4.4 * size, 0.42 * size, 0.42 * size, 4.4 * size)
			if authored:
				var turn := Basis(Vector3.UP, yaw)
				camera_box(_root, foot + turn * Vector3(-0.28, 2.2, 0) * size, Vector3(2.95, 1.4, 2.1) * size, yaw)
				camera_box(_root, foot + turn * Vector3(-0.12, 3.48, 0) * size, Vector3(1.95, 1.52, 1.66) * size, yaw)
			else:
				var turn := Basis(Vector3.UP, yaw)
				camera_box(_root, foot + turn * Vector3(0.25, 2.5, 0) * size, Vector3(3.88, 1.45, 2.2) * size, yaw)
				camera_box(_root, foot + turn * Vector3(0, 4.07, 0) * size, Vector3(1.8, 1.38, 2.0) * size, yaw)
			_tone = NEEDLE
			if authored:
				_cast(cylinder(0.67, 1.0, 1.18, 6), place * at(Vector3(0, 3.17, 0), Vector3(1.38, 1, 0.80)))
			else:
				for pad: Vector4 in [Vector4(-0.75, 2.1, -0.1, 1.0), Vector4(1.25, 2.9, 0.15, 0.95), Vector4(0.1, 4.0, -0.1, 0.9)]:
					_cast(cylinder(pad.w * 0.6, pad.w, 0.4, 7), place * at(Vector3(pad.x, pad.y, pad.z)))
		"blossom":
			solid_prism(foot + Vector3.UP * 3.6 * size, 0.42 * size, 0.42 * size, 3.6 * size)
			_tone = BLOSSOM
			if authored:
				_cast(cylinder(0.86, 1.22, 1.35, 7), place * at(Vector3(0, 3.62, 0), Vector3(1.35, 1, 0.85)))
			else:
				_cast(ball(1.0, 7), place * at(Vector3(0, 3.0, 0), Vector3(1.7, 0.75, 1.0)))
				_tone = BLOSSOM_LIGHT
				_cast(ball(1.0, 6), place * at(Vector3(0, 3.7, -0.2), Vector3(1.0, 0.8, 1.0)))
		"stone":
			solid_prism(foot + Vector3.UP * 1.65 * size, 0.42 * size, 0.42 * size, 1.65 * size)
			_tone = MASONRY
			if authored:
				_cast(cylinder(0.5, 0.4, 1.56, 6), place * at(Vector3.UP * 0.78))
			else:
				_cast(cylinder(0.2, 0.4, 1.3, 6), place * at(Vector3.UP * 0.65))
				_cast(cylinder(0.15, 0.6, 0.35, 6), place * at(Vector3.UP * 1.42))
	_tone = MASONRY
