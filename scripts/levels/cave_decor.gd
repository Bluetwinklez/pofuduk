extends RefCounted
## Decorative geometry and vertex-painted light pools for Crystal Cave.

const Parts := preload("res://scripts/level_parts.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const WaterShader := preload("res://shaders/fountain.gdshader")

const CYAN := Color("4ee3e0")
const VIOLET := Color("aa8be8")
const AMBER := Color("ffad51")
const DEEP_VIOLET := Color("1c8c9a")
const MOSS := Color("3e8f86")
const MOSS_LIGHT := Color("66b6a9")
const MOSS_DARK := Color("27645f")
const WALL_DARK := Color("26233e")
const WALL_MID := Color("574e73")
const WALL_HIGH := Color("574e73")
const WALL_BLUE := Color("342f50")
const FALL_ROCK := Color("574e73")
const FALL_TOP := Color("615b77")


static func _hash_f(x: float, z: float, salt: int = 0) -> float:
	var n := sin(x * 12.9898 + z * 78.233 + float(salt) * 37.719) * 43758.5453
	return n - floorf(n)


## Faceted 6-sided crystal with bevelled base and pale pointed tip.
static func crystal_mesh(foot: Vector3, radius: float, height: float, color: Color, lean: Vector3) -> ArrayMesh:
	var faces := Kit.Facets.new()
	var shoulder := foot + Vector3.UP * (height * 0.68) + lean * 0.68
	var tip := foot + Vector3.UP * height + lean
	var seed_offset := _hash_f(foot.x + lean.x, foot.z + height, 3) * 0.6
	for i in 6:
		var next_i := (i + 1) % 6
		var angle := TAU * i / 6.0 + seed_offset
		var next_angle := TAU * next_i / 6.0 + seed_offset
		var r_a := radius * (0.88 + 0.18 * _hash_f(float(i), foot.x, 7))
		var r_b := radius * (0.88 + 0.18 * _hash_f(float(next_i), foot.x, 7))
		var a := Vector3(cos(angle), 0.0, sin(angle)) * r_a
		var b := Vector3(cos(next_angle), 0.0, sin(next_angle)) * r_b
		var facet_tone: float = [0.06, -0.08, -0.22, -0.16, 0.02, 0.12][i]
		var mid := color.lightened(facet_tone) if facet_tone > 0.0 else color.darkened(-facet_tone)
		var low := mid.darkened(0.32)
		var pale := mid.lerp(Color.WHITE, 0.68)
		faces.triangle(foot + a * 0.72, foot + b * 0.72, shoulder + b, low, low, mid)
		faces.triangle(foot + a * 0.72, shoulder + b, shoulder + a, low, mid, mid)
		faces.triangle(shoulder + a, shoulder + b, tip, mid, mid, pale)
	return faces.mesh()


## Rounded 3-ring, 10-sided faceted mushroom dome with a drooping rim and paler underside.
static func cap_pieces(top: Vector3, radius: float, height_m: float, color: Color, compact := false) -> Array[Array]:
	var sides := 6 if compact else 10
	var faces := Kit.Facets.new()
	var apex := top + Vector3.UP * (height_m * 0.05)
	var r2 := PackedVector3Array()
	var r1 := PackedVector3Array()
	var r0 := PackedVector3Array()
	var u1 := PackedVector3Array()
	var u2 := PackedVector3Array()
	for i in sides:
		var ang := TAU * i / float(sides)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		r2.append(top + dir * (radius * 0.48) - Vector3.UP * (height_m * 0.22))
		r1.append(top + dir * (radius * 0.85) - Vector3.UP * (height_m * 0.60))
		r0.append(top + dir * radius - Vector3.UP * (height_m * 1.02))
		u1.append(top + dir * (radius * 0.72) - Vector3.UP * (height_m * 0.82))
		u2.append(top + dir * (radius * 0.24) - Vector3.UP * (height_m * 0.94))
	var c_apex := color.lerp(Color.WHITE, 0.26)
	var c_u1 := color.lerp(Color.WHITE, 0.52)
	var c_u2 := color.lerp(Color.WHITE, 0.64)
	for i in sides:
		var next := (i + 1) % sides
		var wobble := 0.06 if i % 2 == 0 else -0.06
		var c_r2 := color.lerp(Color.WHITE, 0.10 + wobble * 0.5)
		var c_r1 := color.lightened(wobble) if wobble > 0.0 else color.darkened(-wobble)
		var c_r0 := color.darkened(0.16 - wobble * 0.5)
		faces.triangle(apex, r2[i], r2[next], c_apex, c_r2, c_r2)
		faces.triangle(r2[i], r1[i], r1[next], c_r2, c_r1, c_r1)
		faces.triangle(r2[i], r1[next], r2[next], c_r2, c_r1, c_r2)
		faces.triangle(r1[i], r0[i], r0[next], c_r1, c_r0, c_r0)
		faces.triangle(r1[i], r0[next], r1[next], c_r1, c_r0, c_r1)
		# Underside facing downward
		faces.triangle(r0[i], u1[next], r0[next], c_u1, c_u1, c_r0.lerp(c_u1, 0.5))
		faces.triangle(r0[i], u1[i], u1[next], c_u1, c_u1, c_u1)
		faces.triangle(u1[i], u2[next], u1[next], c_u1, c_u2, c_u1)
		faces.triangle(u1[i], u2[i], u2[next], c_u1, c_u2, c_u2)
	# Subtle bright pale spots on the crown
	var spot_color := color.lerp(Color.WHITE, 0.80)
	for i in (0 if compact else 5):
		var ang := TAU * (i + 0.35) / 5.0
		var center := top + Vector3(cos(ang) * radius * 0.42, -height_m * 0.24, sin(ang) * radius * 0.42)
		var out := Vector3(cos(ang), 0.72, sin(ang)).normalized()
		var side_a := Vector3(-sin(ang), 0.0, cos(ang)) * (radius * 0.075)
		var side_b := out.cross(side_a).normalized() * (radius * 0.075)
		var lift := out * 0.012
		faces.triangle(center + lift + side_a, center + lift + side_b, center + lift - side_a, spot_color, spot_color, spot_color)
		faces.triangle(center + lift + side_a, center + lift - side_a, center + lift - side_b, spot_color, spot_color, spot_color)
	return [[faces.mesh(), &"", Transform3D.IDENTITY]]


## Tapered stem with a gentle inner glow for decorative cave mushrooms.
static func tapered_stem(foot: Vector3, size: float, color: Color, compact := false) -> ArrayMesh:
	var sides := 5 if compact else 7
	var faces := Kit.Facets.new()
	var h := size * 0.90
	var r_bot := size * 0.23
	var r_mid := size * 0.15
	var r_top := size * 0.13
	# The stem glows in the colour of its cap, brightest under the dome.
	var c_top := color.lerp(Color.WHITE, 0.55)
	var c_mid := color.lerp(Color.WHITE, 0.30)
	var c_bot := color.darkened(0.18)
	var ring_bot := PackedVector3Array()
	var ring_mid := PackedVector3Array()
	var ring_top := PackedVector3Array()
	for i in sides:
		var ang := TAU * i / float(sides)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		ring_bot.append(foot + dir * r_bot)
		ring_mid.append(foot + dir * r_mid + Vector3.UP * (h * 0.54))
		ring_top.append(foot + dir * r_top + Vector3.UP * h)
	for i in sides:
		var next := (i + 1) % sides
		var shade := 0.05 * ((i % 3) - 1)
		var ct := c_top.lightened(shade) if shade > 0.0 else c_top.darkened(-shade)
		var cm := c_mid.lightened(shade) if shade > 0.0 else c_mid.darkened(-shade)
		var cb := c_bot.lightened(shade) if shade > 0.0 else c_bot.darkened(-shade)
		faces.triangle(ring_mid[i], ring_bot[i], ring_bot[next], cm, cb, cb)
		faces.triangle(ring_mid[i], ring_bot[next], ring_mid[next], cm, cb, cm)
		faces.triangle(ring_top[i], ring_mid[i], ring_mid[next], ct, cm, cm)
		faces.triangle(ring_top[i], ring_mid[next], ring_top[next], ct, cm, ct)
	return faces.mesh()


static func add_single_mushroom(glowing: Array[Array], foot: Vector3, size: float, color: Color, tilt := Vector3.ZERO, compact := false) -> void:
	var xform := Transform3D(Basis.from_euler(tilt), foot)
	glowing.append([tapered_stem(Vector3.ZERO, size, color, compact), &"", xform])
	for piece: Array in cap_pieces(Vector3.UP * (size * 1.12), size * 0.59, size * 0.39, color, compact):
		glowing.append([piece[0], &"", xform * (piece[2] as Transform3D)])


## Group of one large mushroom and 2 or 3 smaller companions.
static func mushroom_group(glowing: Array[Array], glow_sources: Array[Array], foot: Vector3, size: float, color: Color, seed_val: int, small_count := 3, add_glow := true) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var main_tilt := Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(0.0, TAU), rng.randf_range(-0.06, 0.06))
	add_single_mushroom(glowing, foot, size, color, main_tilt, size < 1.3)
	if add_glow:
		glow_sources.append([foot + Vector3.UP * (size * 0.45), color, maxf(4.8, size * 2.1), 0.42])
	var base_ang := rng.randf_range(0.0, TAU)
	for i in clampi(small_count, 2, 3):
		var ang := base_ang + float(i) * (TAU / float(small_count)) + rng.randf_range(-0.28, 0.28)
		var dist := size * rng.randf_range(0.55, 0.88)
		var sub_size := size * rng.randf_range(0.36, 0.58)
		var sub_foot := foot + Vector3(cos(ang) * dist, -0.04, sin(ang) * dist)
		var tilt := Vector3(sin(ang) * 0.11, ang, -cos(ang) * 0.11)
		add_single_mushroom(glowing, sub_foot, sub_size, color, tilt, true)


## Crystal cluster with primary colour and optional accent crystals.
static func cluster_pieces(glowing: Array[Array], glow_sources: Array[Array], foot: Vector3, size: float, color: Color, seed_val: int, count := 6, glow_radius := 5.5, glow_strength := 0.44) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var base_yaw := rng.randf_range(0.0, TAU)
	for i in count:
		var ang := base_yaw + float(i) * (TAU / float(maxi(count - 1, 1))) + rng.randf_range(-0.25, 0.25)
		var direction := Vector3(cos(ang), 0.0, sin(ang))
		var h := size * (1.0 if i == 0 else rng.randf_range(0.36, 0.72))
		var r := h * rng.randf_range(0.18, 0.25)
		var base := foot if i == 0 else foot + direction * (size * rng.randf_range(0.14, 0.30))
		var lean := Vector3.ZERO if i == 0 else direction * (h * rng.randf_range(0.18, 0.36))
		if i == 0:
			lean = Vector3(cos(base_yaw), 0.0, sin(base_yaw)) * (h * 0.08)
		glowing.append([crystal_mesh(base, r, h, color, lean), &"", Transform3D.IDENTITY])
	if glow_strength > 0.0:
		glow_sources.append([foot + Vector3.UP * 0.3, color, glow_radius, glow_strength])


## Paints soft radial light pools into vertex colours without extra light nodes or draw calls.
static func paint_glow_pools(mesh: ArrayMesh, sources: Array[Array]) -> ArrayMesh:
	if mesh.get_surface_count() == 0 or sources.is_empty():
		return mesh
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if verts.is_empty() or colors.is_empty():
		return mesh
	for i in verts.size():
		var v := verts[i]
		var base_c := colors[i]
		var best_c := base_c
		var total_w := 0.0
		var accum := Color(0.0, 0.0, 0.0, 0.0)
		for src: Array in sources:
			var spos: Vector3 = src[0]
			var scol: Color = src[1]
			var srad: float = src[2]
			var sstr: float = src[3]
			var d := v.distance_to(spos)
			if d >= srad:
				continue
			var t := 1.0 - d / srad
			var w := t * t * sstr
			accum += scol * w
			total_w += w
		if total_w > 0.001:
			var avg_glow := accum / total_w
			var blend := clampf(total_w, 0.0, 0.65)
			var lifted := base_c.lerp(avg_glow.lerp(Color.WHITE, 0.14), blend)
			best_c = Color(
				minf(lifted.r + accum.r * 0.18, 1.0),
				minf(lifted.g + accum.g * 0.18, 1.0),
				minf(lifted.b + accum.b * 0.18, 1.0),
				base_c.a
			)
			colors[i] = best_c
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := mesh.surface_get_material(0)
	if mat != null:
		out.surface_set_material(0, mat)
	return out


## Muted moss patches and small pointed leaf clusters along the outer edges of a shelf.
static func moss_and_leaves(pieces: Array[Array], rim: PackedVector2Array, y: float, path_points: PackedVector2Array, keep_clear: PackedVector2Array, seed_val: int) -> void:
	if rim.size() < 3:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var faces := Kit.Facets.new()
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var seg_len := a.distance_to(b)
		if seg_len < 2.2:
			continue
		var dir := (b - a) / seg_len
		var inward := Vector2(-dir.y, dir.x)
		# Check orientation: rim may be CW or CCW, nudge inward toward polygon center
		var mid := (a + b) * 0.5
		if not Geometry2D.is_point_in_polygon(mid + inward * 0.2, rim):
			inward = -inward
		var tufts := mini(3, floori(seg_len / 3.5))
		for k in tufts:
			if rng.randf() < 0.30:
				continue
			var frac := (float(k) + rng.randf_range(0.32, 0.68)) / float(maxi(tufts, 1))
			var spot2 := a.lerp(b, frac) + inward * rng.randf_range(0.28, 0.55)
			if not Geometry2D.is_point_in_polygon(spot2, rim):
				continue
			if _near_points(spot2, path_points, 2.7) or _near_points(spot2, keep_clear, 2.2):
				continue
			var foot := Vector3(spot2.x, y, spot2.y)
			_leaf_cluster(faces, foot, rng)
	if not faces.points.is_empty():
		pieces.append([faces.mesh(), &"", Transform3D.IDENTITY])


static func _near_points(p: Vector2, pts: PackedVector2Array, radius: float) -> bool:
	for q in pts:
		if p.distance_to(q) < radius:
			return true
	return false


static func _leaf_cluster(faces: Kit.Facets, foot: Vector3, rng: RandomNumberGenerator) -> void:
	var blades := rng.randi_range(3, 5)
	var base_ang := rng.randf_range(0.0, TAU)
	for i in blades:
		var ang := base_ang + float(i) * (TAU / float(blades)) + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-out.z, 0.0, out.x)
		var h := rng.randf_range(0.40, 0.70)
		var w := rng.randf_range(0.14, 0.21)
		var tip := foot + out * rng.randf_range(0.20, 0.38) + Vector3.UP * h
		var left := foot + out * 0.04 - side * w - Vector3.UP * 0.01
		var right := foot + out * 0.04 + side * w - Vector3.UP * 0.01
		var c_base := Color(MOSS_DARK if i % 2 == 0 else MOSS, Parts.MODEL_ALPHA)
		var c_tip := Color(MOSS_LIGHT, Parts.MODEL_ALPHA)
		faces.triangle(left, tip, right, c_base, c_tip, c_base)
		faces.triangle(right, tip, left, c_base, c_tip, c_base)


## Decorative crystal ring gate placed behind the goal without collision.
static func crystal_ring_gate(pieces: Array[Array], glowing: Array[Array], glow_sources: Array[Array], center: Vector3, yaw: float) -> void:
	var xform := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.2), center)
	var plinth := Kit.Facets.new()
	var step_colors := [Color("574e73"), Color("615b77"), Color("98816f")]
	for s in 3:
		var r := 4.3 - float(s) * 0.55
		var y_top := 0.03 * float(s + 1)
		var y_bot := 0.03 * float(s)
		var top_ring := PackedVector3Array()
		var bot_ring := PackedVector3Array()
		for i in 10:
			var ang := TAU * i / 10.0
			var v := Vector3(cos(ang) * r, 0.0, sin(ang) * r * 0.62)
			top_ring.append(v + Vector3.UP * y_top)
			bot_ring.append(v + Vector3.UP * y_bot)
		var ct := Color(step_colors[s], Parts.MODEL_ALPHA)
		var cs := Color(step_colors[s].darkened(0.22), Parts.MODEL_ALPHA)
		for i in 10:
			var next := (i + 1) % 10
			plinth.triangle(top_ring[i], bot_ring[i], bot_ring[next], ct, cs, cs)
			plinth.triangle(top_ring[i], bot_ring[next], top_ring[next], ct, cs, ct)
		for i in range(1, 9):
			plinth.triangle(top_ring[0], top_ring[i], top_ring[i + 1], ct, ct, ct)
	pieces.append([plinth.mesh(), &"", xform])

	# Faceted violet ring arch
	var ring := Kit.Facets.new()
	const MAJOR_SEG := 16
	const MINOR_SEG := 6
	var major_r := 3.15
	var minor_r := 0.48
	var arch_center := Vector3.UP * 3.35
	var rings_3d: Array[PackedVector3Array] = []
	for i in MAJOR_SEG:
		var theta := TAU * i / float(MAJOR_SEG)
		var rad_dir := Vector3(cos(theta), sin(theta), 0.0)
		var slice := PackedVector3Array()
		for j in MINOR_SEG:
			var phi := TAU * j / float(MINOR_SEG)
			var offset := rad_dir * (cos(phi) * minor_r) + Vector3.BACK * (sin(phi) * minor_r * 1.15)
			slice.append(arch_center + rad_dir * major_r + offset)
		rings_3d.append(slice)
	for i in MAJOR_SEG:
		var next_i := (i + 1) % MAJOR_SEG
		for j in MINOR_SEG:
			var next_j := (j + 1) % MINOR_SEG
			var tone := 0.08 * sin(float(i) * 1.7 + float(j) * 1.1)
			var ca := VIOLET.lerp(DEEP_VIOLET, 0.35).lightened(maxf(tone, 0.0)).darkened(maxf(-tone, 0.0))
			var cb := ca.darkened(0.14)
			ring.triangle(rings_3d[i][j], rings_3d[next_i][next_j], rings_3d[next_i][j], ca, cb, ca)
			ring.triangle(rings_3d[i][j], rings_3d[i][next_j], rings_3d[next_i][next_j], ca, cb, cb)
	glowing.append([ring.mesh(), &"", xform])

	# Big cyan crystal on top + violet crown spikes + amber & cyan side crystals
	var crown_specs: Array[Array] = [
		[Vector3(0.0, 6.20, 0.0), 0.66, 2.55, CYAN, Vector3.ZERO],
		[Vector3(-1.35, 5.95, 0.0), 0.38, 1.55, VIOLET, Vector3(-0.35, 0.0, 0.0)],
		[Vector3(1.35, 5.95, 0.0), 0.38, 1.55, VIOLET, Vector3(0.35, 0.0, 0.0)],
		[Vector3(-2.35, 4.95, 0.0), 0.42, 1.75, AMBER, Vector3(-0.55, 0.0, 0.0)],
		[Vector3(2.35, 4.95, 0.0), 0.42, 1.75, AMBER, Vector3(0.55, 0.0, 0.0)],
		[Vector3(-2.95, 3.30, 0.0), 0.34, 1.35, VIOLET, Vector3(-0.55, 0.0, 0.0)],
		[Vector3(2.95, 3.30, 0.0), 0.34, 1.35, VIOLET, Vector3(0.55, 0.0, 0.0)],
		[Vector3(-2.95, 0.45, 0.25), 0.56, 2.25, CYAN, Vector3(-0.75, 0.0, 0.15)],
		[Vector3(2.95, 0.45, 0.25), 0.56, 2.25, CYAN, Vector3(0.75, 0.0, 0.15)],
		[Vector3(-2.15, 0.40, 0.55), 0.36, 1.40, VIOLET, Vector3(-0.30, 0.0, 0.20)],
		[Vector3(2.15, 0.40, 0.55), 0.36, 1.40, VIOLET, Vector3(0.30, 0.0, 0.20)],
	]
	for spec: Array in crown_specs:
		var cmesh := crystal_mesh(spec[0], spec[1], spec[2], spec[3], spec[4])
		glowing.append([cmesh, &"", xform])
	glow_sources.append([center + Vector3.UP * 1.2, VIOLET, 8.5, 0.50])
	glow_sources.append([center + xform.basis * Vector3(-3.0, 0.6, 0.4), CYAN, 5.5, 0.48])
	glow_sources.append([center + xform.basis * Vector3(3.0, 0.6, 0.4), CYAN, 5.5, 0.48])


## Glittering cyan and amber geode lining around the outer rim of the hidden room.
static func geode_lining(pieces: Array[Array], glowing: Array[Array], glow_sources: Array[Array], center: Vector3, size: Vector2) -> void:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var rock := Kit.Facets.new()
	# Rock crust around North, East, and South edges (keeping West entrance clear)
	var spots: Array[Array] = [
		[Vector3(center.x - hx * 0.45, center.y, center.z - hz - 0.3), Vector3(0.0, 0.0, 1.0)],
		[Vector3(center.x + hx * 0.10, center.y, center.z - hz - 0.3), Vector3(-0.15, 0.0, 1.0)],
		[Vector3(center.x + hx * 0.65, center.y, center.z - hz + 0.2), Vector3(-0.4, 0.0, 0.9)],
		[Vector3(center.x + hx + 0.2, center.y, center.z - hz * 0.35), Vector3(-1.0, 0.0, 0.2)],
		[Vector3(center.x + hx + 0.2, center.y, center.z + hz * 0.25), Vector3(-1.0, 0.0, -0.2)],
		[Vector3(center.x + hx * 0.60, center.y, center.z + hz + 0.2), Vector3(-0.35, 0.0, -0.9)],
		[Vector3(center.x - hx * 0.10, center.y, center.z + hz + 0.3), Vector3(0.1, 0.0, -1.0)],
		[Vector3(center.x - hx * 0.55, center.y, center.z + hz + 0.3), Vector3(0.2, 0.0, -1.0)],
	]
	for idx in spots.size():
		var p: Vector3 = spots[idx][0]
		var inward: Vector3 = (spots[idx][1] as Vector3).normalized()
		var side := Vector3(-inward.z, 0.0, inward.x)
		var h_rock := 2.4 + 0.7 * float(idx % 3)
		var base_l := p - side * 2.1 - inward * 0.6 + Vector3.DOWN * 0.5
		var base_r := p + side * 2.1 - inward * 0.6 + Vector3.DOWN * 0.5
		var peak := p + Vector3.UP * h_rock - inward * 0.15
		var back := p - inward * 1.8 + Vector3.UP * (h_rock * 0.6)
		var c_a := FALL_TOP
		var c_b := WALL_MID
		rock.triangle(base_l, base_r, peak, c_b, c_b, c_a)
		rock.triangle(base_r, back, peak, c_b, c_b, c_a)
		rock.triangle(back, base_l, peak, c_b, c_b, c_a)
		# Alternating cyan and amber crystal shards pointing inward from the geode shell
		var col: Color = CYAN if idx % 2 == 0 else AMBER
		var accent: Color = AMBER if idx % 2 == 0 else CYAN
		for k in 3:
			var shard_foot := p + side * ((float(k) - 1.0) * 1.05) - inward * 0.45 + Vector3.UP * (0.08 + 0.22 * float(k % 2))
			var shard_h := 1.45 + 0.55 * float((idx + k) % 3)
			var lean := inward * (shard_h * 0.52) + side * ((float(k) - 1.0) * 0.25)
			var shard_col := col if k != 1 else accent
			glowing.append([crystal_mesh(shard_foot, shard_h * 0.21, shard_h, shard_col, lean), &"", Transform3D.IDENTITY])
		glow_sources.append([p + inward * 1.2 + Vector3.UP * 0.4, col, 6.2, 0.46])
	pieces.append([rock.mesh(), &"", Transform3D.IDENTITY])


## Builds the surrounding cavern walls, ceiling vault, ledges, stalactites, columns and distant crystals.
static func cavern_shell(pieces: Array[Array], glowing: Array[Array], kit := false) -> void:
	var rim := PackedVector2Array([
		Vector2(-32, 30), Vector2(18, 32), Vector2(68, 28), Vector2(110, 12),
		Vector2(114, -36), Vector2(112, -88), Vector2(114, -142), Vector2(96, -166),
		Vector2(44, -168), Vector2(-10, -168), Vector2(-32, -142), Vector2(-32, -86),
		Vector2(-34, -30),
	])
	var faces := Kit.Facets.new()
	var levels := PackedFloat32Array([-24.0, -7.0, 9.0, 23.0, 35.0])
	var push := PackedFloat32Array([4.0, 0.5, -2.5, -1.0, 7.5])
	var tones := PackedColorArray([WALL_DARK, Color("464160"), WALL_MID, WALL_HIGH, WALL_DARK])
	var rings: Array[PackedVector3Array] = []
	var center_2d := Vector2(38.0, -68.0)
	for li in levels.size():
		var ring := PackedVector3Array()
		for i in rim.size():
			var out_dir := (rim[i] - center_2d).normalized()
			var wobble := push[li] + 2.8 * sin(float(i) * 2.1 + float(li) * 1.7)
			var p2 := rim[i] + out_dir * wobble
			ring.append(Vector3(p2.x, levels[li] + 1.8 * cos(float(i) * 1.9 + float(li)), p2.y))
		rings.append(ring)
	for li in levels.size() - 1:
		for i in rim.size():
			var next := (i + 1) % rim.size()
			var shade := 0.08 * sin(float(i) * 2.9 + float(li) * 1.3)
			var ca := tones[li].lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
			var cb := tones[li + 1].lightened(maxf(-shade, 0.0)).darkened(maxf(shade, 0.0))
			faces.triangle(rings[li][i], rings[li][next], rings[li + 1][next], ca, ca, cb)
			faces.triangle(rings[li][i], rings[li + 1][next], rings[li + 1][i], ca, cb, cb)
	# Vaulted ceiling and deep cavern floor
	var roof_center := Vector3(38.0, 44.0, -68.0)
	var floor_center := Vector3(38.0, -24.5, -68.0)
	for i in rim.size():
		var next := (i + 1) % rim.size()
		faces.triangle(rings[4][i], rings[4][next], roof_center, WALL_DARK, WALL_MID, WALL_DARK)
		faces.triangle(rings[0][next], rings[0][i], floor_center, WALL_DARK, WALL_BLUE, WALL_DARK)

	if kit:
		pieces.append([faces.mesh(), &"", Transform3D.IDENTITY])
		return
	# Big diagonal rock wedges along the cavern walls
	for i in rim.size():
		var p2 := rim[i]
		var inward := (center_2d - p2).normalized()
		var side := Vector3(-inward.y, 0.0, inward.x)
		var foot := Vector3(p2.x, -22.0, p2.y)
		var top := Vector3(p2.x + inward.x * 5.0, 20.0 + 4.0 * float(i % 3), p2.y + inward.y * 5.0)
		var nose := Vector3(p2.x + inward.x * 7.5, -2.0 + 4.0 * float((i + 1) % 3), p2.y + inward.y * 7.5)
		var c1 := WALL_MID.darkened(0.08 * float(i % 3))
		var c2 := WALL_BLUE
		faces.triangle(foot + side * 5.0, nose, foot - side * 5.0, c2, c1, c2)
		faces.triangle(foot - side * 5.0, nose, top, c2, c1, WALL_HIGH)
		faces.triangle(nose, foot + side * 5.0, top, c1, c2, WALL_HIGH)

	# Distant rock columns rising from deep chasm floor to ceiling (strictly outside walking lines)
	var columns: Array[Array] = [
		[Vector2(-24, -18), 3.2], [Vector2(-24, -62), 3.6], [Vector2(-22, -108), 3.4],
		[Vector2(24, -22), 2.8], [Vector2(56, -54), 3.0], [Vector2(48, -106), 3.4],
		[Vector2(24, -104), 3.2], [Vector2(104, -56), 3.5], [Vector2(104, -106), 3.8],
		[Vector2(52, -154), 4.0], [Vector2(-18, -154), 3.8],
	]
	for idx in columns.size():
		var c2: Vector2 = columns[idx][0]
		var rad: float = columns[idx][1]
		_add_column(faces, c2, rad, -24.0, 36.0, idx)

	# Hanging stalactites: above walking areas stay high (>= 15 m), lower at sides & far away
	var stalactites: Array[Array] = [
		# Sides & foreground flanks
		[Vector3(-23, 33, 6), 3.6, 23.5], [Vector3(22, 33, 4), 3.4, 22.5],
		[Vector3(-24, 34, -22), 4.2, 24.5], [Vector3(25, 34, -24), 3.8, 23.5],
		[Vector3(-25, 34, -54), 4.4, 25.5], [Vector3(-24, 34, -90), 4.0, 24.0],
		# Over chasms & far background
		[Vector3(24, 35, -62), 3.8, 23.5], [Vector3(56, 35, -62), 3.8, 23.5],
		[Vector3(34, 35, -105), 4.5, 25.5], [Vector3(56, 35, -108), 4.6, 24.5],
		[Vector3(104, 34, -64), 4.0, 23.5], [Vector3(105, 34, -112), 4.5, 24.5],
		# Framing the Crystal Gate vista & distant ceiling
		[Vector3(34, 36, -150), 5.0, 26.5], [Vector3(14, 36, -154), 4.8, 26.5],
		[Vector3(-12, 35, -150), 4.6, 25.5], [Vector3(-6, 35, -114), 3.6, 23.0],
		[Vector3(64, 36, -152), 4.8, 25.5], [Vector3(96, 35, -150), 4.2, 24.0],
		# High vault stalactites above shelves (tips >= 15.5 m, always > 12.5 m above walking lines)
		[Vector3(-6, 35, -36), 3.2, 17.5], [Vector3(8, 35, -72), 3.0, 17.0],
		[Vector3(40, 35, -76), 3.2, 17.0], [Vector3(78, 35, -82), 3.4, 17.5],
		[Vector3(78, 35, -124), 3.2, 17.0], [Vector3(16, 35, -126), 3.2, 17.0],
	]
	for idx in stalactites.size():
		var s: Array = stalactites[idx]
		_add_stalactite(faces, s[0], s[1], s[2], idx)

	# Wall ledges at several heights carrying mushrooms and crystals
	var ledges: Array[Array] = [
		[Vector3(-21.5, 2.5, -12), Vector2(6.5, 7.0), "mushroom", AMBER],
		[Vector3(-22.5, 6.2, -38), Vector2(7.0, 8.0), "crystal", VIOLET],
		[Vector3(-22.0, -1.5, -72), Vector2(7.0, 7.5), "mushroom", VIOLET],
		[Vector3(-21.5, 4.5, -96), Vector2(6.5, 7.0), "crystal", CYAN],
		[Vector3(21.5, 4.0, -24), Vector2(6.0, 6.5), "mushroom", CYAN],
		[Vector3(56.0, 5.5, -62), Vector2(7.0, 7.0), "crystal", VIOLET],
		[Vector3(44.0, -1.0, -106), Vector2(8.0, 7.5), "mushroom", AMBER],
		[Vector3(22.0, 5.0, -104), Vector2(7.0, 7.0), "crystal", VIOLET],
		[Vector3(103.5, 5.0, -76), Vector2(7.0, 8.0), "mushroom", CYAN],
		[Vector3(103.0, 0.5, -124), Vector2(7.0, 7.5), "crystal", AMBER],
		[Vector3(-12.0, 5.5, -148), Vector2(7.5, 7.0), "mushroom", AMBER],
		[Vector3(34.0, 6.5, -148), Vector2(8.0, 7.0), "crystal", VIOLET],
	]
	var ledge_glows: Array[Array] = []
	for idx in ledges.size():
		var l: Array = ledges[idx]
		var lpos: Vector3 = l[0]
		var lsize: Vector2 = l[1]
		var kind: String = l[2]
		var col: Color = l[3]
		_add_ledge(faces, lpos, lsize, lpos.y + 25.0, idx)
		if kind == "mushroom":
			mushroom_group(glowing, ledge_glows, lpos, 2.5 + 0.35 * float(idx % 3), col, 700 + idx * 17, 2, true)
		else:
			cluster_pieces(glowing, ledge_glows, lpos, 3.8 + 0.4 * float(idx % 3), col, 900 + idx * 19, 6, 7.5, 0.48)

	# Very large crystal clusters far away on chasm floor & outcrops
	var far_crystals: Array[Array] = [
		[Vector3(-25.0, -9.0, -30.0), 11.5, CYAN],
		[Vector3(21.0, -3.0, -33.5), 5.6, VIOLET],
		[Vector3(24.5, -3.0, -34.0), 4.2, CYAN],
		[Vector3(36.0, -14.0, -108.0), 13.0, VIOLET],
		[Vector3(62.0, -12.0, -105.0), 10.5, AMBER],
		[Vector3(-14.0, -10.0, -112.0), 9.5, VIOLET],
		[Vector3(102.0, -12.0, -42.0), 11.0, CYAN],
		[Vector3(66.0, -11.0, -150.0), 12.0, VIOLET],
	]
	for idx in far_crystals.size():
		var fc: Array = far_crystals[idx]
		cluster_pieces(glowing, ledge_glows, fc[0], fc[1], fc[2], 1200 + idx * 23, 6, 10.0, 0.35)

	var cavern_mesh := paint_glow_pools(faces.mesh(), ledge_glows)
	pieces.append([cavern_mesh, &"", Transform3D.IDENTITY])


## A rock pier that carries a big shelf down to the floor of the cave.
static func pier(pieces: Array[Array], top: Vector3, radius: float) -> void:
	var faces := Kit.Facets.new()
	_add_column(faces, Vector2(top.x, top.z), radius, -24.0, top.y, roundi(top.x + top.z))
	pieces.append([faces.mesh(), &"", Transform3D.IDENTITY])


static func _add_column(faces: Kit.Facets, c2: Vector2, rad: float, y_bot: float, y_top: float, idx: int) -> void:
	const SIDES := 6
	var h_mid := lerpf(y_bot, y_top, 0.5)
	var levels := PackedFloat32Array([y_bot, lerpf(y_bot, h_mid, 0.5), h_mid, lerpf(h_mid, y_top, 0.5), y_top])
	var radii := PackedFloat32Array([rad * 1.45, rad * 0.92, rad * 0.78, rad * 0.96, rad * 1.55])
	var colors := PackedColorArray([WALL_DARK, WALL_BLUE, WALL_MID, WALL_MID, WALL_DARK])
	var rings: Array[PackedVector3Array] = []
	var yaw := float(idx) * 0.7
	for li in levels.size():
		var ring := PackedVector3Array()
		for i in SIDES:
			var ang := yaw + TAU * i / float(SIDES)
			var r := radii[li] * (0.86 + 0.24 * _hash_f(float(i), float(idx), li + 11))
			ring.append(Vector3(c2.x + cos(ang) * r, levels[li], c2.y + sin(ang) * r))
		rings.append(ring)
	for li in levels.size() - 1:
		for i in SIDES:
			var next := (i + 1) % SIDES
			var shade := 0.08 * float((i + idx) % 3 - 1)
			var ca := colors[li].lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
			var cb := colors[li + 1].lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
			faces.triangle(rings[li][i], rings[li][next], rings[li + 1][next], ca, ca, cb)
			faces.triangle(rings[li][i], rings[li + 1][next], rings[li + 1][i], ca, cb, cb)


static func _add_stalactite(faces: Kit.Facets, root: Vector3, rad: float, length: float, idx: int) -> void:
	const SIDES := 6
	var yaw := float(idx) * 0.9
	var r_top := PackedVector3Array()
	var r_mid := PackedVector3Array()
	for i in SIDES:
		var ang := yaw + TAU * i / float(SIDES)
		var jitter := 0.84 + 0.28 * _hash_f(float(i), root.x, idx + 5)
		r_top.append(root + Vector3(cos(ang) * rad * jitter, 0.0, sin(ang) * rad * jitter))
		r_mid.append(root + Vector3(cos(ang) * rad * 0.56 * jitter, -length * 0.45, sin(ang) * rad * 0.56 * jitter))
	var tip := root + Vector3(0.35 * sin(float(idx)), -length, 0.35 * cos(float(idx)))
	for i in SIDES:
		var next := (i + 1) % SIDES
		var shade := 0.10 * float((i + idx) % 3 - 1)
		var c_top := WALL_DARK
		var c_mid := WALL_HIGH.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		var c_tip := WALL_HIGH.lightened(0.08 + maxf(shade, 0.0))
		faces.triangle(r_top[i], r_mid[i], r_mid[next], c_top, c_mid, c_mid)
		faces.triangle(r_top[i], r_mid[next], r_top[next], c_top, c_mid, c_top)
		faces.triangle(r_mid[i], tip, r_mid[next], c_mid, c_tip, c_mid)


static func _add_ledge(faces: Kit.Facets, top: Vector3, size: Vector2, depth: float, idx: int) -> void:
	const SIDES := 7
	var yaw := float(idx) * 0.55
	var r_top := PackedVector3Array()
	var r_lip := PackedVector3Array()
	var r_mid := PackedVector3Array()
	var tip := top + Vector3.DOWN * depth
	for i in SIDES:
		var ang := yaw + TAU * i / float(SIDES)
		var jitter := 0.86 + 0.24 * _hash_f(float(i), top.x, idx + 31)
		var v := Vector3(cos(ang) * size.x * 0.5 * jitter, 0.0, sin(ang) * size.y * 0.5 * jitter)
		r_top.append(top + v)
		r_lip.append(top + v * 0.86 + Vector3.DOWN * (0.9 + 1.3 * _hash_f(float(i), top.z, idx)))
		r_mid.append(top + v * 0.92 + Vector3.DOWN * (depth * 0.44))
	for i in SIDES:
		var next := (i + 1) % SIDES
		var shade := 0.09 * float((i + idx) % 3 - 1)
		var c_edge := Color("574e73").lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		var c_rock := WALL_HIGH.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		var c_mid := WALL_MID.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		faces.triangle(r_top[i], r_lip[i], r_lip[next], c_edge, c_edge, c_edge)
		faces.triangle(r_top[i], r_lip[next], r_top[next], c_edge, c_edge, c_edge)
		faces.triangle(r_lip[i], r_mid[i], r_mid[next], c_rock, c_mid, c_mid)
		faces.triangle(r_lip[i], r_mid[next], r_lip[next], c_rock, c_mid, c_rock)
		faces.triangle(r_mid[i], tip, r_mid[next], c_mid, WALL_DARK, c_mid)
	# Mossy tops, like the ledges of the design.
	var moss := Color("3e8f86")
	for i in range(1, SIDES - 1):
		faces.triangle(r_top[0], r_top[i], r_top[i + 1], moss, moss, moss)


## Broad bright faceted waterfall over a rock lip with cliffs on both sides, foam blocks and shining pool.
static func waterfall(root: Node3D, pieces: Array[Array], glowing: Array[Array]) -> ShaderMaterial:
	var rocks := Kit.Facets.new()
	# Rock cliffs framing both sides of the waterfall (x = 9.5..13.5 and x = 22.0..27.5)
	_add_fall_cliff(rocks, Vector3(11.2, 13.8, -101.5), Vector2(4.2, 5.5), 22.5, 1)
	_add_fall_cliff(rocks, Vector3(24.8, 14.5, -101.0), Vector2(5.4, 5.8), 23.0, 2)
	# Rock lip / ledge behind and under the crest
	_add_ledge(rocks, Vector3(17.8, 11.4, -101.4), Vector2(9.2, 5.0), 19.2, 7)
	# Accent cyan crystal on the upper cliff ridge like in the design
	glowing.append([crystal_mesh(Vector3(24.2, 14.3, -100.6), 0.55, 2.2, CYAN, Vector3(-0.25, 0.0, 0.1)), &"", Transform3D.IDENTITY])
	glowing.append([crystal_mesh(Vector3(25.1, 14.2, -100.2), 0.42, 1.5, VIOLET, Vector3(0.25, 0.0, 0.1)), &"", Transform3D.IDENTITY])
	pieces.append([rocks.mesh(), &"", Transform3D.IDENTITY])

	# Shining pool at the foot (x = 18.0, y = -7.2, z = -90.5) + rocky basin rim
	var pool_center := Vector3(18.0, -7.2, -90.5)
	var pool := Kit.Facets.new()
	var rim_rock := Kit.Facets.new()
	const POOL_SIDES := 20
	for i in POOL_SIDES:
		var ang0 := TAU * i / float(POOL_SIDES)
		var ang1 := TAU * ((i + 1) % POOL_SIDES) / float(POOL_SIDES)
		var r0 := 11.6 + 0.8 * sin(float(i) * 1.9)
		var r1 := 11.6 + 0.8 * sin(float((i + 1) % POOL_SIDES) * 1.9)
		var p0 := pool_center + Vector3(cos(ang0) * r0, 0.0, sin(ang0) * r0 * 1.05)
		var p1 := pool_center + Vector3(cos(ang1) * r1, 0.0, sin(ang1) * r1 * 1.05)
		var mid0 := pool_center.lerp(p0, 0.55)
		var mid1 := pool_center.lerp(p1, 0.55)
		var c_in := CYAN.lerp(Color("a4f9ff"), 0.35)
		var c_mid := Color("1c8c9a")
		var c_out := Color("2e6098")
		pool.triangle(pool_center, mid0, mid1, c_in, c_mid, c_mid)
		pool.triangle(mid0, p0, p1, c_mid, c_out, c_out)
		pool.triangle(mid0, p1, mid1, c_mid, c_out, c_mid)
		# Dark rock basin rim
		var r_out0 := pool_center + Vector3(cos(ang0) * (r0 + 1.6), -0.45, sin(ang0) * (r0 + 1.6) * 1.05)
		var r_out1 := pool_center + Vector3(cos(ang1) * (r1 + 1.6), -0.45, sin(ang1) * (r1 + 1.6) * 1.05)
		var r_top0 := p0 + Vector3.UP * 0.25
		var r_top1 := p1 + Vector3.UP * 0.25
		rim_rock.triangle(r_top0, r_out1, r_top1, WALL_MID, WALL_DARK, WALL_MID)
		rim_rock.triangle(r_top0, r_out0, r_out1, WALL_MID, WALL_DARK, WALL_DARK)
	pieces.append([rim_rock.mesh(), &"", Transform3D.IDENTITY])
	glowing.append([pool.mesh(), &"", Transform3D.IDENTITY])

	# Ripple rings on the pool surface
	for i in 4:
		var r := 1.4 + float(i) * 1.65
		var ripple := Kit.Facets.new()
		for side in 16:
			var a := Vector3(cos(TAU * side / 16.0), 0.0, sin(TAU * side / 16.0))
			var b := Vector3(cos(TAU * (side + 1) / 16.0), 0.0, sin(TAU * (side + 1) / 16.0))
			var p := Vector3(17.8, -7.12, -94.6)
			var c := Color("bdfcff").darkened(0.08 + float(i) * 0.12)
			ripple.triangle(p + a * r, p + b * r, p + b * (r - 0.12), c, c, c)
			ripple.triangle(p + a * r, p + b * (r - 0.12), p + a * (r - 0.12), c, c, c)
		glowing.append([ripple.mesh(), &"", Transform3D.IDENTITY])

	# Faceted foam blocks clustered where the broad waterfall lands
	var foam := Kit.Facets.new()
	for i in 10:
		var fx := 13.8 + float(i) * 0.86 + 0.2 * sin(float(i) * 2.1)
		var fz := -95.6 + 0.65 * cos(float(i) * 1.7)
		var fr := 0.55 + 0.35 * _hash_f(float(i), fx, 5)
		var fh := 0.42 + 0.36 * _hash_f(fz, float(i), 9)
		_add_foam_block(foam, Vector3(fx, -7.25, fz), fr, fh, i)
	glowing.append([foam.mesh(), &"", Transform3D.IDENTITY])

	# Pale facets that stand out of the falling water.
	var facets := Kit.Facets.new()
	for i in 14:
		var x := 14.1 + 7.6 * _hash_f(float(i), 3.0, 21)
		var high := 9.2 - 1.05 * float(i)
		var long := 1.6 + 2.2 * _hash_f(float(i), 7.0, 22)
		var wide := 0.22 + 0.22 * _hash_f(float(i), 9.0, 23)
		var z_at := -98.1 + 2.3 * clampf((9.6 - high) / 16.8, 0.0, 1.0) + 0.35
		var head := Vector3(x, high, z_at - 0.05)
		var foot := Vector3(x + 0.1, high - long, z_at + 2.3 * long / 16.8)
		var nose := Vector3(x + 0.05, high - long * 0.45, z_at + 0.35)
		var pale := Color("d8fbff")
		var blue := Color("62cdee")
		facets.triangle(head, nose, head.lerp(foot, 0.5) - Vector3(wide, 0, 0), pale, pale, blue)
		facets.triangle(head, head.lerp(foot, 0.5) + Vector3(wide, 0, 0), nose, pale, blue, pale)
		facets.triangle(nose, head.lerp(foot, 0.5) - Vector3(wide, 0, 0), foot, pale, blue, blue)
		facets.triangle(nose, foot, head.lerp(foot, 0.5) + Vector3(wide, 0, 0), pale, blue, blue)
	glowing.append([facets.mesh(), &"", Transform3D.IDENTITY])

	# Broad faceted waterfall curtain curving over the rock lip
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STRIPS := 11
	var lip_y := 11.4
	var foot_y := -7.2
	for i in STRIPS:
		var x0 := 13.6 + float(i) * 0.76
		var x1 := x0 + 0.82
		var z_off0 := 0.18 * sin(float(i) * 1.8)
		var z_off1 := 0.18 * sin(float(i + 1) * 1.8)
		var p_back_l := Vector3(x0, lip_y + 0.15, -100.6 + z_off0)
		var p_back_r := Vector3(x1, lip_y + 0.15, -100.6 + z_off1)
		var p_crest_l := Vector3(x0, lip_y - 0.35, -99.1 + z_off0)
		var p_crest_r := Vector3(x1, lip_y - 0.35, -99.1 + z_off1)
		var p_mid_l := Vector3(x0, 9.6, -98.1 + z_off0)
		var p_mid_r := Vector3(x1, 9.6, -98.1 + z_off1)
		var p_bot_l := Vector3(x0 - 0.12, foot_y, -95.8 + z_off0)
		var p_bot_r := Vector3(x1 + 0.12, foot_y, -95.8 + z_off1)
		var phase := float(i % 3) * 0.14
		_append_quad_uv(surface, p_back_l, p_back_r, p_crest_r, p_crest_l, phase, phase + 0.16)
		_append_quad_uv(surface, p_crest_l, p_crest_r, p_mid_r, p_mid_l, phase + 0.16, phase + 0.34)
		_append_quad_uv(surface, p_mid_l, p_mid_r, p_bot_r, p_bot_l, phase + 0.34, 1.34)
	surface.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = WaterShader
	paint.set_shader_parameter("wavelength", 0.32)
	var curtain := MeshInstance3D.new()
	curtain.name = "WaterCurtain"
	curtain.mesh = surface.commit()
	curtain.material_override = paint
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(curtain)
	return paint


static func _append_quad_uv(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, v0: float, v1: float) -> void:
	var verts: Array[Vector3] = [a, b, c, a, c, d]
	var uvs: Array[Vector2] = [Vector2(0.08, v0), Vector2(0.92, v0), Vector2(0.92, v1),
		Vector2(0.08, v0), Vector2(0.92, v1), Vector2(0.08, v1)]
	for j in verts.size():
		surface.set_color(Color.RED)
		surface.set_uv(uvs[j])
		surface.add_vertex(verts[j])


static func _add_fall_cliff(faces: Kit.Facets, top: Vector3, size: Vector2, height: float, idx: int) -> void:
	const SIDES := 6
	var r_top := PackedVector3Array()
	var r_mid := PackedVector3Array()
	var r_bot := PackedVector3Array()
	for i in SIDES:
		var ang := TAU * i / float(SIDES) + float(idx) * 0.4
		var j := 0.85 + 0.25 * _hash_f(float(i), top.x, idx + 41)
		var v := Vector3(cos(ang) * size.x * 0.5 * j, 0.0, sin(ang) * size.y * 0.5 * j)
		r_top.append(top + v)
		r_mid.append(top + v * 1.15 + Vector3.DOWN * (height * 0.45))
		r_bot.append(top + v * 1.35 + Vector3.DOWN * height)
	for i in SIDES:
		var next := (i + 1) % SIDES
		var shade := 0.07 * float((i + idx) % 3 - 1)
		var ct := FALL_ROCK.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		var cm := WALL_HIGH.lightened(maxf(shade, 0.0)).darkened(maxf(-shade, 0.0))
		var cb := WALL_DARK
		faces.triangle(r_top[i], r_mid[i], r_mid[next], ct, cm, cm)
		faces.triangle(r_top[i], r_mid[next], r_top[next], ct, cm, ct)
		faces.triangle(r_mid[i], r_bot[i], r_bot[next], cm, cb, cb)
		faces.triangle(r_mid[i], r_bot[next], r_mid[next], cm, cb, cm)
	for i in range(1, SIDES - 1):
		faces.triangle(r_top[0], r_top[i], r_top[i + 1], FALL_TOP, FALL_TOP, FALL_TOP)


static func _add_foam_block(faces: Kit.Facets, foot: Vector3, rad: float, height: float, idx: int) -> void:
	const SIDES := 5
	var r_bot := PackedVector3Array()
	var r_top := PackedVector3Array()
	var yaw := float(idx) * 1.1
	for i in SIDES:
		var ang := yaw + TAU * i / float(SIDES)
		var j := 0.8 + 0.35 * _hash_f(float(i), foot.x, idx + 3)
		r_bot.append(foot + Vector3(cos(ang) * rad * j, 0.0, sin(ang) * rad * j))
		r_top.append(foot + Vector3(cos(ang) * rad * 0.65 * j, height, sin(ang) * rad * 0.65 * j))
	var c_top := Color("ebffff")
	var c_side := Color("b4f6ff")
	var c_low := Color("7be2f6")
	for i in SIDES:
		var next := (i + 1) % SIDES
		faces.triangle(r_top[i], r_bot[i], r_bot[next], c_side, c_low, c_low)
		faces.triangle(r_top[i], r_bot[next], r_top[next], c_side, c_low, c_side)
	for i in range(1, SIDES - 1):
		faces.triangle(r_top[0], r_top[i], r_top[i + 1], c_top, c_top, c_top)
