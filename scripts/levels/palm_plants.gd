extends RefCounted
## Plants, bushes, hibiscus flowers, faceted boulders, and themed bank props for Palm Volcano Island.

const LevelParts := preload("res://scripts/level_parts.gd")
const Parts := preload("res://scripts/level_parts.gd")
const Kit := preload("res://scripts/levels/land_kit.gd")
const Foliage := preload("res://scripts/levels/palm_foliage.gd")
const Land := preload("res://scripts/levels/palm_land.gd")

const BUSH_DARK := Color("194833")
const BUSH_MID := Color("297647")
const BUSH_LIGHT := Color("43905c")
const HIBISCUS_RED := Color("e63e5c")
const HIBISCUS_TIP := Color("f97586")
const HIBISCUS_HEART := Color("f4cd82")
const WOOD_PLANK := Color("b77a43")
const WOOD_POST := Color("874528")
const ROPE_TINT := Color("f0d290")

static var _bush_mound: ArrayMesh
static var _broad_bush: ArrayMesh
static var _hibiscus_mesh: ArrayMesh
static var _light_palm: ArrayMesh
static var _light_bush: ArrayMesh
static var _light_hibiscus: ArrayMesh
static var _boulder_meshes: Array[ArrayMesh] = []
static var _tiki_mesh: ArrayMesh
static var _shell_meshes: Array[ArrayMesh] = []
static var _flag_meshes: Array[ArrayMesh] = []


static func _large(parts: LevelParts, mesh: Mesh, pose: Transform3D) -> void:
	var scenery: Array[Array] = parts.get("scenery")
	scenery.append([mesh, &"", pose])


## Group of 2 or 3 palms in varied sizes and lean angles.
static func palm_group(parts: LevelParts, spots: Array, with_collision: bool) -> void:
	var fallback := Parts.model("desert_palm")
	var near := String((parts.get("_root") as Node).name) == "Beach"
	for entry: Array in spots:
		var foot: Vector3 = entry[0]
		var framing := near and foot.z > 0.0 and absf(foot.x) < 13.0
		var tall := Foliage.plant("tall", fallback) if framing else _get_light_palm()
		var short := Foliage.plant("short", fallback) if framing else _get_light_palm()
		var size: float = entry[1]
		var yaw: float = entry[2]
		var lean: Vector2 = entry[3]
		if with_collision:
			parts.solid_prism(foot + Vector3.UP * 3.6 * size, 0.35, 0.35, 3.6 * size)
		var tree := tall if size >= 0.95 else short
		if not with_collision:
			# The trunk is solid as far as anyone can touch it; it leans as the drawn one does.
			var trunk := CylinderShape3D.new()
			trunk.radius = 0.22
			trunk.height = 3.6 * size
			var up := Basis.from_euler(Vector3(lean.x * 0.7, yaw, lean.y * 0.68))
			parts._add_shape(trunk, foot + up.y * 1.8 * size)
			(parts._body.get_child(-1) as Node3D).basis = up
		if tree != null:
			var height := clampf(size * 8.6, 8.6, 10.6) if size >= 0.95 else 8.2
			var bounds := tree.get_aabb()
			var width := (7.2 if size >= 0.95 else 5.3) / maxf(bounds.size.x, bounds.size.z)
			var scale := Vector3(width, height / bounds.size.y, width)
			var tilt := Vector3(lean.x * 0.7, yaw, lean.y * 0.68)
			var pose := Parts.at(foot, scale, tilt)
			pose.origin.y -= bounds.position.y * scale.y
			_large(parts, tree, pose)
			if with_collision:
				parts._cast(Parts.cylinder(0.18, 0.28, 3.4 * size, 5), Parts.at(foot + Vector3.UP * 1.7 * size))
		else:
			parts._look(Parts.cylinder(0.2, 0.36, 3.8 * size, 6), &"wood", Parts.at(foot + Vector3.UP * 1.9 * size))
			parts._look(Parts.ball(1.4 * size, 7), &"leaf", Parts.at(foot + Vector3.UP * 3.9 * size))


## Broad-leaf tropical bush (mound + radiating broad leaves).
static func bush(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var near := String((parts.get("_root") as Node).name) == "Beach"
	var mesh := Foliage.plant("bush", _get_broad_bush()) if near and foot.z > 5.0 else _get_light_bush()
	var factor := minf(size, 2.6 / maxf(mesh.get_aabb().size.x, mesh.get_aabb().size.z))
	var batch := parts.get("foliage") as Foliage
	batch.add(mesh, Parts.at(foot, Vector3.ONE * factor, Vector3(0.0, yaw, 0.0)))


static func bush_mound(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	parts._look(_get_bush_mound(), &"", Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0)))


## Cluster of 2 to 3 red hibiscus flowers with yellow hearts.
static func hibiscus_cluster(parts: LevelParts, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var batch := parts.get("foliage") as Foliage
	if String((parts.get("_root") as Node).name) != "Beach" or foot.z < 8.0:
		batch.add(_get_light_hibiscus(), Parts.at(foot, Vector3.ONE * size, Vector3(0.0, yaw, 0.0)))
		return
	var flower := Foliage.plant("hibiscus", _get_hibiscus())
	if flower != _hibiscus_mesh:
		var width := maxf(flower.get_aabb().size.x, flower.get_aabb().size.z)
		batch.add(flower, Parts.at(foot, Vector3.ONE * minf(size, 1.55 / width), Vector3(0.0, yaw, 0.0)))
		return
	var offsets: Array[Array] = [
		[Vector3(0.0, 0.34, 0.0), 1.3, Vector3(0.35, yaw, 0.1)],
		[Vector3(0.42, 0.22, 0.22), 1.05, Vector3(-0.2, yaw + 1.4, 0.4)],
		[Vector3(-0.36, 0.25, 0.3), 1.1, Vector3(0.4, yaw + 2.8, -0.2)],
	]
	for item: Array in offsets:
		var pos := foot + (item[0] as Vector3).rotated(Vector3.UP, yaw) * size
		var sc: float = float(item[1]) * size
		batch.add(flower, Parts.at(pos, Vector3.ONE * sc, item[2]))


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
	_rock(parts, main_mesh, foot, size, yaw)
	parts._cast(Parts.ball(0.75 * size, 5), Parts.at(foot + Vector3.UP * 0.45 * size))
	var off := Vector3(1.15, 0.0, 0.65).rotated(Vector3.UP, yaw) * size
	# Beside a way (`solid`) the small rock stops the body too, though it is narrow.
	_rock(parts, side_mesh, foot + off, size * 0.58, yaw + 1.7, solid)


## `small`: stop the body even where the rock is no wider than 1.2 m.
static func _rock(parts: LevelParts, mesh: ArrayMesh, foot: Vector3, radius: float, yaw: float, small := false) -> void:
	var bounds := mesh.get_aabb()
	var width := 2.0 * radius / maxf(bounds.size.x, bounds.size.z)
	var scale := Vector3(width, 1.15 * radius / bounds.size.y, width)
	var pose := Parts.at(foot, scale, Vector3(0.0, yaw, 0.0))
	parts._look(mesh, &"", pose)
	if small or 2.0 * radius > 1.2:
		solid_rock(parts, mesh, pose)


## Collision of the drawn shape of a basalt rock: a hull round each of its stones.
static func solid_rock(parts: LevelParts, mesh: Mesh, pose: Transform3D) -> void:
	parts.solid_hulls(mesh, pose, 0.6)


## Faceted basalt boulder standing in water with a thin soft foam ring around its foot.
static func water_boulder(parts: LevelParts, water_pos: Vector3, radius: float, height: float, yaw := 0.0) -> void:
	var idx := absi(roundi(water_pos.x + water_pos.z)) % 3
	var mesh := _get_boulder(idx, false)
	var bounds := mesh.get_aabb()
	var width := 2.0 * radius / maxf(bounds.size.x, bounds.size.z)
	var scale := Vector3(width, height / bounds.size.y, width)
	var pose := Parts.at(water_pos + Vector3.DOWN * 0.35, scale, Vector3(0.0, yaw, 0.0))
	parts._look(mesh, &"", pose)
	if 2.0 * radius > 1.2:
		solid_rock(parts, mesh, pose)
	parts._look(Land.water_rock_foam(water_pos, radius * 1.12), &"", Transform3D.IDENTITY)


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
		var p_mesh := Land.tint(Parts.box(Vector3(width, 0.14, span / planks - 0.08)), Color(WOOD_PLANK if i % 2 == 0 else "985d3b", Parts.MODEL_ALPHA))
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
			var fc := Color(palette[i % palette.size()], Parts.MODEL_ALPHA)  # sways gently with wind, frozen under Reduce Motion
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
		var calyx := Parts.cylinder(0.18, 0.06, 0.16, 4)
		calyx.cap_top = false
		calyx.cap_bottom = false
		var heart := Parts.cylinder(0.02, 0.08, 0.09, 4)
		heart.cap_bottom = false
		var stamen := Parts.cylinder(0.015, 0.03, 0.13, 3)
		stamen.cap_bottom = false
		_hibiscus_mesh = Parts.merge([
			[out.mesh(), &"", Transform3D.IDENTITY],
			[Land.tint(calyx, Color(BUSH_MID, 0.9)), &"", Parts.at(Vector3(0.0, -0.10, 0.0), Vector3(1.15, 0.9, 1.15))],
			[Land.tint(heart, c_heart), &"", Parts.at(Vector3(0.0, 0.11, 0.0))],
			[Land.tint(stamen, c_heart.lightened(0.15)), &"", Parts.at(Vector3(0.0, 0.18, 0.0))],
		])
	return _hibiscus_mesh


## A folded leaf from `from`, bending over at `mid` to its tip, seen from above and below.
static func _frond(out: Kit.Facets, from: Vector3, mid: Vector3, tip: Vector3, width: float,
		inner: Color, middle: Color, outer: Color) -> void:
	var side := (tip - from).cross(Vector3.UP).normalized() * width
	var left := mid - side + Vector3.DOWN * width * 0.45
	var right := mid + side + Vector3.DOWN * width * 0.45
	for tri: Array in [[from, left, mid, inner, middle, middle], [from, mid, right, inner, middle, middle],
			[left, tip, mid, middle, outer, middle], [mid, tip, right, middle, outer, middle]]:
		out.triangle(tri[0], tri[1], tri[2], tri[3], tri[4], tri[5])
		out.triangle(tri[0], tri[2], tri[1], tri[3], tri[5], tri[4])


## A palm of about a hundred triangles: a ringed, slightly bent trunk and eight fronds.
static func _get_light_palm() -> ArrayMesh:
	if _light_palm == null:
		var out := Kit.Facets.new()
		var bark := Color("8c5a3a", 0.98)
		var ring := Color("6e452c", 0.98)
		for s in 3:
			var low := Vector3(0.09 * s * s, 5.6 / 3.0 * s, 0.0)
			var high := Vector3(0.09 * (s + 1) * (s + 1), 5.6 / 3.0 * (s + 1), 0.0)
			var thick := 0.36 - 0.06 * s
			for i in 4:
				var a := TAU * i / 4.0
				var b := TAU * (i + 1) / 4.0
				var p := low + Vector3(cos(a), 0.0, sin(a)) * thick
				var q := low + Vector3(cos(b), 0.0, sin(b)) * thick
				var u := high + Vector3(cos(a), 0.0, sin(a)) * thick * 0.72
				var v := high + Vector3(cos(b), 0.0, sin(b)) * thick * 0.72
				out.triangle(p, u, q, bark, ring, bark)
				out.triangle(q, u, v, bark, ring, ring)
		var top := Vector3(0.8, 5.6, 0.0)
		for i in 7:
			var a := TAU * i / 7.0 + 0.2
			var dir := Vector3(cos(a), 0.0, sin(a))
			var lift := 0.35 * (i % 2)
			var green := Color("2e9b57") if i % 2 == 0 else Color("3caa55")
			_frond(out, top, top + dir * 1.5 + Vector3.UP * (0.75 + lift), top + dir * 3.0 + Vector3.UP * (lift - 0.55),
					0.55, Color(green.darkened(0.2), 0.9), Color(green, 0.83), Color(green.lightened(0.12), 0.76))
		_light_palm = out.mesh()
	return _light_palm


static func _get_light_bush() -> ArrayMesh:
	if _light_bush == null:
		var out := Kit.Facets.new()
		for i in 5:
			var a := TAU * i / 5.0 + 0.3 * (i % 2)
			var dir := Vector3(cos(a), 0.0, sin(a))
			var high := 0.95 if i % 2 == 0 else 0.6
			_frond(out, Vector3.UP * 0.05, dir * 0.6 + Vector3.UP * high, dir * 1.2 + Vector3.UP * high * 0.5,
					0.48, Color(BUSH_DARK, 0.95), Color(BUSH_MID if i % 2 == 0 else BUSH_LIGHT, 0.88), Color(BUSH_LIGHT.lightened(0.1), 0.82))
		_light_bush = out.mesh()
	return _light_bush


## Three open flowers over four leaves, about fifty triangles.
static func _get_light_hibiscus() -> ArrayMesh:
	if _light_hibiscus == null:
		var out := Kit.Facets.new()
		var red := Color("e23b5a", 0.9)
		var tip := Color("f4607a", 0.84)
		var heart := Color("f7d77e", 0.88)
		var leaf := Color("2b7a45", 0.93)
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			var end := Vector3(cos(a), 0.0, sin(a)) * 0.78 + Vector3.UP * 0.16
			var l := Vector3(cos(a - 0.6), 0.0, sin(a - 0.6)) * 0.4 + Vector3.UP * 0.2
			var r := Vector3(cos(a + 0.6), 0.0, sin(a + 0.6)) * 0.4 + Vector3.UP * 0.2
			out.triangle(Vector3.ZERO, l, end, leaf, leaf, leaf.lightened(0.15))
			out.triangle(Vector3.ZERO, end, r, leaf, leaf.lightened(0.15), leaf)
			out.triangle(Vector3.ZERO, end, l, leaf, leaf.lightened(0.15), leaf)
			out.triangle(Vector3.ZERO, r, end, leaf, leaf, leaf.lightened(0.15))
		for spot: Vector3 in [Vector3(0.0, 0.42, 0.0), Vector3(0.46, 0.3, 0.2), Vector3(-0.3, 0.32, -0.38)]:
			for i in 5:
				var a := TAU * i / 5.0 + spot.x * 3.0
				var l := spot + Vector3(cos(a - 0.62) * 0.31, 0.11, sin(a - 0.62) * 0.31)
				var r := spot + Vector3(cos(a + 0.62) * 0.31, 0.11, sin(a + 0.62) * 0.31)
				out.triangle(spot, l, r, red, tip, tip)
			var top := spot + Vector3.UP * 0.17
			out.triangle(spot + Vector3(-0.06, 0.04, 0.0), top, spot + Vector3(0.06, 0.04, 0.0), heart, heart, heart)
			out.triangle(spot + Vector3(0.06, 0.04, 0.0), top, spot + Vector3(-0.06, 0.04, 0.0), heart, heart, heart)
		_light_hibiscus = out.mesh()
	return _light_hibiscus


static func _get_boulder(variant: int, lava: bool) -> ArrayMesh:
	var key_offset := 3 if lava else 0
	var suffix := "abc".substr(variant % 3, 1)
	var model := Parts.model(("palm_lava_" if lava else "palm_rock_") + suffix)
	if model != null:
		return model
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
				var sh := 0.06 * cos(i * TAU / sides)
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
	var depth := 20.0 if index == 0 else (34.0 if index == 1 else (52.0 if index == 6 else 36.0))
	var rim := Land.merge_convex(Land.bank_shore_pieces(top, depth, index))
	var walked := 2.0
	var k := 0
	for i in range(curve.size() - 1):
		var seg := curve[i + 1] - curve[i]
		var length := seg.length()
		var dir := seg / maxf(length, 0.01)
		while walked < length:
			var side := 1.0 if k % 2 == 0 else -1.0
			var off := 6.6 + 1.25 * absf(sin(k * 2.3 + index))
			var spot := curve[i] + dir * walked + Vector2(-dir.y, dir.x) * side * off
			var foot := Vector3(spot.x, top.y, spot.y)
			walked += 5.8
			k += 1
			if not Geometry2D.is_point_in_polygon(spot, rim) or Land._inside_dist(rim, spot) < 1.1:
				continue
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
	_rock(parts, _get_boulder(absi(roundi(yaw * 3.0)) % 3, lava), foot, size, yaw)


## Places all beach palms, bushes, hibiscus flowers, shore boulders, and water boulders.
static func decorate_beach(parts: LevelParts) -> void:
	var hut := Parts.model("palm_hut")
	if hut != null:
		var scale := 4.8 / maxf(hut.get_aabb().size.x, hut.get_aabb().size.z)
		var foot := Vector3(15.5, 1.05, -5.8)
		_large(parts, hut, Parts.at(foot, Vector3.ONE * scale, Vector3(0, -0.64, 0)))
		_shelf(parts, foot, 4.3, 1.65, Land.SAND_DARK)
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 10.8, -0.65, 4.8)
		_shelf(parts, base, 2.9, 0.85, Land.SAND_DARK)
		palm_group(parts, [[base, 1.0, side * 0.9, Vector2(0.06, side * 0.1)]], false)
		var drift := Parts.model("palm_drift")
		if drift != null:
			parts._look(drift, &"", Parts.at(base + Vector3(0, 0, -1.2), Vector3.ONE * 0.72))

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
	for spot: Array in [[-6.4, 9.6, 0.78, 0.7], [6.7, 6.4, 0.72, 2.0], [-7.0, 1.2, 0.62, 1.2], [6.4, -0.6, 0.6, 3.0]]:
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
		[Vector3(-7.6, 1.2, -12.8), 0.95, 0.8, Vector2(0.06, 0.2)],
		[Vector3(-8.2, 1.2, -14.2), 0.68, 2.2, Vector2(-0.08, 0.22)],
		[Vector3(7.6, 1.2, -12.4), 0.88, 3.4, Vector2(0.05, -0.2)],
		[Vector3(8.2, 1.2, -14.1), 0.64, 5.0, Vector2(-0.06, -0.22)],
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
	var depth := 20.0 if index == 0 else (34.0 if index == 1 else (52.0 if index == 6 else 36.0))
	if index == 5:
		path_side(parts, top, Land.bank_curve(top, depth, index), index)
	if index <= 4:
		_jungle(parts, top, index)
	var side := -1.0 if index % 2 == 0 else 1.0
	var bank := top + Vector3(side * 25.0, -0.15, 0.0)
	_shelf(parts, bank, 3.9, 1.35, Land.LAVA_BASE if index >= 5 else Land.GRASS_EDGE)
	_shelf(parts, bank + Vector3(side * 1.0, 0.65, 0), 2.6, 1.0, Land.BASALT_TOP)
	if index == 3:
		var root := bank + Vector3(side * 1.0, 0.65, 0)
		palm_group(parts, [
			[root, 1.18, 0.8, Vector2(0.07, side * 0.14)],
			[root + Vector3(0, 0, 1.8), 0.86, 2.6, Vector2(-0.08, -side * 0.09)],
			[root + Vector3(-side * 1.5, 0, -1.2), 1.0, 4.2, Vector2(0.06, side * 0.08)],
		], false)
		var log := Parts.model("palm_log")
		if log != null:
			parts._look(log, &"", Parts.at(bank + Vector3(0, 0, 2.7), Vector3.ONE * 0.75))
	match index:
		0:
			palm_group(parts, [
				[top + Vector3(-17.5, 0.0, 5.0), 1.18, 0.5, Vector2(0.08, -0.14)],
				[top + Vector3(-19.5, 0.0, 1.5), 0.85, 2.2, Vector2(-0.08, -0.10)],
				[top + Vector3(17.5, 0.0, 4.5), 1.22, 1.4, Vector2(0.09, 0.14)],
				[top + Vector3(19.2, 0.0, -1.5), 0.92, 3.8, Vector2(-0.07, 0.12)],
			], true)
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


## A flat, irregular crown with a sloping skirt beyond the walkable rim.
static func _shelf(parts: LevelParts, center: Vector3, radius: float, drop: float, tint: Color) -> void:
	var faces := Kit.Facets.new()
	var upper := Color(tint, Parts.MODEL_ALPHA)
	var lower := Color(Land.BASALT_LOW, Parts.MODEL_ALPHA)
	var rim := PackedVector3Array()
	for i in 10:
		var angle := TAU * i / 10.0
		var length := radius * (0.96 + 0.08 * sin(i * 2.3))
		rim.append(Vector3(cos(angle), 0.0, sin(angle)) * length)
	for i in 10:
		var a := center + rim[i]
		var b := center + rim[(i + 1) % 10]
		var c := center + rim[i] * 1.32 + Vector3.DOWN * drop
		var d := center + rim[(i + 1) % 10] * 1.32 + Vector3.DOWN * drop
		faces.triangle(center, a, b, upper, upper, upper)
		faces.triangle(a, c, b, upper, lower, upper)
		faces.triangle(b, c, d, upper, lower, lower)
	_large(parts, faces.mesh(), Transform3D.IDENTITY)


const SKIRT := 9.3


static func landmark(parts: LevelParts, foot: Vector3, factor: float, keep_west := 0.0) -> void:
	var cone := Parts.model("palm_volcano")
	if cone == null:
		var built := Land.build_volcano(Vector3.UP * 4.2)
		cone = built["near"] as ArrayMesh
	if keep_west > 0.0:
		cone = _drawn_in(cone, keep_west)
	var bounds := cone.get_aabb()
	var node := MeshInstance3D.new()
	node.mesh = cone
	node.position = foot - Vector3.UP * bounds.position.y * factor
	node.scale = Vector3.ONE * factor
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts._root.add_child(node)
	if keep_west > 0.0:
		_solid_skirt(parts, cone, node.transform, foot.y + SKIRT)
	_smoke(parts, foot + Vector3.UP * bounds.size.y * factor, factor)


## Where the islands run into the foot of the middle volcano, its flank stops the body. Only up to
## SKIRT over its foot: the camera passes above.
static func _solid_skirt(parts: LevelParts, cone: Mesh, pose: Transform3D, top: float) -> void:
	var faces: PackedVector3Array = pose * cone.get_faces()
	var axis := pose.origin
	var triangles: Array[PackedVector3Array] = []
	for i in range(0, faces.size(), 3):
		var face := faces.slice(i, i + 3)
		var clipped := _clip_skirt(face, Plane(Vector3.UP, top))
		if not clipped.is_empty():
			triangles.append(clipped)
	# A hull for each 30 degrees of the sides toward the islands (+z and -z): one hull round
	# the whole cone would bridge its gullies.
	for turn: int in [-2, -1, 0, 1, 4, 5, 6, 7]:
		var start := TAU * turn / 12.0
		var end := start + TAU / 12.0
		var left := Plane(Vector3(-cos(start), 0, sin(start)), axis)
		var right := Plane(Vector3(cos(end), 0, -sin(end)), axis)
		var points := PackedVector3Array()
		var low := INF
		for triangle in triangles:
			var piece := _clip_skirt(triangle, left)
			if piece.is_empty():
				continue
			for point in _clip_skirt(piece, right):
				points.append(point)
				low = minf(low, point.y)
		points.append(Vector3(axis.x, low, axis.z))
		points.append(Vector3(axis.x, top, axis.z))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		parts._add_shape(shape, Vector3.ZERO)


## Keep the corners below the plane and the cuts where a face crosses it.
static func _clip_skirt(face: PackedVector3Array, plane: Plane) -> PackedVector3Array:
	var out := PackedVector3Array()
	var previous := face[-1]
	var before := plane.distance_to(previous)
	for current in face:
		var after := plane.distance_to(current)
		if (before < 0.0) != (after < 0.0):
			out.append(previous.lerp(current, before / (before - after)))
		if after <= 0.0:
			out.append(current)
		previous = current
		before = after
	return out


## The same cone, broader to the east, its western flank drawn in so that the raft lane stays open.
static func _drawn_in(source: ArrayMesh, keep: float) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		if vertices[i].x > 0.0:
			vertices[i].x *= 1.18
		elif vertices[i].x < -keep:
			# Nothing over the deck of the raft that passes by.
			vertices[i].x = maxf(-keep + (vertices[i].x + keep) * 0.25, -keep - 0.2)
	return Parts._colored_mesh(vertices, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_COLOR], arrays[Mesh.ARRAY_INDEX])


static func _smoke(parts: LevelParts, summit: Vector3, factor: float) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color("fffcf3", 0.92))
	gradient.set_color(1, Color("d4dce4", 0.0))
	gradient.add_point(0.52, Color("e9e9e5", 0.78))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.billboard_keep_scale = true
	paint.albedo_texture = texture
	var card := QuadMesh.new()
	card.material = paint
	card.size = Vector2(13.0, 11.5) * factor
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = card
	batch.instance_count = 3
	for i in 3:
		var center := summit + Vector3(i * 3.2, 3.0 + i * 5.4, 0.0) * factor
		batch.set_instance_transform(i, Parts.at(center, Vector3.ONE * (1.0 + i * 0.18)))
	var plume := MultiMeshInstance3D.new()
	plume.multimesh = batch
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.add_to_group("palm_smoke")
	parts._root.add_child(plume)


## Rounded tree crowns: squashed icospheres with smooth normals, lighter on top, merged into one mesh.
class Crowns:
	const GREENS: Array[Color] = [Color("2f7a40"), Color("398a45"), Color("47994b")]
	static var _points := PackedVector3Array()
	static var _faces := PackedInt32Array()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func add(center: Vector3, radius: float, seed: int) -> void:
		if _points.is_empty():
			_sphere()
		var first := vertices.size()
		var green := GREENS[posmod(seed, 3)]
		var turn := Basis(Vector3.UP, seed * 1.3)
		for i in _points.size():
			var dir := turn * _points[i]
			var lump := 1.0 + 0.13 * sin(i * 2.7 + seed)
			var at := dir * radius * lump * Vector3(1.0, 0.72, 1.0)
			# The open rim hangs down as a skirt, so a raised crown never shows a flat cut.
			if dir.y < 0.1:
				at.y = -radius * 0.6
			vertices.append(center + at)
			normals.append((dir * Vector3(1.0, 1.4, 1.0)).normalized())
			var tone := green.lightened(0.2 * smoothstep(0.1, 1.0, dir.y)).darkened(0.22 * smoothstep(0.0, 0.8, -dir.y))
			colors.append(Color(tone, Parts.MODEL_ALPHA - 0.05 * smoothstep(0.2, 1.0, dir.y)))
		for index in _faces:
			indices.append(first + index)

	func mesh() -> ArrayMesh:
		return Parts._colored_mesh(vertices, normals, colors, indices)

	## One subdivision of an icosahedron, without the faces that only look at the ground.
	static func _sphere() -> void:
		var t := (1.0 + sqrt(5.0)) * 0.5
		var points: Array[Vector3] = []
		for p: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
				Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
				Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
			points.append(p.normalized())
		var halves := {}
		for f: Vector3i in [Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
				Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
				Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
				Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1)]:
			var mid := PackedInt32Array()
			for edge: Vector2i in [Vector2i(f.x, f.y), Vector2i(f.y, f.z), Vector2i(f.z, f.x)]:
				var key := Vector2i(mini(edge.x, edge.y), maxi(edge.x, edge.y))
				if not halves.has(key):
					halves[key] = points.size()
					points.append((points[edge.x] + points[edge.y]).normalized())
				var at: int = halves[key]
				mid.append(at)
			for tri: Vector3i in [Vector3i(f.x, mid[0], mid[2]), Vector3i(f.y, mid[1], mid[0]),
					Vector3i(f.z, mid[2], mid[1]), Vector3i(mid[0], mid[1], mid[2])]:
				var a := points[tri.x]
				var b := points[tri.y]
				var c := points[tri.z]
				if (a.y + b.y + c.y) / 3.0 < -0.05:
					continue
				# Godot's front faces wind clockwise.
				if (b - a).cross(c - a).dot(a + b + c) > 0.0:
					_faces.append_array(PackedInt32Array([tri.x, tri.z, tri.y]))
				else:
					_faces.append_array(PackedInt32Array([tri.x, tri.y, tri.z]))
		for p in points:
			_points.append(p)


## The broad jungle foot of the middle volcano: a sand rim, small palms, then a belt of crowns.
## Nothing reaches the raft lane at x = -16.
static func volcano_foot(parts: LevelParts, foot: Vector3) -> void:
	var base := foot + Vector3.UP * 0.58
	var shore := PackedVector2Array()
	var sand := Kit.Facets.new()
	var tone := Color(Land.SAND_MAIN, Parts.MODEL_ALPHA)
	var wet := Color(Land.SAND_EDGE, Parts.MODEL_ALPHA)
	var rim := PackedVector3Array()
	for i in 28:
		var angle := TAU * i / 28.0
		var reach := 22.5 + 1.3 * sin(i * 2.3)
		var at := base + Vector3(sin(angle), 0.0, cos(angle)) * reach
		at.x = maxf(at.x, -12.6)
		rim.append(at)
		shore.append(Vector2(at.x, at.z))
	parts._look(Land.shore_foam(shore, 3.28, -INF, INF, 0.6), &"", Transform3D.IDENTITY)
	for i in 28:
		var a := rim[i] + Vector3.UP * 0.35
		var b := rim[(i + 1) % 28] + Vector3.UP * 0.35
		var c := a + (a - base) * Vector3(0.06, 0.0, 0.06) + Vector3.DOWN * 1.5
		var d := b + (b - base) * Vector3(0.06, 0.0, 0.06) + Vector3.DOWN * 1.5
		sand.triangle(base + Vector3.UP * 0.35, a, b, tone, tone, tone)
		sand.triangle(a, c, b, tone, wet, tone)
		sand.triangle(b, c, d, tone, wet, wet)
	_large(parts, sand.mesh(), Transform3D.IDENTITY)

	var crowns := Crowns.new()
	for i in 30:
		var angle := TAU * i / 30.0
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		# Only the sides the player sees: front, both flanks.
		if dir.z < -0.55:
			continue
		for ring in 2:
			var radius := (3.3 if ring == 0 else 2.3) + 0.6 * sin(i * 2.2 + ring)
			var out := (16.2 if ring == 0 else 19.2) + 0.7 * sin(i * 3.1)
			var at := base + dir * out + Vector3.UP * (radius * (0.75 if ring == 0 else 0.5) + (1.3 if ring == 0 else 0.2))
			if ring == 0 and i % 3 == 1:
				at.y += 1.6
			at.x = maxf(at.x, -12.2 + radius)
			crowns.add(at, radius, i + ring)
	_large(parts, crowns.mesh(), Transform3D.IDENTITY)
	var spots: Array = []
	for i in 7:
		var angle := (i - 3.0) * 0.36 + 0.07 * sin(i * 4.0)
		var at := base + Vector3(sin(angle), 0.0, cos(angle)) * (20.8 + 0.6 * sin(i * 2.0))
		at.x = maxf(at.x, -11.0)
		spots.append([at, 0.66, angle + i, Vector2(0.05, 0.1 * sin(angle * 2.0 + 1.0))])
	palm_group(parts, spots, false)


## Two rocks with palms standing in the water left and right of the last island.
static func final_frame(parts: LevelParts) -> void:
	for side: float in [-1.0, 1.0]:
		var pos := Vector3(side * 25.5, 19.28, -440.0 + side * 2.0)
		var rock := _get_boulder(0, true)
		var pose := Parts.at(pos - Vector3.UP * 0.6, Vector3(2.1, 1.4, 2.1), Vector3(0, side, 0))
		_large(parts, rock, pose)
		solid_rock(parts, rock, pose)
		parts._look(Land.water_rock_foam(pos, 3.4), &"", Transform3D.IDENTITY)
		var ledge := pos + Vector3.UP * 1.9
		_shelf(parts, ledge, 2.0, 1.6, Land.SAND_MAIN)
		palm_group(parts, [
			[ledge, 1.06, side * 1.2, Vector2(0.05, -side * 0.16)],
			[ledge + Vector3(side * 1.2, 0, -1.1), 0.78, side * 2.3, Vector2(-0.07, -side * 0.18)],
		], false)
		bush(parts, ledge + Vector3(-side * 1.1, 0, 0.8), 1.0, side)


static func cliff_foot(parts: LevelParts, rim: PackedVector2Array, top: Vector3, index: int) -> void:
	if index == 0:
		return
	if index == 6:
		for spot: Array in [[-13.0, 2.4], [-9.6, 1.4], [-6.6, 1.0], [7.2, 1.6], [11.8, 2.2]]:
			var x: float = spot[0]
			var size: float = spot[1]
			var pos := Vector3(x, top.y - 4.72, top.z + 26.0 + Land.TALL_FOOT + 0.4 - absf(x) * 0.1)
			_rock(parts, _get_boulder(roundi(absf(x)) % 3, true), pos - Vector3.UP * 0.3, size, x)
	var edge := Land._even(rim, 5.6)
	for i in edge.size():
		if i % 5 != 0:
			continue
		var p := edge[i]
		if absf(p.x) < 12.5:
			continue
		var level := top.y - (5.1 if index == 1 else 4.72)
		if p.y < top.z - 1.5:
			level = top.y - (25.1 if index == 6 else 0.72)
		# Clear of the piers: the walk to a raft passes beside some of these.
		var pos := _off_way(Vector3(p.x + signf(p.x) * 2.1, level, p.y), _ways(top, PackedVector2Array()), 3.3)
		_rock(parts, _get_boulder(i % 2, true), pos - Vector3.UP * 0.42, 1.7, i * 1.2)
		parts._look(Land.water_rock_foam(pos, 1.9), &"", Transform3D.IDENTITY)


## Where the jungle of a bank must stay clear of: [centre, radius] in the XZ plane.
static func _taken(top: Vector3) -> Array[Vector3]:
	var level: Script = load("res://scripts/levels/level_palm.gd")
	var rules := level.get_script_constant_map()
	var out: Array[Vector3] = []
	for list: Array in [rules["CAGES"], rules["TREASURES"]]:
		for at: Vector3 in list:
			if absf(at.y - top.y) < 0.5:
				out.append(Vector3(at.x, 4.5, at.z))
	for entry: Array in rules["CHECKPOINTS"]:
		var at: Vector3 = entry[0]
		if absf(at.y - top.y) < 0.5:
			out.append(Vector3(at.x, 4.5, at.z))
	for entry: Array in rules["ENEMIES"]:
		var from: Vector3 = entry[0]
		var to: Vector3 = entry[1]
		if absf(from.y - top.y) < 0.5:
			out.append(Vector3(from.x, 4.0, from.z))
			out.append(Vector3(to.x, 4.0, to.z))
	for channel: Array in rules["CHANNELS"]:
		for at: Vector3 in channel:
			if absf(at.y - top.y) < 1.5:
				out.append(Vector3(at.x, 7.5, at.z))
	return out


## The lines the player walks on this bank: the sand curve and the runs of the main path.
static func _ways(top: Vector3, curve: PackedVector2Array) -> Array[PackedVector2Array]:
	var ways: Array[PackedVector2Array] = [curve]
	var level: Script = load("res://scripts/levels/level_palm.gd")
	var path: Array = level.main_path()
	for i in range(1, path.size()):
		var from: Vector3 = path[i - 1][0]
		var to: Vector3 = path[i][0]
		if absf(from.y - top.y) < 0.5 and absf(to.y - top.y) < 0.5 and path[i][1] != "ride":
			ways.append(PackedVector2Array([Vector2(from.x, from.z), Vector2(to.x, to.z)]))
	return ways


static func _room(spot: Vector2, rim: PackedVector2Array, ways: Array[PackedVector2Array], taken: Array[Vector3],
		from_way: float, from_rim: float) -> bool:
	if not Geometry2D.is_point_in_polygon(spot, rim) or Land._inside_dist(rim, spot) < from_rim:
		return false
	for way in ways:
		for i in range(way.size() - 1):
			if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, way[i], way[i + 1])) < from_way:
				return false
	for area in taken:
		if spot.distance_to(Vector2(area.x, area.z)) < area.y:
			return false
	return true


## A solid rock keeps `room` from the lines that are walked.
static func _off_way(at: Vector3, ways: Array[PackedVector2Array], room: float) -> Vector3:
	var spot := Vector2(at.x, at.z)
	for way in ways:
		for i in range(way.size() - 1):
			var near := Geometry2D.get_closest_point_to_segment(spot, way[i], way[i + 1])
			if spot.distance_to(near) < room:
				spot = near + (spot - near).normalized() * room
	return Vector3(spot.x, at.y, spot.y)


## Groups of palms, bushes, flowers, logs and rocks along both sides of the way, at uneven steps,
## and a belt of crowns at the far edges. The ends of the island stay open towards the piers.
static func _jungle(parts: LevelParts, top: Vector3, index: int) -> void:
	var depth := 20.0 if index == 0 else (34.0 if index == 1 else 36.0)
	var rim := Land.merge_convex(Land.bank_shore_pieces(top, depth, index))
	var curve := Land.bank_curve(top, depth, index)
	var ways := _ways(top, curve)
	var taken := _taken(top)
	if index == 3:
		taken.append(Vector3(top.x + 6.0, 7.0, top.z))
	var log := Parts.model("palm_log")
	var palms: Array = []
	var steps: Array[float] = [6.5, 9.0, 7.0, 8.5]
	var k := index
	for side: float in [-1.0, 1.0]:
		var walked := 2.0 if side < 0.0 else 5.5
		var along := 0.0
		for i in range(curve.size() - 1):
			var seg := curve[i + 1] - curve[i]
			var length := seg.length()
			var dir := seg / maxf(length, 0.01)
			var across := Vector2(-dir.y, dir.x) * side
			while walked < along + length:
				var on := curve[i] + dir * (walked - along)
				walked += steps[k % 4]
				k += 1
				for off: float in [6.2 + 1.6 * absf(sin(k * 2.1)), 8.6, 10.8, 5.2]:
					var spot := on + across * off
					if not _room(spot, rim, ways, taken, 4.6, 1.4):
						continue
					var foot := Vector3(spot.x, top.y, spot.y)
					var out := Vector3(across.x, 0.0, across.y)
					var on_side := Vector3(dir.x, 0.0, dir.y)
					var yaw := k * 1.27
					bush(parts, foot, 1.0, yaw)
					bush(parts, foot + on_side * 1.7 + out * 0.6, 0.72, yaw + 2.0)
					hibiscus_cluster(parts, foot - out * 1.1 - on_side * 0.6, 0.95, yaw)
					var palm_at := spot + across * 2.0
					var tall_here := k % 2 == 1 and _room(palm_at, rim, ways, taken, 6.0, 1.0)
					if tall_here:
						palms.append([Vector3(palm_at.x, top.y, palm_at.y), 1.1, yaw, Vector2(0.07, 0.09 * side)])
						var second := spot + across * 1.2 - dir * 2.4
						if k % 4 == 1 and _room(second, rim, ways, taken, 6.0, 1.0):
							palms.append([Vector3(second.x, top.y, second.y), 0.8, yaw + 1.9, Vector2(-0.08, 0.12 * side)])
					match k % 3:
						0:
							if log != null:
								parts._look(log, &"", Parts.at(foot - on_side * 1.9 + out * 0.5, Vector3.ONE * 0.8, Vector3(0, atan2(dir.x, dir.y) + 0.35, 0)))
						1:
							var rock := foot - on_side * 1.8 + out * 0.4
							_rock(parts, _get_boulder(k % 3, false), _off_way(rock, ways, 2.6), 1.15, yaw)
					break
			along += length
	palm_group(parts, palms, false)

	var crowns := Crowns.new()
	var edge := Land._even(rim, 4.4)
	var back := curve[curve.size() - 1]
	var front := curve[0]
	for i in edge.size():
		var p := edge[i]
		# Open towards the pier ahead and behind.
		if (absf(p.y - back.y) < 8.0 and absf(p.x - back.x) < 11.0) or (absf(p.y - front.y) < 6.0 and absf(p.x - front.x) < 11.0):
			continue
		var inward := (top.z - p.y)
		var centre := p + Vector2(-signf(p.x) * 2.4, signf(inward) * 0.6)
		if absf(p.x) < 12.0:
			centre = p + Vector2(0.0, signf(inward) * 2.4)
		if not _room(centre, rim, ways, taken, 7.5, 1.0):
			continue
		var radius := 1.75 + 0.3 * sin(i * 2.4 + index)
		crowns.add(Vector3(centre.x, top.y + radius * 0.55, centre.y), radius, i + index)
		var near := centre + Vector2(-signf(centre.x) * 1.7, 1.3 * sin(i * 1.7))
		if i % 4 == 0 and _room(near, rim, ways, taken, 7.0, 1.0):
			crowns.add(Vector3(near.x, top.y + 0.55, near.y), 1.1, i + index + 1)
		if i % 3 == 0:
			crowns.add(Vector3(centre.x, top.y + radius * 1.4, centre.y + 1.2), radius * 0.72, i + index + 2)
	if not crowns.vertices.is_empty():
		_large(parts, crowns.mesh(), Transform3D.IDENTITY)
