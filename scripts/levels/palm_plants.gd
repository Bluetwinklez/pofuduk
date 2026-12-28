extends RefCounted
## Plants, bushes, hibiscus flowers, faceted boulders, and themed bank props for Palm Volcano Island.

const LevelParts := preload("res://scripts/level_parts.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Land := preload("res://scripts/levels/palm_land.gd")

const BUSH_DARK := Color("3b8025")
const BUSH_MID := Color("55a42e")
const BUSH_LIGHT := Color("72c43d")
const HIBISCUS_RED := Color("eb3c28")
const HIBISCUS_TIP := Color("ff6542")
const HIBISCUS_HEART := Color("ffd433")
const WOOD_PLANK := Color("d6803e")
const WOOD_POST := Color("874528")
const ROPE_TINT := Color("f0d290")

static var _bush_mound: ArrayMesh
static var _broad_bush: ArrayMesh
static var _hibiscus_mesh: ArrayMesh
static var _boulder_meshes: Array[ArrayMesh] = []
static var _tiki_mesh: ArrayMesh
static var _shell_meshes: Array[ArrayMesh] = []
static var _flag_meshes: Array[ArrayMesh] = []


## Group of 2 or 3 palms in varied sizes and lean angles.
static func palm_group(parts: LevelParts, spots: Array, with_collision: bool) -> void:
	var tree := Parts.model("desert_palm")
	for entry: Array in spots:
		var foot: Vector3 = entry[0]
		var size: float = entry[1]
		var yaw: float = entry[2]
		var lean: Vector2 = entry[3]
		if with_collision:
			parts.solid_prism(foot + Vector3.UP * 3.6 * size, 0.35, 0.35, 3.6 * size)
		if tree != null:
			var scale_factor := 5.2 * size / maxf(tree.get_aabb().size.y, 0.1)
			parts._look(tree, &"", Parts.at(foot, Vector3.ONE * scale_factor, Vector3(lean.x, yaw, lean.y)))
			parts._cast(Parts.cylinder(0.18, 0.28, 3.4 * size, 5), Parts.at(foot + Vector3.UP * 1.7 * size))
		else:
			parts._look(Parts.cylinder(0.2, 0.36, 3.8 * size, 6), &"wood", Parts.at(foot + Vector3.UP * 1.9 * size))
			parts._look(Parts.ball(1.4 * size, 7), &"leaf", Parts.at(foot + Vector3.UP * 3.9 * size))


## Broad-leaf tropical bush (mound + radiating broad leaves).
static func bush(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	parts._look(_get_broad_bush(), &"", Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0)))


static func bush_mound(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	parts._look(_get_bush_mound(), &"", Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0)))


## Cluster of 2 to 3 red hibiscus flowers with yellow hearts.
static func hibiscus_cluster(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var flower := _get_hibiscus()
	var offsets: Array[Array] = [
		[Vector3(0.0, 0.34, 0.0), 1.3, Vector3(0.35, yaw, 0.1)],
		[Vector3(0.42, 0.22, 0.22), 1.05, Vector3(-0.2, yaw + 1.4, 0.4)],
		[Vector3(-0.36, 0.25, 0.3), 1.1, Vector3(0.4, yaw + 2.8, -0.2)],
	]
	for item: Array in offsets:
		var pos := foot + (item[0] as Vector3).rotated(Vector3.UP, yaw) * size
		var sc: float = float(item[1]) * size
		parts._look(flower, &"", Parts.at(pos, Vector3.ONE * sc, item[2]))


static func fern(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var mesh := Parts.model("forest_fern")
	if mesh != null:
		parts._look(mesh, &"", Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0)))
	else:
		bush(parts, foot, size * 0.7, yaw)


## Group of faceted basalt boulders on land (with optional solid collision where player can walk).
static func boulder_group(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0, solid := true, lava := false) -> void:
	var idx := absi(roundi(foot.x * 3.0 + foot.z * 5.0)) % 3
	var main_mesh := _get_boulder(idx, lava)
	var side_mesh := _get_boulder((idx + 1) % 3, lava)
	if solid:
		parts.solid_prism(foot + Vector3.UP * 1.15 * size, 0.95 * size, 0.9 * size, 1.15 * size)
	parts._look(main_mesh, &"", Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0)))
	parts._cast(Parts.ball(0.75 * size, 6), Parts.at(foot + Vector3.UP * 0.45 * size))
	var off := Vector3(1.15, 0.0, 0.65).rotated(Vector3.UP, yaw) * size
	if solid:
		parts.solid_prism(foot + off + Vector3.UP * 0.65 * size, 0.55 * size, 0.55 * size, 0.65 * size)
	parts._look(side_mesh, &"", Parts.at(foot + off, Vector3.ONE * (size * 0.58), Vector3(0.0, yaw + 1.7, 0.0)))


## Faceted basalt boulder standing in water with a thin soft foam ring around its foot.
static func water_boulder(parts: LevelParts, water_pos: Vector3, radius: float, height: float, yaw := 0.0) -> void:
	var idx := absi(roundi(water_pos.x + water_pos.z)) % 3
	parts._look(
		_get_boulder(idx, false),
		&"",
		Parts.at(water_pos + Vector3.DOWN * 0.35, Vector3(radius, height, radius * 0.92), Vector3(0.0, yaw, 0.0))
	)
	parts._look(Land.water_rock_foam(water_pos, radius * 0.92), &"", Transform3D.IDENTITY)


# --- Bank Variety Props (No New Gameplay) -------------------------------------------------------

## Bank 3: Shallow turquoise lagoon pool with a smooth wooden plank bridge arching over it.
static func lagoon_and_bridge(parts: LevelParts, center: Vector3, rx: float, rz: float, bridge_from: Vector3, bridge_to: Vector3) -> void:
	var out := Kit.Facets.new()
	var sides := 14
	var c_center := Color(Land.WATER_MID, Parts.MODEL_ALPHA)
	var c_edge := Color(Land.WATER_SHALLOW, Parts.MODEL_ALPHA)
	var c_foam := Color(Land.WATER_FOAM, Parts.MODEL_ALPHA)
	var ring_in := PackedVector3Array()
	var ring_foam := PackedVector3Array()
	var ring_stone := PackedVector3Array()
	for i in sides:
		var a := TAU * i / sides
		var wobble := 1.0 + 0.08 * sin(i * 2.3)
		var dir := Vector3(cos(a) * rx * wobble, 0.0, sin(a) * rz * wobble)
		ring_in.append(center + dir * 0.85 + Vector3.UP * 0.028)
		ring_foam.append(center + dir + Vector3.UP * 0.030)
		ring_stone.append(center + dir * 1.12 + Vector3.UP * 0.012)
	var mid_pt := center + Vector3.UP * 0.026
	var stone_c := Color(Land.BASALT_MID, Parts.MODEL_ALPHA)
	for i in sides:
		var nxt := (i + 1) % sides
		out.triangle(mid_pt, ring_in[i], ring_in[nxt], c_center, c_edge, c_edge)
		out.triangle(ring_in[i], ring_foam[i], ring_foam[nxt], c_edge, c_foam, c_foam)
		out.triangle(ring_in[i], ring_foam[nxt], ring_in[nxt], c_edge, c_foam, c_edge)
		out.triangle(ring_foam[i], ring_stone[i], ring_stone[nxt], stone_c, stone_c, stone_c)
		out.triangle(ring_foam[i], ring_stone[nxt], ring_foam[nxt], stone_c, stone_c, stone_c)
	parts._look(out.mesh(), &"", Transform3D.IDENTITY)

	# Small shoreline boulders around the lagoon edges (outside the bridge ends).
	boulder_group(parts, center + Vector3(0.0, 0.0, -rz * 0.95), 0.72, 0.5, true)
	boulder_group(parts, center + Vector3(0.0, 0.0, rz * 0.95), 0.68, 2.2, true)

	# Low wooden plank bridge with solid walkable deck arching gently across the lagoon.
	var span := bridge_from.distance_to(bridge_to)
	var dir_3d := (bridge_to - bridge_from) / maxf(span, 0.01)
	var side_3d := dir_3d.cross(Vector3.UP).normalized()
	var width := 2.6
	var planks := 10
	for i in planks:
		var t := (float(i) + 0.5) / planks
		var arch := 0.28 * sin(PI * t)
		var pos := bridge_from.lerp(bridge_to, t) + Vector3.UP * (arch + 0.04)
		var yaw := atan2(dir_3d.x, dir_3d.z)
		var p_mesh := Land.tint(Parts.box(Vector3(width, 0.14, span / planks - 0.08)), Color(WOOD_PLANK if i % 2 == 0 else "c76f34", Parts.MODEL_ALPHA))
		parts._look(p_mesh, &"", Parts.at(pos, Vector3.ONE, Vector3(0.0, yaw, 0.0)))
	# One hull under the arch: the ends meet the ground, so the player walks up without a step.
	var hull := PackedVector3Array()
	for t: float in [0.0, 0.2, 0.5, 0.8, 1.0]:
		var height := 0.02 if t == 0.0 or t == 1.0 else 0.28 * sin(PI * t) + 0.11
		for edge: float in [-1.0, 1.0]:
			var spot := bridge_from.lerp(bridge_to, t) + side_3d * edge * width * 0.5
			hull.append(spot + Vector3.UP * height - center)
			hull.append(spot + Vector3.DOWN * 0.2 - center)
	var deck := ConvexPolygonShape3D.new()
	deck.points = hull
	parts._add_shape(deck, center)
	for edge: float in [-1.0, 1.0]:
		var last := Vector3.ZERO
		for j in 3:
			var t := float(j) * 0.5
			var arch := 0.28 * sin(PI * t)
			var post_base := bridge_from.lerp(bridge_to, t) + side_3d * edge * (width * 0.5 + 0.12) + Vector3.UP * arch
			parts._look(Land.tint(Parts.box(Vector3(0.22, 1.05, 0.22)), Color(WOOD_POST, Parts.MODEL_ALPHA)), &"", Parts.at(post_base + Vector3.UP * 0.48))
			var rope_top := post_base + Vector3.UP * 0.88
			if j > 0:
				var mid := (last + rope_top) * 0.5 - Vector3.UP * 0.12
				for seg: Array in [[last, mid], [mid, rope_top]]:
					var diff: Vector3 = seg[1] - seg[0]
					parts._look(
						Land.tint(Parts.box(Vector3(0.07, 0.07, diff.length())), Color(ROPE_TINT, Parts.MODEL_ALPHA)),
						&"",
						Transform3D(Basis.looking_at(diff), (seg[0] + seg[1]) * 0.5)
					)
			last = rope_top


## Bank 4: Tiki wooden torch lamp (warm glowing vertex colors, no extra Light3D).
static func tiki_lamp(parts: LevelParts, foot: Vector3, yaw := 0.0, solid := false) -> void:
	if solid:
		parts.solid_prism(foot + Vector3.UP * 1.9, 0.28, 0.28, 1.9)
	parts._look(_get_tiki(), &"", Parts.at(foot, Vector3.ONE, Vector3(0.0, yaw, 0.0)))
	parts._cast(Parts.cylinder(0.16, 0.2, 1.8, 5), Parts.at(foot + Vector3.UP * 0.9))


## Bank 4: Giant tropical shells on the sand.
static func shell(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0, kind := 0) -> void:
	parts._look(_get_shell(kind % 2), &"", Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0)))


## Bank 5: Warm glowing orange-amber lava cracks inlaid flat on the dark basalt field.
static func lava_cracks(parts: LevelParts, y: float, cracks: Array) -> void:
	var out := Kit.Facets.new()
	var c_hot := Color("ffd65a", Parts.MODEL_ALPHA)
	var c_warm := Color("ff6c22", Parts.MODEL_ALPHA)
	var c_crust := Color("7d2d1d", Parts.MODEL_ALPHA)
	for line: PackedVector2Array in cracks:
		for i in range(line.size() - 1):
			var a := Vector3(line[i].x, y + 0.016, line[i].y)
			var b := Vector3(line[i + 1].x, y + 0.016, line[i + 1].y)
			var dir := (b - a).normalized()
			var side := Vector3(-dir.z, 0.0, dir.x)
			var w_in := 0.11 if i == 1 else 0.06
			var w_out := 0.24
			out.triangle(a - side * w_in, b + side * w_in, a + side * w_in, c_hot, c_warm, c_hot)
			out.triangle(a - side * w_in, b - side * w_in, b + side * w_in, c_hot, c_warm, c_warm)
			out.triangle(a - side * w_out, b - side * w_in, a - side * w_in, c_crust, c_warm, c_hot)
			out.triangle(a - side * w_out, b - side * w_out, b - side * w_in, c_crust, c_crust, c_warm)
			out.triangle(a + side * w_in, b + side * w_in, b + side * w_out, c_hot, c_warm, c_crust)
			out.triangle(a + side * w_in, b + side * w_out, a + side * w_out, c_hot, c_crust, c_crust)
	parts._look(out.mesh(), &"", Transform3D.IDENTITY)


## Bank 6: Festive finish flags & pennant bunting strings.
static func festive_flag(parts: LevelParts, foot: Vector3, yaw := 0.0, color_idx := 0, solid := false) -> void:
	if solid:
		parts.solid_prism(foot + Vector3.UP * 2.4, 0.2, 0.2, 2.4)
	parts._look(_get_flag(color_idx % 4), &"", Parts.at(foot, Vector3.ONE, Vector3(0.0, yaw, 0.0)))
	parts._cast(Parts.cylinder(0.08, 0.1, 2.6, 4), Parts.at(foot + Vector3.UP * 1.3))


static func flag_garland(parts: LevelParts, from: Vector3, to: Vector3) -> void:
	var out := Kit.Facets.new()
	var palette: Array[Color] = [
		Color("ff5a45"), Color("ffd438"), Color("28c9c4"), Color("fff2dd"),
	]
	var count := 9
	var rope_c := Color("f0d290", Parts.MODEL_ALPHA)
	var span := from.distance_to(to)
	var dir := (to - from) / maxf(span, 0.01)
	var side := dir.cross(Vector3.UP).normalized() * 0.03
	var prev := from
	for i in range(1, count + 1):
		var t := float(i) / count
		var sag := 0.55 * sin(PI * t)
		var cur := from.lerp(to, t) + Vector3.DOWN * sag
		out.triangle(prev - side, cur + side, prev + side, rope_c, rope_c, rope_c)
		out.triangle(prev - side, cur - side, cur + side, rope_c, rope_c, rope_c)
		if i < count:
			var p_mid := cur.lerp(prev, 0.5)
			var f_a := cur.lerp(prev, 0.2)
			var f_b := cur.lerp(prev, 0.8)
			var tip := p_mid + Vector3.DOWN * 0.42 + side * 1.5
			var fc := Color(palette[i % palette.size()], 0.72)  # sways gently with wind, frozen under Reduce Motion
			out.triangle(f_a, f_b, tip, fc, fc, fc.darkened(0.1))
			out.triangle(f_b, f_a, tip, fc, fc, fc.darkened(0.1))
		prev = cur
	parts._look(out.mesh(), &"", Transform3D.IDENTITY)


# --- Cached Mesh Builders -----------------------------------------------------------------------

static func _get_bush_mound() -> ArrayMesh:
	if _bush_mound == null:
		var pieces: Array[Array] = [
			[Land.tint(Parts.ball(0.62, 5), Color(BUSH_MID, 0.88)), &"", Parts.at(Vector3(0.0, 0.36, 0.0), Vector3(1.15, 0.78, 1.15))],
			[Land.tint(Parts.ball(0.46, 5), Color(BUSH_LIGHT, 0.82)), &"", Parts.at(Vector3(0.38, 0.28, 0.22), Vector3(1.0, 0.75, 1.0))],
			[Land.tint(Parts.ball(0.48, 5), Color(BUSH_DARK, 0.90)), &"", Parts.at(Vector3(-0.34, 0.25, -0.2), Vector3(1.05, 0.72, 1.0))],
		]
		_bush_mound = Parts.merge(pieces)
	return _bush_mound


static func _get_broad_bush() -> ArrayMesh:
	if _broad_bush == null:
		var out := Kit.Facets.new()
		var leaves := 6
		for i in leaves:
			var angle := TAU * i / leaves + 0.3 * (i % 2)
			var lean := 0.55 + 0.16 * (i % 2)
			var length := 0.85 + 0.18 * (i % 3)
			var width := 0.28
			var dir := Vector3(cos(angle), 0.0, sin(angle))
			var side := Vector3(-dir.z, 0.0, dir.x)
			var p0 := dir * 0.08 + Vector3.UP * 0.06
			var p_mid := dir * (length * 0.55) + Vector3.UP * (length * lean * 0.82)
			var p_tip := dir * length + Vector3.UP * (length * lean * 0.48)
			var p_l := p_mid - side * width - Vector3.UP * 0.05
			var p_r := p_mid + side * width - Vector3.UP * 0.05
			var c_base := Color(BUSH_DARK, 0.94)
			var c_mid := Color(BUSH_MID if i % 2 == 0 else BUSH_LIGHT, 0.82)
			var c_tip := Color(BUSH_LIGHT, 0.74)
			# Upper & lower faces so leaves read cleanly from every camera angle.
			out.triangle(p0, p_l, p_mid, c_base, c_mid, c_mid)
			out.triangle(p0, p_mid, p_r, c_base, c_mid, c_mid)
			out.triangle(p_mid, p_l, p_tip, c_mid, c_mid, c_tip)
			out.triangle(p_mid, p_tip, p_r, c_mid, c_tip, c_mid)
			out.triangle(p0, p_mid, p_l, c_base, c_mid, c_mid)
			out.triangle(p0, p_r, p_mid, c_base, c_mid, c_mid)
			out.triangle(p_mid, p_tip, p_l, c_mid, c_tip, c_mid)
			out.triangle(p_mid, p_r, p_tip, c_mid, c_mid, c_tip)
		_broad_bush = Parts.merge([[_get_bush_mound(), &"", Parts.at(Vector3.ZERO, Vector3.ONE * 0.78)], [out.mesh(), &"", Transform3D.IDENTITY]])
	return _broad_bush


static func _get_hibiscus() -> ArrayMesh:
	if _hibiscus_mesh == null:
		var out := Kit.Facets.new()
		var c_base := Color(HIBISCUS_RED, 0.90)
		var c_tip := Color(HIBISCUS_TIP, 0.82)
		var c_heart := Color(HIBISCUS_HEART, 0.92)
		var c_leaf := Color(BUSH_DARK, 0.94)
		var center := Vector3(0.0, 0.08, 0.0)
		# Five broad coral-red petals in a shallow cup.
		for i in 5:
			var a := TAU * i / 5.0
			var a_l := a - 0.52
			var a_r := a + 0.52
			var p_l := Vector3(cos(a_l) * 0.25, 0.19, sin(a_l) * 0.25)
			var p_r := Vector3(cos(a_r) * 0.25, 0.19, sin(a_r) * 0.25)
			var p_tip := Vector3(cos(a) * 0.32, 0.27, sin(a) * 0.32)
			out.triangle(center, p_r, p_l, c_base, c_tip, c_tip)
			out.triangle(p_l, p_r, p_tip, c_tip, c_tip, c_tip)
			out.triangle(center, p_l, p_r, c_base, c_tip, c_tip)
			out.triangle(p_r, p_l, p_tip, c_tip, c_tip, c_tip)
		# Three base green leaves.
		for i in 3:
			var a := TAU * i / 3.0 + 0.4
			var l_l := Vector3(cos(a - 0.35) * 0.24, 0.03, sin(a - 0.35) * 0.24)
			var l_r := Vector3(cos(a + 0.35) * 0.24, 0.03, sin(a + 0.35) * 0.24)
			var l_tip := Vector3(cos(a) * 0.36, 0.06, sin(a) * 0.36)
			out.triangle(Vector3.ZERO, l_r, l_l, c_leaf, c_leaf, c_leaf)
			out.triangle(l_l, l_r, l_tip, c_leaf, c_leaf, c_leaf.lightened(0.1))
		_hibiscus_mesh = Parts.merge([
			[out.mesh(), &"", Transform3D.IDENTITY],
			[Land.tint(Parts.ball(0.2, 4), Color(BUSH_MID, 0.9)), &"", Parts.at(Vector3(0.0, -0.12, 0.0), Vector3(1.2, 0.9, 1.2))],
			[Land.tint(Parts.ball(0.08, 4), c_heart), &"", Parts.at(Vector3(0.0, 0.12, 0.0), Vector3(1.0, 0.85, 1.0))],
			[Land.tint(Parts.cylinder(0.02, 0.03, 0.14, 4), c_heart.lightened(0.15)), &"", Parts.at(Vector3(0.0, 0.19, 0.0))],
		])
	return _hibiscus_mesh


static func _get_boulder(variant: int, lava: bool) -> ArrayMesh:
	var key_offset := 3 if lava else 0
	if _boulder_meshes.is_empty():
		for v in 6:
			var is_lava := v >= 3
			var rng := RandomNumberGenerator.new()
			rng.seed = 3100 + (v % 3) * 77
			var out := Kit.Facets.new()
			var sides := 6
			var r_top := PackedVector3Array()
			var r_mid := PackedVector3Array()
			var r_bot := PackedVector3Array()
			for i in sides:
				var a := TAU * i / sides + rng.randf_range(-0.15, 0.15)
				var rad := rng.randf_range(0.76, 1.12)
				var p := Vector2(cos(a), sin(a)) * rad
				r_top.append(Vector3(p.x * 0.54, 0.92 + rng.randf_range(-0.12, 0.12), p.y * 0.54))
				r_mid.append(Vector3(p.x, 0.45 + rng.randf_range(-0.08, 0.08), p.y))
				r_bot.append(Vector3(p.x * 0.82, -0.15, p.y * 0.82))
			var peak := Vector3(rng.randf_range(-0.1, 0.1), 1.16, rng.randf_range(-0.1, 0.1))
			var c_hi := Color(Land.LAVA_BASE if is_lava else Land.BASALT_TOP, Parts.MODEL_ALPHA)
			var c_mid := Color(Land.LAVA_DARK if is_lava else Land.BASALT_MID, Parts.MODEL_ALPHA)
			var c_lo := Color(Color("261e24") if is_lava else Land.BASALT_LOW, Parts.MODEL_ALPHA)
			for i in sides:
				var nxt := (i + 1) % sides
				var sh := 0.06 if i % 2 == 0 else -0.05
				var ch := c_hi.lightened(sh) if sh > 0.0 else c_hi.darkened(-sh)
				var cm := c_mid.lightened(sh) if sh > 0.0 else c_mid.darkened(-sh)
				out.triangle(peak, r_top[i], r_top[nxt], ch.lightened(0.05), ch, ch)
				out.triangle(r_top[i], r_mid[i], r_mid[nxt], ch, cm, cm)
				out.triangle(r_top[i], r_mid[nxt], r_top[nxt], ch, cm, ch)
				out.triangle(r_mid[i], r_bot[i], r_bot[nxt], cm, c_lo, c_lo)
				out.triangle(r_mid[i], r_bot[nxt], r_mid[nxt], cm, c_lo, cm)
			_boulder_meshes.append(out.mesh())
	return _boulder_meshes[(variant % 3) + key_offset]


static func _get_tiki() -> ArrayMesh:
	if _tiki_mesh == null:
		var pieces: Array[Array] = [
			[Land.tint(Parts.cylinder(0.18, 0.24, 1.55, 6), Color(WOOD_POST, Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 0.77)],
			[Land.tint(Parts.cylinder(0.26, 0.20, 0.36, 6), Color("a85c32", Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 1.65)],
			[Land.tint(Parts.box(Vector3(0.36, 0.44, 0.36)), Color("ff9e36", Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 1.98)],
			[Land.tint(Parts.ball(0.18, 5), Color("ffe869", Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 2.02)],
			[Land.tint(Parts.cylinder(0.04, 0.38, 0.26, 6), Color("6e341e", Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 2.34)],
		]
		_tiki_mesh = Parts.merge(pieces)
	return _tiki_mesh


static func _get_shell(kind: int) -> ArrayMesh:
	if _shell_meshes.is_empty():
		# Kind 0: Scallop shell.
		var out := Kit.Facets.new()
		var c0 := Color("fff0e0", Parts.MODEL_ALPHA)
		var c1 := Color("f7b5a6", Parts.MODEL_ALPHA)
		var hinge := Vector3(0.0, 0.04, 0.24)
		var fan := PackedVector3Array()
		for i in 7:
			var a := lerpf(-1.05, 1.05, float(i) / 6.0)
			fan.append(Vector3(sin(a) * 0.42, 0.14 if i % 2 == 0 else 0.06, 0.22 - cos(a) * 0.46))
		for i in 6:
			out.triangle(hinge, fan[i], fan[i + 1], c1, c0 if i % 2 == 0 else c1, c0 if i % 2 == 1 else c1)
		_shell_meshes.append(out.mesh())
		# Kind 1: Conch spiral shell.
		var conch: Array[Array] = [
			[Land.tint(Parts.cylinder(0.12, 0.26, 0.42, 7), Color("ffdfc4", Parts.MODEL_ALPHA)), &"", Parts.at(Vector3(0.0, 0.14, 0.0), Vector3.ONE, Vector3(1.1, 0.0, 0.0))],
			[Land.tint(Parts.cylinder(0.02, 0.14, 0.28, 6), Color("f59e8b", Parts.MODEL_ALPHA)), &"", Parts.at(Vector3(0.0, 0.24, -0.26), Vector3.ONE, Vector3(1.2, 0.0, 0.0))],
		]
		_shell_meshes.append(Parts.merge(conch))
	return _shell_meshes[kind % 2]


static func _get_flag(idx: int) -> ArrayMesh:
	if _flag_meshes.is_empty():
		var colors: Array[Color] = [
			Color("ff5a45"), Color("ffd438"), Color("28c9c4"), Color("ff80ab"),
		]
		for c in colors:
			var out := Kit.Facets.new()
			var fc := Color(c, 0.72)
			var fc_tip := Color(c.lightened(0.12), 0.62)
			out.triangle(Vector3(0.0, 2.45, 0.0), Vector3(0.0, 1.85, 0.0), Vector3(0.95, 2.15, 0.0), fc, fc, fc_tip)
			out.triangle(Vector3(0.0, 1.85, 0.0), Vector3(0.0, 2.45, 0.0), Vector3(0.95, 2.15, 0.0), fc, fc, fc_tip)
			var pieces: Array[Array] = [
				[Land.tint(Parts.cylinder(0.06, 0.08, 2.55, 6), Color(WOOD_POST, Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 1.27)],
				[Land.tint(Parts.ball(0.11, 5), Color("ffd438", Parts.MODEL_ALPHA)), &"", Parts.at(Vector3.UP * 2.58)],
				[out.mesh(), &"", Transform3D.IDENTITY],
			]
			_flag_meshes.append(Parts.merge(pieces))
	return _flag_meshes[idx % _flag_meshes.size()]


## Low plants, flowers and pebbles beside the sand path, where the camera sees them.
## Nothing here is solid or taller than a knee, so the way and the things on it stay clear.
static func path_side(parts: LevelParts, top: Vector3, curve: PackedVector2Array, index: int) -> void:
	var walked := 2.0
	var k := 0
	for i in range(curve.size() - 1):
		var seg := curve[i + 1] - curve[i]
		var length := seg.length()
		var dir := seg / maxf(length, 0.01)
		while walked < length:
			var side := 1.0 if k % 2 == 0 else -1.0
			var off := 3.6 + 1.9 * absf(sin(k * 2.3 + index))
			var spot := curve[i] + dir * walked + Vector2(-dir.y, dir.x) * side * off
			var foot := Vector3(spot.x, top.y, spot.y)
			walked += 4.2
			k += 1
			if index == 3 and foot.distance_to(top + Vector3(6.0, 0.0, 0.0)) < 6.0:
				continue
			if index == 5:
				_pebble(parts, foot, 0.28 + 0.05 * (k % 3), k * 1.7, true)
				continue
			match k % 4:
				0:
					bush(parts, foot, 0.62, k * 1.3)
					hibiscus_cluster(parts, foot + Vector3(-side * 0.7, 0.0, 0.3), 0.85, k * 0.9)
				1:
					_pebble(parts, foot, 0.36, k * 2.1, false)
					bush_mound(parts, foot + Vector3(side * 0.7, 0.0, 0.4), 0.6, k * 0.7)
				2:
					hibiscus_cluster(parts, foot, 1.0, k * 1.9)
					bush_mound(parts, foot + Vector3(side * 0.6, 0.0, -0.5), 0.55, k)
				_:
					fern(parts, foot, 0.85, k * 1.1)
					_pebble(parts, foot + Vector3(side * 0.8, 0.0, 0.5), 0.34, k * 0.5, false)
		walked -= length


static func _pebble(parts: LevelParts, foot: Vector3, size: float, yaw: float, lava: bool) -> void:
	parts._look(_get_boulder(absi(roundi(yaw * 3.0)) % 3, lava), &"", Parts.at(foot, Vector3(size, size * 0.75, size), Vector3(0.0, yaw, 0.0)))


## Places all beach palms, bushes, hibiscus flowers, shore boulders, and water boulders.
static func decorate_beach(parts: LevelParts) -> void:
	palm_group(parts, [
		[Vector3(-10.6, -0.35, 8.6), 1.22, 0.4, Vector2(0.08, -0.14)],
		[Vector3(-11.8, -0.45, 6.2), 0.88, 1.9, Vector2(-0.10, -0.12)],
		[Vector3(10.2, -0.35, 9.6), 1.18, 2.5, Vector2(0.06, 0.14)],
		[Vector3(11.6, -0.45, 7.2), 0.78, 4.1, Vector2(-0.08, 0.12)],
	], false)
	boulder_group(parts, Vector3(-10.2, -0.55, 7.4), 1.25, 0.4, false)
	boulder_group(parts, Vector3(10.5, -0.55, 8.2), 1.15, 2.1, false)
	bush(parts, Vector3(-7.4, 0.0, 10.6), 1.05, 0.3)
	hibiscus_cluster(parts, Vector3(-6.8, 0.0, 11.4), 1.0, 0.6)
	bush(parts, Vector3(7.0, 0.0, 12.6), 0.95, 2.1)
	hibiscus_cluster(parts, Vector3(6.4, 0.0, 13.0), 0.95, 1.5)
	boulder_group(parts, Vector3(-5.2, 0.0, -3.9), 0.78, 0.8, true)
	bush(parts, Vector3(-5.8, 0.0, -3.2), 0.85, 1.2)
	hibiscus_cluster(parts, Vector3(-4.6, 0.0, -4.3), 0.9, 0.2)
	boulder_group(parts, Vector3(5.3, 0.0, -3.7), 0.82, 2.4, true)
	bush(parts, Vector3(5.9, 0.0, -3.0), 0.85, 2.8)
	hibiscus_cluster(parts, Vector3(4.5, 0.0, -4.2), 0.9, 1.9)

	# Rocks, leaves and flowers that frame the first view, beside the sand and not on the way.
	for spot: Array in [[-6.4, 9.6, 0.78, 0.7], [5.9, 8.4, 0.72, 2.0], [-7.0, 1.2, 0.62, 1.2], [6.4, -0.6, 0.6, 3.0]]:
		var foot := Vector3(spot[0] as float, 0.0, spot[1] as float)
		var size: float = spot[2]
		var yaw: float = spot[3]
		boulder_group(parts, foot, size, yaw, true)
		bush(parts, foot + Vector3(signf(foot.x) * 0.3, 0.0, 1.2), 1.25, yaw)
		hibiscus_cluster(parts, foot + Vector3(-signf(foot.x) * 1.0, 0.0, 0.7), 1.2, yaw + 1.0)
	_pebble(parts, Vector3(-3.8, 0.0, 12.0), 0.3, 0.4, false)
	_pebble(parts, Vector3(3.4, 0.0, 7.2), 0.24, 1.9, false)
	for spot: Vector2 in [Vector2(3.9, 3.6), Vector2(-4.4, -0.8), Vector2(3.6, -2.2)]:
		hibiscus_cluster(parts, Vector3(spot.x, 0.0, spot.y), 0.8, spot.x)

	palm_group(parts, [
		[Vector3(-5.6, 1.2, -12.8), 0.95, 0.8, Vector2(0.06, -0.10)],
		[Vector3(-6.2, 1.2, -14.2), 0.68, 2.2, Vector2(-0.08, -0.14)],
		[Vector3(5.6, 1.2, -12.4), 0.88, 3.4, Vector2(0.05, 0.12)],
		[Vector3(6.0, 1.2, -14.1), 0.64, 5.0, Vector2(-0.06, 0.10)],
	], true)
	bush(parts, Vector3(-4.9, 1.2, -14.6), 0.85, 0.5)
	hibiscus_cluster(parts, Vector3(4.8, 1.2, -14.5), 0.9, 2.3)

	palm_group(parts, [
		[Vector3(21.2, 0.0, -0.6), 1.05, 1.1, Vector2(0.08, 0.10)],
		[Vector3(21.6, 0.0, 5.4), 0.78, 3.2, Vector2(-0.09, 0.12)],
	], true)
	boulder_group(parts, Vector3(17.4, 0.0, 7.6), 0.85, 0.7, true)
	bush(parts, Vector3(19.6, 0.0, 7.2), 1.0, 1.4)
	hibiscus_cluster(parts, Vector3(15.6, 0.0, -1.2), 1.0, 0.3)
	bush(parts, Vector3(16.8, 0.0, -1.8), 0.95, 2.6)

	var beach_rocks: Array[Array] = [
		[Vector3(-9.4, -1.1, 1.8), 1.35, 1.5, 0.4],
		[Vector3(-6.4, -1.1, -9.2), 1.15, 1.3, 1.7],
		[Vector3(6.8, -1.1, -8.8), 1.2, 1.35, 2.9],
		[Vector3(10.8, -1.1, -2.4), 1.1, 1.2, 0.9],
		[Vector3(15.5, -1.1, 10.2), 1.3, 1.4, 2.2],
		[Vector3(-13.2, -1.1, -3.5), 1.55, 1.7, 1.1],
	]
	for wb: Array in beach_rocks:
		water_boulder(parts, wb[0] as Vector3, wb[1] as float, wb[2] as float, wb[3] as float)


## Places distinct plants, boulders, and theme props on each of the seven banks.
static func decorate_bank(parts: LevelParts, top: Vector3, index: int) -> void:
	var y := top.y
	var depth := 20.0 if index == 0 else (34.0 if index == 1 else (52.0 if index == 6 else 36.0))
	path_side(parts, top, Land.bank_curve(top, depth, index), index)
	match index:
		0:
			palm_group(parts, [
				[top + Vector3(-17.5, 0.0, 5.0), 1.18, 0.5, Vector2(0.08, -0.14)],
				[top + Vector3(-19.5, 0.0, 1.5), 0.85, 2.2, Vector2(-0.08, -0.10)],
				[top + Vector3(17.5, 0.0, 4.5), 1.22, 1.4, Vector2(0.09, 0.14)],
				[top + Vector3(19.2, 0.0, -1.5), 0.92, 3.8, Vector2(-0.07, 0.12)],
			], true)
			var spots0: Array[Array] = [
				[-14.5, 3.5, 1.1], [-16.5, -2.5, 1.0], [14.0, 4.0, 1.15],
				[16.5, -3.5, 1.0], [-12.0, -7.2, 0.9], [12.5, -6.8, 0.95],
			]
			for spot: Array in spots0:
				var sx: float = spot[0]
				var sz: float = spot[1]
				var sc: float = spot[2]
				bush(parts, top + Vector3(sx, 0.0, sz), sc, sx)
				hibiscus_cluster(parts, top + Vector3(sx * 0.88, 0.0, sz + 0.9), 1.05, sz)
			hibiscus_cluster(parts, top + Vector3(11.5, 0.0, 1.5), 1.1, 0.8)
			hibiscus_cluster(parts, top + Vector3(-12.5, 0.0, 1.0), 1.1, 2.4)
			boulder_group(parts, top + Vector3(-18.5, 0.0, -4.5), 1.05, 0.6, true)
			boulder_group(parts, top + Vector3(18.0, 0.0, 1.5), 1.0, 2.2, true)
			water_boulder(parts, Vector3(-26.5, -1.1, top.z + 2.0), 1.4, 1.6, 0.5)
			water_boulder(parts, Vector3(26.5, -1.1, top.z - 3.0), 1.3, 1.45, 2.1)

		1:
			palm_group(parts, [
				[top + Vector3(-16.5, 0.0, 9.5), 1.26, 0.7, Vector2(0.08, -0.12)],
				[top + Vector3(-19.5, 0.0, 5.5), 0.92, 2.5, Vector2(-0.10, -0.10)],
				[top + Vector3(-21.0, 0.0, -2.0), 1.15, 1.3, Vector2(0.09, -0.14)],
				[top + Vector3(-20.8, 0.0, -10.5), 0.86, 3.6, Vector2(-0.07, -0.12)],
				[top + Vector3(18.5, 0.0, -12.5), 1.18, 0.9, Vector2(0.08, 0.14)],
			], true)
			var spots1: Array[Array] = [[-18.0, 7.5, 1.0], [-14.0, 8.5, 0.95], [-20.0, 1.5, 1.0], [17.0, -12.5, 1.05], [-9.5, 12.5, 0.9]]
			for spot: Array in spots1:
				var sx: float = spot[0]
				var sz: float = spot[1]
				var sc: float = spot[2]
				bush(parts, top + Vector3(sx, 0.0, sz), sc, sx)
				fern(parts, top + Vector3(sx * 0.92, 0.0, sz - 0.8), 1.0, sz)
			hibiscus_cluster(parts, top + Vector3(-11.5, 0.0, 9.5), 1.0, 1.2)
			hibiscus_cluster(parts, top + Vector3(14.5, 0.0, -11.8), 1.0, 2.7)
			boulder_group(parts, top + Vector3(-19.0, 0.0, 1.5), 1.05, 0.9, true)
			boulder_group(parts, top + Vector3(20.0, 0.0, -11.5), 0.95, 2.4, true)
			parts.call("cascade", Vector3(-25.2, 8.2, -98.0), 2.6, 4.9, PI * 0.36)

		2:
			boulder_group(parts, top + Vector3(-18.5, 0.0, -9.5), 1.3, 0.5, true)
			boulder_group(parts, top + Vector3(-17.0, 0.0, -1.0), 1.15, 1.8, true)
			boulder_group(parts, top + Vector3(16.5, 0.0, 10.5), 1.25, 2.7, true)
			boulder_group(parts, top + Vector3(18.5, 0.0, 1.5), 1.1, 0.9, true)
			boulder_group(parts, top + Vector3(20.0, 0.0, -7.5), 1.0, 3.4, true)
			palm_group(parts, [
				[top + Vector3(-19.5, 0.0, -6.5), 1.15, 0.4, Vector2(0.07, -0.14)],
				[top + Vector3(-16.0, 0.0, -12.5), 0.74, 2.8, Vector2(-0.08, -0.10)],
				[top + Vector3(18.5, 0.0, 7.5), 1.18, 1.6, Vector2(0.08, 0.12)],
				[top + Vector3(15.0, 0.0, 12.2), 0.82, 4.2, Vector2(-0.06, 0.14)],
			], true)
			var spots2: Array[Array] = [[-17.2, -3.5, 1.0], [-14.5, -10.5, 0.9], [16.5, 4.0, 1.0], [18.0, -3.5, 0.95]]
			for spot: Array in spots2:
				var sx: float = spot[0]
				var sz: float = spot[1]
				var sc: float = spot[2]
				fern(parts, top + Vector3(sx, 0.0, sz), 1.15, sx)
				bush_mound(parts, top + Vector3(sx + 0.8, 0.0, sz + 0.5), sc, sz)
			water_boulder(parts, Vector3(-26.0, 7.28, top.z + 2.0), 1.45, 1.6, 0.8)
			water_boulder(parts, Vector3(26.0, 7.28, top.z + 8.0), 1.35, 1.4, 2.5)
			parts.call("cascade", Vector3(24.8, 12.2, -172.0), 2.6, 4.9, -PI * 0.36)

		3:
			lagoon_and_bridge(parts, top + Vector3(6.0, 0.0, 0.0), 3.8, 3.6, top + Vector3(1.8, 0.0, 0.0), top + Vector3(10.2, 0.0, 0.0))
			palm_group(parts, [
				[top + Vector3(-17.5, 0.0, 8.5), 1.2, 0.8, Vector2(0.09, -0.14)],
				[top + Vector3(-19.5, 0.0, 1.5), 0.86, 2.6, Vector2(-0.08, -0.12)],
				[top + Vector3(18.5, 0.0, -10.5), 1.12, 1.9, Vector2(0.08, 0.12)],
			], true)
			var spots3: Array[Array] = [[-15.5, 5.0, 1.0], [-16.0, -3.5, 1.05], [16.5, -11.5, 0.95], [6.0, -4.6, 0.85]]
			for spot: Array in spots3:
				var sx: float = spot[0]
				var sz: float = spot[1]
				var sc: float = spot[2]
				bush(parts, top + Vector3(sx, 0.0, sz), sc, sz)
				hibiscus_cluster(parts, top + Vector3(sx * 0.92, 0.0, sz + 0.6), 0.95, sx)
			boulder_group(parts, top + Vector3(-19.0, 0.0, -3.0), 1.0, 1.2, true)
			water_boulder(parts, Vector3(-26.0, 11.28, top.z - 2.0), 1.35, 1.5, 1.4)

		4:
			var lamps: Array[Array] = [
				[-12.2, 14.5, 0.3], [-19.5, 10.5, 0.8], [-3.5, 10.5, 0.2], [10.5, 3.5, -0.4],
				[10.8, -4.2, -0.8], [12.0, -13.5, -0.2], [19.5, -13.5, -0.7], [-17.5, -11.0, 0.9],
			]
			for lamp_off: Array in lamps:
				tiki_lamp(parts, top + Vector3(lamp_off[0] as float, 0.0, lamp_off[1] as float), lamp_off[2] as float, true)
			for i in 10:
				var sx := -14.5 + (i % 5) * 7.2 + sin(i * 2.1) * 1.4
				var sz := -11.5 + floori(float(i) / 5.0) * 21.0 + cos(i * 1.7) * 1.8
				shell(parts, top + Vector3(sx, 0.0, sz), 0.95 + 0.22 * (i % 3), i * 1.3, i)
			palm_group(parts, [
				[top + Vector3(-18.5, 0.0, 4.0), 1.15, 0.6, Vector2(0.08, -0.14)],
				[top + Vector3(-16.5, 0.0, -12.5), 0.78, 2.9, Vector2(-0.07, -0.10)],
				[top + Vector3(17.5, 0.0, 9.5), 1.2, 1.7, Vector2(0.08, 0.14)],
				[top + Vector3(19.2, 0.0, 3.0), 0.86, 4.1, Vector2(-0.06, 0.12)],
			], true)
			bush(parts, top + Vector3(-17.0, 0.0, 0.0), 1.0, 0.8)
			hibiscus_cluster(parts, top + Vector3(-15.8, 0.0, 1.2), 1.0, 1.5)
			bush(parts, top + Vector3(16.5, 0.0, 6.0), 1.0, 2.1)
			hibiscus_cluster(parts, top + Vector3(15.2, 0.0, 5.2), 1.0, 0.4)
			boulder_group(parts, top + Vector3(18.5, 0.0, -4.5), 1.05, 1.1, true)

		5:
			var cracks: Array[PackedVector2Array] = [
				PackedVector2Array([Vector2(-19.5, top.z + 4.0), Vector2(-15.0, top.z + 1.5), Vector2(-11.5, top.z - 2.0), Vector2(-7.5, top.z - 3.5)]),
				PackedVector2Array([Vector2(-15.0, top.z + 1.5), Vector2(-14.2, top.z + 6.0), Vector2(-16.5, top.z + 9.0)]),
				PackedVector2Array([Vector2(-17.5, top.z - 8.5), Vector2(-13.5, top.z - 10.5), Vector2(-9.0, top.z - 12.5)]),
				PackedVector2Array([Vector2(10.5, top.z + 3.0), Vector2(14.5, top.z + 0.5), Vector2(18.5, top.z - 2.5), Vector2(21.0, top.z - 5.5)]),
				PackedVector2Array([Vector2(14.5, top.z + 0.5), Vector2(16.0, top.z - 5.0), Vector2(14.0, top.z - 9.0)]),
				PackedVector2Array([Vector2(8.5, top.z - 11.5), Vector2(12.5, top.z - 13.0), Vector2(16.0, top.z - 11.0)]),
			]
			cracks.append(PackedVector2Array([Vector2(-7.0, top.z + 12.0), Vector2(-3.5, top.z + 8.5), Vector2(-4.5, top.z + 4.5), Vector2(-2.5, top.z + 2.0)]))
			cracks.append(PackedVector2Array([Vector2(11.0, top.z - 2.0), Vector2(7.5, top.z - 4.0), Vector2(8.0, top.z - 7.5), Vector2(5.5, top.z - 9.0)]))
			cracks.append(PackedVector2Array([Vector2(20.0, top.z + 10.0), Vector2(17.0, top.z + 8.0), Vector2(16.5, top.z + 5.0)]))
			lava_cracks(parts, y, cracks)
			boulder_group(parts, top + Vector3(-18.5, 0.0, 6.5), 1.25, 0.7, true, true)
			boulder_group(parts, top + Vector3(-17.5, 0.0, -7.5), 1.15, 2.3, true, true)
			boulder_group(parts, top + Vector3(17.5, 0.0, -6.5), 1.25, 1.4, true, true)
			boulder_group(parts, top + Vector3(18.5, 0.0, 3.5), 1.05, 3.1, true, true)
			palm_group(parts, [
				[top + Vector3(-20.2, 0.0, -1.5), 0.96, 1.2, Vector2(0.08, -0.14)],
				[top + Vector3(20.0, 0.0, -1.5), 1.02, 4.0, Vector2(-0.07, 0.14)],
			], true)
			fern(parts, top + Vector3(-16.0, 0.0, 2.5), 1.0, 0.6)
			fern(parts, top + Vector3(16.0, 0.0, -2.5), 1.0, 2.1)

		6:
			for i in 5:
				var fz := 20.0 - i * 7.5
				festive_flag(parts, top + Vector3(-7.6, 0.0, fz), 0.25, i, true)
				festive_flag(parts, top + Vector3(7.6, 0.0, fz), -0.25 + PI, i + 1, true)
			flag_garland(parts, top + Vector3(-12.5, 2.6, 12.0), top + Vector3(-6.8, 2.5, -2.0))
			flag_garland(parts, top + Vector3(12.5, 2.6, 12.0), top + Vector3(6.8, 2.5, -2.0))
			palm_group(parts, [
				[top + Vector3(-18.5, 0.0, 12.5), 1.24, 0.5, Vector2(0.08, -0.14)],
				[top + Vector3(-19.8, 0.0, 5.0), 0.88, 2.4, Vector2(-0.07, -0.10)],
				[top + Vector3(18.5, 0.0, 12.0), 1.20, 1.5, Vector2(0.09, 0.14)],
				[top + Vector3(19.6, 0.0, 4.0), 0.90, 3.6, Vector2(-0.06, 0.12)],
			], true)
			var spots6: Array[Array] = [
				[-14.0, 10.0, 1.05], [-15.5, -2.0, 1.0], [14.0, 9.5, 1.05],
				[15.5, -3.5, 1.0], [12.5, -15.5, 0.95], [-9.5, -20.0, 0.9], [9.5, -20.0, 0.95],
			]
			for spot: Array in spots6:
				var sx: float = spot[0]
				var sz: float = spot[1]
				var sc: float = spot[2]
				bush(parts, top + Vector3(sx, 0.0, sz), sc, sx)
				hibiscus_cluster(parts, top + Vector3(sx * 0.90, 0.0, sz + 0.8), 1.05, sz)
			boulder_group(parts, top + Vector3(17.5, 0.0, -14.5), 1.1, 1.8, true)
			boulder_group(parts, top + Vector3(-19.5, 0.0, -19.5), 1.05, 0.7, true)
