extends "res://scripts/level_parts.gd"
## Cave meshes use the shared rock material, irregular rock shelves, faceted paths, and a vertex-colour glow batch.

const CaveKit := preload("res://scripts/levels/land_kit.gd")
const CaveStyle := preload("res://scripts/levels/world_style.gd")
const CaveDecor := preload("res://scripts/levels/cave_decor.gd")
const CaveGlow := preload("res://shaders/night_lights.gdshader")

const CYAN := Color("4ee3e0")
const VIOLET := Color("aa8be8")
const AMBER := Color("ffad51")
const ROCK := Color("574e73")
const FLOOR := Color("555069")
const RIM := Color("414058")
const FLOOR_SHADE := Color("3a394e")
const PATH_COLOR := Color("856e64")
const MOSS_PATCH := Color("3e8f86")
const KERB_TOP := Color("615b77")
const KERB_SIDE := Color("574e73")

static var _cave_glow: ShaderMaterial
var _glowing: Array[Array] = []
var _glow_sources: Array[Array] = []


static func glow() -> ShaderMaterial:
	if _cave_glow == null:
		_cave_glow = ShaderMaterial.new()
		_cave_glow.shader = CaveGlow
		_cave_glow.set_shader_parameter("lantern_travel", 0.0)
		_cave_glow.set_shader_parameter("star_twinkle", 0.0)
	return _cave_glow


static func tint(mesh: Mesh, color: Color) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors := PackedColorArray()
	colors.resize(verts.size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	var painted := ArrayMesh.new()
	painted.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return painted


static func lit_mesh(pieces: Array[Array]) -> ArrayMesh:
	var mesh := merge(pieces)
	mesh.surface_set_material(0, glow())
	return mesh


static func crystal(foot: Vector3, radius: float, height: float, color: Color, lean: Vector3) -> ArrayMesh:
	return CaveDecor.crystal_mesh(foot, radius, height, color, lean)


static func cap_pieces(top: Vector3, radius: float, height_m: float, color: Color) -> Array[Array]:
	return CaveDecor.cap_pieces(top, radius, height_m, color)


func cave_finish() -> void:
	if not _pieces.is_empty() and not _glow_sources.is_empty():
		var painted := CaveDecor.paint_glow_pools(merge(_pieces), _glow_sources)
		_pieces = [[painted, &"", Transform3D.IDENTITY]]
	finish()
	if not _glowing.is_empty():
		var lights := MeshInstance3D.new()
		lights.name = "MineralGlow"
		lights.mesh = lit_mesh(_glowing)
		lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(lights)
	_glow_sources.clear()


func shelf(top: Vector3, size: Vector2, depth: float, bridge: bool, extra := {}) -> void:
	if bridge:
		solid_box(top - Vector3.UP * (depth * 0.5), Vector3(size.x, depth, size.y))
		_build_bridge(top, size, depth, extra)
		return
	var cuts: Array = extra.get("cuts", [2.6, 2.6, 2.6, 2.6])
	var keep_inside: PackedVector2Array = extra.get("keep_inside", PackedVector2Array())
	var straight_edges: Array = extra.get("straight_edges", [])
	var path_points: PackedVector2Array = extra.get("path", PackedVector2Array())
	var rim := _make_shelf_rim(top, size, cuts, keep_inside, straight_edges)
	_add_convex_prism(rim, top, depth)

	var style: Dictionary = CaveStyle.ROWS["cave"].duplicate()
	style.seed = int(style.seed) + roundi(top.x * 13.0 - top.z * 17.0)
	var upper_depth := minf(1.8, depth * 0.35)
	style.depth = Vector2(upper_depth, maxf(1.1, depth - upper_depth))
	var cliff_mesh := CaveKit.cliff(rim, top.y, style)
	if cliff_mesh.get_surface_count() > 0:
		_look(cliff_mesh, &"", Transform3D.IDENTITY)
	else:
		_look(_fallback_cliff(rim, top.y, depth), &"", Transform3D.IDENTITY)
	_look(CaveKit.lip(rim, top.y, style), &"", Transform3D.IDENTITY)
	if size.x >= 14.0:
		CaveDecor.pier(_pieces, top - Vector3.UP * (depth * 0.6), minf(size.x, size.y) * 0.17)
	var glow_hints: PackedVector2Array = extra.get("glow_hints", PackedVector2Array())
	_look(_shelf_top(rim, top.y, path_points, glow_hints, int(style.seed)), &"", Transform3D.IDENTITY)
	_worn_track(path_points, rim, top.y, int(style.seed))
	if not extra.get("no_moss", false):
		CaveDecor.moss_and_leaves(_pieces, rim, top.y, path_points, keep_inside, int(style.seed) + 91)


func _make_shelf_rim(top: Vector3, size: Vector2, cuts: Array, keep_inside: PackedVector2Array, straight_edges: Array) -> PackedVector2Array:
	var cx := top.x
	var cz := top.z
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	# Corners in order: NW (-,-), NE (+,-), SE (+,+), SW (-,+)
	var signs: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var safe_cuts := PackedFloat32Array()
	for ci in 4:
		var c: float = clampf(float(cuts[ci]), 0.0, minf(hx, hz) * 0.45)
		var sx := signs[ci].x
		var sz := signs[ci].y
		for p in keep_inside:
			var lx := sx * (p.x - cx)
			var lz := sz * (p.y - cz)
			var excess := lx + lz - (hx + hz - 1.35)
			if excess > 0.0:
				c = minf(c, maxf(0.0, hx + hz - lx - lz - 1.35))
		safe_cuts.append(c)

	var pts := PackedVector2Array()
	# NW
	var nw := safe_cuts[0]
	pts.append(Vector2(cx - hx, cz - hz + nw))
	if nw > 0.15:
		pts.append(Vector2(cx - hx + nw * 0.92, cz - hz))
	# North edge (0)
	if not (0 in straight_edges) and size.x > 14.0:
		pts.append(Vector2(cx + 0.8, cz - hz - 0.05))
	# NE
	var ne := safe_cuts[1]
	if ne > 0.15:
		pts.append(Vector2(cx + hx - ne * 1.05, cz - hz))
	pts.append(Vector2(cx + hx, cz - hz + ne * 0.92))
	# East edge (1)
	if not (1 in straight_edges) and size.y > 14.0:
		pts.append(Vector2(cx + hx + 0.05, cz + 0.6))
	# SE
	var se := safe_cuts[2]
	pts.append(Vector2(cx + hx, cz + hz - se))
	if se > 0.15:
		pts.append(Vector2(cx + hx - se * 0.95, cz + hz))
	# South edge (2)
	if not (2 in straight_edges) and size.x > 14.0:
		pts.append(Vector2(cx - 0.7, cz + hz + 0.05))
	# SW
	var sw := safe_cuts[3]
	if sw > 0.15:
		pts.append(Vector2(cx - hx + sw * 1.04, cz + hz))
	pts.append(Vector2(cx - hx, cz + hz - sw * 0.90))
	# West edge (3)
	if not (3 in straight_edges) and size.y > 14.0:
		pts.append(Vector2(cx - hx - 0.05, cz - 0.6))

	var hull := Geometry2D.convex_hull(pts)
	if hull.size() > 3 and hull[0].is_equal_approx(hull[-1]):
		hull.resize(hull.size() - 1)
	return hull


func _add_convex_prism(rim: PackedVector2Array, top: Vector3, depth: float) -> void:
	var points := PackedVector3Array()
	for p in rim:
		var rel := Vector3(p.x - top.x, 0.0, p.y - top.z)
		points.append(rel)
		points.append(rel + Vector3.DOWN * depth)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape(shape, top)


func _fallback_cliff(rim: PackedVector2Array, y: float, depth: float) -> ArrayMesh:
	var faces := CaveKit.Facets.new()
	var n := rim.size()
	for i in n:
		var next := (i + 1) % n
		var a := Vector3(rim[i].x, y, rim[i].y)
		var b := Vector3(rim[next].x, y, rim[next].y)
		var c := Vector3(rim[next].x, y - depth, rim[next].y)
		var d := Vector3(rim[i].x, y - depth, rim[i].y)
		faces.triangle(a, d, c, ROCK, ROCK.darkened(0.35), ROCK.darkened(0.35))
		faces.triangle(a, c, b, ROCK, ROCK.darkened(0.35), ROCK)
	return faces.mesh()


func _shelf_top(rim: PackedVector2Array, y: float, path_points: PackedVector2Array, glow_hints: PackedVector2Array, seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var pts := PackedVector2Array()
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var seg := a.distance_to(b)
		var steps := maxi(1, roundi(seg / 1.85))
		for k in steps:
			pts.append(a.lerp(b, float(k) / float(steps)))

	var bounds := Rect2(rim[0], Vector2.ZERO)
	for p in rim:
		bounds = bounds.expand(p)

	var step := 1.86
	var cols := maxi(2, floori(bounds.size.x / step))
	var rows := maxi(2, floori(bounds.size.y / step))
	for ix in range(1, cols):
		for iz in range(1, rows):
			var jx := rng.randf_range(-0.21, 0.21)
			var jz := rng.randf_range(-0.21, 0.21)
			var cand := Vector2(
				bounds.position.x + bounds.size.x * (float(ix) / float(cols)) + jx,
				bounds.position.y + bounds.size.y * (float(iz) / float(rows)) + jz
			)
			if _rim_clearance(cand, rim) > 0.42:
				pts.append(cand)

	# Retain dense samples along the track even on the coarser outer floor.
	for leg in range(1, path_points.size()):
		var a := path_points[leg - 1]
		var b := path_points[leg]
		var across := (b - a).normalized().orthogonal()
		var count := maxi(1, roundi(a.distance_to(b) / 1.6))
		for i in count:
			var middle := a.lerp(b, (i + 0.5) / count)
			for side: float in [-1.0, 1.0]:
				var sample := middle + across * side * 1.65
				if _rim_clearance(sample, rim) > 0.45:
					pts.append(sample)
	for gh in glow_hints:
		if _rim_clearance(gh, rim) > 0.7:
			pts.append(gh)

	var net := Geometry2D.triangulate_delaunay(pts)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in range(0, net.size(), 3):
		var a2 := pts[net[i]]
		var b2 := pts[net[i + 1]]
		var c2 := pts[net[i + 2]]
		var turn := (b2 - a2).cross(c2 - a2)
		if absf(turn) < 0.01:
			continue
		var mid := (a2 + b2 + c2) / 3.0
		if not Geometry2D.is_point_in_polygon(mid, rim):
			continue

		var va := Vector3(a2.x, y, a2.y)
		var vb := Vector3(b2.x, y, b2.y)
		var vc := Vector3(c2.x, y, c2.y)
		var base_idx := verts.size()
		if turn > 0.0:
			verts.append_array(PackedVector3Array([va, vb, vc]))
		else:
			verts.append_array(PackedVector3Array([va, vc, vb]))
		normals.append_array(PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP]))
		var ca := _floor_color(a2, rim, path_points)
		var cb := _floor_color(b2, rim, path_points)
		var cc := _floor_color(c2, rim, path_points)
		colors.append_array(PackedColorArray([ca, cb, cc] if turn > 0.0 else [ca, cc, cb]))
		indices.append_array(PackedInt32Array([base_idx, base_idx + 1, base_idx + 2]))
	return _colored_mesh(verts, normals, colors, indices)


func _floor_color(mid: Vector2, rim: PackedVector2Array, path_points: PackedVector2Array) -> Color:
	var edge_dist := _rim_clearance(mid, rim)
	var base := FLOOR_SHADE.lerp(FLOOR, smoothstep(0.0, 2.2, edge_dist))
	var path_dist := _polyline_distance(mid, path_points)
	if path_points.size() >= 2:
		var sway := 0.22 * sin(mid.x * 1.4 + mid.y * 0.7)
		var path_w := 1.0 - smoothstep(1.1, 2.65, path_dist + sway)
		var border := 1.0 - smoothstep(0.0, 1.15, absf(path_dist - 2.8))
		base = base.lerp(Color("364c4c"), 0.65 * border)
		base = base.lerp(PATH_COLOR, path_w)
	if edge_dist < 2.2 and path_dist > 3.2:
		var moss_noise := sin(mid.x * 0.42 + mid.y * 0.31) + cos(mid.y * 0.53 - mid.x * 0.27)
		if moss_noise > -0.05:
			var moss_w := (1.0 - smoothstep(0.5, 2.2, edge_dist)) * smoothstep(-0.05, 0.7, moss_noise)
			base = base.lerp(MOSS_PATCH, moss_w * 0.92)
	base.a = 1.0
	return base


func _worn_track(path: PackedVector2Array, rim: PackedVector2Array, y: float, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var faces := CaveKit.Facets.new()
	for leg in range(1, path.size()):
		var start := path[leg - 1]
		var end := path[leg]
		var across := (end - start).normalized().orthogonal()
		var count := maxi(1, roundi(start.distance_to(end) / 1.58))
		for i in count:
			var center := start.lerp(end, (i + 0.5) / count)
			for side: int in [-1, 1]:
				var pos := center + across * (side * rng.randf_range(0.48, 0.75))
				if _rim_clearance(pos, rim) < 0.95:
					continue
				var tone := PATH_COLOR.lerp(Color("998071"), rng.randf_range(0.05, 0.36))
				var foot := Vector3(pos.x, y + 0.014, pos.y)
				var ring := PackedVector3Array()
				for j in 6:
					var angle := TAU * j / 6.0
					var d := Vector2(cos(angle), sin(angle)) * rng.randf_range(0.46, 0.68)
					ring.append(foot + Vector3(d.x, 0, d.y))
				for j in 6:
					faces.triangle(foot, ring[j], ring[(j + 1) % 6], tone, tone.darkened(0.09), tone.darkened(0.09))
			if i % 3 == 0:
				var edge := center + across * (3.2 if i % 6 == 0 else -3.2)
				if _rim_clearance(edge, rim) > 0.5:
					var foot := Vector3(edge.x, y, edge.y)
					CaveDecor._leaf_cluster(faces, foot, rng)
					for j in 3:
						var p := foot + Vector3(j * 0.16, 0.008, 0.3)
						var tint := Color("736a68")
						faces.triangle(p, p + Vector3(0.09, 0.03, 0.1), p + Vector3(0.15, 0, 0), tint, tint.lightened(0.3), tint)
	if not faces.points.is_empty():
		_look(faces.mesh(), &"", Transform3D.IDENTITY)


static func _rim_clearance(point: Vector2, rim: PackedVector2Array) -> float:
	if not Geometry2D.is_point_in_polygon(point, rim):
		return -1.0
	var best := INF
	for i in rim.size():
		var near := Geometry2D.get_closest_point_to_segment(point, rim[i], rim[(i + 1) % rim.size()])
		best = minf(best, near.distance_to(point))
	return best


static func _polyline_distance(point: Vector2, line: PackedVector2Array) -> float:
	if line.size() < 2:
		return INF
	var best := INF
	for i in range(1, line.size()):
		var near := Geometry2D.get_closest_point_to_segment(point, line[i - 1], line[i])
		best = minf(best, near.distance_to(point))
	return best


func _build_bridge(top: Vector3, size: Vector2, depth: float, extra: Dictionary) -> void:
	var along_x: bool = extra.get("along_x", size.x > size.y)
	var length_m := size.x if along_x else size.y
	var width_m := size.y if along_x else size.x
	var along := Vector3.RIGHT if along_x else Vector3.BACK
	var across := Vector3.BACK if along_x else Vector3.RIGHT
	var faces := CaveKit.Facets.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(top.x * 19.0 + top.z * 31.0) + 501

	# Faceted bridge deck
	var segs := maxi(3, roundi(length_m / 2.2))
	var step_l := length_m / float(segs)
	for i in segs:
		var l0 := -length_m * 0.5 + float(i) * step_l
		var l1 := l0 + step_l
		var p00 := top + along * l0 - across * (width_m * 0.5)
		var p01 := top + along * l0 + across * (width_m * 0.5)
		var p10 := top + along * l1 - across * (width_m * 0.5)
		var p11 := top + along * l1 + across * (width_m * 0.5)
		var mid0 := top + along * ((l0 + l1) * 0.5) + across * rng.randf_range(-0.35, 0.35)
		var c0 := PATH_COLOR
		var c1 := FLOOR
		c0.a = 1.0
		c1.a = 1.0
		if along_x:
			faces.triangle(p00, p10, mid0, c1, c1, c0)
			faces.triangle(p10, p11, mid0, c1, c1, c0)
			faces.triangle(p11, p01, mid0, c1, c1, c0)
			faces.triangle(p01, p00, mid0, c1, c1, c0)
		else:
			faces.triangle(p00, mid0, p10, c1, c0, c1)
			faces.triangle(p10, mid0, p11, c1, c0, c1)
			faces.triangle(p11, mid0, p01, c1, c0, c1)
			faces.triangle(p01, mid0, p00, c1, c0, c1)

	# Low rounded kerb stones on both sides, outside walking width, <= 0.30 m high
	var kerb_count := maxi(2, roundi(length_m / 1.85))
	var k_step := length_m / float(kerb_count)
	for side: float in [-1.0, 1.0]:
		var out := across * side
		for i in kerb_count:
			var c_along := -length_m * 0.5 + (float(i) + 0.5) * k_step
			var half_k := k_step * 0.43
			var h_top := rng.randf_range(0.18, 0.28)
			var w_in := width_m * 0.5 + 0.01
			var w_out := width_m * 0.5 + 0.40
			var k_center := top + along * c_along + out * ((w_in + w_out) * 0.5)
			var stone_c := KERB_TOP.lightened(0.04) if i % 2 == 0 else KERB_TOP.darkened(0.05)
			stone_c.a = MODEL_ALPHA
			var side_c := Color(KERB_SIDE, MODEL_ALPHA)
			_add_kerb_stone(faces, k_center, along, out, half_k, (w_out - w_in) * 0.5, h_top, 0.52, stone_c, side_c)

	# Arched rock underside
	var arches := 3 if length_m > 22.0 else 1
	var arch_span := length_m / float(arches)
	for a_idx in arches:
		var l_start := -length_m * 0.5 + float(a_idx) * arch_span
		var l_end := l_start + arch_span
		_add_bridge_arch(faces, top, along, across, l_start, l_end, width_m, depth, length_m > 9.0)

	_look(faces.mesh(), &"", Transform3D.IDENTITY)


func _add_kerb_stone(faces: CaveKit.Facets, center: Vector3, along: Vector3, out: Vector3, hl: float, hw: float, h_up: float, h_down: float, c_top: Color, c_side: Color) -> void:
	var a_min := along * (-hl * 0.78)
	var a_max := along * (hl * 0.78)
	var o_in := out * (-hw * 0.85)
	var o_out := out * (hw * 0.85)
	var t0 := center + a_min + o_in + Vector3.UP * h_up
	var t1 := center + a_max + o_in + Vector3.UP * h_up
	var t2 := center + a_max + o_out + Vector3.UP * (h_up * 0.72)
	var t3 := center + a_min + o_out + Vector3.UP * (h_up * 0.72)
	var b0 := center + along * (-hl) - out * hw - Vector3.UP * h_down
	var b1 := center + along * hl - out * hw - Vector3.UP * h_down
	var b2 := center + along * hl + out * hw - Vector3.UP * h_down
	var b3 := center + along * (-hl) + out * hw - Vector3.UP * h_down
	# Flip winding if (along x out).y > 0 so normals always face outward
	var flip := along.cross(out).y > 0.0
	_quad_orient(faces, t0, t1, t2, t3, c_top, flip)
	_quad_orient(faces, t3, t2, b2, b3, c_side, flip)
	_quad_orient(faces, t1, t0, b0, b1, c_side, flip)
	_quad_orient(faces, t0, t3, b3, b0, c_side, flip)
	_quad_orient(faces, t2, t1, b1, b2, c_side, flip)


func _add_bridge_arch(faces: CaveKit.Facets, top: Vector3, along: Vector3, across: Vector3, l0: float, l1: float, width_m: float, depth: float, deep_piers: bool) -> void:
	const SEG := 6
	var hw := width_m * 0.49
	var flip := along.cross(across).y > 0.0
	var rock_hi := Color(ROCK, 1.0)
	var rock_lo := Color(Color("342f50"), 1.0)
	var pier_drop := depth + (3.4 if deep_piers else 0.8)
	var crown_drop := 0.65 if deep_piers else 0.95
	for i in SEG:
		var t0 := float(i) / float(SEG)
		var t1 := float(i + 1) / float(SEG)
		var la := lerpf(l0, l1, t0)
		var lb := lerpf(l0, l1, t1)
		var arch_a := pow(absf(t0 * 2.0 - 1.0), 1.8)
		var arch_b := pow(absf(t1 * 2.0 - 1.0), 1.8)
		var ya := lerpf(crown_drop, pier_drop, arch_a)
		var yb := lerpf(crown_drop, pier_drop, arch_b)
		var top_al := top + along * la - across * hw
		var top_ar := top + along * la + across * hw
		var top_bl := top + along * lb - across * hw
		var top_br := top + along * lb + across * hw
		var bot_al := top_al + Vector3.DOWN * ya + across * (hw * 0.14)
		var bot_ar := top_ar + Vector3.DOWN * ya - across * (hw * 0.14)
		var bot_bl := top_bl + Vector3.DOWN * yb + across * (hw * 0.14)
		var bot_br := top_br + Vector3.DOWN * yb - across * (hw * 0.14)
		var c0 := rock_hi.lerp(rock_lo, arch_a * 0.65)
		var c1 := rock_hi.lerp(rock_lo, arch_b * 0.65)
		_quad_orient(faces, top_bl, top_al, bot_al, bot_bl, c0, flip)
		_quad_orient(faces, top_ar, top_br, bot_br, bot_ar, c0, flip)
		_quad_orient(faces, bot_al, bot_ar, bot_br, bot_bl, rock_lo, flip)


func _quad_orient(faces: CaveKit.Facets, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, flip: bool) -> void:
	if flip:
		faces.triangle(a, d, c, col, col, col)
		faces.triangle(a, c, b, col, col, col)
	else:
		faces.triangle(a, b, c, col, col, col)
		faces.triangle(a, c, d, col, col, col)


func cluster(foot: Vector3, size: float, color: Color) -> void:
	var seed_val := roundi(foot.x * 17.0 + foot.z * 31.0 + size * 7.0)
	CaveDecor.cluster_pieces(_glowing, _glow_sources, foot, size, color, seed_val, 6, maxf(4.5, size * 2.1), 0.44)


func mushroom(foot: Vector3, size: float, color: Color) -> void:
	CaveDecor.add_single_mushroom(_glowing, foot, size, color)
	_glow_sources.append([foot + Vector3.UP * (size * 0.4), color, maxf(4.5, size * 1.8), 0.38])


func mushroom_group(foot: Vector3, size: float, color: Color, small_count := 3) -> void:
	var seed_val := roundi(foot.x * 23.0 + foot.z * 41.0 + size * 11.0)
	CaveDecor.mushroom_group(_glowing, _glow_sources, foot, size, color, seed_val, small_count, true)


func crystal_ring_gate(center: Vector3, yaw: float) -> void:
	CaveDecor.crystal_ring_gate(_pieces, _glowing, _glow_sources, center, yaw)


func geode_lining(center: Vector3, size: Vector2) -> void:
	CaveDecor.geode_lining(_pieces, _glowing, _glow_sources, center, size)


func cavern_shell(kit := false) -> void:
	CaveDecor.cavern_shell(_pieces, _glowing, kit)


func waterfall() -> ShaderMaterial:
	return CaveDecor.waterfall(_root, _pieces, _glowing)
