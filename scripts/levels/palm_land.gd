extends RefCounted
## Terrain, curved paths, calm faceted water, foam rings, waterfalls, and volcano for Palm Volcano Island.

const LevelParts := preload("res://scripts/level_parts.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const FallShader := preload("res://shaders/fountain.gdshader")

const SAND_MAIN := Color("e6a84a")
const SAND_LIGHT := Color("efba5e")
const SAND_DARK := Color("d18f3a")
const SAND_EDGE := Color("bd7b2e")
const GRASS_MAIN := Color("56a032")
const GRASS_LIGHT := Color("68b03a")
const GRASS_SHADE := Color("428827")
const GRASS_EDGE := Color("39741f")
const BASALT_TOP := Color("876b73")
const BASALT_MID := Color("785c63")
const BASALT_LOW := Color("764d3b")
const LAVA_BASE := Color("453941")
const LAVA_DARK := Color("332930")
const LAVA_PATH := Color("765e54")

const WATER_FOAM := Color("e6fffb")
const WATER_SHALLOW := Color("1ea6ad")
const WATER_MID := Color("127e98")
const WATER_DEEP := Color("0a5878")
const WATER_LANE := Color("2fbcbc")
const WATER_CHEVRON := Color("bdeeea")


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


static func bank_shore_pieces(top: Vector3, depth: float, index: int) -> Array[PackedVector2Array]:
	var z_front := top.z + depth * 0.5
	var z_back := top.z - depth * 0.5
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
	var z_back := top.z - depth * 0.5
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
	seed_offset := 0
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
	var rock := BASALT_TOP
	var foot := BASALT_LOW
	if surface_mode == &"lava":
		rock = LAVA_BASE
		foot = LAVA_DARK
		style["lip"] = LAVA_BASE
		style["lip_shade"] = LAVA_DARK
	elif surface_mode == &"sand":
		rock = Color("997268")
		style["lip"] = SAND_DARK
		style["lip_shade"] = SAND_EDGE

	parts._look(_terrace_top(rim, y, route_curves, surface_mode, seed_offset), &"", Transform3D.IDENTITY)
	parts._look(_cliff(rim, y, cliff_limit, rock, foot, seed_offset), &"", Transform3D.IDENTITY)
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
			var mid := (a + b) * 0.5
			for off: float in [-1.65, -0.7, 0.7, 1.65]:
				var spot := mid + side * off
				if _inside_dist(rim, spot) > 0.55 and _far_from(points, spot, 0.75):
					points.append(spot)

	var box := _bounds(rim)
	var grid := 2.8 if box.size.x * box.size.y > 500.0 else 1.9
	var cols := int(box.size.x / grid) + 1
	var rows := int(box.size.y / grid) + 1
	for ix in cols:
		for iz in rows:
			var spot := box.position + Vector2(
				ix + 0.45 * (iz % 2) + 0.22 * sin(ix * 2.9 + iz * 1.7 + seed_offset),
				iz + 0.22 * cos(ix * 1.4 + iz * 3.7)
			) * grid
			if _inside_dist(rim, spot) > 1.0 and _far_from(points, spot, 1.05):
				points.append(spot)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for i in points.size():
		var p := points[i]
		verts.append(Vector3(p.x, y, p.y))
		normals.append(Vector3.UP)
		var edge_dist := 0.0 if i < border_count else clampf(_inside_dist(rim, p) / 2.8, 0.0, 1.0)
		var reach := 1.0 - edge_dist
		colors.append(_surface_color(noise, p, reach, route_curves, surface_mode))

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


static func _surface_color(
	noise: FastNoiseLite,
	p: Vector2,
	reach: float,
	route_curves: Array,
	surface_mode: StringName
) -> Color:
	var n1 := noise.get_noise_2d(p.x * 0.75, p.y * 0.75)
	var n2 := noise.get_noise_2d(p.x * 2.1 + 19.0, p.y * 2.1 - 13.0)
	if surface_mode == &"sand":
		var col := SAND_MAIN.lerp(SAND_LIGHT, smoothstep(0.05, 0.34, n1) * 0.85)
		col = col.lerp(SAND_DARK, smoothstep(0.06, 0.36, -n1) * 0.8)
		col = col.lerp(SAND_DARK, smoothstep(0.75, 1.0, reach) * 0.45)
		return Color(col, 1.0)

	var nearest := INF
	for curve: PackedVector2Array in route_curves:
		for i in range(curve.size() - 1):
			var near := Geometry2D.get_closest_point_to_segment(p, curve[i], curve[i + 1])
			nearest = minf(nearest, p.distance_to(near))
	nearest += n2 * 0.45
	var path_w := 1.0 - smoothstep(0.75, 1.85, nearest)

	if surface_mode == &"lava":
		var rock := LAVA_BASE.lerp(LAVA_DARK, smoothstep(-0.2, 0.35, n1))
		rock = rock.lerp(LAVA_PATH, path_w * 0.9)
		return Color(rock, Parts.MODEL_ALPHA)

	var grass := GRASS_MAIN.lerp(GRASS_LIGHT, smoothstep(0.08, 0.34, n1) * 0.8)
	grass = grass.lerp(GRASS_SHADE, smoothstep(0.06, 0.34, -n1) * 0.85)
	grass = grass.lerp(GRASS_EDGE, smoothstep(0.72, 1.0, reach) * 0.55)
	var sand := SAND_MAIN.lerp(SAND_DARK, smoothstep(0.05, 0.35, n2) * 0.45)
	return Color(grass.lerp(sand, path_w * 0.94), 1.0)


## Broken basalt under a terrace: two uneven rows and a foot drawn in under the water. Every face
## has its own shade, so the wall never reads as pleats or bricks. Nothing reaches further than
## 0.14 m past the walking edge.
static func _cliff(rim: PackedVector2Array, y: float, depth: float, rock: Color, foot: Color, seed_val: int) -> ArrayMesh:
	var edge := _even(rim, 2.9)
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
	# Depth as a share of the whole, then the least and the most each point stands out.
	var steps: Array[Vector3] = [
		Vector3(0.0, -0.04, -0.04), Vector3(0.26, -0.55, 0.14), Vector3(0.62, -0.9, 0.1), Vector3(1.0, -1.3, -0.6),
	]
	var rows: Array[PackedVector3Array] = []
	for r in steps.size():
		var row := PackedVector3Array()
		for i in n:
			var p := edge[i] + outs[i] * rng.randf_range(steps[r].y, steps[r].z)
			var drop := depth * steps[r].x
			if r == 1 or r == 2:
				drop += rng.randf_range(-0.12, 0.12) * depth
			row.append(Vector3(p.x, y - 0.06 - drop, p.y))
		rows.append(row)
	var out := Kit.Facets.new()
	for r in rows.size() - 1:
		var high := rock.lerp(foot, float(r) / 3.0)
		var low := rock.lerp(foot, float(r + 1) / 3.0)
		for i in n:
			var next := (i + 1) % n
			var quad: Array[Vector3] = [rows[r][i], rows[r + 1][i], rows[r + 1][next], rows[r][next]]
			var turn := rng.randi() % 2
			for half: Array in ([[0, 1, 2], [0, 2, 3]] if turn == 0 else [[0, 1, 3], [1, 2, 3]]):
				var shade := rng.randf_range(-0.07, 0.08)
				var top_tone := Color(high.lightened(shade) if shade > 0.0 else high.darkened(-shade), Parts.MODEL_ALPHA)
				var low_tone := Color(low.lightened(shade) if shade > 0.0 else low.darkened(-shade), Parts.MODEL_ALPHA)
				var colors: Array[Color] = [top_tone, low_tone, low_tone, top_tone]
				var i0: int = half[0]
				var i1: int = half[1]
				var i2: int = half[2]
				out.triangle(quad[i0], quad[i1], quad[i2], colors[i0], colors[i1], colors[i2])
	return out.mesh()


## Thin soft foam ring hugging the irregular shore at water_y.
static func shore_foam(rim: PackedVector2Array, water_y: float, z_min := -INF, z_max := INF) -> ArrayMesh:
	var edge := _even(rim, 2.2)
	if edge.size() < 3:
		return ArrayMesh.new()
	if _signed_area(edge) < 0.0:
		edge.reverse()
	var out := Kit.Facets.new()
	var n := edge.size()
	var normals := PackedVector2Array()
	for i in n:
		var a := (edge[i] - edge[(i + n - 1) % n]).normalized()
		var b := (edge[(i + 1) % n] - edge[i]).normalized()
		var raw := Vector2(a.y + b.y, -a.x - b.x)
		var bis := raw.normalized() if raw.length_squared() > 0.0001 else Vector2(b.y, -b.x)
		normals.append(bis)

	for i in n:
		var nxt := (i + 1) % n
		var mid := (edge[i] + edge[nxt]) * 0.5
		if mid.y < z_min or mid.y > z_max:
			continue
		var w0 := 0.48 + 0.12 * sin(i * 1.9)
		var w1 := 0.48 + 0.12 * sin(nxt * 1.9)
		var w2 := 1.15 + 0.22 * cos(i * 1.5)
		var w3 := 1.15 + 0.22 * cos(nxt * 1.5)
		var p_in0 := Vector3(edge[i].x - normals[i].x * 0.25, water_y + 0.014, edge[i].y - normals[i].y * 0.25)
		var p_in1 := Vector3(edge[nxt].x - normals[nxt].x * 0.25, water_y + 0.014, edge[nxt].y - normals[nxt].y * 0.25)
		var p_f0 := Vector3(edge[i].x + normals[i].x * w0, water_y + 0.012, edge[i].y + normals[i].y * w0)
		var p_f1 := Vector3(edge[nxt].x + normals[nxt].x * w1, water_y + 0.012, edge[nxt].y + normals[nxt].y * w1)
		var p_s0 := Vector3(edge[i].x + normals[i].x * w2, water_y + 0.004, edge[i].y + normals[i].y * w2)
		var p_s1 := Vector3(edge[nxt].x + normals[nxt].x * w3, water_y + 0.004, edge[nxt].y + normals[nxt].y * w3)

		var cf := Color(WATER_FOAM, Parts.MODEL_ALPHA)
		var cm := Color(WATER_FOAM.lerp(WATER_SHALLOW, 0.45), Parts.MODEL_ALPHA)
		var cs := Color(WATER_SHALLOW, Parts.MODEL_ALPHA)
		out.triangle(p_in0, p_f0, p_f1, cf, cm, cm)
		out.triangle(p_in0, p_f1, p_in1, cf, cm, cf)
		out.triangle(p_f0, p_s0, p_s1, cm, cs, cs)
		out.triangle(p_f0, p_s1, p_f1, cm, cs, cm)
	return out.mesh()


static func _signed_area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		a += (poly[i] - poly[0]).cross(poly[(i + 1) % poly.size()] - poly[0])
	return a


## Calm large-faceted water surface with deep teal far out, clear turquoise near land, and optional gentle raft lane.
static func water_sheet(
	bounds: Rect2,
	water_y: float,
	shallow_rects: Array,
	lane_x := NAN,
	lane_z := Vector2.ZERO,
	step := 8.5
) -> ArrayMesh:
	var cols := maxi(roundi(bounds.size.x / step), 4)
	var rows := maxi(roundi(bounds.size.y / step), 3)
	var dx := bounds.size.x / cols
	var dz := bounds.size.y / rows
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for iz in range(rows + 1):
		var z := bounds.position.y + iz * dz
		for ix in range(cols + 1):
			var x := bounds.position.x + ix * dx
			var wave := 0.045 * sin(x * 0.21 + z * 0.17) + 0.025 * cos(x * 0.13 - z * 0.27)
			verts.append(Vector3(x, water_y + wave, z))
			var d := _dist_to_rects(Vector2(x, z), shallow_rects)
			if not is_nan(lane_x) and z >= lane_z.x - 4.0 and z <= lane_z.y + 4.0:
				d = minf(d, maxf(0.0, absf(x - lane_x) - 3.5))
			var col := WATER_SHALLOW.lerp(WATER_MID, smoothstep(2.0, 18.0, d))
			col = col.lerp(WATER_DEEP, smoothstep(16.0, 44.0, d))
			colors.append(Color(col, Parts.MODEL_ALPHA))

	var out := Kit.Facets.new()
	var stride := cols + 1
	for iz in rows:
		for ix in cols:
			var a := iz * stride + ix
			var b := a + 1
			var c := a + stride + 1
			var d := a + stride
			var tint := 0.022 * sin(ix * 2.1 + iz * 1.7)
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
		_add_raft_lane(out, lane_x, water_y, lane_z.x, lane_z.y)
	return out.mesh()


static func _dist_to_rects(p: Vector2, rects: Array) -> float:
	var best := INF
	for r: Rect2 in rects:
		var clamped := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		best = minf(best, p.distance_to(clamped))
	return best


static func _add_raft_lane(out: Kit.Facets, lane_x: float, water_y: float, z_min: float, z_max: float) -> void:
	var y := water_y + 0.055
	var hw := 2.7
	var h_out := 3.8
	var steps := 6
	var c_in := Color(WATER_LANE, Parts.MODEL_ALPHA)
	var c_edge := Color(WATER_SHALLOW, Parts.MODEL_ALPHA)
	for i in steps:
		var z0 := lerpf(z_min, z_max, float(i) / steps)
		var z1 := lerpf(z_min, z_max, float(i + 1) / steps)
		var l0 := Vector3(lane_x - hw, y, z0)
		var r0 := Vector3(lane_x + hw, y, z0)
		var l1 := Vector3(lane_x - hw, y, z1)
		var r1 := Vector3(lane_x + hw, y, z1)
		var ol0 := Vector3(lane_x - h_out, y - 0.015, z0)
		var or0 := Vector3(lane_x + h_out, y - 0.015, z0)
		var ol1 := Vector3(lane_x - h_out, y - 0.015, z1)
		var or1 := Vector3(lane_x + h_out, y - 0.015, z1)
		out.triangle(l0, r1, l1, c_in, c_in, c_in)
		out.triangle(l0, r0, r1, c_in, c_in, c_in)
		out.triangle(ol0, l1, ol1, c_edge, c_in, c_edge)
		out.triangle(ol0, l0, l1, c_edge, c_in, c_in)
		out.triangle(r0, or1, r1, c_in, c_edge, c_in)
		out.triangle(r0, or0, or1, c_in, c_edge, c_edge)

	# 5 subtle small foam chevrons pointing downstream (-Z).
	var cf := Color(WATER_CHEVRON, Parts.MODEL_ALPHA)
	for i in 5:
		var cz := lerpf(z_max - 4.0, z_min + 4.0, float(i) / 4.0)
		var tip := Vector3(lane_x, y + 0.01, cz - 0.65)
		for side: float in [-1.0, 1.0]:
			var wing := Vector3(lane_x + side * 1.15, y + 0.01, cz + 0.35)
			var back_tip := tip + Vector3(0, 0, 0.22)
			var back_wing := wing + Vector3(0, 0, 0.22)
			if side < 0.0:
				out.triangle(tip, back_tip, wing, cf, cf, cf)
				out.triangle(wing, back_tip, back_wing, cf, cf, cf)
			else:
				out.triangle(tip, wing, back_tip, cf, cf, cf)
				out.triangle(wing, back_wing, back_tip, cf, cf, cf)


## Thin soft foam ring around a rock standing in the water.
static func water_rock_foam(center: Vector3, radius: float) -> ArrayMesh:
	var out := Kit.Facets.new()
	var sides := 8
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for i in sides:
		var a := TAU * i / sides
		var dir := Vector3(cos(a), 0.0, sin(a))
		var r_in := radius * (0.88 + 0.08 * sin(i * 2.1))
		var r_out := radius * (1.42 + 0.14 * cos(i * 1.7))
		inner.append(center + dir * r_in + Vector3.UP * 0.055)
		outer.append(center + dir * r_out + Vector3.UP * 0.04)
	var cf := Color(WATER_FOAM, Parts.MODEL_ALPHA)
	var cs := Color(WATER_SHALLOW, Parts.MODEL_ALPHA)
	for i in sides:
		var nxt := (i + 1) % sides
		out.triangle(inner[i], outer[i], outer[nxt], cf, cs, cs)
		out.triangle(inner[i], outer[nxt], inner[nxt], cf, cs, cf)
	return out.mesh()


## Natural basalt reef framing the sides of an elevated lagoon channel so water never floats in mid-air.
static func lagoon_reef(x_center: float, z_start: float, z_end: float, half_w: float, water_y: float, seed_val: int) -> ArrayMesh:
	var out := Kit.Facets.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var z_min := minf(z_start, z_end)
	var z_max := maxf(z_start, z_end)
	for side: float in [-1.0, 1.0]:
		var rx := x_center + side * half_w
		var count := 6
		for i in count:
			var z := lerpf(z_min, z_max, (float(i) + 0.5) / count) + rng.randf_range(-1.5, 1.5)
			var w := rng.randf_range(2.6, 4.2)
			var d := rng.randf_range(3.8, 5.8)
			var top_y := water_y + rng.randf_range(0.85, 1.85)
			var bot_y := water_y - 4.8
			_add_faceted_rock(out, Vector2(rx + side * rng.randf_range(-0.6, 0.8), z), w, d, top_y, bot_y, rng)
	return out.mesh()


static func _add_faceted_rock(out: Kit.Facets, center: Vector2, rx: float, rz: float, top_y: float, bot_y: float, rng: RandomNumberGenerator) -> void:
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
		_add_faceted_rock(out, Vector2(flank.x, flank.z), 2.1, 2.2, top.y + 0.3, foot_y - 0.9, rng)
		var front_b := top + turn * Vector3(side * (width * 0.46 + 0.9), 0.0, 0.85)
		_add_faceted_rock(out, Vector2(front_b.x, front_b.z), 1.35, 1.25, foot_y + 1.3, foot_y - 0.5, rng)

	# Backing cliff behind the waterfall with grass cap on top.
	var back := top + turn * Vector3(0.0, 0.0, -1.65)
	_add_faceted_rock(out, Vector2(back.x, back.z), width * 0.62, 1.75, top.y + 0.25, foot_y - 0.9, rng)
	parts._look(out.mesh(), &"", Transform3D.IDENTITY)
	parts._look(
		_colored_cylinder(width * 0.52, width * 0.56, 0.38, 8, Color(GRASS_MAIN, Parts.MODEL_ALPHA)),
		&"",
		Transform3D(turn, top + turn * Vector3(0.0, 0.12, -1.0))
	)

	# Foam puffs and pool ring at the foot.
	var foam_mesh := _colored_ball(1.0, 6, Color(WATER_FOAM, Parts.MODEL_ALPHA))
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
		Color("96483f", Parts.MODEL_ALPHA),
		Color("c0553b", Parts.MODEL_ALPHA),
		Color("7f3329", Parts.MODEL_ALPHA),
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

	var lava_center := Vector3(foot.x, peak_y - 1.55, foot.z)
	var lava_hot := Color("ffdd55", Parts.MODEL_ALPHA)
	var lava_warm := Color("ff7828", Parts.MODEL_ALPHA)
	var inner_ring := rings[5]
	for i in sides:
		var nxt := (i + 1) % sides
		var p0 := Vector3(inner_ring[i].x, peak_y - 1.7, inner_ring[i].z)
		var p1 := Vector3(inner_ring[nxt].x, peak_y - 1.7, inner_ring[nxt].z)
		out.triangle(lava_center, p1, p0, lava_hot, lava_warm, lava_warm)

	for notch_idx: int in [2, 4, 9]:
		var top_pt := rings[4][notch_idx]
		var mid_pt := rings[3][notch_idx]
		var low_pt := rings[2][notch_idx].lerp(mid_pt, 0.35)
		var dir := Vector3(top_pt.x - foot.x, 0.0, top_pt.z - foot.z).normalized()
		var side_v := Vector3(-dir.z, 0.0, dir.x)
		var a0 := top_pt + dir * 0.25 - side_v * 0.65
		var a1 := top_pt + dir * 0.25 + side_v * 0.65
		var b0 := mid_pt + dir * 0.35 - side_v * 0.45
		var b1 := mid_pt + dir * 0.35 + side_v * 0.45
		var tip := low_pt + dir * 0.28
		out.triangle(a0, b1, a1, lava_hot, lava_warm, lava_hot)
		out.triangle(a0, b0, b1, lava_hot, lava_warm, lava_warm)
		out.triangle(b0, tip, b1, lava_warm, Color("e65120", Parts.MODEL_ALPHA), lava_warm)

	var near_pieces: Array[Array] = [[out.mesh(), &"", Transform3D.IDENTITY]]
	var puff_mesh := _colored_ball(1.0, 7, Color("fff1e0", Parts.MODEL_ALPHA))
	for i in 4:
		var s := 2.4 - i * 0.32
		var p := Vector3(foot.x + i * 1.65, peak_y + 2.2 + i * 2.1, foot.z - i * 0.6)
		near_pieces.append([puff_mesh, &"", Parts.at(p, Vector3(s * 1.2, s * 0.9, s))])

	var far_out := Kit.Facets.new()
	var far_sides := 8
	var far_base := PackedVector3Array()
	var far_rim := PackedVector3Array()
	for i in far_sides:
		var a := TAU * i / far_sides
		far_base.append(Vector3(foot.x + sin(a) * 14.2, base_y, foot.z + cos(a) * 14.2))
		far_rim.append(Vector3(foot.x + sin(a) * 4.9, peak_y - 0.3, foot.z + cos(a) * 4.9))
	var fc_lo := Color(BASALT_MID, Parts.MODEL_ALPHA)
	var fc_hi := Color("a8503f", Parts.MODEL_ALPHA)
	for i in far_sides:
		var nxt := (i + 1) % far_sides
		far_out.triangle(far_base[i], far_rim[nxt], far_base[nxt], fc_lo, fc_hi, fc_lo)
		far_out.triangle(far_base[i], far_rim[i], far_rim[nxt], fc_lo, fc_hi, fc_hi)
	var f_center := Vector3(foot.x, peak_y - 0.4, foot.z)
	for i in far_sides:
		var nxt := (i + 1) % far_sides
		far_out.triangle(f_center, far_rim[nxt], far_rim[i], lava_hot, lava_warm, lava_warm)
	var far_pieces: Array[Array] = [
		[far_out.mesh(), &"", Transform3D.IDENTITY],
		[_colored_ball(2.2, 5, Color("fff1e0", Parts.MODEL_ALPHA)), &"", Parts.at(Vector3(foot.x + 1.0, peak_y + 2.4, foot.z))],
	]
	return {
		"near": Parts.merge(near_pieces),
		"far": Parts.merge(far_pieces),
	}


## Endless deep-teal sea, distant tropical mountain silhouettes, and far horizon volcano ahead of Bank5/6.
static func horizon_mesh() -> ArrayMesh:
	var pieces: Array[Array] = []
	var h_rects: Array[Rect2] = [Rect2(-24.0, -76.0, 48.0, 92.0)]
	var ocean := water_sheet(Rect2(-240.0, -590.0, 480.0, 700.0), -1.16, h_rects, NAN, Vector2.ZERO, 28.0)
	pieces.append([ocean, &"", Transform3D.IDENTITY])

	var out := Kit.Facets.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4042
	var m_tone := Color("8f6592", Parts.MODEL_ALPHA)
	var m_base := Color("6f5584", Parts.MODEL_ALPHA)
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

	var vx := -26.0
	var vz := -565.0
	var v_sides := 10
	var v_base := PackedVector3Array()
	var v_rim := PackedVector3Array()
	for i in v_sides:
		var a := TAU * i / v_sides
		v_base.append(Vector3(vx + sin(a) * 32.0, -2.0, vz + cos(a) * 32.0))
		v_rim.append(Vector3(vx + sin(a) * 10.5, 48.0 + 1.5 * sin(i * 2.3), vz + cos(a) * 10.5))
	var vc_lo := Color("8b6a7a", Parts.MODEL_ALPHA)
	var vc_hi := Color("c96f5b", Parts.MODEL_ALPHA)
	var vc_lava := Color("ffb43a", Parts.MODEL_ALPHA)
	for i in v_sides:
		var nxt := (i + 1) % v_sides
		out.triangle(v_base[i], v_rim[nxt], v_base[nxt], vc_lo, vc_hi, vc_lo)
		out.triangle(v_base[i], v_rim[i], v_rim[nxt], vc_lo, vc_hi, vc_hi)
	var v_center := Vector3(vx, 47.0, vz)
	for i in v_sides:
		var nxt := (i + 1) % v_sides
		out.triangle(v_center, v_rim[nxt], v_rim[i], vc_lava, vc_lava, vc_lava)
	pieces.append([out.mesh(), &"", Transform3D.IDENTITY])
	var smoke := _colored_ball(1.0, 6, Color("fff1e0", Parts.MODEL_ALPHA))
	for i in 3:
		var sr := 4.4 - i * 0.7
		pieces.append([smoke, &"", Parts.at(Vector3(vx + i * 2.6, 52.0 + i * 3.6, vz), Vector3(sr * 1.2, sr * 0.85, sr))])

	return Parts.merge(pieces)
