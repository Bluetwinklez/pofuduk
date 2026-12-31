extends RefCounted
## Terrain, curved paths, calm faceted water, foam rings, waterfalls, and volcano for Palm Volcano Island.

const LevelParts := preload("res://scripts/level_parts.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const FallShader := preload("res://shaders/fountain.gdshader")

const SAND_MAIN := Color("dfbf8d")
const SAND_LIGHT := Color("e6c996")
const SAND_DARK := Color("d9a86c")
const SAND_EDGE := Color("b58257")
const GRASS_MAIN := Color("287a49")
const GRASS_LIGHT := Color("329052")
const GRASS_SHADE := Color("205e3e")
const GRASS_EDGE := Color("194833")
const BASALT_TOP := Color("6b4e4a")
const BASALT_MID := Color("513b3c")
const BASALT_LOW := Color("3a2c33")
const CLIFF_GRASS_BAND := Color("a68064")
const CLIFF_WET_TOP := Color("452d25")
const CLIFF_WET_LOW := Color("311e18")
const LAVA_BASE := Color("463840")
const LAVA_DARK := Color("2d232a")
const LAVA_PATH := Color("69534a")

const WATER_FOAM := Color("e8fffc")
const WATER_SHALLOW := Color("52d3cf")
const WATER_MID := Color("14899e")
const WATER_DEEP := Color("105670")
const WATER_LANE := Color("26baba")
const WATER_CHEVRON := Color("c6f3ef")

## How far the island wall stands out from the rim at the waterline.
const LOW_FOOT := 1.3
const TALL_FOOT := 1.9

static var _water_noise_cache: FastNoiseLite


static func tint(mesh: Mesh, color: Color) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	colors.resize(vertices.size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


static func style_copy(seed_offset := 0) -> Dictionary:
	var s: Dictionary = Style.ROWS["palm"].duplicate()
	s["seed"] = int(s["seed"]) + seed_offset
	return s


## Merges convex 2D shore pieces into one non-self-intersecting outline.
static func merge_convex(pieces: Array[PackedVector2Array]) -> PackedVector2Array:
	if pieces.is_empty():
		return PackedVector2Array()
	var whole := pieces[0]
	for i in range(1, pieces.size()):
		var best := whole
		var area := 0.0
		for poly: PackedVector2Array in Geometry2D.merge_polygons(whole, pieces[i]):
			var box := _bounds(poly)
			if box.get_area() > area:
				area = box.get_area()
				best = poly
		whole = best
	return whole


static func _bounds(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


static func _inside_dist(poly: PackedVector2Array, spot: Vector2) -> float:
	var best := INF
	for i in poly.size():
		var near := Geometry2D.get_closest_point_to_segment(spot, poly[i], poly[(i + 1) % poly.size()])
		best = minf(best, spot.distance_to(near))
	return best if Geometry2D.is_point_in_polygon(spot, poly) else -best


static func _even(poly: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var n := maxi(roundi(a.distance_to(b) / step), 1)
		for k in n:
			out.append(a.lerp(b, float(k) / n))
	return out


## Catmull-Rom smooth curve through 2D waypoints, returning `steps + 1` points (10..16 total).
static func smooth_curve(waypoints: Array, steps := 12) -> PackedVector2Array:
	var out := PackedVector2Array()
	if waypoints.size() < 2:
		return out
	var w0: Vector2 = waypoints[0]
	var w1: Vector2 = waypoints[1]
	var wn: Vector2 = waypoints[-1]
	var w_prev: Vector2 = waypoints[-2]
	var pts := PackedVector2Array()
	pts.append(w0 + (w0 - w1))
	for p: Vector2 in waypoints:
		pts.append(p)
	pts.append(wn + (wn - w_prev))
	var spans := waypoints.size() - 1
	for s in range(steps + 1):
		var u := (float(s) / steps) * spans
		var seg := mini(floori(u), spans - 1)
		var t := u - seg
		var p0 := pts[seg]
		var p1 := pts[seg + 1]
		var p2 := pts[seg + 2]
		var p3 := pts[seg + 3]
		var t2 := t * t
		var t3 := t2 * t
		var pos := 0.5 * (
			(2.0 * p1) +
			(-p0 + p2) * t +
			(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 +
			(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
		)
		out.append(pos)
	return out


static func _departure_rim(top: Vector3, depth: float, index: int) -> float:
	var z := top.z - depth * 0.5
	if index in [1, 2, 3, 4, 5]:
		z += 2.375 if index == 5 else 2.5
	return z


static func bank_shore_pieces(top: Vector3, depth: float, index: int) -> Array[PackedVector2Array]:
	var z_front := top.z + depth * 0.5
	var z_back := _departure_rim(top, depth, index)
	var z_mid := top.z
	var pts := PackedVector2Array()
	match index:
		0:
			pts = PackedVector2Array([
				Vector2(-4.0, z_back), Vector2(4.0, z_back),
				Vector2(14.5, z_back + 0.8), Vector2(21.5, z_back + 4.0),
				Vector2(23.5, z_mid - 0.5), Vector2(21.0, z_front - 3.5),
				Vector2(13.0, z_front - 0.6), Vector2(4.0, z_front),
				Vector2(-4.0, z_front), Vector2(-13.5, z_front - 0.8),
				Vector2(-21.8, z_front - 4.0), Vector2(-23.6, z_mid + 0.2),
				Vector2(-21.2, z_back + 3.5), Vector2(-14.0, z_back + 0.6),
			])
		1:
			pts = PackedVector2Array([
				Vector2(-19.5, z_back), Vector2(-12.5, z_back),
				Vector2(-2.0, z_back + 1.0), Vector2(12.0, z_back + 2.0),
				Vector2(21.0, z_back + 6.5), Vector2(23.8, z_mid - 3.0),
				Vector2(24.2, z_mid + 5.0), Vector2(21.8, z_front - 4.2),
				Vector2(14.0, z_front - 1.2), Vector2(4.5, z_front),
				Vector2(-4.5, z_front), Vector2(-14.5, z_front - 1.5),
				Vector2(-22.0, z_front - 6.0), Vector2(-23.8, z_mid + 2.5),
				Vector2(-23.0, z_back + 8.0), Vector2(-21.5, z_back + 1.5),
			])
		2, 4:
			var shift := 1.2 if index == 2 else -1.0
			pts = PackedVector2Array([
				Vector2(12.5, z_back), Vector2(19.5, z_back),
				Vector2(22.8, z_back + 3.5), Vector2(23.8, z_mid - 4.0),
				Vector2(21.5 + shift * 0.4, z_front - 9.5), Vector2(14.5, z_front - 3.0),
				Vector2(2.0, z_front - 1.2), Vector2(-12.5, z_front),
				Vector2(-19.5, z_front), Vector2(-23.0, z_front - 4.0),
				Vector2(-23.8, z_mid + 3.0), Vector2(-21.5, z_back + 8.0),
				Vector2(-14.0, z_back + 1.5), Vector2(1.0, z_back + 0.6),
			])
		3:
			pts = PackedVector2Array([
				Vector2(-19.5, z_back), Vector2(-12.5, z_back),
				Vector2(1.0, z_back + 0.8), Vector2(14.5, z_back + 3.0),
				Vector2(22.0, z_back + 9.0), Vector2(23.6, z_mid + 2.0),
				Vector2(22.4, z_front - 4.0), Vector2(19.5, z_front),
				Vector2(12.5, z_front), Vector2(-1.5, z_front - 1.5),
				Vector2(-14.5, z_front - 5.5), Vector2(-22.2, z_mid + 5.0),
				Vector2(-23.6, z_mid - 6.0), Vector2(-22.0, z_back + 3.0),
			])
		5:
			pts = PackedVector2Array([
				Vector2(-4.0, z_back), Vector2(4.0, z_back),
				Vector2(14.5, z_back + 2.0), Vector2(22.2, z_back + 9.5),
				Vector2(23.8, z_mid + 4.0), Vector2(22.4, z_front - 3.5),
				Vector2(19.5, z_front), Vector2(12.5, z_front),
				Vector2(-2.0, z_front - 2.0), Vector2(-15.5, z_front - 6.5),
				Vector2(-22.5, z_mid + 3.0), Vector2(-23.0, z_back + 10.0),
				Vector2(-14.5, z_back + 2.0),
			])
		_:
			pts = PackedVector2Array([
				Vector2(-4.0, z_front), Vector2(4.0, z_front),
				Vector2(14.5, z_front - 1.5), Vector2(22.0, z_front - 8.0),
				Vector2(23.8, z_mid + 4.0), Vector2(22.5, z_back + 14.0),
				Vector2(17.0, z_back + 3.5), Vector2(6.0, z_back + 0.5),
				Vector2(-7.0, z_back + 0.5), Vector2(-19.5, z_back + 3.5),
				Vector2(-23.6, z_back + 14.0), Vector2(-23.8, z_mid + 4.0),
				Vector2(-21.8, z_front - 8.5), Vector2(-14.0, z_front - 1.5),
			])
	return [pts]


static func bank_curve(top: Vector3, depth: float, index: int) -> PackedVector2Array:
	var z_front := top.z + depth * 0.5
	var z_back := _departure_rim(top, depth, index)
	match index:
		0:
			return smooth_curve([
				Vector2(0.0, z_front), Vector2(0.4, top.z + 4.5),
				Vector2(2.6, top.z), Vector2(0.6, top.z - 5.0), Vector2(0.0, z_back),
			], 12)
		1:
			return smooth_curve([
				Vector2(0.0, z_front), Vector2(-0.8, top.z + 7.5),
				Vector2(-4.5, top.z - 1.0), Vector2(-10.5, top.z - 9.0), Vector2(-16.0, z_back),
			], 13)
		2:
			return smooth_curve([
				Vector2(-16.0, z_front), Vector2(-13.0, top.z + 8.5),
				Vector2(2.0, top.z + 0.5), Vector2(11.5, top.z - 8.5), Vector2(16.0, z_back),
			], 14)
		3:
			return smooth_curve([
				Vector2(16.0, z_front), Vector2(9.5, top.z + 9.0),
				Vector2(-4.0, top.z), Vector2(-10.5, top.z - 9.5), Vector2(-16.0, z_back),
			], 14)
		4:
			return smooth_curve([
				Vector2(-16.0, z_front), Vector2(-13.0, top.z + 9.0),
				Vector2(3.5, top.z), Vector2(12.0, top.z - 9.0), Vector2(16.0, z_back),
			], 14)
		5:
			return smooth_curve([
				Vector2(16.0, z_front), Vector2(13.5, top.z + 8.5),
				Vector2(4.0, top.z), Vector2(0.5, top.z - 9.5), Vector2(0.0, z_back),
			], 13)
		_:
			return smooth_curve([
				Vector2(0.0, z_front), Vector2(0.5, top.z + 12.0),
				Vector2(0.0, top.z + 6.0), Vector2(-0.5, top.z - 4.0), Vector2(0.0, z_back + 8.0),
			], 13)


## Builds collision prisms (exact match to pieces), walkable flat top, faceted basalt cliff, and lip.
static func build_terrace(
	parts: LevelParts,
	pieces: Array[PackedVector2Array],
	y: float,
	depth: float,
	route_curves: Array,
	surface_mode: StringName,
	has_lip: bool,
	cliff_limit: float,
	seed_offset := 0,
	arrival_x := INF
) -> PackedVector2Array:
	for poly in pieces:
		var hull := PackedVector3Array()
		for pt in poly:
			hull.append(Vector3(pt.x, 0.0, pt.y))
			hull.append(Vector3(pt.x, -depth, pt.y))
		var shape := ConvexPolygonShape3D.new()
		shape.points = hull
		parts._add_shape(shape, Vector3(0.0, y, 0.0))

	var rim := merge_convex(pieces)
	var box := _bounds(rim)
	var center := box.get_center()
	parts._cast(
		Parts.cylinder(0.45 * box.size.x, 0.42 * box.size.x, minf(depth, cliff_limit) * 0.9, 10),
		Parts.at(Vector3(center.x, y - minf(depth, cliff_limit) * 0.46, center.y), Vector3(1.0, 1.0, box.size.y / maxf(box.size.x, 0.1)))
	)

	var style := style_copy(seed_offset)
	if surface_mode == &"lava":
		style["lip"] = LAVA_BASE
		style["lip_shade"] = LAVA_DARK
	elif surface_mode == &"sand":
		style["lip"] = SAND_DARK
		style["lip_shade"] = SAND_EDGE

	parts._look(_terrace_top(rim, y, route_curves, surface_mode, seed_offset), &"", Transform3D.IDENTITY)
	var cliff := _cliff(rim, y, cliff_limit, surface_mode, center.y, seed_offset)
	parts._look(cliff, &"", Transform3D.IDENTITY)
	if arrival_x != INF and y >= 4.0:
		var faces := cliff.get_faces()
		var wall := PackedVector3Array()
		for i in range(0, faces.size(), 3):
			var a := faces[i]
			var b := faces[i + 1]
			var c := faces[i + 2]
			if a.z > center.y and absf((a.x + b.x + c.x) / 3.0 - arrival_x) < 8.0:
				wall.append_array([a, b, c])
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(wall)
		parts._add_shape(shape, Vector3.ZERO)
	if has_lip:
		parts._look(Kit.lip(rim, y, style), &"", Transform3D.IDENTITY)
	return rim


static func _terrace_top(
	rim: PackedVector2Array,
	y: float,
	route_curves: Array,
	surface_mode: StringName,
	seed_offset: int
) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 17 + seed_offset
	noise.frequency = 0.15

	var points := _even(rim, 2.3)
	var border_count := points.size()

	# Extra vertices along the curved paths so sand-to-grass edges stay soft and clean.
	for curve: PackedVector2Array in route_curves:
		for i in range(curve.size() - 1):
			var a := curve[i]
			var b := curve[i + 1]
			var seg := b - a
			var len_m := seg.length()
			if len_m < 0.1:
				continue
			var dir := seg / len_m
			var side := Vector2(-dir.y, dir.x)
			var steps := ceili(len_m / 1.7)
			for j in steps:
				var mid := a.lerp(b, (j + 0.5) / steps)
				var wobble := _path_wobble(mid)
				for off: float in [-1.95, -1.45, 1.45, 1.95]:
					var spot := mid + side * (off + signf(off) * wobble)
					if _inside_dist(rim, spot) > 0.4 and _far_from(points, spot, 0.38):
						points.append(spot)

	var box := _bounds(rim)
	var grid := 5.6 if box.size.x * box.size.y > 500.0 else 1.9
	var cols := int(box.size.x / grid) + 1
	var rows := int(box.size.y / grid) + 1
	for ix in cols:
		for iz in rows:
			var spot := box.position + Vector2(
				ix + 0.45 * (iz % 2) + 0.22 * sin(ix * 2.9 + iz * 1.7 + seed_offset),
				iz + 0.22 * cos(ix * 1.4 + iz * 3.7)
			) * grid
			if _inside_dist(rim, spot) > 1.0 and _far_from(points, spot, 0.9 if surface_mode == &"lava" else 1.05) and _off_way(spot, route_curves):
				points.append(spot)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var z_center := box.get_center().y
	for i in points.size():
		var p := points[i]
		verts.append(Vector3(p.x, y, p.y))
		normals.append(Vector3.UP)
		var edge_dist := 0.0 if i < border_count else clampf(_inside_dist(rim, p) / 2.8, 0.0, 1.0)
		var reach := 1.0 - edge_dist
		colors.append(_surface_color(noise, p, reach, route_curves, surface_mode, z_center))

	var paint := Kit.Facets.new()
	paint.points = verts
	paint.colors = colors.duplicate()
	var style := style_copy(seed_offset)
	if surface_mode == &"grass":
		style.ground = GRASS_MAIN
		style.ground_shade = GRASS_EDGE
		style.path = SAND_MAIN
		style.worn_path = false
	var route := PackedVector2Array()
	if not route_curves.is_empty():
		route = route_curves[0]
	Kit.paint_ground(paint, rim, route, style)
	if surface_mode != &"lava":
		for i in colors.size():
			var weight := 0.32 if surface_mode == &"sand" else 0.28 * (1.0 - smoothstep(310.0, 330.0, -points[i].y))
			if surface_mode == &"grass" and colors[i].r > colors[i].g:
				weight = 0.0
			colors[i] = colors[i].lerp(paint.colors[i], weight)

	var net := Geometry2D.triangulate_delaunay(points)
	var indices := PackedInt32Array()
	for i in range(0, net.size(), 3):
		var a := points[net[i]]
		var b := points[net[i + 1]]
		var c := points[net[i + 2]]
		var turn := (b - a).cross(c - a)
		if absf(turn) < 0.01 or not Geometry2D.is_point_in_polygon((a + b + c) / 3.0, rim):
			continue
		if turn > 0.0:
			indices.append_array(PackedInt32Array([net[i], net[i + 1], net[i + 2]]))
		else:
			indices.append_array(PackedInt32Array([net[i], net[i + 2], net[i + 1]]))
	return Parts._colored_mesh(verts, normals, colors, indices)


static func _far_from(pts: PackedVector2Array, spot: Vector2, min_dist: float) -> bool:
	var min_sq := min_dist * min_dist
	for p in pts:
		if p.distance_squared_to(spot) < min_sq:
			return false
	return true


static func _off_way(spot: Vector2, curves: Array) -> bool:
	for curve: PackedVector2Array in curves:
		for i in range(curve.size() - 1):
			if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, curve[i], curve[i + 1])) < 2.7:
				return false
	return true


static func _path_wobble(p: Vector2) -> float:
	return 0.22 * sin(p.y * 1.25 + p.x * 0.55) + 0.08 * cos(p.x * 1.6 - p.y * 0.5)


static func _surface_color(
	noise: FastNoiseLite,
	p: Vector2,
	reach: float,
	route_curves: Array,
	surface_mode: StringName,
	z_center := 0.0
) -> Color:
	var n1 := noise.get_noise_2d(p.x * 0.75, p.y * 0.75)
	var n2 := noise.get_noise_2d(p.x * 2.1 + 19.0, p.y * 2.1 - 13.0)
	if surface_mode == &"sand":
		var col := SAND_MAIN.lerp(SAND_LIGHT, smoothstep(0.05, 0.34, n1) * 0.85)
		col = col.lerp(SAND_DARK, smoothstep(0.06, 0.36, -n1) * 0.8)
		col = col.lerp(SAND_DARK, smoothstep(0.48, 1.0, reach))
		return Color(col, 1.0)

	var nearest := INF
	for curve: PackedVector2Array in route_curves:
		for i in range(curve.size() - 1):
			var near := Geometry2D.get_closest_point_to_segment(p, curve[i], curve[i + 1])
			nearest = minf(nearest, p.distance_to(near))
	nearest -= _path_wobble(p)
	var path_w := 1.0 - smoothstep(1.45, 1.95, nearest)

	var rock := Color("75605f").lerp(Color("5a484d"), smoothstep(-0.18, 0.32, n1))
	rock = rock.lerp(Color("b08a68"), path_w * 0.85)
	if surface_mode == &"lava":
		return rock

	var grass := GRASS_MAIN.lerp(GRASS_LIGHT, smoothstep(0.08, 0.34, n1) * 0.8)
	grass = grass.lerp(GRASS_SHADE, smoothstep(0.06, 0.34, -n1) * 0.85)
	grass = grass.lerp(GRASS_EDGE, smoothstep(0.72, 1.0, reach) * 0.55)
	var sand := SAND_MAIN.lerp(SAND_DARK, smoothstep(0.05, 0.35, n2) * 0.45)
	var floor_tone := grass.lerp(sand, path_w * 0.94)
	var basalt := smoothstep(0.0, 1.0, (-p.y - 313.0 + n1 * 4.0) / 17.0)
	if z_center < -440.0:
		basalt = smoothstep(-2.0, 14.0, z_center - p.y + n1 * 3.0)
	return floor_tone.lerp(rock, basalt)


## Broken basalt under a terrace: warm lighter band under grass, bold sculpted facets getting darker
## and browner towards the water, and a wet dark line just above the foam.
static func _cliff(
	rim: PackedVector2Array,
	y: float,
	depth: float,
	surface_mode: StringName,
	mid_z: float,
	seed_val: int
) -> ArrayMesh:
	var edge := _even(rim, 4.0)
	if _signed_area(edge) < 0.0:
		edge.reverse()
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + seed_val
	var n := edge.size()
	var outs := PackedVector2Array()
	for i in n:
		var a := (edge[i] - edge[(i + n - 1) % n]).normalized()
		var b := (edge[(i + 1) % n] - edge[i]).normalized()
		outs.append(Vector2(a.y + b.y, -a.x - b.x).normalized())

	var rows: Array[PackedVector3Array] = []
	for r in 7:
		rows.append(PackedVector3Array())
	for i in n:
		var p := edge[i]
		var wd := 1.1
		if y >= 3.5:
			var is_front := p.y > mid_z - 1.5
			if is_front:
				wd = 5.1 if y < 5.0 else 4.72
			else:
				wd = 0.72 if y < 22.0 else 25.1
		elif y > 0.5:
			wd = 2.3

		var pillar := 0.48 * sin(i * 1.15 + seed_val) + 0.28 * cos(i * 0.62 - seed_val * 0.7)
		var vis_h := minf(wd, depth)
		var drops: PackedFloat32Array
		var offs: PackedFloat32Array
		if wd <= 1.4:
			drops = PackedFloat32Array([0.0, wd * 0.2, wd * 0.4, wd * 0.6, wd * 0.8, wd + 0.04, depth])
			offs = PackedFloat32Array([-0.04, 0.3, 0.6, 0.85, 1.1, LOW_FOOT, LOW_FOOT + 0.3])
		else:
			# Three rock layers with a flat step between them.
			var one := vis_h * 0.30 + rng.randf_range(-0.14, 0.14)
			var two := vis_h * 0.63 + rng.randf_range(-0.14, 0.14)
			var wet := (wd + 0.04) if wd < depth else depth * 0.92
			drops = PackedFloat32Array([0.0, one, one + 0.14, two, two + 0.14, wet, depth])
			offs = PackedFloat32Array([-0.04, 0.12, 0.92, 1.06, 1.8, TALL_FOOT, TALL_FOOT + 0.25])
		for r in 7:
			var offset := offs[r]
			# Keep the first half metre vertical at the boarding edge.
			if p.y < mid_z and y > 0.5 and y < 22.0 and r < 4:
				offset = 0.0
				drops[r] = r * 0.18 - 0.06
			if r > 0 and offset != 0.0:
				offset += pillar * (0.24 if surface_mode != &"sand" else 0.12)
			var pt := p + outs[i] * offset
			rows[r].append(Vector3(pt.x, y - 0.06 - drops[r], pt.y))

	# Riser, step, riser, step, riser, under water.
	var band_top := PackedColorArray([Color("a9713f"), Color("cf9a62"), Color("8a5734"), Color("b98453"), Color("70442d"), Color("4a2e22")])
	var band_bot := PackedColorArray([Color("8d5b36"), Color("b98453"), Color("744630"), Color("9c6a42"), Color("533225"), Color("35252a")])
	if surface_mode == &"lava":
		band_top = PackedColorArray([Color("5e4b4f"), Color("6f5a5e"), Color("48383d"), Color("5a474b"), Color("382a2d"), Color("241918")])
		band_bot = PackedColorArray([Color("4a3a3f"), Color("5a474b"), Color("362829"), Color("48383d"), Color("271b1c"), Color("1e1514")])
	elif surface_mode == &"sand":
		band_top = PackedColorArray([SAND_DARK, SAND_DARK, SAND_EDGE, SAND_EDGE, Color("996447"), Color("38231b")])
		band_bot = PackedColorArray([SAND_DARK, SAND_EDGE, SAND_EDGE, Color("996447"), Color("7a4c36"), Color("2c1b15")])

	var out := Kit.Facets.new()
	for r in 6:
		var high := band_top[r]
		var low := band_bot[r]
		for i in n:
			var next := (i + 1) % n
			var quad: Array[Vector3] = [rows[r][i], rows[r + 1][i], rows[r + 1][next], rows[r][next]]
			var halves: Array = [[0, 1, 2], [0, 2, 3]] if rng.randi() % 2 == 0 else [[0, 1, 3], [1, 2, 3]]
			for h_idx in 2:
				var half: Array = halves[h_idx]
				var shade := 0.07 * sin(i * 1.7 + seed_val + r)
				var top_tone := Color(high.lightened(shade) if shade > 0.0 else high.darkened(-shade), Parts.MODEL_ALPHA)
				var low_tone := Color(low.lightened(shade) if shade > 0.0 else low.darkened(-shade), Parts.MODEL_ALPHA)
				var colors: Array[Color] = [top_tone, low_tone, low_tone, top_tone]
				var i0: int = half[0]
				var i1: int = half[1]
				var i2: int = half[2]
				out.triangle(quad[i0], quad[i1], quad[i2], colors[i0], colors[i1], colors[i2])
	return out.mesh()


static func _water_noise() -> FastNoiseLite:
	if _water_noise_cache == null:
		_water_noise_cache = FastNoiseLite.new()
		_water_noise_cache.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_water_noise_cache.seed = 411
		_water_noise_cache.frequency = 0.036
		_water_noise_cache.fractal_octaves = 2
	return _water_noise_cache


static func _water_wave(x: float, z: float) -> float:
	return 0.032 * sin(x * 0.17 + z * 0.13) + 0.022 * cos(x * 0.11 - z * 0.21)


static func _foam_outer_color(x: float, z: float, noise: FastNoiseLite) -> Color:
	var n_large := noise.get_noise_2d(x, z)
	var col := Color("69dbd4").lerp(Color("3bc6c5"), smoothstep(0.04, 0.34, n_large) * 0.28)
	col = col.lerp(Color("0d6e8c"), smoothstep(0.06, 0.36, -n_large) * 0.16)
	return Color(col, Parts.MODEL_ALPHA)


## A 0.4-0.8 m foam line where the island wall meets the water, then a pale shallow band.
## `foot` is how far the wall stands out from the rim at that height.
static func shore_foam(rim: PackedVector2Array, water_y: float, z_min := -INF, z_max := INF, foot := LOW_FOOT) -> ArrayMesh:
	var edge := _even(rim, 4.2)
	if edge.size() < 3:
		return ArrayMesh.new()
	if _signed_area(edge) < 0.0:
		edge.reverse()
	var out := Kit.Facets.new()
	var noise := _water_noise()
	var n := edge.size()
	var normals := PackedVector2Array()
	for i in n:
		var a := (edge[i] - edge[(i + n - 1) % n]).normalized()
		var b := (edge[(i + 1) % n] - edge[i]).normalized()
		var raw := Vector2(a.y + b.y, -a.x - b.x)
		var bis := raw.normalized() if raw.length_squared() > 0.0001 else Vector2(b.y, -b.x)
		normals.append(bis)

	# Rows out from the rim: under the wall, foam edge, shallow edge, open water.
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var tones: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray(), PackedColorArray(), PackedColorArray()]
	for i in n:
		var p := edge[i]
		var swell := clampf(0.5 + noise.get_noise_2d(p.x * 1.9 + 13.0, p.y * 1.9 - 7.0) * 1.35 + 0.25 * sin(i * 0.85), 0.0, 1.0)
		var line := foot + lerpf(0.05, 0.3, swell)
		var reach: Array[float] = [foot - 0.7, line, line + 0.15, line + lerpf(1.3, 2.4, swell)]
		var lift: Array[float] = [0.034, 0.03, 0.022, 0.008]
		var open := _foam_outer_color(p.x + normals[i].x * reach[3], p.y + normals[i].y * reach[3], noise)
		var pale := Color(Color("74d8d2"), Parts.MODEL_ALPHA)
		var paint: Array[Color] = [Color(WATER_FOAM, Parts.MODEL_ALPHA), Color(WATER_FOAM, Parts.MODEL_ALPHA), pale, open]
		for r in 4:
			var at := p + normals[i] * reach[r]
			rows[r].append(Vector3(at.x, water_y + _water_wave(at.x, at.y) + lift[r], at.y))
			tones[r].append(paint[r])

	for i in n:
		var nxt := (i + 1) % n
		var mid := (edge[i] + edge[nxt]) * 0.5
		if mid.y < z_min or mid.y > z_max:
			continue
		for r in 3:
			out.triangle(rows[r][i], rows[r + 1][i], rows[r + 1][nxt], tones[r][i], tones[r + 1][i], tones[r + 1][nxt])
			out.triangle(rows[r][i], rows[r + 1][nxt], rows[r][nxt], tones[r][i], tones[r + 1][nxt], tones[r][nxt])
	return out.mesh()


static func _signed_area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		a += (poly[i] - poly[0]).cross(poly[(i + 1) % poly.size()] - poly[0])
	return a


static func _water_color_at(
	pos: Vector2,
	adjusted_rects: Array[Rect2],
	lane_x: float,
	lane_z: Vector2,
	bounds: Rect2,
	water_y: float,
	noise: FastNoiseLite
) -> Color:
	var d := 0.0
	if is_nan(lane_x):
		d = _dist_to_rects(pos, adjusted_rects)
	else:
		var d_ends := maxf(0.0, minf(pos.y - lane_z.x, lane_z.y - pos.y))
		if water_y > 0.0:
			var d_sides := maxf(0.0, minf(pos.x - (bounds.position.x + 2.5), (bounds.end.x - 2.5) - pos.x))
			d = minf(d_ends, d_sides * 1.15)
			if absf(water_y - 3.28) < 0.2:
				d = minf(d, maxf(0.0, pos.distance_to(Vector2(0.0, -129.0)) - 21.0))
		else:
			var d_beach := Vector2(maxf(absf(pos.x) - 8.5, 0.0), maxf(absf(pos.y) - 15.0, 0.0)).length()
			var d_bank0 := Vector2(maxf(absf(pos.x) - 21.5, 0.0), maxf(absf(pos.y + 64.0) - 10.0, 0.0)).length()
			d = minf(minf(d_beach, d_bank0), _dist_to_rects(pos, adjusted_rects))
			d = minf(d, maxf(0.0, pos.distance_to(Vector2(-11.0, -38.0)) - 4.0))
			d = minf(d, maxf(0.0, pos.distance_to(Vector2(11.0, -38.0)) - 4.0))

	var col := WATER_SHALLOW.lerp(WATER_MID, smoothstep(0.0, 8.0, d))
	col = col.lerp(WATER_DEEP, smoothstep(6.0, 19.0, d))

	var n_large := noise.get_noise_2d(pos.x, pos.y)
	var n_broad := noise.get_noise_2d(pos.x * 0.52 + 97.0, pos.y * 0.52 - 61.0)
	var shallow_fade := 1.0 - smoothstep(8.0, 24.0, d)
	col = col.lerp(Color("29c0be"), smoothstep(0.04, 0.34, n_large) * (0.14 + 0.16 * shallow_fade))
	col = col.lerp(Color("0d6e8c"), smoothstep(0.06, 0.36, -n_large) * 0.30)
	if n_broad > 0.0:
		col = col.lightened(n_broad * 0.08)
	else:
		col = col.darkened(-n_broad * 0.08)

	if not is_nan(lane_x):
		var z_fade := smoothstep(lane_z.x, lane_z.x + 3.5, pos.y) * (1.0 - smoothstep(lane_z.y - 3.5, lane_z.y, pos.y))
		var x_fade := 1.0 - smoothstep(0.4, 3.8, absf(pos.x - lane_x))
		col = col.lerp(WATER_LANE, x_fade * z_fade * 0.42)
	return Color(col, Parts.MODEL_ALPHA)


## Calm large-faceted water surface with deep teal far out, clear turquoise near shores,
## gentle large patches, and optional soft raft lane + chevrons.
static func water_sheet(
	bounds: Rect2,
	water_y: float,
	shallow_rects: Array,
	lane_x := NAN,
	lane_z := Vector2.ZERO,
	step := 8.5
) -> ArrayMesh:
	var noise := _water_noise()
	var effective_step := step
	if step < 20.0:
		effective_step = 8.0 if (not is_nan(lane_x) and water_y > 0.0) else 7.5

	var adjusted_rects: Array[Rect2] = []
	for r: Rect2 in shallow_rects:
		if is_nan(lane_x) and r.size.x > 6.0 and r.size.y > 6.0 and step < 20.0:
			adjusted_rects.append(r.grow(-2.0))
		else:
			adjusted_rects.append(r)

	var xs := PackedFloat32Array()
	var cols := maxi(roundi(bounds.size.x / effective_step), 4)
	for ix in range(cols + 1):
		var x := bounds.position.x + bounds.size.x * float(ix) / cols
		if not is_nan(lane_x) and ix > 0 and ix < cols and absf(x - lane_x) < 4.5:
			continue
		xs.append(x)
	if not is_nan(lane_x):
		for lx: float in [lane_x - 3.8, lane_x, lane_x + 3.8]:
			if lx > bounds.position.x + 0.5 and lx < bounds.end.x - 0.5:
				xs.append(lx)
		xs.sort()

	if water_y < -1.3:
		xs.append_array(PackedFloat32Array([-32, -20, -12, -7, 7, 12, 20, 32]))
		xs.sort()
	var rows := maxi(roundi(bounds.size.y / effective_step), 3)
	var dz := bounds.size.y / rows
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for iz in range(rows + 1):
		var z := bounds.position.y + iz * dz
		if water_y < -1.3 and iz >= 21 and iz <= 26:
			z = -80.0 + (iz - 21) * 16.0
		for x in xs:
			var height := water_y
			if water_y < -1.3:
				var distance := maxf(absf(x) - 32.0, absf(z + 28.0) - 52.0)
				height = lerpf(-1.1, water_y, smoothstep(0.0, 55.0, distance))
			verts.append(Vector3(x, height + _water_wave(x, z), z))
			colors.append(_water_color_at(Vector2(x, z), adjusted_rects, lane_x, lane_z, bounds, water_y, noise))

	var out := Kit.Facets.new()
	var stride := xs.size()
	for iz in rows:
		for ix in range(stride - 1):
			var a := iz * stride + ix
			var b := a + 1
			var c := a + stride + 1
			var d := a + stride
			var mid_x := (verts[a].x + verts[c].x) * 0.5
			var mid_z := (verts[a].z + verts[c].z) * 0.5
			var tint := 0.015 * noise.get_noise_2d(mid_x * 3.1, mid_z * 3.1)
			var ca := colors[a].lightened(tint) if tint > 0.0 else colors[a].darkened(-tint)
			var cb := colors[b].lightened(tint) if tint > 0.0 else colors[b].darkened(-tint)
			var cc := colors[c].lightened(tint) if tint > 0.0 else colors[c].darkened(-tint)
			var cd := colors[d].lightened(tint) if tint > 0.0 else colors[d].darkened(-tint)
			if (ix + iz) % 2 == 0:
				out.triangle(verts[a], verts[b], verts[c], ca, cb, cc)
				out.triangle(verts[a], verts[c], verts[d], ca, cc, cd)
			else:
				out.triangle(verts[a], verts[b], verts[d], ca, cb, cd)
				out.triangle(verts[b], verts[c], verts[d], cb, cc, cd)

	if not is_nan(lane_x):
		_add_raft_lane(out, lane_x, maxf(water_y, -1.1), lane_z.x, lane_z.y)
	return out.mesh()


static func _dist_to_rects(p: Vector2, rects: Array[Rect2]) -> float:
	var best := INF
	for r: Rect2 in rects:
		var clamped := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		best = minf(best, p.distance_to(clamped))
	return best


static func _add_raft_lane(out: Kit.Facets, lane_x: float, water_y: float, z_min: float, z_max: float) -> void:
	# Keep only 5 small foam chevrons pointing downstream (-Z), floating cleanly above the wave.
	var cf := Color(WATER_CHEVRON, Parts.MODEL_ALPHA)
	for i in 5:
		var cz := lerpf(z_max - 4.0, z_min + 4.0, float(i) / 4.0)
		var tip := Vector3(lane_x, water_y + _water_wave(lane_x, cz - 0.55) + 0.035, cz - 0.55)
		var back_tip := Vector3(lane_x, water_y + _water_wave(lane_x, cz - 0.37) + 0.035, cz - 0.37)
		for side: float in [-1.0, 1.0]:
			var wx := lane_x + side * 0.95
			var wing := Vector3(wx, water_y + _water_wave(wx, cz + 0.30) + 0.035, cz + 0.30)
			var back_wing := Vector3(wx, water_y + _water_wave(wx, cz + 0.48) + 0.035, cz + 0.48)
			if side < 0.0:
				out.triangle(tip, back_tip, wing, cf, cf, cf)
				out.triangle(wing, back_tip, back_wing, cf, cf, cf)
			else:
				out.triangle(tip, wing, back_tip, cf, cf, cf)
				out.triangle(wing, back_wing, back_tip, cf, cf, cf)


## Thin soft foam ring around a rock standing in the water, varying in width and fading out.
static func water_rock_foam(center: Vector3, radius: float) -> ArrayMesh:
	var out := Kit.Facets.new()
	var noise := _water_noise()
	var sides := 8
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	var outer_cols := PackedColorArray()
	for i in sides:
		var a := TAU * i / sides
		var dir := Vector3(cos(a), 0.0, sin(a))
		var r_in := radius * (0.85 + 0.08 * sin(i * 2.1))
		var r_out := radius * (1.55 + 0.22 * sin(i * 2.3 + center.x) + 0.12 * cos(i * 1.5))
		var pi := center + dir * r_in
		var po := center + dir * r_out
		inner.append(Vector3(pi.x, center.y + _water_wave(pi.x, pi.z) + 0.032, pi.z))
		outer.append(Vector3(po.x, center.y + _water_wave(po.x, po.z) + 0.008, po.z))
		outer_cols.append(_foam_outer_color(po.x, po.z, noise))
	var cf := Color(WATER_FOAM, Parts.MODEL_ALPHA)
	for i in sides:
		var nxt := (i + 1) % sides
		var ci := cf.lerp(outer_cols[i], 0.08)
		var cn := cf.lerp(outer_cols[nxt], 0.08)
		out.triangle(inner[i], outer[i], outer[nxt], ci, outer_cols[i], outer_cols[nxt])
		out.triangle(inner[i], outer[nxt], inner[nxt], ci, outer_cols[nxt], cn)
	return out.mesh()


## Natural basalt reef framing the sides of an elevated lagoon channel so water never floats in mid-air.
static func lagoon_reef(parts: LevelParts, x_center: float, z_start: float, z_end: float, half_w: float, water_y: float, seed_val: int) -> ArrayMesh:
	var out := Kit.Facets.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var z_min := minf(z_start, z_end)
	var z_max := maxf(z_start, z_end)
	for side: float in [-1.0, 1.0]:
		var rx := x_center + side * half_w
		var count := 4
		for i in count:
			var z := lerpf(z_min, z_max, (float(i) + 0.5) / count) + rng.randf_range(-1.5, 1.5)
			var w := rng.randf_range(2.6, 4.2)
			var d := rng.randf_range(3.8, 5.8)
			var top_y := water_y + rng.randf_range(0.85, 1.85)
			var bot_y := water_y - 4.8
			var spot := Vector2(rx + side * rng.randf_range(-0.6, 0.8), z)
			_solid_hull(parts, _add_faceted_rock(out, spot, w, d, top_y, bot_y, rng))
	return out.mesh()


## Returns the corners of the rock, for a collision hull that follows the drawing.
static func _add_faceted_rock(out: Kit.Facets, center: Vector2, rx: float, rz: float, top_y: float, bot_y: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var sides := 6
	var turn := rng.randf_range(0.0, TAU)
	var r_top := PackedVector3Array()
	var r_mid := PackedVector3Array()
	var r_bot := PackedVector3Array()
	var mid_y := lerpf(top_y, bot_y, 0.42)
	for i in sides:
		var a := turn + TAU * i / sides
		var jitter := rng.randf_range(0.78, 1.15)
		var off := Vector2(cos(a) * rx, sin(a) * rz) * jitter
		r_top.append(Vector3(center.x + off.x * 0.55, top_y - rng.randf_range(0.0, 0.25), center.y + off.y * 0.55))
		r_mid.append(Vector3(center.x + off.x, mid_y, center.y + off.y))
		r_bot.append(Vector3(center.x + off.x * 0.85, bot_y, center.y + off.y * 0.85))
	var peak := Vector3(center.x, top_y + 0.22, center.y)
	var c_top := Color(BASALT_TOP.lightened(rng.randf_range(-0.04, 0.08)), Parts.MODEL_ALPHA)
	var c_mid := Color(BASALT_MID, Parts.MODEL_ALPHA)
	var c_bot := Color(BASALT_LOW, Parts.MODEL_ALPHA)
	for i in sides:
		var nxt := (i + 1) % sides
		out.triangle(peak, r_top[i], r_top[nxt], c_top.lightened(0.06), c_top, c_top)
		out.triangle(r_top[i], r_mid[i], r_mid[nxt], c_top, c_mid, c_mid)
		out.triangle(r_top[i], r_mid[nxt], r_top[nxt], c_top, c_mid, c_top)
		out.triangle(r_mid[i], r_bot[i], r_bot[nxt], c_mid, c_bot, c_bot)
		out.triangle(r_mid[i], r_bot[nxt], r_mid[nxt], c_mid, c_bot, c_mid)
	var corners := r_top + r_mid + r_bot
	corners.append(peak)
	return corners


static func _solid_hull(parts: LevelParts, points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	parts._add_shape(shape, Vector3.ZERO)


## Adds one continuous curved waterfall curtain into `curtains` (uses fountain.gdshader).
static func waterfall_curtain(curtains: SurfaceTool, top: Vector3, width: float, drop: float, yaw: float) -> void:
	var cols := 5
	var rows := 5
	var turn := Basis(Vector3.UP, yaw)
	var grid: Array[Array] = []
	for r in range(rows + 1):
		var t := float(r) / rows
		var z_local := 0.72 * sqrt(t) + 0.14 * t - 0.18
		var y_local := -drop * (t * t * 0.72 + t * 0.28)
		var w_scale := 1.0 + 0.08 * t
		var row_pts := []
		for c in range(cols + 1):
			var u := float(c) / cols
			var x_local := (u - 0.5) * width * w_scale
			var p := top + turn * Vector3(x_local, y_local, z_local)
			row_pts.append([p, Vector2(u, t * 1.28)])
		grid.append(row_pts)

	for r in rows:
		for c in cols:
			var tl: Array = grid[r][c]
			var tr: Array = grid[r][c + 1]
			var bl: Array = grid[r + 1][c]
			var br: Array = grid[r + 1][c + 1]
			var tri_verts: Array[Array] = [tl, tr, br, tl, br, bl]
			for v: Array in tri_verts:
				curtains.set_color(Color.RED)
				curtains.set_uv(v[1] as Vector2)
				curtains.add_vertex(v[0] as Vector3)


## Builds rock flanks on both sides of a waterfall plus crisp faceted foam at its foot.
static func waterfall_framing(parts: LevelParts, top: Vector3, width: float, drop: float, yaw: float, seed_val: int) -> void:
	var turn := Basis(Vector3.UP, yaw)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var out := Kit.Facets.new()
	var foot_y := top.y - drop

	# Flanking basalt cliffs on both left and right of the water curtain.
	for side: float in [-1.0, 1.0]:
		var px := side * (width * 0.5 + 1.55)
		var flank := top + turn * Vector3(px, 0.0, -0.5)
		_solid_hull(parts, _add_faceted_rock(out, Vector2(flank.x, flank.z), 2.1, 2.2, top.y + 0.3, foot_y - 0.9, rng))
		var front_b := top + turn * Vector3(side * (width * 0.46 + 0.9), 0.0, 0.85)
		_solid_hull(parts, _add_faceted_rock(out, Vector2(front_b.x, front_b.z), 1.35, 1.25, foot_y + 1.3, foot_y - 0.5, rng))

	# Backing cliff behind the waterfall with grass cap on top.
	var back := top + turn * Vector3(0.0, 0.0, -1.65)
	_add_faceted_rock(out, Vector2(back.x, back.z), width * 0.62, 1.75, top.y + 0.25, foot_y - 0.9, rng)
	if width <= 4.0:  # the broad falls have their own prism
		parts.solid_prism(Vector3(back.x, top.y + 0.15, back.z), width * 0.56, 1.58, drop + 1.0)
	parts._look(out.mesh(), &"", Transform3D.IDENTITY)
	parts._look(
		_colored_cylinder(width * 0.52, width * 0.56, 0.38, 8, Color(GRASS_MAIN, Parts.MODEL_ALPHA)),
		&"",
		Transform3D(turn, top + turn * Vector3(0.0, 0.12, -1.0))
	)

	# Foam puffs and pool ring at the foot.
	var foam_mesh := _colored_ball(1.0, 5, Color(WATER_FOAM, Parts.MODEL_ALPHA))
	for i in 5:
		var u := (float(i) / 4.0 - 0.5) * width * 0.82
		var r := 0.72 + 0.24 * sin(i * 2.1)
		var fp := top + turn * Vector3(u, -drop + 0.16, 0.72 + 0.22 * cos(i * 1.9))
		parts._look(foam_mesh, &"", Parts.at(fp, Vector3(r * 1.2, r * 0.75, r)))
	parts._look(water_rock_foam(top + turn * Vector3(0.0, -drop, 0.65), width * 0.52), &"", Transform3D.IDENTITY)


static func _colored_ball(radius: float, segments: int, color: Color) -> ArrayMesh:
	var m := Parts.ball(radius, segments)
	var arrays := m.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	cols.fill(color)
	return Parts._colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], cols, arrays[Mesh.ARRAY_INDEX])


static func _colored_cylinder(top_r: float, bot_r: float, height: float, sides: int, color: Color) -> ArrayMesh:
	var m := Parts.cylinder(top_r, bot_r, height, sides)
	var arrays := m.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(verts.size())
	cols.fill(color)
	return Parts._colored_mesh(verts, arrays[Mesh.ARRAY_NORMAL], cols, arrays[Mesh.ARRAY_INDEX])


## Builds the detailed hero volcano and a cheap far silhouette for out-of-range views.
static func build_volcano(foot: Vector3) -> Dictionary:
	var out := Kit.Facets.new()
	var sides := 12
	var base_y := foot.y - 4.2
	var peak_y := foot.y + 23.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091

	var radii: Array[float] = [14.2, 11.4, 8.6, 5.6, 4.9, 3.6]
	var heights: Array[float] = [base_y, foot.y + 3.5, foot.y + 11.5, foot.y + 19.8, peak_y, peak_y - 2.4]
	var tones: Array[Color] = [
		Color(BASALT_LOW.darkened(0.14), Parts.MODEL_ALPHA),
		Color(BASALT_MID.darkened(0.14), Parts.MODEL_ALPHA),
		Color(BASALT_TOP.darkened(0.16), Parts.MODEL_ALPHA),
		Color("564344", Parts.MODEL_ALPHA),
		Color("493838", Parts.MODEL_ALPHA),
		Color("30242b", Parts.MODEL_ALPHA),
	]

	var rings: Array[PackedVector3Array] = []
	var rim_notches := PackedFloat32Array()
	for i in sides:
		var notch := -1.65 if (i == 2 or i == 4 or i == 9) else rng.randf_range(-0.65, 0.85)
		rim_notches.append(notch)

	for r in heights.size():
		var ring := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides + 0.14 * (r % 2)
			var rx := radii[r] * (1.16 if r == 0 and cos(a) > -0.15 else 1.0)
			if r <= 1 and sin(a) < -0.2:
				rx = minf(rx, 11.6)
			var wobble := 1.0 + (0.09 * sin(i * 2.7 + r * 1.4) if r < 4 else 0.06 * cos(i * 3.1))
			var y_off := rim_notches[i] if r == 4 else (0.45 * sin(i * 2.1 + r) if r > 0 and r < 4 else 0.0)
			ring.append(Vector3(foot.x + sin(a) * rx * wobble, heights[r] + y_off, foot.z + cos(a) * rx * wobble))
		rings.append(ring)

	for r in range(heights.size() - 1):
		for i in sides:
			var nxt := (i + 1) % sides
			var shade := 0.04 * sin(i * 2.3 + r)
			var c_hi := tones[r + 1].lightened(shade) if shade > 0.0 else tones[r + 1].darkened(-shade)
			var c_lo := tones[r].lightened(shade) if shade > 0.0 else tones[r].darkened(-shade)
			if r == 4:
				out.triangle(rings[r][i], rings[r][nxt], rings[r + 1][nxt], c_lo, c_lo, c_hi)
				out.triangle(rings[r][i], rings[r + 1][nxt], rings[r + 1][i], c_lo, c_hi, c_hi)
			else:
				out.triangle(rings[r][i], rings[r + 1][nxt], rings[r][nxt], c_lo, c_hi, c_lo)
				out.triangle(rings[r][i], rings[r + 1][i], rings[r + 1][nxt], c_lo, c_hi, c_hi)

	var throat := foot + Vector3.UP * 20.5
	for i in sides:
		out.triangle(throat, rings[5][i], rings[5][(i + 1) % sides], tones[5], tones[5], tones[5])
	var near_pieces: Array[Array] = [[out.mesh(), &"", Transform3D.IDENTITY]]
	var far_out := Kit.Facets.new()
	var far_sides := 8
	var far_base := PackedVector3Array()
	var far_rim := PackedVector3Array()
	for i in far_sides:
		var a := TAU * i / far_sides
		far_base.append(Vector3(foot.x + sin(a) * 14.2, base_y, foot.z + cos(a) * 14.2))
		far_rim.append(Vector3(foot.x + sin(a) * 4.9, peak_y - 0.3, foot.z + cos(a) * 4.9))
	var fc_lo := Color(BASALT_MID, Parts.MODEL_ALPHA)
	var fc_hi := Color("493838", Parts.MODEL_ALPHA)
	for i in far_sides:
		var nxt := (i + 1) % far_sides
		far_out.triangle(far_base[i], far_rim[nxt], far_base[nxt], fc_lo, fc_hi, fc_lo)
		far_out.triangle(far_base[i], far_rim[i], far_rim[nxt], fc_lo, fc_hi, fc_hi)
	for i in far_sides:
		far_out.triangle(throat, far_rim[i], far_rim[(i + 1) % far_sides], tones[5], tones[5], tones[5])
	var far_pieces: Array[Array] = [[far_out.mesh(), &"", Transform3D.IDENTITY]]
	return {
		"near": Parts.merge(near_pieces),
		"far": Parts.merge(far_pieces),
	}


## One continuous sea, including the first raft lane and distant ridges.
static func horizon_mesh() -> ArrayMesh:
	var pieces: Array[Array] = []
	var h_rects: Array[Rect2] = [Rect2(13.0, -3.0, 10.0, 12.0), Rect2(11.0, -10.0, 9.0, 8.0)]
	var ocean := water_sheet(Rect2(-240.0, -590.0, 480.0, 700.0), -1.374, h_rects, 0.0, Vector2(-53.75, -15.75), 24.0)
	pieces.append([ocean, &"", Transform3D.IDENTITY])

	var out := Kit.Facets.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4042
	var m_tone := Color("62909a", Parts.MODEL_ALPHA)
	var m_base := Color("486878", Parts.MODEL_ALPHA)
	var ring_spots: Array[Array] = [
		[-125.0, -105.0, 26.0, 12.0], [130.0, -110.0, 28.0, 14.0],
		[-140.0, -240.0, 32.0, 16.0], [138.0, -255.0, 30.0, 15.0],
		[-135.0, -390.0, 34.0, 18.0], [132.0, -410.0, 30.0, 16.0],
		[-115.0, -530.0, 36.0, 20.0], [115.0, -540.0, 34.0, 19.0],
	]
	for spot: Array in ring_spots:
		var mx: float = spot[0]
		var mz: float = spot[1]
		var mr: float = spot[2]
		var mh: float = spot[3]
		var sides := 6
		var base := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides + rng.randf_range(-0.15, 0.15)
			base.append(Vector3(mx + cos(a) * mr, -2.0, mz + sin(a) * mr * 0.75))
		var peak := Vector3(mx + rng.randf_range(-3.0, 3.0), mh, mz)
		# A long low ridge with a lower shoulder beside the summit, not a lone pyramid.
		var shoulder := Vector3(mx + mr * 0.45, mh * 0.62, mz + 3.0)
		for i in sides:
			var nxt := (i + 1) % sides
			out.triangle(base[i], base[nxt], peak, m_base, m_base, m_tone)
			out.triangle(base[i] + Vector3(mr * 0.5, 0, 0), base[nxt] + Vector3(mr * 0.5, 0, 0), shoulder, m_base, m_base, m_tone)

	_far_volcano(out, Vector3(84.0, -2.0, -205.0))
	pieces.append([out.mesh(), &"", Transform3D.IDENTITY])
	return Parts.merge(pieces)


## The volcano of the island's name, far out at sea: the one on the route stands behind the palms
## and the top of the screen when the level begins, this one is in the open sky of that view.
static func _far_volcano(out: Kit.Facets, foot: Vector3) -> void:
	var sides := 9
	var rings: Array[PackedVector3Array] = []
	# Height, radius and tone: a flared foot, straight flanks and a narrow open summit.
	var levels: Array[Array] = [
		[0.0, 34.0, Color("23584f")], [4.0, 22.0, Color("3f3344")], [12.0, 12.5, Color("452f3a")],
		[19.5, 7.0, Color("31222c")], [17.0, 4.2, Color("ff6a1a")]]
	for r in levels.size():
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides
			var notch := 1.1 * sin(i * 2.6) if r >= 3 else 0.0
			var reach: float = levels[r][1] * (1.0 + 0.09 * sin(i * 2.7 + r))
			ring.append(foot + Vector3(sin(angle) * reach, levels[r][0] + notch, cos(angle) * reach))
		rings.append(ring)
	for r in range(1, levels.size()):
		for i in sides:
			var j := (i + 1) % sides
			var shade := 0.05 * sin(i * 2.3)
			var low := Color((levels[r - 1][2] as Color).lightened(shade), Parts.MODEL_ALPHA)
			var high := Color((levels[r][2] as Color).lightened(shade), Parts.MODEL_ALPHA)
			out.triangle(rings[r - 1][i], rings[r][j], rings[r - 1][j], low, high, low)
			out.triangle(rings[r - 1][i], rings[r][i], rings[r][j], low, high, high)
	var glow := Color("ffb04a", Parts.MODEL_ALPHA)
	for i in sides:
		out.triangle(foot + Vector3.UP * 17.5, rings[4][i], rings[4][(i + 1) % sides], glow, glow, glow)
	# Two tongues of lava down the near flank, a little proud of the rock.
	var proud := Vector3.BACK * 0.5
	var lava := Color("c4300a", Parts.MODEL_ALPHA)
	for side: int in [0, sides - 1]:
		var top := rings[3][side].lerp(rings[3][(side + 1) % sides], 0.5) + proud
		var low := rings[2][side].lerp(rings[2][(side + 1) % sides], 0.3 if side == 0 else 0.6) + proud
		var end := low.lerp(rings[1][side].lerp(rings[1][(side + 1) % sides], 0.5) + proud, 0.7 if side == 0 else 0.3)
		var wide := Vector3.RIGHT * 1.5
		var thin := Vector3.RIGHT * 0.7
		out.triangle(top - wide, top + wide, low + thin, lava, lava, lava)
		out.triangle(top - wide, low + thin, low - thin, lava, lava, lava)
		out.triangle(low - thin, low + thin, end, lava, lava, lava)
	# A drifting plume of overlapping lumps.
	var smoke := Color("e4dad8", Parts.MODEL_ALPHA)
	var under := Color("8f8796", Parts.MODEL_ALPHA)
	for puff: Array in [[Vector3(0.5, 20.0, 0), 3.0], [Vector3(3.0, 22.5, 0.5), 3.8], [Vector3(7.5, 23.5, -0.5), 4.4], [Vector3(12.5, 24.0, 0), 3.6]]:
		var middle: Vector3 = foot + puff[0]
		var size: float = puff[1]
		for i in 6:
			var here := TAU * i / 6.0
			var next := TAU * (i + 1) / 6.0
			var a := middle + Vector3(sin(here), 0.45, cos(here)) * size * 0.8
			var b := middle + Vector3(sin(next), 0.45, cos(next)) * size * 0.8
			var c := middle + Vector3(sin(here), -0.45, cos(here)) * size * 0.8
			var d := middle + Vector3(sin(next), -0.45, cos(next)) * size * 0.8
			out.triangle(a, middle + Vector3.UP * size * 0.85, b, smoke, smoke, smoke)
			out.triangle(a, b, d, smoke, smoke, under)
			out.triangle(a, d, c, smoke, under, under)
			out.triangle(c, d, middle + Vector3.DOWN * size * 0.75, under, under, under)
