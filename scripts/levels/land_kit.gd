extends RefCounted
## Visual meshes in section coordinates. Rims are X/Z outlines of the existing ground.
## Each result can be queued with [mesh, &"", Transform3D.IDENTITY] in the section's batch.

const Parts := preload("res://scripts/level_parts.gd")

const CLIFF_TRIS_PER_METRE := 8.6
const KERB_SPACING := 1.6
const PATH_SPACING := 2.5
const LIP_WIDTH := 0.25
const LIP_DROP := 0.06
const LIP_FACE := 0.16
const CORE_STEP := 4.4
const BOULDER_STEP := 3.3
const ROCK_SIDES := 5
const ROCK_TRIANGLES := 28
const LIP_STEP := 2.0
const WEDGE_SIDES := 6
const WEDGE_TRIANGLES := 4 * WEDGE_SIDES + 2 * (WEDGE_SIDES - 2)
const KERB_STEP := 2.6
const MIN_DETAIL := 0.12
const MIN_WEDGES := 5
const MAX_WEDGES := 8
const CLIFF_TRIS_PER_SAMPLE := 8
const KERB_ROUTE_CLEARANCE := 1.6
const PLANK_STEP := 0.85
const POST_STEP := 3.2
const POST_HEIGHT := 0.92
const ROPE_SAG := 0.22
const FAR_DEPTHS := [55.0, 114.0, 196.0]
const FAR_ISLANDS_PER_DEPTH := 8
const EPSILON := 0.00001


class Facets:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func triangle(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		# Front faces in the engine wind clockwise.
		var normal := (c - a).cross(b - a)
		if normal.length_squared() <= EPSILON * EPSILON:
			return
		normal = normal.normalized()
		var first := points.size()
		points.append_array(PackedVector3Array([a, b, c]))
		normals.append_array(PackedVector3Array([normal, normal, normal]))
		colors.append_array(PackedColorArray([ca, cb, cc]))
		indices.append_array(PackedInt32Array([first, first + 1, first + 2]))

	## A patch shares normals with its own faces. Its neighbours can keep their crease.
	func patch(verts: PackedVector3Array, tones: PackedColorArray, order: PackedInt32Array, directions := PackedVector3Array()) -> void:
		if directions.is_empty():
			directions.resize(verts.size())
			for i in range(0, order.size(), 3):
				var a := order[i]
				var b := order[i + 1]
				var c := order[i + 2]
				var normal := (verts[c] - verts[a]).cross(verts[b] - verts[a]).normalized()
				directions[a] += normal
				directions[b] += normal
				directions[c] += normal
			for i in directions.size():
				directions[i] = directions[i].normalized()
		var first := points.size()
		points.append_array(verts)
		normals.append_array(directions)
		colors.append_array(tones)
		for index in order:
			indices.append(first + index)

	func mesh() -> ArrayMesh:
		return Parts._colored_mesh(points, normals, colors, indices)


## Paint a sampled walk surface in place before batching. Rim and route use the
## same XZ coordinates as the transformed vertices. The height and indices stay intact.
static func paint_ground(surface: Facets, rim: PackedVector2Array, route: PackedVector2Array,
		style: Dictionary, placement := Transform3D.IDENTITY) -> void:
	var worn: bool = style.get("worn_path", false) and route.size() >= 2
	var dark: bool = style.get("dark_lip", false) and rim.size() >= 3
	var patches: bool = style.get("soft_patches", false)
	if not (worn or dark or patches):
		return
	var ground: Color = style.ground
	var shade: Color = style.ground_shade
	var path: Color = style.path
	var half_width := maxf(1.5, float(style.get("path_width", 3.4)) * 0.5)
	var lip_width := maxf(0.1, float(style.get("lip_fade", 2.2)))
	var phase := float(style.seed) * 0.031
	for i in surface.points.size():
		var point := _xz(placement * surface.points[i])
		var tone := ground
		if patches:
			var wave := sin(point.x * 0.34 + point.y * 0.19 + phase)
			wave += cos(point.y * 0.41 - point.x * 0.23 - phase)
			tone = ground.lerp(shade, 0.42 * smoothstep(-0.9, 1.6, wave))
		if worn:
			var distance := INF
			for leg in range(1, route.size()):
				var nearest := Geometry2D.get_closest_point_to_segment(point, route[leg - 1], route[leg])
				distance = minf(distance, point.distance_to(nearest))
			var wear := 0.18 * sin(point.x * 1.2 + point.y * 0.7 + phase)
			var blend := 1.0 - smoothstep(half_width - 0.35, half_width + 0.65, distance + wear)
			tone = tone.lerp(path, blend)
		if dark:
			var edge := _rim_distance(point, rim)
			tone = shade.lerp(tone, smoothstep(0.0, lip_width, edge))
		surface.colors[i] = Color(tone, surface.colors[i].a)


## A single course along a straight wall edge, at the supplied top height.
## Add to the wall's own batch. Split long runs at corners and leave openings clear.
static func edge_course(surface: Facets, start: Vector3, end: Vector3, style: Dictionary) -> void:
	if not style.get("edge_blocks", false):
		return
	var span := _xz(end - start)
	var length := span.length()
	if length < 2.48:
		return
	var count := clampi(floori(length / 0.95), 4, 8)
	var width := length / count
	var color := Color(style.rock, Parts.MODEL_ALPHA)
	for i in count:
		var center := _xz(start) + span * ((i + 0.5) / count)
		var corners := _bevel(center, span.normalized(), width * 0.5 - 0.01, 0.32, 2)
		var top := _at_height(corners, start.y)
		_stone(surface, top, 0.6, 0.96, color)


## Closed rock solids under the island: a tapering core of big facets, a ring of rounded boulders
## under the grass lip and a few blunt chunks of unequal length below. Ground stays at y.
static func cliff(rim: PackedVector2Array, y: float, style: Dictionary) -> ArrayMesh:
	var edge := _rim(rim)
	var length := _perimeter(edge)
	# A very small island may take what its plain core needs.
	var cap := maxi(floori(length * float(style.get("cliff_tris_per_metre", CLIFF_TRIS_PER_METRE))), edge.size() * CLIFF_TRIS_PER_SAMPLE)
	if edge.size() < 3 or not _simple(edge):
		return ArrayMesh.new()
	if style.get("rounded_cliff", false):
		return _rounded_cliff(edge, y, style, length)
	var rng := _random(style, 0)
	var foot: Color = Color(style.rock_base, Parts.MODEL_ALPHA)
	var rock: Color = Color(style.rock, Parts.MODEL_ALPHA)
	var depth: Vector2 = style.depth
	var overhang: float = style.get("cliff_overhang", 1.0)
	var limit: float = style.get("cliff_limit", INF)
	# The core keeps the corners of the rim; long sides get a few more points for broken facets.
	var stacked := overhang < 0.5
	var ring := _resample(edge, CORE_STEP * (0.7 if stacked else 1.0))
	if ring.size() * CLIFF_TRIS_PER_SAMPLE > cap:
		ring = edge
	var area := _area(edge) * 0.5
	var inset := minf(4.2, area / length * 1.3)
	var low := minf(limit, depth.x + 0.4 + minf(depth.y * 0.6, inset * 0.9))
	var shift := PackedFloat32Array()
	var sink := PackedFloat32Array()
	for i in ring.size():
		shift.append((0.22 if i % 2 == 0 else -0.12) + rng.randf_range(-0.1, 0.1))
		sink.append(rng.randf_range(-0.22, 0.22))
	var top := _at_height(_offset_ring(ring, _filled(ring.size(), -0.04)), y - LIP_DROP - LIP_FACE)
	# A narrow neck can make a wide inset impossible to close; then take a smaller one.
	var rows: Array[PackedVector3Array] = []
	var belly := PackedVector3Array()
	var out := Facets.new()
	for share: float in [1.0, 0.6, 0.3, 0.0]:
		rows = [top]
		for row: Vector3 in [Vector3(0.08, depth.x * 0.75, 1.0), Vector3(0.5, lerpf(depth.x * 0.75, low, 0.55), 1.8)]:
			var offsets := PackedFloat32Array()
			for i in ring.size():
				# Faces that carry a walking edge above lower land stay on the outline.
				# There they are broken inwards only, so that the face is never a smooth drum.
				offsets.append(-absf(shift[i]) * row.z * 1.6 if stacked else (shift[i] * row.z - inset * share * row.x) * overhang)
			var level := _at_height(_offset_ring(ring, offsets), y - row.y)
			for i in ring.size():
				level[i].y = y - minf(limit, maxf(0.35, row.y + sink[i] * row.z))
			rows.append(level)
		belly = _at_height(_offset_ring(ring, _filled(ring.size(), -inset * share)), y - low)
		rows.append(belly)
		out = Facets.new()
		if _cap(out, belly, foot, false):
			break
	var closed := out.points.size() == 3 * (ring.size() - 2)
	if not _cap(out, top, rock, true) or not closed:
		return ArrayMesh.new()
	var lip_shadow: float = float(style.get("cliff_lip_shadow", 0.22))
	var tones: Array[Color] = [rock.darkened(lip_shadow), rock.darkened(0.02), rock.lerp(foot, 0.6), foot]
	for i in ring.size():
		var next := (i + 1) % ring.size()
		var light := (0.09 if i % 2 == 0 else -0.07) * (1.8 if stacked else 1.0) + rng.randf_range(-0.03, 0.03)
		for k in 3:
			var high := tones[k].lightened(light) if light > 0.0 else tones[k].darkened(-light)
			var deep := tones[k + 1].lightened(light) if light > 0.0 else tones[k + 1].darkened(-light)
			_quad(out, rows[k], rows[k + 1], i, next, high, deep)
	# Chunks and boulders take what is left of the triangle cap.
	var spare := cap - floori(out.points.size() / 3.0)
	var wedges := clampi(floori(spare * float(style.get("wedge_share", 0.3)) / WEDGE_TRIANGLES) - 2, 0, int(style.wedges))
	if wedges > 0:
		spare -= (wedges + 3) * WEDGE_TRIANGLES
	var count := mini(floori(length / float(style.get("boulder_step", BOULDER_STEP))), floori(float(spare) / ROCK_TRIANGLES))
	if count > 2:
		if stacked:
			# A wall gets a second, lower row: big stones laid on each other.
			_boulders(out, edge, ceili(count * 0.55), y, style, rng, limit)
			_boulders(out, edge, floori(count * 0.45), y - minf(1.5, low * 0.45), style, rng, limit - minf(1.5, low * 0.45))
		else:
			_boulders(out, edge, count, y, style, rng, limit)
	if wedges > 0:
		_wedges(out, edge, wedges, y, style, rng, limit)
	return out.mesh()


## Open only at the top, where the ground covers it. Stone rows share their contact curves but retain separate normals at joints.
static func _rounded_cliff(edge: PackedVector2Array, y: float, style: Dictionary, length: float) -> ArrayMesh:
	var rng := _random(style, 0)
	var depth: Vector2 = style.depth
	var limit: float = style.get("cliff_limit", depth.x + depth.y)
	var overhang: float = style.get("cliff_overhang", 1.0)
	var wall: bool = style.get("cliff_wall", false)
	var width: Vector2 = style.cliff_rock_width
	var reach: Vector2 = style.cliff_bulge
	var rock := Color(style.rock, 1.0)
	var foot := Color(style.rock_base, 1.0)
	var graded: bool = style.get("cliff_graded", false)
	var ring := _resample(edge, width.y * 0.6)
	var count := ring.size()
	var inset := minf(_area(edge) / (2.0 * length) * 1.7, depth.y * 1.35)
	var low := minf(limit, depth.x + depth.y)
	var tiers := 3 if wall else (2 if low > depth.x + 0.62 else 1)
	var shelf_depth: float = style.get("cliff_shelf_depth", lerpf(depth.x, low, 0.52))
	var soil_depth: float = style.get("soil_depth", 0.0)
	var inner := _offset_ring(ring, _filled(count, -0.025))
	var top := _at_height(inner, y - 0.015 - soil_depth)
	var out := Facets.new()
	if soil_depth > 0.0:
		var soil: Color = style.soil
		_band(out, _at_height(inner, y - 0.015), top, Color(soil, 1.0), Color(soil.darkened(0.19), 1.0))
	var upper := top
	var tier_top := 0.015 + soil_depth
	for tier in tiers:
		var last := tier == tiers - 1
		var tier_bottom := low if last else (depth.x if tier == 0 else shelf_depth)
		var ends := _stone_joints(ring, width * (1.0 if tier == 0 else 1.6), tier, rng)
		var shoulder_offset := _filled(count, 0.0)
		var toe_offset := _filled(count, 0.0)
		var shoulder_drop := _filled(count, 0.0)
		var toe_drop := _filled(count, 0.0)
		var start_inset := (0.0 if tier == 0 else inset * (0.19 if tier == 1 else 0.48)) * overhang
		var end_inset := inset * (1.0 if last else (0.19 if tier == 0 else 0.48)) * overhang
		var front_inset := start_inset if tier == 0 else lerpf(start_inset, end_inset, 0.32)
		var thickness := tier_bottom - tier_top
		for stone in ends.size():
			var first := ends[stone]
			var next := ends[stone + 1] if stone + 1 < ends.size() else ends[0] + count
			var bulge := rng.randf_range(reach.x, reach.y)
			var drop := rng.randf_range(0.14, 0.30) * thickness
			for k in range(first, next):
				var index := k % count
				var arc := sin(PI * (k - first) / (next - first))
				shoulder_offset[index] = -front_inset - bulge * 0.28 + arc * bulge * (0.28 + overhang)
				toe_offset[index] = -end_inset - (0.08 + 0.08 * (1.0 - arc)) * (1.0 - overhang)
				if tier > 0:
					toe_offset[index] -= (1.0 - arc) * inset * 0.18 * overhang
				shoulder_drop[index] = tier_top + thickness * (0.35 + arc * 0.10)
				toe_drop[index] = tier_bottom - drop * (1.0 - arc)
		var shoulder := _at_height(_offset_ring(ring, shoulder_offset, 1.28), y)
		var toe := _at_height(_offset_ring(ring, toe_offset), y)
		for i in count:
			shoulder[i].y -= shoulder_drop[i]
			toe[i].y -= toe_drop[i]
		var tone := rock if tier == 0 else (rock.lerp(foot, 0.35) if wall else foot)
		var tip := PackedVector3Array()
		if last and tier > 0 and overhang > 0.5:
			for stone in ends.size():
				var first := ends[stone]
				var finish := ends[stone + 1] if stone + 1 < ends.size() else ends[0] + count
				for k in range(first, finish, 2):
					tip.append(toe[k % count])
			var footprint := PackedVector2Array()
			for point in tip:
				footprint.append(_xz(point))
			if not _simple(footprint):
				tip.clear()
		var base := Color.TRANSPARENT
		if graded:
			tone = rock.lerp(foot, tier_top / low)
			base = rock.lerp(foot, tier_bottom / low)
		_rock_row(out, upper, shoulder, toe, ends, tone, rng, not tip.is_empty(), base)
		upper = tip if not tip.is_empty() else toe
		tier_top = tier_bottom
	# The wall texture draws the single stones; the ground hides the top, so it gets no cap.
	var keel: float = style.get("cliff_keel", 0.0)
	if keel > 0.0:
		var keel_tip := Vector3.ZERO
		for point in upper:
			keel_tip += point
		keel_tip /= upper.size()
		keel_tip.y = y - low - keel
		for i in upper.size():
			out.triangle(upper[(i + 1) % upper.size()], upper[i], keel_tip, foot, foot, foot.darkened(0.12))
	elif not _indexed_cap(out, upper, foot, false):
		return ArrayMesh.new()
	return out.mesh()


static func _indexed_cap(out: Facets, ring: PackedVector3Array, color: Color, up: bool) -> bool:
	var order := _ears(ring)
	if order.size() != 3 * (ring.size() - 2):
		return false
	if not up:
		order.reverse()
	var tones := PackedColorArray()
	tones.resize(ring.size())
	tones.fill(color)
	out.patch(ring, tones, order)
	return true


static func _stone_joints(ring: PackedVector2Array, width: Vector2, phase: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var count := ring.size()
	var start := phase % count
	var ends := PackedInt32Array([start])
	var run := 0.0
	var target := rng.randf_range(width.x, width.y)
	for k in range(start + 1, start + count - 1):
		run += ring[(k - 1) % count].distance_to(ring[k % count])
		if k - ends[-1] >= 2 and run >= target - 0.5 * ring[k % count].distance_to(ring[(k + 1) % count]):
			ends.append(k)
			run = 0.0
			target = rng.randf_range(width.x, width.y)
	return ends


static func _rock_row(out: Facets, upper: PackedVector3Array, shoulder: PackedVector3Array, toe: PackedVector3Array, ends: PackedInt32Array, tone: Color, rng: RandomNumberGenerator, blunt: bool, base := Color.TRANSPARENT) -> void:
	var count := upper.size()
	for stone in ends.size():
		var first := ends[stone]
		var finish := ends[stone + 1] if stone + 1 < ends.size() else ends[0] + count
		var span := finish - first + 1
		var verts := PackedVector3Array()
		var tones := PackedColorArray()
		var order := PackedInt32Array()
		var light := tone.lerp(Color.WHITE, rng.randf_range(0.025, 0.11))
		light.a = 1.0  # painted: the wall texture draws the single stones
		var dark := light.darkened(0.11)
		if base.a > 0.0:
			light = tone.lerp(light, 0.38)
			dark = base
		var rows: Array[PackedVector3Array] = [upper, shoulder]
		for row in 2:
			var color := light.darkened(0.055 * row)
			if base.a > 0.0:
				color = light.lerp(dark, 0.42 * row)
			for k in range(first, finish + 1):
				verts.append(rows[row][k % count])
				tones.append(color)
		for k in span - 1:
			var b := span + k
			order.append_array(PackedInt32Array([k, b, b + 1, k, b + 1, k + 1]))
		var step := 2 if blunt else 1
		verts.append(toe[first % count])
		tones.append(dark)
		for k in range(0, span - 1, step):
			var link := mini(k + step, span - 1)
			var previous := verts.size() - 1
			verts.append(toe[(first + link) % count])
			tones.append(dark)
			for sample in range(k, link):
				order.append_array(PackedInt32Array([span + sample, previous, span + sample + 1]))
			order.append_array(PackedInt32Array([span + link, previous, previous + 1]))
		out.patch(verts, tones, order)


## Big rounded rocks side by side under the lip: what makes the island look carried by stone.
static func _boulders(out: Facets, edge: PackedVector2Array, count: int, y: float, style: Dictionary, rng: RandomNumberGenerator, limit: float) -> void:
	var length := _perimeter(edge)
	var step := length / count
	var overhang: float = style.get("cliff_overhang", 1.0)
	var rock: Color = style.rock
	var crown := rock.lerp(style.get("boulder_crown", Color("f0ddcb")), 0.22)
	var shade := rock.lerp(style.rock_base, 0.55)
	var start := rng.randf() * step
	for i in count:
		var at := start + step * i + rng.randf_range(-0.12, 0.12) * step
		var along := (_along_rim(edge, at + 0.4) - _along_rim(edge, at - 0.4)).normalized()
		var outward := Vector2(along.y, -along.x)
		var half := clampf(step * rng.randf_range(0.54, 0.66), 0.4, 1.9)
		var wide := minf(half * rng.randf_range(0.65, 0.85), 1.15)
		var stick := lerpf(0.12, rng.randf_range(0.34, 0.56), overhang)
		var center := _along_rim(edge, at) + outward * (stick - wide)
		var top_y := y - LIP_DROP - (rng.randf_range(0.02, 0.12) if i % 2 == 0 else rng.randf_range(0.2, 0.45))
		var height := half * rng.randf_range(1.0, 1.55) * (1.15 if i % 2 == 0 else 0.85)
		var low_y := maxf(top_y - height, y - limit - 0.05)
		if low_y > top_y - 0.2:
			continue
		var tint := rng.randf_range(-0.06, 0.08)
		var high := crown.lightened(tint) if tint > 0.0 else crown.darkened(-tint)
		var deep := shade.lightened(tint) if tint > 0.0 else shade.darkened(-tint)
		_rock(out, center, along * half, outward * wide, top_y, low_y,
			Color(high, Parts.MODEL_ALPHA), Color(deep, Parts.MODEL_ALPHA), rng)


## A closed rounded rock of 28 triangles: narrow foot, full waist, domed top.
static func _rock(out: Facets, center: Vector2, along: Vector2, across: Vector2, top_y: float, low_y: float, high: Color, deep: Color, rng: RandomNumberGenerator, soften := false) -> void:
	# The footprint turns the same way for every rock, so that the faces point outwards.
	if along.cross(across) < 0.0:
		across = -across
	var turn := rng.randf_range(0.0, TAU)
	var uneven := PackedFloat32Array()
	for i in ROCK_SIDES:
		uneven.append(rng.randf_range(0.82, 1.08))
	var rings: Array[PackedVector3Array] = []
	for row: Vector2 in [Vector2(0.66, 0.82), Vector2(1.0, 0.44), Vector2(0.58, 0.0)]:
		var ring := PackedVector3Array()
		for i in ROCK_SIDES:
			var angle := turn + TAU * i / ROCK_SIDES
			var spot := center + (along * cos(angle) + across * sin(angle)) * row.x * uneven[i]
			ring.append(Vector3(spot.x, lerpf(top_y, low_y, clampf(row.y * (1.0 + (uneven[(i + 2) % ROCK_SIDES] - 0.95) * 0.8), 0.0, 1.0)), spot.y))
		rings.append(ring)
	var mid := deep.lerp(high, 0.55)
	var faces := Facets.new() if soften else out
	_band(faces, rings[2], rings[1], high, mid)
	_band(faces, rings[1], rings[0], mid, deep)
	var peak := Vector3(center.x, top_y + minf(0.12, (top_y - low_y) * 0.1), center.y)
	peak.y = minf(peak.y, top_y + 0.05)
	for i in ROCK_SIDES:
		var next := (i + 1) % ROCK_SIDES
		faces.triangle(peak, rings[2][i], rings[2][next], high.lightened(0.05), high, high)
	for i in range(1, ROCK_SIDES - 1):
		faces.triangle(rings[0][0], rings[0][i + 1], rings[0][i], deep, deep, deep)
	if soften:
		var normals := Parts.soft_normals(faces.points, faces.normals, faces.indices, 130.0)
		out.patch(faces.points, faces.colors, faces.indices, normals)


## The rim's own corners, with more points on its long sides.
static func _resample(edge: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in edge.size():
		var b := edge[(i + 1) % edge.size()]
		var count := maxi(roundi(edge[i].distance_to(b) / step), 1)
		for k in count:
			out.append(edge[i].lerp(b, k / float(count)))
	return out


## A rim of grass from the walking edge down over the cliff, with tongues of unequal length.
static func lip(rim: PackedVector2Array, y: float, style: Dictionary) -> ArrayMesh:
	var edge := _rim(rim)
	if edge.size() < 3:
		return ArrayMesh.new()
	if style.get("dark_lip", false):
		style = style.duplicate()
		style.lip = style.ground_shade
		style.lip_shade = (style.ground_shade as Color).darkened(0.14)
		style.erase("lip_colors")
	if style.has("lip_tongues"):
		return _grass_edge(rim, y, style)
	edge = _resample(edge, LIP_STEP)
	var width: float = style.get("lip_width", LIP_WIDTH)
	var lip_drop: float = float(style.get("lip_drop", LIP_DROP))
	var lip_face: float = float(style.get("lip_face", LIP_FACE))
	var lip_sag: float = float(style.get("lip_sag", 0.16))
	var outer := _offset_ring(edge, _filled(edge.size(), width))
	var out := Facets.new()
	var color := Color(style.lip, Parts.MODEL_ALPHA)
	var shade := Color(style.get("lip_shade", color.darkened(0.2)), Parts.MODEL_ALPHA)
	var brow := _at_height(outer, y - lip_drop)
	var hem_offset: float = -style.get("lip_hem_inset", -width * 0.7)
	var hem_depth: float = style.get("lip_hem_depth", lip_drop + lip_face)
	var hem := _at_height(_offset_ring(edge, _filled(edge.size(), hem_offset)), y - hem_depth)
	for i in hem.size():
		hem[i].y -= 0.0 if i % 2 == 0 else lip_sag + 0.12 * absf(sin(i * 2.3))
	_band(out, _at_height(edge, y), brow, color, color.lightened(0.08))
	_band(out, brow, hem, color.darkened(0.04), shade)
	return out.mesh()


static func _grass_edge(rim: PackedVector2Array, y: float, style: Dictionary) -> ArrayMesh:
	var edge := PackedVector2Array()
	var colors := PackedColorArray()
	var source: PackedColorArray = style.get("lip_colors", PackedColorArray())
	var green: Color = style.lip
	for i in rim.size():
		var next := (i + 1) % rim.size()
		var steps := ceili(rim[i].distance_to(rim[next]) / 1.5)
		for j in steps:
			var part := float(j) / steps
			edge.append(rim[i].lerp(rim[next], part))
			colors.append(source[i].lerp(source[next], part) if source.size() == rim.size() else green)
	if _area(edge) < 0.0:
		edge.reverse()
		colors.reverse()
	var width: float = style.get("lip_width", LIP_WIDTH)
	var tongue: Vector2 = style.lip_tongues
	var rng := _random(style, 4)
	var drops := PackedFloat32Array()
	var offsets := PackedFloat32Array()
	for i in edge.size():
		var wave := rng.randf_range(0.58, 1.0) if i % 3 == 1 else rng.randf_range(0.0, 0.66)
		drops.append(lerpf(tongue.x, tongue.y, wave))
		offsets.append(width * lerpf(0.42, 1.0, wave))
	var hem := _offset_ring(edge, offsets, 1.18)
	var verts := _at_height(edge, y)
	var directions := PackedVector3Array()
	for i in edge.size():
		directions.append(Vector3.UP)
	for i in edge.size():
		var tangent := (edge[(i + 1) % edge.size()] - edge[i - 1]).normalized()
		verts.append(Vector3(hem[i].x, y - drops[i], hem[i].y))
		directions.append(Vector3(tangent.y, 0.09, -tangent.x).normalized())
		colors.append(Color(green.lerp(colors[i], 0.28).darkened(0.13), Parts.MODEL_ALPHA))
	var order := PackedInt32Array()
	for i in edge.size():
		var next := (i + 1) % edge.size()
		order.append_array(PackedInt32Array([i, i + edge.size(), next + edge.size(), i, next + edge.size(), next]))
	var out := Facets.new()
	out.patch(verts, colors, order, directions)
	return out.mesh()


## Large rounded edge stones, with gaps between them and at bridge approaches.
## Pass each route crossing as a continuous polyline in skip_route.
static func kerbs(rim: PackedVector2Array, y: float, style: Dictionary, skip_route: Array[PackedVector3Array] = []) -> ArrayMesh:
	var edge := _rim(rim)
	var length := _perimeter(edge)
	if style.get("coping_kerbs", false):
		return _coping_kerbs(edge, y, style, length)
	var group_spacing: float = style.get("kerb_group_spacing", 0.0)
	if style.get("flush_kerbs", false):
		return _flush_kerbs(edge, y, style, length)
	if style.get("inset_kerbs", false):
		return _inset_kerbs(edge, y, style, skip_route, group_spacing, length)
	if group_spacing > 0.0:
		return _kerb_groups(edge, y, style, skip_route, group_spacing, length)
	var kerb_step: float = float(style.get("kerb_step", KERB_STEP))
	var count := floori(length / kerb_step)
	var out := Facets.new()
	if edge.size() < 3 or count == 0:
		return out.mesh()
	var rng := _random(style, 1)
	var step := length / count
	var rock: Color = style.rock
	var kerb_tint: Color = style.get("kerb_tint", Color("fbeee2"))
	var kerb_height: Vector2 = style.get("kerb_height", Vector2(0.30, 0.52))
	var kerb_drop: Vector2 = style.get("kerb_drop", Vector2(0.30, 0.50))
	var kerb_wide: Vector2 = style.get("kerb_wide", Vector2(0.42, 0.56))
	for i in count:
		var want := step * (i + rng.randf_range(0.42, 0.58))
		var half := minf(step * rng.randf_range(0.30, 0.47), 1.2)
		var wide := rng.randf_range(kerb_wide.x, kerb_wide.y)
		var turn := rng.randf_range(-0.07, 0.07)
		var top_y := y + rng.randf_range(kerb_height.x, kerb_height.y)
		var low_y := y - rng.randf_range(kerb_drop.x, kerb_drop.y)
		var tint := rock.lerp(kerb_tint, rng.randf_range(0.55, 0.85))
		for attempt in 4:
			var from := _along_rim(edge, want - half)
			var to := _along_rim(edge, want + half)
			var along := (to - from).normalized()
			var outward := Vector2(along.y, -along.x)
			var sticks := maxf(0.0, (_along_rim(edge, want) - from).dot(outward))
			var here := 0.0
			for corner in edge.size():
				if here > want - half and here < want + half:
					sticks = maxf(sticks, (edge[corner] - from).dot(outward))
				here += edge[corner].distance_to(edge[(corner + 1) % edge.size()])
			var center := (from + to) * 0.5 + outward * (sticks + wide + 0.07)
			var hull := _bevel(center, along.rotated(turn), half, wide, int(style.kerb_model))
			if sticks < 0.24 and _outside(hull, edge) and not _near_route(hull, skip_route):
				_pillow(out, hull, center, low_y, top_y, Color(tint, Parts.MODEL_ALPHA))
				break
			half *= 0.68
	return out.mesh()


## Low coping follows the walkable outline. The gaps reveal the stone immediately below it.
static func _coping_kerbs(edge: PackedVector2Array, y: float, style: Dictionary, length: float) -> ArrayMesh:
	var out := Facets.new()
	if edge.size() < 3 or length <= EPSILON:
		return out.mesh()
	var count := maxi(ceili(length / 2.5), 6)
	var step := length / count
	var color: Color = style.kerb_color
	var inset := _offset_ring(edge, _filled(edge.size(), -0.82), 1.3)
	var rng := _random(style, 1)
	for i in count:
		var start := i * step
		var verts := PackedVector3Array()
		var tones := PackedColorArray()
		var normals := PackedVector3Array()
		var order := PackedInt32Array()
		var tint := Color(color.darkened(rng.randf_range(0.0, 0.045)), Parts.MODEL_ALPHA)
		for along: float in [0.023, 0.16, 0.84, 0.977]:
			var place := start + step * along
			var outside := _along_rim(edge, place)
			var toward := _along_rim(edge, place, inset)
			var outward := (outside - toward).normalized()
			var end := along < 0.05 or along > 0.95
			var height := 0.035 if not end else 0.012
			var bevel := 0.18 if not end else 0.35
			for across: float in [0.0, bevel, 1.0 - bevel]:
				var spot := outside.lerp(toward, across)
				verts.append(Vector3(spot.x, y + (-0.14 if across == 0.0 else height), spot.y))
				tones.append(tint.darkened(0.12) if across == 0.0 else tint)
				var normal := Vector3(outward.x, 0.32, outward.y).normalized() if across == 0.0 else Vector3.UP
				normals.append(normal)
		for j in 3:
			for lane in 2:
				var a := j * 3 + lane
				order.append_array(PackedInt32Array([a, a + 3, a + 1, a + 1, a + 3, a + 4]))
		out.patch(verts, tones, order, normals)
	return out.mesh()


## A bevel below the walking contour. Open on the buried side and joined to the cliff at its foot.
## Every stone lies on the sides of the contour itself, and neighbours share their mitred end, so
## that the ground neither shows past a stone nor between two.
static func _flush_kerbs(edge: PackedVector2Array, y: float, style: Dictionary, length: float) -> ArrayMesh:
	var out := Facets.new()
	if edge.size() < 3 or length <= EPSILON:
		return out.mesh()
	var rng := _random(style, 1)
	var stone: Color = style.kerb_color
	var spacing: float = style.kerb_group_spacing
	var size := edge.size()
	for i in range(0, size, 2):
		# Two sides of the contour; the last group of an odd ring has one.
		var spine := PackedVector2Array([edge[i], edge[(i + 1) % size]])
		if i < size - 1:
			spine.append(edge[(i + 2) % size])
		var lengths := PackedFloat32Array([0.0])
		for k in range(1, spine.size()):
			lengths.append(lengths[-1] + spine[k - 1].distance_to(spine[k]))
		var span := lengths[-1]
		var count := maxi(1, ceili(span / (spacing * 1.22)))
		var corner := lengths[1] / span
		for j in count:
			var from := float(j) / count
			var to := float(j + 1) / count
			# Two stones meet on the corner between the sides, if it is not far from the middle.
			if count == 2 and absf(corner - 0.5) < 0.2:
				from = 0.0 if j == 0 else corner
				to = corner if j == 0 else 1.0
			var middle := (from + to) * 0.5
			if corner > from + 0.01 and corner < to - 0.01:
				middle = corner
			var bevel := minf(0.07, span * (to - from) * 0.13)
			var width: float = style.kerb_width * rng.randf_range(0.90, 1.0)
			var tint := Color(stone.darkened(rng.randf_range(0.0, 0.12)), Parts.MODEL_ALPHA)
			var drop := rng.randf_range(0.51, 0.72)
			var verts := PackedVector3Array()
			var colors := PackedColorArray()
			var samples: Array[float] = [from, middle, to]
			for k in 3:
				var at := samples[k] * span
				var leg := 1
				while leg < spine.size() - 1 and lengths[leg] < at - 0.001:
					leg += 1
				var spot := spine[leg - 1].lerp(spine[leg], (at - lengths[leg - 1]) / maxf(lengths[leg] - lengths[leg - 1], EPSILON))
				var side := _out_of(spine[leg - 1], spine[leg])
				# On a corner the section is mitred, the same from both sides.
				var index := -1
				if at < 0.001:
					index = i
				elif absf(at - lengths[leg]) < 0.001:
					index = (i + leg) % size
				if index >= 0:
					spot = edge[index]
					side = _miter(_out_of(edge[index - 1], spot), _out_of(spot, edge[(index + 1) % size]))
				# Ends have one size for both neighbours.
				var front: float = width if k == 1 else style.kerb_width * 0.95 - bevel
				var foot := drop if k == 1 else 0.6
				var section := PackedVector2Array([
					spot - side * 0.46, spot + side * front * 0.73,
					spot + side * front, spot - side * 0.16,
				])
				for row in 4:
					var sink := foot if row == 3 else (0.14 if row == 2 else 0.0)
					verts.append(Vector3(section[row].x, y - 0.003 - sink, section[row].y))
					# Darker buried side, joints and front face; the light falls on the crown.
					var shade: float = [0.10, 0.0, 0.32, 0.46][row]
					colors.append(tint.darkened(shade + (0.0 if k == 1 else 0.12)))
			var order := PackedInt32Array([0, 2, 1, 0, 3, 2, 8, 9, 10, 8, 10, 11])
			for k in 2:
				for row in 3:
					var j0 := k * 4 + row
					order.append_array(PackedInt32Array([j0, j0 + 1, j0 + 5, j0, j0 + 5, j0 + 4]))
			out.patch(verts, colors, order)
	return out.mesh()


static func _out_of(a: Vector2, b: Vector2) -> Vector2:
	var along := (b - a).normalized()
	return Vector2(along.y, -along.x)


## Offset direction of the corner between two edges with these outward normals.
static func _miter(before: Vector2, after: Vector2) -> Vector2:
	var sum := before + after
	return sum / maxf(1.0 + before.dot(after), 0.5)


static func _inset_kerbs(edge: PackedVector2Array, y: float, style: Dictionary, skip_route: Array[PackedVector3Array], spacing: float, length: float) -> ArrayMesh:
	var out := Facets.new()
	var rng := _random(style, 1)
	var count := floori(length / maxf(spacing, KERB_SPACING))
	var color := Color(style.get("kerb_inset_color", style.rock), Parts.MODEL_ALPHA)
	for i in count:
		var at := length / count * (i + 0.54)
		var from := _along_rim(edge, at - 1.0)
		var to := _along_rim(edge, at + 1.0)
		var along := (to - from).normalized()
		var outward := Vector2(along.y, -along.x)
		var spot := _along_rim(edge, at)
		var hull := _bevel(spot, along, 1.12, 0.52, 0)
		if _near_route(hull, skip_route) or absf((spot - from).dot(outward)) > 0.10:
			continue
		var sizes := PackedFloat32Array([0.49, 0.39, 0.32] if i % 2 == 0 else [0.46, 0.40])
		var cursor := -0.78
		for half in sizes:
			var center := spot + along * (cursor + half) + outward * 0.17
			_rock(out, center, along * half, outward * 0.37, y - 0.135, y - 0.70,
				color, color.darkened(0.14), rng, true)
			cursor += half * 2.0 - 0.22
	return out.mesh()


static func _kerb_groups(edge: PackedVector2Array, y: float, style: Dictionary, skip_route: Array[PackedVector3Array], spacing: float, length: float) -> ArrayMesh:
	var out := Facets.new()
	var count := floori(length / spacing)
	var rng := _random(style, 1)
	var color: Color = style.get("kerb_color", style.rock)
	for i in count:
		var sizes := PackedFloat32Array()
		var span := 0.0
		for j in rng.randi_range(2, 4):
			var half := (0.56 if (i + j) % 2 == 0 else 0.34) * rng.randf_range(0.9, 1.12)
			sizes.append(half)
			span += 2.0 * half - 0.12
		var begin := length / count * (i + rng.randf_range(0.42, 0.58)) - span * 0.5
		var edge_start := _along_rim(edge, begin)
		var along := (_along_rim(edge, begin + span) - edge_start).normalized()
		var outward := Vector2(along.y, -along.x)
		var bend := 0.0
		var walked := 0.0
		for j in edge.size():
			if walked > begin and walked < begin + span:
				bend = maxf(bend, (edge[j] - edge_start).dot(outward))
			walked += edge[j].distance_to(edge[(j + 1) % edge.size()])
		if bend > 0.39:
			continue
		var stones: Array[PackedVector2Array] = []
		var centers := PackedVector2Array()
		var cursor := 0.0
		for half in sizes:
			var center := edge_start + along * (cursor + half) + outward * (bend + 0.34)
			var hull := _bevel(center, along, half, 0.32, int(style.kerb_model))
			if not _outside(hull, edge) or _near_route(hull, skip_route):
				break
			stones.append(hull)
			centers.append(center)
			cursor += 2.0 * half - 0.12
		if stones.size() != sizes.size():
			continue
		for j in stones.size():
			var top := y + (rng.randf_range(0.16, 0.26) if sizes[j] > 0.45 else rng.randf_range(0.04, 0.12))
			var tint := color.lerp(Color("f8e7d3"), rng.randf_range(0.0, 0.3))
			_pillow(out, stones[j], centers[j], y - 0.55, top, Color(tint, Parts.MODEL_ALPHA))
	return out.mesh()


## Large flat stones in a loose line, in groups of three to five. Supply only grounded route
## segments, with Y on the surface. The top follows the slope; all thickness goes below it.
static func path_stones(route: PackedVector3Array, style: Dictionary) -> ArrayMesh:
	var lengths := PackedFloat32Array()
	var total := 0.0
	for i in range(1, route.size()):
		var span := _xz(route[i]).distance_to(_xz(route[i - 1]))
		lengths.append(span)
		total += span
	var path_spacing: float = style.get("path_spacing", PATH_SPACING)
	var count := floori(total * clampf(float(style.stone_density), 0.0, 1.0) / path_spacing)
	var continuous := style.has("path_count")
	count = int(style.get("path_count", count)) if total > EPSILON else 0
	var out := Facets.new()
	if count == 0:
		return out.mesh()
	var rng := _random(style, 2)
	var groups := 1 if continuous else ceili(count / 5.0)
	var leg := 0
	var done := 0.0
	var spacing := total / count
	var spread := 1.0 if continuous else 0.82
	var path: Color = style.path
	var lift: float = style.get("path_lift", -0.001)
	for group in groups:
		var first := floori(float(group * count) / groups)
		var size := floori(float((group + 1) * count) / groups) - first
		for i in size:
			var want := (first + size * 0.5 + (i + 0.5 - size * 0.5) * spread) * spacing
			while leg < lengths.size() - 1 and done + lengths[leg] <= want:
				done += lengths[leg]
				leg += 1
			var run := lengths[leg]
			if run <= EPSILON:
				continue
			var start := route[leg]
			var end := route[leg + 1]
			var along := (_xz(end) - _xz(start)) / run
			var offset := want - done
			if style.get("raised_path", false):
				_path_slab(out, start, end, offset, run, first + i, style, rng)
				continue
			var half_length := minf(rng.randf_range(0.74, 0.96), minf(offset, run - offset) - MIN_DETAIL)
			if half_length < MIN_DETAIL:
				continue
			var half_width := minf(half_length * rng.randf_range(0.85, 1.05), 0.86)
			var center := _xz(start) + along * offset + Vector2(-along.y, along.x) * rng.randf_range(-0.28, 0.28)
			var turn := rng.randf_range(0.0, TAU)
			var top := PackedVector3Array()
			for corner in 8:
				var angle := turn + TAU * corner / 8.0
				var point := Vector2(cos(angle) * half_length, sin(angle) * half_width) * rng.randf_range(0.88, 1.0)
				point = center + along * point.x + Vector2(-along.y, along.x) * point.y
				var height := lerpf(start.y, end.y, along.dot(point - _xz(start)) / run) + lift
				top.append(Vector3(point.x, height, point.y))
			var face: Color = style.get("path_stone", path.lightened(0.3))
			_stone(out, top, MIN_DETAIL, 0.86, Color(face.lightened(rng.randf_range(0.0, 0.1)), Parts.MODEL_ALPHA))
	return out.mesh()


static func _path_slab(out: Facets, start: Vector3, end: Vector3, offset: float, run: float, index: int, style: Dictionary, rng: RandomNumberGenerator) -> void:
	var size: Vector2 = style.path_slab
	var continuous := style.has("path_count")
	var half := 0.5 * rng.randf_range(size.x, size.y)
	if not continuous:
		half = minf(half, minf(offset, run - offset) - MIN_DETAIL)
	if half < size.x * 0.5:
		return
	var along := (_xz(end) - _xz(start)) / run
	var across := Vector2(-along.y, along.x)
	var drift := rng.randf_range(0.22, 0.39) * (1.0 if index % 2 == 0 else -1.0)
	if continuous:
		drift *= minf(1.0, half * 1.5)
	var center := _xz(start) + along * offset + across * drift
	var floor_y := lerpf(start.y, end.y, offset / run)
	var turn := rng.randf_range(-0.36, 0.36)
	var sides := maxi(rng.randi_range(5, 7), int(style.get("path_min_sides", 5)))
	if continuous:
		sides = 7
	var rise: float = style.path_relief
	var tone: Color = style.path_stone
	var top := Color(tone.lightened(rng.randf_range(0.0, 0.085)), Parts.MODEL_ALPHA)
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	var hull := PackedVector2Array()
	for i in sides:
		var angle := TAU * (i + rng.randf_range(-0.12, 0.12)) / sides
		var shape := Vector2(cos(angle), sin(angle) * 0.78).rotated(turn) * half * rng.randf_range(0.90, 1.0)
		hull.append(along * shape.x + across * shape.y)
	var up := (Vector3.UP - Vector3(along.x, 0.0, along.y) * ((end.y - start.y) / run)).normalized()
	for row in 2:
		for point in hull:
			var spread := point * (0.86 if row == 0 else 1.0)
			var spot := center + spread
			var height := floor_y + spread.dot(along) * (end.y - start.y) / run
			verts.append(Vector3(spot.x, height + (rise if row == 0 else 0.001), spot.y))
			colors.append(top if row == 0 else top.darkened(style.get("path_rim", 0.20)))
			normals.append(up if row == 0 else (up * 0.32 + Vector3(point.x, 0.0, point.y).normalized()).normalized())
	for i in sides:
		var next := (i + 1) % sides
		order.append_array(PackedInt32Array([i, i + sides, next + sides, i, next + sides, next]))
	for i in range(1, sides - 1):
		order.append_array(PackedInt32Array([0, i, i + 1]))
	out.patch(verts, colors, order, normals)


## a and b mark the existing deck surface at its centreline; rise adds to b.y.
## Rope and posts stay beyond the edges of width, and the planks are flush with the solid.
static func deck(a: Vector3, b: Vector3, width: float, rise: float, style: Dictionary) -> ArrayMesh:
	var span := _xz(b - a).length()
	var out := Facets.new()
	if span < MIN_DETAIL * 2.0 or width < MIN_DETAIL * 2.0:
		return out.mesh()
	var end := b + Vector3.UP * rise
	var along := _xz(b - a) / span
	var side := Vector3(-along.y, 0.0, along.x)
	var wood: Color = Color(style.wood, Parts.MODEL_ALPHA)
	var rng := _random(style, 3)
	var support: PackedVector3Array = style.get("deck_support", PackedVector3Array([a, end]))
	var fitted: bool = style.has("deck_support")
	var plank_step := maxf(style.get("deck_plank_step", PLANK_STEP), MIN_DETAIL)
	for segment in range(1, support.size()):
		var start := support[segment - 1]
		var finish := support[segment]
		var run := _xz(finish - start).length()
		var planks := ceili(run / plank_step)
		var step := run / planks
		for i in planks:
			var spot := start.lerp(finish, (i + 0.5) / planks)
			var half := step * 0.5
			if fitted:
				var first := float(i)
				var last := float(i + 1)
				if i > 0:
					first += 0.16 * sin(float(i + segment) * 2.4)
				if i + 1 < planks:
					last += 0.16 * sin(float(i + 1 + segment) * 2.4)
				spot = start.lerp(finish, (first + last) * 0.5 / planks)
				half *= last - first
			else:
				half = step * rng.randf_range(0.455, 0.485)
			# A dark gap between the planks, and boards of two woods.
			var shade := rng.randf_range(0.0, 0.07) + (0.02 if i % 2 == 0 else -0.16)
			var hull := _bevel(_xz(spot), along, half * (0.86 if fitted else 1.0), width * 0.5, rng.randi_range(0, 2) if fitted else 2)
			var top := PackedVector3Array()
			for point in hull:
				top.append(Vector3(point.x, spot.y + along.dot(point - _xz(spot)) * (finish.y - start.y) / run, point.y))
			_stone(out, top, 0.45 if fitted else MIN_DETAIL, 1.0 if fitted else 0.93, wood.lightened(shade) if shade > 0.0 else wood.darkened(-shade))
	if not style.get("deck_ropes", true):
		return out.mesh()
	var bays := ceili(span / POST_STEP)
	var inset: float = style.get("deck_post_inset", minf(0.22, span * 0.20))
	var post: ArrayMesh = style.get("deck_post")
	var pieces: Array[Array] = []
	for sign_value: float in [-1.0, 1.0]:
		var outside := side * sign_value * (width * 0.5 + (0.13 if fitted else 0.22))
		var last := Vector3.ZERO
		for i in range(bays + 1):
			var share := lerpf(inset, span - inset, float(i) / bays) / span
			var at_segment := share * (support.size() - 1)
			var segment := mini(floori(at_segment), support.size() - 2)
			var foot := support[segment].lerp(support[segment + 1], at_segment - segment) + outside
			var head := foot + Vector3.UP * rng.randf_range(POST_HEIGHT - 0.06, POST_HEIGHT + 0.06)
			var anchor := head - Vector3.UP * MIN_DETAIL
			var hull := _bevel(_xz(head), along, 0.14, 0.13, 2)
			if post == null:
				_stone(out, _at_height(hull, head.y), head.y - foot.y + 0.18, 1.09, wood)
			else:
				pieces.append([post, &"", Parts.at(foot, Vector3(1.0, (head.y - foot.y) / 1.13, 1.0))])
			if i > 0:
				var previous := last
				for j in range(1, 4):
					var t := j / 3.0
					var next := last.lerp(anchor, t) - Vector3.UP * sin(PI * t) * ROPE_SAG
					_beam(out, previous, next, side, Color(Color("e8cc8e"), Parts.MODEL_ALPHA))
					previous = next
			last = anchor
	if pieces.is_empty():
		return out.mesh()
	pieces.append([out.mesh(), &"", Transform3D.IDENTITY])
	return Parts.merge(pieces)


## One distant mesh in three bands. Supply up to three positions for the themed silhouettes.
static func far_ring(places: PackedVector3Array, style: Dictionary) -> ArrayMesh:
	var out := Facets.new()
	var rng := _random(style, 4)
	var haze: Color = style.horizon
	var blue := Color("d4dff3")
	var island_count := clampi(int(style.get("far_islands_per_depth", FAR_ISLANDS_PER_DEPTH)), 1, FAR_ISLANDS_PER_DEPTH)
	for tier in FAR_DEPTHS.size():
		var depth: float = FAR_DEPTHS[tier]
		var color := haze.lerp(blue, tier * 0.29)
		for i in island_count:
			var angle := TAU * (i + tier * 0.31 + rng.randf_range(-0.17, 0.17)) / island_count
			var spot := Vector3(cos(angle) * depth, rng.randf_range(-14.0, -2.0), sin(angle) * depth)
			var size := depth * rng.randf_range(0.078, 0.124)
			_far_island(out, spot, size, angle, color)
	var crest: Vector3 = style.crest
	var tint: Color = style.crest_tint
	var motif: StringName = style.far_motif
	var accent: Color = style.accent
	for i in mini(places.size(), 3):
		var spot := places[i]
		var depth := _xz(spot).length()
		if depth < 40.0:
			continue
		var color := haze.lerp(blue, clampf(depth / FAR_DEPTHS[2], 0.0, 1.0) * 0.6)
		var size := depth * 0.092
		var yaw := rng.randf_range(-PI, PI)
		var base := _oval(spot, size * 0.48 * crest.x, size * 0.39, yaw, 5)
		var middle := _oval(spot + Vector3.UP * size * 0.85, size * 0.48 * crest.y, size * 0.46 * crest.y, yaw, 5)
		var crown := _oval(spot + Vector3.UP * size * 1.14, size * 0.48 * crest.z, size * 0.38 * crest.z, yaw, 5)
		_far_island(out, spot, size, yaw, color)
		if motif == &"canopy":
			var neck := _oval(spot + Vector3.UP * size * 0.67, size * 0.23 * crest.x, size * 0.20, yaw, 5)
			_band(out, neck, base, color.lerp(tint, 0.24), color)
			_band(out, middle, neck, color.lerp(tint, 0.38), color.lerp(tint, 0.24))
		else:
			_band(out, middle, base, color.lerp(tint, 0.27), color)
		var upper := color.lerp(accent, 0.32) if motif == &"roof" else color.lerp(tint, 0.48)
		_band(out, crown, middle, upper.lightened(0.08), upper)
		_cap(out, crown, color.lerp(blue, 0.32), true)
		_far_detail(out, spot, size, motif, color.lerp(accent, 0.38), yaw)
	return out.mesh()


static func _random(style: Dictionary, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(style.seed) + 104729 * salt
	return rng


static func _xz(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func _rim(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in points:
		if not point.is_finite():
			return PackedVector2Array()
		if out.is_empty() or not point.is_equal_approx(out[-1]):
			out.append(point)
	if out.size() > 1 and out[0].is_equal_approx(out[-1]):
		out.resize(out.size() - 1)
	if _area(out) < 0.0:
		out.reverse()
	return out


static func _area(edge: PackedVector2Array) -> float:
	var area := 0.0
	if edge.size() < 3:
		return area
	for i in edge.size():
		area += (edge[i] - edge[0]).cross(edge[(i + 1) % edge.size()] - edge[0])
	return area


static func _perimeter(edge: PackedVector2Array) -> float:
	var length := 0.0
	for i in edge.size():
		length += edge[i].distance_to(edge[(i + 1) % edge.size()])
	return length


static func _filled(size: int, value: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(size)
	out.fill(value)
	return out


## Mitered offsets keep the given vertices and join cleanly at both convex and concave corners.
## Reduce the offset at tight bends until the new ring is simple.
static func _offset_ring(edge: PackedVector2Array, offsets: PackedFloat32Array, max_miter := 1.0 / 0.45) -> PackedVector2Array:
	var miters := PackedVector2Array()
	for i in edge.size():
		var before := (edge[i] - edge[i - 1]).normalized()
		var after := (edge[(i + 1) % edge.size()] - edge[i]).normalized()
		var bisector := Vector2(before.y + after.y, -before.x - after.x).normalized()
		miters.append(bisector / maxf(bisector.dot(Vector2(after.y, -after.x)), 1.0 / max_miter))
	for attempt in 5:
		var out := PackedVector2Array()
		var scale := pow(0.5, attempt)
		for i in edge.size():
			out.append(edge[i] + miters[i] * offsets[i] * scale)
		if _simple(out):
			return out
	return edge


static func _simple(edge: PackedVector2Array) -> bool:
	if _area(edge) <= EPSILON:
		return false
	for i in edge.size():
		var finish := (i + 1) % edge.size()
		if edge[i].distance_squared_to(edge[finish]) <= EPSILON * EPSILON:
			return false
		for j in range(i + 2, edge.size()):
			var next := (j + 1) % edge.size()
			if next != i and Geometry2D.segment_intersects_segment(edge[i], edge[finish], edge[j], edge[next]) != null:
				# The engine also reports pieces of one straight line that lie apart.
				var near := Geometry2D.get_closest_points_between_segments(edge[i], edge[finish], edge[j], edge[next])
				if near[0].distance_to(near[1]) < 0.001:
					return false
	return true


static func _at_height(edge: PackedVector2Array, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for point in edge:
		out.append(Vector3(point.x, y, point.y))
	return out


static func _quad(out: Facets, top: PackedVector3Array, bottom: PackedVector3Array, i: int, next: int, light: Color, dark: Color) -> void:
	out.triangle(top[i], bottom[i], bottom[next], light, dark, dark)
	out.triangle(top[i], bottom[next], top[next], light, dark, light)


static func _along_rim(edge: PackedVector2Array, distance: float, matched := PackedVector2Array()) -> Vector2:
	var left := fposmod(distance, _perimeter(edge))
	var ring := edge if matched.is_empty() else matched
	for i in edge.size():
		var next := (i + 1) % edge.size()
		var run := edge[i].distance_to(edge[next])
		if left <= run:
			return ring[i].lerp(ring[next], left / maxf(run, EPSILON))
		left -= run
	return ring[0]


static func _rim_distance(point: Vector2, edge: PackedVector2Array) -> float:
	var best := INF
	for i in edge.size():
		var near := Geometry2D.get_closest_point_to_segment(point, edge[i], edge[(i + 1) % edge.size()])
		best = minf(best, near.distance_to(point))
	return best if Geometry2D.is_point_in_polygon(point, edge) else -best


## One long wedge under the widest part and a ring of shorter ones behind the slabs.
static func _wedges(out: Facets, edge: PackedVector2Array, count: int, y: float, style: Dictionary, rng: RandomNumberGenerator, limit: float) -> void:
	var box := Rect2(edge[0], Vector2.ZERO)
	for point in edge:
		box = box.expand(point)
	var middle := box.get_center()
	var reach := _rim_distance(middle, edge)
	for i in 21:
		for j in 21:
			var point := box.position + box.size * Vector2(i, j) / 20.0
			var far := _rim_distance(point, edge)
			if far > reach + 0.2:
				middle = point
				reach = far
	if reach < 0.4:
		return
	var depth: Vector2 = style.depth
	var length := _perimeter(edge)
	var big := clampf(reach * 0.78, 0.4, 7.0)
	_wedge(out, middle, big, y - depth.x * 0.7, y - minf(limit, depth.x + clampf(big * 1.9, depth.y * 1.1, depth.y * 2.1)), style, rng)
	# Under a wide island two more big ones stand against the middle one.
	if reach > 5.0:
		var turn := rng.randf_range(0.0, TAU)
		for k in 2:
			var spot := middle + Vector2.from_angle(turn + PI * k + rng.randf_range(-0.5, 0.5)) * big * 0.8
			var r := minf(big * rng.randf_range(0.55, 0.68), _rim_distance(spot, edge) * 0.95)
			if r > 1.0:
				_wedge(out, spot, r, y - depth.x * 0.7, y - minf(limit, depth.x + depth.y * rng.randf_range(1.15, 1.45)), style, rng)
	var radius := clampf(minf(length / count * 0.6, reach * 0.6), 0.4, 3.5)
	var shift := rng.randf()
	for k in count:
		var at := (k + shift + rng.randf_range(-0.12, 0.12)) * length / count
		var spot := _along_rim(edge, at)
		var along := (_along_rim(edge, at + 0.5) - _along_rim(edge, at - 0.5)).normalized()
		var inward := Vector2(-along.y, along.x)
		var r := radius * rng.randf_range(0.8, 1.15)
		for attempt in 4:
			var center := spot + inward * (r * 0.8)
			if _rim_distance(center, edge) >= r * 0.76:
				var share := (1.8 if k % 2 == 0 else 1.0) + rng.randf_range(-0.15, 0.25)
				var tip_y := y - minf(limit, depth.x + 0.6 + minf(r * share, depth.y * 1.15))
				_wedge(out, center, r, y - depth.x * 0.55, tip_y, style, rng)
				break
			r *= 0.72


## A faceted blunt cone, closed on its own.
static func _wedge(out: Facets, center: Vector2, radius: float, top_y: float, tip_y: float, style: Dictionary, rng: RandomNumberGenerator) -> void:
	var foot: Color = Color(style.rock_base, Parts.MODEL_ALPHA)
	var rock: Color = Color(style.rock, Parts.MODEL_ALPHA)
	var light := rng.randf_range(-0.04, 0.1)
	var face := rock.lightened(light) if light > 0.0 else rock.darkened(-light)
	var yaw := rng.randf_range(0.0, TAU)
	var waist_y := lerpf(top_y, tip_y, rng.randf_range(0.34, 0.46))
	var lean := Vector2(rng.randf_range(-0.14, 0.14), rng.randf_range(-0.14, 0.14)) * radius
	var rings: Array[PackedVector3Array] = []
	var uneven := PackedFloat32Array()
	for i in WEDGE_SIDES:
		uneven.append(rng.randf_range(0.78, 1.0))
	for row: Vector3 in [Vector3(0.9, top_y, 0.0), Vector3(1.0, waist_y, 0.0), Vector3(0.16, tip_y, 1.0)]:
		var ring := PackedVector3Array()
		for i in WEDGE_SIDES:
			var angle := yaw + TAU * i / WEDGE_SIDES
			var size := maxf(radius * row.x * uneven[i], MIN_DETAIL)
			var point := center + lean * row.z + Vector2(cos(angle), sin(angle)) * size
			ring.append(Vector3(point.x, row.y, point.y))
		rings.append(ring)
	for i in WEDGE_SIDES:
		var next := (i + 1) % WEDGE_SIDES
		_quad(out, rings[0], rings[1], i, next, face, face.lightened(0.14))
		_quad(out, rings[1], rings[2], i, next, face.lightened(0.04), foot.lerp(face, 0.3))
	for i in range(1, WEDGE_SIDES - 1):
		out.triangle(rings[0][0], rings[0][i], rings[0][i + 1], face, face, face)
		out.triangle(rings[2][0], rings[2][i + 1], rings[2][i], foot, foot, foot)


## A rounded edge stone: narrow foot, full waist, inset top.
static func _pillow(out: Facets, hull: PackedVector2Array, center: Vector2, low_y: float, top_y: float, color: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for row: Vector2 in [Vector2(0.7, top_y), Vector2(1.0, top_y - 0.2), Vector2(0.82, low_y)]:
		var ring := PackedVector3Array()
		for point in hull:
			var at := center + (point - center) * row.x
			ring.append(Vector3(at.x, row.y, at.y))
		rings.append(ring)
	var shade := Color(color.darkened(0.26), color.a)
	_band(out, rings[0], rings[1], color, color.darkened(0.05))
	_band(out, rings[1], rings[2], color.darkened(0.1), shade)
	for i in range(1, hull.size() - 1):
		out.triangle(rings[0][0], rings[0][i], rings[0][i + 1], color, color, color)
		out.triangle(rings[2][0], rings[2][i + 1], rings[2][i], shade, shade, shade)


static func _band(out: Facets, top: PackedVector3Array, bottom: PackedVector3Array, light: Color, dark: Color) -> void:
	for i in top.size():
		var next := (i + 1) % top.size()
		out.triangle(top[i], bottom[i], bottom[next], light, dark, dark)
		out.triangle(top[i], bottom[next], top[next], light, dark, light)


static func _cap(out: Facets, ring: PackedVector3Array, color: Color, up: bool) -> bool:
	var order := _ears(ring)
	if order.size() != 3 * (ring.size() - 2):
		return false
	for i in range(0, order.size(), 3):
		var a := ring[order[i]]
		var b := ring[order[i + 1]]
		var c := ring[order[i + 2]]
		if (_xz(b - a).cross(_xz(c - a)) > 0.0) == up:
			out.triangle(a, b, c, color, color, color)
		else:
			out.triangle(a, c, b, color, color, color)
	return true


## Ear clipping that uses every point of the ring, also those on a straight side, and never makes
## a flat triangle (the engine's triangulation does both on the loft samples). The best shaped
## ear goes first, so that no thin rest is left over.
static func _ears(ring: PackedVector3Array) -> PackedInt32Array:
	var plane := PackedVector2Array()
	for point in ring:
		plane.append(_xz(point))
	var turn := signf(_area(plane))
	var left := PackedInt32Array(range(plane.size()))
	var order := PackedInt32Array()
	while left.size() > 2:
		var size := left.size()
		var best := -1
		var best_shape := 0.0
		for at in size:
			var a := plane[left[(at + size - 1) % size]]
			var b := plane[left[at]]
			var c := plane[left[(at + 1) % size]]
			var doubled := (b - a).cross(c - a) * turn
			if doubled <= 0.0001:
				continue
			var shape := doubled / (a.distance_squared_to(b) + b.distance_squared_to(c) + c.distance_squared_to(a))
			if shape > best_shape and _is_empty(plane, left, at, turn):
				best = at
				best_shape = shape
		if best < 0:
			return PackedInt32Array()
		order.append_array(PackedInt32Array([left[(best + size - 1) % size], left[best], left[(best + 1) % size]]))
		left.remove_at(best)
	return order


static func _is_empty(plane: PackedVector2Array, left: PackedInt32Array, at: int, turn: float) -> bool:
	var size := left.size()
	var i := left[(at + size - 1) % size]
	var j := left[at]
	var k := left[(at + 1) % size]
	var a := plane[i]
	var b := plane[j]
	var c := plane[k]
	for other in left:
		if other == i or other == j or other == k:
			continue
		var p := plane[other]
		if (b - a).cross(p - a) * turn >= -0.00002 and (c - b).cross(p - b) * turn >= -0.00002 \
				and (a - c).cross(p - c) * turn >= -0.00002:
			return false
	return true


static func _bevel(center: Vector2, along: Vector2, half_length: float, half_width: float, profile: int) -> PackedVector2Array:
	var side := Vector2(-along.y, along.x)
	var cut_x := half_length * (0.33 if profile == 0 else 0.20)
	var cut_z := half_width * (0.43 if profile == 1 else 0.23)
	var corners: Array[Vector2] = [
		Vector2(-half_length + cut_x, -half_width), Vector2(half_length - cut_x, -half_width),
		Vector2(half_length, -half_width + cut_z), Vector2(half_length, half_width - cut_z),
		Vector2(half_length - cut_x, half_width), Vector2(-half_length + cut_x, half_width),
		Vector2(-half_length, half_width - cut_z), Vector2(-half_length, -half_width + cut_z),
	]
	var out := PackedVector2Array()
	for corner in corners:
		out.append(center + along * corner.x + side * corner.y)
	return out


static func _stone(out: Facets, top: PackedVector3Array, height: float, taper: float, color: Color) -> void:
	var center := Vector3.ZERO
	for p in top:
		center += p
	center /= top.size()
	var bottom := PackedVector3Array()
	for p in top:
		bottom.append(center.lerp(p, taper) - Vector3.UP * height)
	var shade := Color(color.darkened(0.24), color.a)
	_band(out, top, bottom, color, shade)
	# These rings are convex, even on a sloping support plane.
	for i in range(1, top.size() - 1):
		out.triangle(top[0], top[i], top[i + 1], color, color, color)
		out.triangle(bottom[0], bottom[i + 1], bottom[i], shade, shade, shade)


static func _outside(hull: PackedVector2Array, rim: PackedVector2Array) -> bool:
	for p in hull:
		if Geometry2D.is_point_in_polygon(p, rim):
			return false
	for p in rim:
		if Geometry2D.is_point_in_polygon(p, hull):
			return false
	for i in hull.size():
		for j in rim.size():
			if Geometry2D.segment_intersects_segment(hull[i], hull[(i + 1) % hull.size()], rim[j], rim[(j + 1) % rim.size()]) != null:
				return false
	return true


static func _near_route(hull: PackedVector2Array, routes: Array[PackedVector3Array]) -> bool:
	for route in routes:
		for i in route.size():
			var start := _xz(route[i])
			var end := _xz(route[mini(i + 1, route.size() - 1)])
			for j in hull.size():
				var point := hull[j]
				var nearest := start if start.is_equal_approx(end) else Geometry2D.get_closest_point_to_segment(point, start, end)
				if nearest.distance_to(point) < KERB_ROUTE_CLEARANCE:
					return true
			if Geometry2D.is_point_in_polygon(start, hull):
				return true
	return false


static func _beam(out: Facets, from: Vector3, to: Vector3, side: Vector3, color: Color) -> void:
	var radius := MIN_DETAIL * 0.7
	var offsets := PackedVector3Array([Vector3.UP * radius, side * radius, Vector3.DOWN * radius, -side * radius])
	var top := PackedVector3Array()
	var bottom := PackedVector3Array()
	if (to - from).cross(side).y > 0.0:
		offsets.reverse()
	for offset in offsets:
		top.append(from + offset)
		bottom.append(to + offset)
	_band(out, top, bottom, color, color.darkened(0.18))


static func _oval(center: Vector3, x: float, z: float, yaw: float, sides: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		var point := Vector2(cos(angle) * x, sin(angle) * z).rotated(yaw)
		ring.append(center + Vector3(point.x, 0.0, point.y))
	return ring


static func _far_island(out: Facets, spot: Vector3, size: float, yaw: float, color: Color) -> void:
	var top := _oval(spot, size, size * 0.74, yaw, 6)
	var shoulder := _oval(spot + Vector3.DOWN * size * 0.14, size * 1.05, size * 0.8, yaw, 6)
	var toe := _oval(spot + Vector3.DOWN * size * 0.82, size * 0.2, size * 0.15, yaw, 6)
	_band(out, top, shoulder, color.lightened(0.16), color)
	_band(out, shoulder, toe, color, color.darkened(0.13))
	_cap(out, top, color.lightened(0.16), true)
	_cap(out, toe, color.darkened(0.13), false)


static func _far_detail(out: Facets, spot: Vector3, size: float, motif: StringName, tint: Color, yaw: float) -> void:
	if motif == &"eaves":
		for tier in 3:
			var reach := size * (0.64 - tier * 0.13)
			var center := spot + Vector3.UP * size * (0.39 + tier * 0.30)
			var edge := _oval(center, reach, reach * 0.78, yaw, 4)
			var peak := _oval(center + Vector3.UP * size * 0.15, reach * 0.58, reach * 0.43, yaw, 4)
			_band(out, peak, edge, tint, tint.darkened(0.18))
		return
	if motif not in [&"star", &"sun", &"sails"]:
		return
	var facing := Vector3(-spot.x, 0.0, -spot.z).normalized()
	var side := Vector3.UP.cross(facing)
	var center := spot + (Vector3.UP * 1.20 + facing * 0.32) * size
	if motif == &"sails":
		center -= Vector3.UP * size * 0.35
		for i in 4:
			var angle := PI * (0.14 + i * 0.5)
			var along := Vector3.UP * cos(angle) + side * sin(angle)
			var across := along.cross(facing)
			var a := center + along * size * 0.10
			var b := center + along * size * 0.67
			_panel(out, a, b - across * size * 0.07, b + across * size * 0.11, tint)
		return
	var sides := 10 if motif == &"star" else 8
	var rim := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		var radius := size * (0.12 if motif == &"star" and i % 2 == 1 else 0.28)
		rim.append(center + (Vector3.UP * cos(angle) + side * sin(angle)) * radius)
	for i in sides:
		_panel(out, center, rim[i], rim[(i + 1) % sides], tint)


static func _panel(out: Facets, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	out.triangle(a, b, c, tint, tint, tint)
	out.triangle(a, c, b, tint, tint, tint)
