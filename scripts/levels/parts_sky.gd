extends "res://scripts/levels/parts_desert.gd"
## Marble courts and the scenery of Noon Keep. Player shapes retain the original dimensions.

# The lantern valley inherits the far-mesh tint bookkeeping and banded rim.
var _tone := Color(0.86, 0.74, 0.70)
var _tones: Array[Color] = []

func _cast(mesh: Mesh, xform: Transform3D) -> void:
	super(mesh, xform)
	_tones.append(_tone)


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
			var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[3]).normalized()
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


const Shapes := preload("res://scripts/levels/parts_meadow.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const Noon := preload("res://scripts/levels/sky_noon.gd")
const CREAM := Color("e0d5bf")
const MARBLE_SHADE := Color("9ea6d2")
const INLAY := Color("315abb")
const PAD_BLUE := Color("4d83cf")
const RIDE_GOLD := Color("f2b632")
const CLOUD_SHADE := Color("a9bedc")
const CLOUD_WHITE := Color("f7fbff")
const GOLD := Color("e8b53a")
const MILL_LOW := Color("825530")
const LANDING := Color("d6ccba")
# Shared with the storm court.
const LILAC := MARBLE_SHADE
const TILE := CREAM
static var SKY_STYLE: Dictionary = Style.ROWS["sky"]

var sky_pad_approaches: Array[PackedVector3Array] = []
var _laid: Array[Vector3] = []
const SLABS: Array[Color] = [Color("cbbd9f"), Color("d2c6ab"), Color("c4b698")]
const ARROW := Color("4b68b4")
const RING_STONE := Color("b9b4c4")
const RING_BLUE := Color("5a74bc")
const LEAF := Color("4f9a55")
const BLOOMS: Array[Color] = [Color("e96f93"), Color("f2eee4"), Color("6b7fe0")]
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


func island(top: Vector3, rx: float, rz: float, _foot := 0.0) -> void:
	var edge := outline(top, rx, rz)
	var rim := PackedVector2Array()
	for spot in edge:
		rim.append(spot + Vector2(top.x, top.z))
	_island_solids(top, edge)
	_look(_court_cap(top, rx, rz, edge, rim), &"", Transform3D.IDENTITY)
	_cloud_belly(top, edge)
	_cast(cylinder(0.94, 0.88, 1.9, SIDES), at(top + Vector3.DOWN * 1.05, Vector3(rx, 1, rz)))


## The solid island in bands that narrow as the drawn keel does: [depth, width] from top to bottom.
func _island_solids(top: Vector3, edge: PackedVector2Array) -> void:
	var bands: Array[Vector2] = [Vector2(0, 1), Vector2(0.8, 1), Vector2(1.45, 1), Vector2(3.4, 0.9), Vector2(4.05, 0.74)]
	for i in range(1, bands.size()):
		var points := PackedVector3Array()
		for band: Vector2 in [bands[i - 1], bands[i]]:
			for spot in edge:
				points.append(Vector3(spot.x * band.y, -band.x, spot.y * band.y))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		_add_shape(shape, top)


## The last ring is level and closed. The shoulders sit below the walking surface.
func _cloud_belly(top: Vector3, edge: PackedVector2Array) -> void:
	var shell := LandKit.Facets.new()
	var levels := PackedFloat32Array([0, 0.5, 1.45, 3.4, 4.05])
	var widths := PackedFloat32Array([1, 0.99, 1.02, 0.9, 0.74])
	var tones: Array[Color] = [CREAM, MARBLE_SHADE, CLOUD_WHITE, CLOUD_SHADE, CLOUD_SHADE]
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for row in levels.size():
		for i in EDGE:
			var scale: float = widths[row]
			if row > 1:
				scale += 0.045 * sin(i * TAU / 6.0 + top.z)
			var spot: Vector2 = edge[i] * scale
			points.append(top + Vector3(spot.x, -levels[row], spot.y))
			colors.append(Color(tones[row], MODEL_ALPHA))
			if row > 0:
				var a := (row - 1) * EDGE + i
				var b := (row - 1) * EDGE + (i + 1) % EDGE
				order.append_array(PackedInt32Array([a, b, b + EDGE, a, b + EDGE, a + EDGE]))
	shell.patch(points, colors, order)
	var last := points.size() - EDGE
	var belly := Color(CLOUD_SHADE, MODEL_ALPHA)
	for i in EDGE:
		shell.triangle(top + Vector3.DOWN * 4.05, points[last + i], points[last + (i + 1) % EDGE],
			belly, belly, belly)
	_look(shell.mesh(), &"", Transform3D.IDENTITY)


func _court_cap(top: Vector3, rx: float, rz: float, edge: PackedVector2Array, rim: PackedVector2Array) -> ArrayMesh:
	var ground := LandKit.Facets.new()
	var rings := clampi(ceili(maxf(rx, rz) / 2.8), 3, 7)
	ground.points.append(top)
	for ring in range(1, rings + 1):
		for offset in edge:
			ground.points.append(top + Vector3(offset.x, 0, offset.y) * (float(ring) / rings))
	for i in EDGE:
		var next := (i + 1) % EDGE
		ground.indices.append_array(PackedInt32Array([0, 1 + next, 1 + i]))
		for ring in range(1, rings):
			var inner := 1 + (ring - 1) * EDGE
			var outer := inner + EDGE
			ground.indices.append_array(PackedInt32Array([inner + i, outer + next, outer + i,
				inner + i, inner + next, outer + next]))
	ground.normals.resize(ground.points.size())
	ground.normals.fill(Vector3.UP)
	ground.colors.resize(ground.points.size())
	ground.colors.fill(CREAM)
	LandKit.paint_ground(ground, rim, PackedVector2Array(), SKY_STYLE)
	return ground.mesh()


## Stone slabs lead onwards, with a small blue arrow head set into every second one.
func pave(top: Vector3, rx: float, rz: float, _keep_clear: Array[Vector3]) -> void:
	var inlay := LandKit.Facets.new()
	for leg: PackedVector3Array in route + sky_pad_approaches:
		if absf(leg[0].y - top.y) > 0.1 or absf(leg[1].y - top.y) > 1.2:
			continue
		var a := Vector3(leg[0].x, top.y, leg[0].z)
		var b := Vector3(leg[1].x, top.y, leg[1].z)
		if a.distance_to(b) < 0.5 or table_reach(a, top, rx, rz) > 1.0 or table_reach(b, top, rx, rz) > 1.0:
			continue
		var along := (b - a).normalized()
		var across := along.cross(Vector3.UP)
		var count := maxi(1, roundi(a.distance_to(b) / 1.7))
		var long := a.distance_to(b) / count * 0.5 - 0.07
		for i in count:
			var mid := a.lerp(b, (i + 0.5) / count)
			if _laid_near(mid):
				continue
			var wide := 1.3
			if maxf(table_reach(mid + across * wide, top, rx, rz), table_reach(mid - across * wide, top, rx, rz)) > 0.97:
				continue
			var turn := _laid.size()
			_laid.append(mid)
			var lift := Vector3.UP * (0.012 + 0.0012 * (turn % 4))
			var corners: Array[Vector3] = []
			for spot: Vector2 in [Vector2(-wide + 0.24, -long), Vector2(wide - 0.24, -long), Vector2(wide, -long + 0.2),
					Vector2(wide, long - 0.2), Vector2(wide - 0.24, long), Vector2(-wide + 0.24, long),
					Vector2(-wide, long - 0.2), Vector2(-wide, -long + 0.2)]:
				corners.append(mid + across * spot.x + along * spot.y + lift)
			_flat(inlay, corners, SLABS[turn % SLABS.size()])
			if turn % 2 == 0:
				var up := mid + lift + Vector3.UP * 0.006
				_flat(inlay, [up + along * 0.38, up + across * 0.44 - along * 0.2, up + along * 0.02], ARROW)
				_flat(inlay, [up + along * 0.38, up + along * 0.02, up - across * 0.44 - along * 0.2], ARROW)
	if not inlay.points.is_empty():
		_look(inlay.mesh(), &"", Transform3D.IDENTITY)


func _laid_near(spot: Vector3) -> bool:
	for other in _laid:
		if other.distance_to(spot) < 1.25:
			return true
	return false


## A flat convex shape on the ground, seen from above.
static func _flat(surface: LandKit.Facets, corners: Array, color: Color) -> void:
	var tone := Color(color, MODEL_ALPHA)
	for i in range(1, corners.size() - 1):
		var a: Vector3 = corners[0]
		var b: Vector3 = corners[i]
		var c: Vector3 = corners[i + 1]
		if (c - a).cross(b - a).y < 0.0:
			surface.triangle(a, c, b, tone, tone, tone)
		else:
			surface.triangle(a, b, c, tone, tone, tone)


## A ring of set stones around a court's middle.
func ring(center: Vector3, radius: float) -> void:
	var surface := LandKit.Facets.new()
	var count := 16
	for i in count:
		var from := TAU * (i + 0.04) / count
		var to := TAU * (i + 0.96) / count
		var near := radius - 0.34
		var lift := center + Vector3.UP * 0.022
		_flat(surface, [lift + Vector3(sin(from), 0, cos(from)) * near, lift + Vector3(sin(from), 0, cos(from)) * radius,
			lift + Vector3(sin(to), 0, cos(to)) * radius, lift + Vector3(sin(to), 0, cos(to)) * near],
			RING_BLUE if i % 4 == 0 else RING_STONE)
	_look(surface.mesh(), &"", Transform3D.IDENTITY)


## A low round flower bed, walked through like grass.
func flower_bed(foot: Vector3, radius: float, turn := 0) -> void:
	paint(cylinder(radius, radius * 1.08, 0.16, 8), Color(LANDING, MODEL_ALPHA), at(foot + Vector3.UP * 0.08))
	paint(cylinder(radius * 0.62, radius * 0.86, 0.14, 8), Color(LEAF, MODEL_ALPHA), at(foot + Vector3.UP * 0.21))
	for i in 7:
		var angle := TAU * i / 6.0 + turn
		var out := radius * (0.55 if i < 6 else 0.0)
		var spot := foot + Vector3(sin(angle) * out, 0.31 if i < 6 else 0.38, cos(angle) * out)
		paint(ball(0.13, 3), Color(BLOOMS[(turn + i / 2) % BLOOMS.size()], MODEL_ALPHA), at(spot, Vector3(1, 0.7, 1)))


## A knee-high stone edging along the rim, with a gap where the way leads on (towards -Z).
func kerb(top: Vector3, rx: float, rz: float) -> void:
	var edge := outline(top, rx, rz)
	for i in EDGE:
		var a: Vector2 = edge[i] * 0.95
		var b: Vector2 = edge[(i + 1) % EDGE] * 0.95
		var mid := (a + b) * 0.5
		if mid.y < 0.0 and absf(mid.x) < 4.5:
			continue
		var span := b - a
		var yaw := -span.angle()
		paint(box(Vector3(span.length() + 0.1, 0.24, 0.34)), Color(LANDING, MODEL_ALPHA),
			at(top + Vector3(mid.x, 0.12, mid.y), Vector3.ONE, Vector3(0, yaw, 0)))
		if i % 2 == 0:
			paint(box(Vector3(0.46, 0.5, 0.46)), Color(CREAM, MODEL_ALPHA), at(top + Vector3(a.x, 0.25, a.y), Vector3.ONE, Vector3(0, yaw, 0)))
			paint(cylinder(0.02, 0.3, 0.22, 4), Color(INLAY, MODEL_ALPHA), at(top + Vector3(a.x, 0.61, a.y), Vector3.ONE, Vector3(0, yaw + PI * 0.25, 0)))


## A cloth hung flat on a tower's face (+Z).
func drape(top: Vector3, width: float, drop: float) -> void:
	paint(box(Vector3(width + 0.24, 0.1, 0.12)), Color(GOLD, MODEL_ALPHA), at(top))
	paint(box(Vector3(width, drop, 0.06)), Color(INLAY, MODEL_ALPHA), at(top + Vector3.DOWN * (drop * 0.5)))
	paint(cylinder(0.02, width * 0.5, 0.4, 4), Color(INLAY, MODEL_ALPHA),
		at(top + Vector3.DOWN * (drop + 0.2), Vector3(1.4, 1, 0.08), Vector3(PI, 0, 0)))
	paint(box(Vector3(width * 0.3, width * 0.3, 0.02)), Color(GOLD, MODEL_ALPHA),
		at(top + Vector3(0, -drop * 0.45, 0.045), Vector3.ONE, Vector3(0, 0, PI * 0.25)))


func _place(id: String, pose: Transform3D, camera := false) -> void:
	var mesh := Noon.model(id)
	_look(mesh, &"", pose)
	if camera:
		camera_mesh(_root, mesh, pose)


func bank(id: String, foot: Vector3, yaw := 0.0, scale := Vector3.ONE) -> void:
	_place("cloud_" + id, at(foot, scale, Vector3(0, yaw, 0)))


## Free-standing towers are beyond the court rims, with their feet in the banks.
func spire(foot: Vector3, roof: String, height: float, lean: float) -> void:
	var pose := at(foot, Vector3(1, height / 9.0, 1), Vector3(0, 0, lean))
	_place("tower", pose, true)
	var tip := pose * (Vector3.UP * 9.0)
	var width := 1.32 if roof == "b" else 1.0
	_place("roof_" + roof, at(tip, Vector3(width, 1, width), Vector3(0, 0, lean)), true)


func arch(foot: Vector3, width: float, height: float) -> void:
	# Keep the vane above the opening in the arrival view.
	var pose := at(foot, Vector3(width, height, 1))
	_place("gate", pose)
	# Below that the solid piers hold the camera; the whole mesh there pulled it onto the animal's back.
	camera_mesh(_root, Noon.model("gate"), pose, foot.y + 12.0)
	for side: float in [-1.0, 1.0]:
		# The pier and what it carries, as drawn; the way between the two stays open.
		var points := PackedVector3Array()
		for point in Noon.model("gate").get_faces():
			if point.x * side > 2.69 and point.y < 7.4:
				points.append(pose * point)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		_add_shape(shape, Vector3.ZERO)
		var base := foot + Vector3(3.8 * width * side, 0, 0)
		var pier := painted(cylinder(1.14, 1.38, 3.0, 10), Color(MARBLE_SHADE, MODEL_ALPHA))
		var support := at(base + Vector3.DOWN * 1.48)
		_look(pier, &"", support)
		camera_mesh(_root, pier, support)
		_cast(box(Vector3(1.9 * width, 6, 1.0)), at(base + Vector3.UP * 3))


func keep_block(foot: Vector3, size: Vector3) -> void:
	stone(foot, size, Color(MARBLE_SHADE, MODEL_ALPHA))
	for y: float in [0.0, size.y - 0.36]:
		paint(box(Vector3(size.x + 0.08, 0.36, size.z + 0.08)), Color(CREAM, MODEL_ALPHA),
			at(foot + Vector3.UP * (y + 0.18)))
	paint(box(Vector3(size.x + 0.035, 0.14, size.z + 0.035)), Color(INLAY, MODEL_ALPHA),
		at(foot + Vector3.UP * (size.y - 0.57)))
	for side in 2:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var depth := size.z if side == 0 else size.x
		_look(_arch_slit(depth * 0.5 + 0.012, 0.37, 1.3), &"",
			Transform3D(turn, foot + Vector3.UP * (size.y - 3.6)))


## Read the storm court's existing floor, porch and two rail shapes directly.
static func storm_mesh(body: StaticBody3D) -> ArrayMesh:
	var pieces: Array[Array] = []
	for node: CollisionShape3D in body.get_children():
		var pose := node.transform
		if node.shape is CylinderShape3D:
			var floor_shape := node.shape as CylinderShape3D
			var radius := floor_shape.radius
			var deck := pose.origin + Vector3.UP * floor_shape.height * 0.5
			pieces.append([painted(cylinder(radius, radius * 0.82, 3, 40), Color(CLOUD_SHADE, MODEL_ALPHA)),
				&"", at(deck + Vector3.DOWN * 1.5)])
			pieces.append([painted(cylinder(radius, radius, 0.46, 40), Color(CREAM, MODEL_ALPHA)),
				&"", at(deck + Vector3.DOWN * 0.23)])
			pieces.append([Noon.model("cloud_a"), &"", at(deck + Vector3(-5, -5.4, -6.5))])
			pieces.append([Noon.model("cloud_b"), &"", at(deck + Vector3(5, -4.6, 7.5))])
			continue
		var slab := node.shape as BoxShape3D
		var size := slab.size
		if size.z > 1.0:
			pieces.append([painted(box(size), Color(CREAM, MODEL_ALPHA)), &"", pose])
			var count := maxi(1, roundi(size.x / 1.7))
			var step := size.x / count
			for i in count:
				var along := Vector3(step * (i + 0.5) - size.x * 0.5, size.y * 0.5 + 0.004, 0)
				pieces.append([painted(box(Vector3(step - 0.14, 0.02, minf(2.6, size.z - 0.5))), Color(SLABS[i % SLABS.size()], MODEL_ALPHA)),
					&"", at(pose.origin + along)])
		else:
			_parapet(pieces, pose.origin + Vector3.DOWN * size.y * 0.5, size)
	return merge(pieces)


static func _parapet(pieces: Array[Array], top: Vector3, size: Vector3) -> void:
	var count := roundi(size.x / 4.0)
	var scale := Vector3(size.x / (4.0 * count), size.y / 0.9, size.z / 0.5)
	for i in count:
		var offset := size.x * ((i + 0.5) / count - 0.5)
		pieces.append([Noon.model("bridge"), &"", at(top + Vector3.RIGHT * offset, scale)])


func rampart(top: Vector3, length: float, width: float) -> void:
	var size := Vector3(length, 1.6, width)
	solid_box(top + Vector3.DOWN * 0.8, size)
	paint(box(Vector3(length, 1.46, width)), Color(MARBLE_SHADE, MODEL_ALPHA), at(top + Vector3.DOWN * 0.87))
	paint(box(Vector3(length, 0.14, width)), Color(CREAM, MODEL_ALPHA), at(top + Vector3.DOWN * 0.07))
	_cast(box(size - Vector3.ONE * 0.05), at(top + Vector3.DOWN * 0.8))
	for side: float in [-1.0, 1.0]:
		var rail := top + Vector3(0, 0.2, side * (width * 0.5 - 0.2))
		solid_box(rail, Vector3(length, 0.4, 0.4))
		_parapet(_pieces, rail + Vector3.DOWN * 0.2, Vector3(length, 0.4, 0.4))
	var walk := LandKit.Facets.new()
	var count := roundi(length / 1.7)
	var step := length / count
	for i in count:
		var mid := top + Vector3(length * 0.5 - step * (i + 0.5), 0.014, 0)
		var corners: Array[Vector3] = []
		for spot: Vector2 in [Vector2(-step * 0.5 + 0.27, -1.3), Vector2(step * 0.5 - 0.27, -1.3), Vector2(step * 0.5 - 0.07, -1.06),
				Vector2(step * 0.5 - 0.07, 1.06), Vector2(step * 0.5 - 0.27, 1.3), Vector2(-step * 0.5 + 0.27, 1.3),
				Vector2(-step * 0.5 + 0.07, 1.06), Vector2(-step * 0.5 + 0.07, -1.06)]:
			corners.append(mid + Vector3(spot.x, 0, spot.y))
		_flat(walk, corners, SLABS[i % SLABS.size()])
		if i % 2 == 0:
			var up := mid + Vector3.UP * 0.006
			_flat(walk, [up + Vector3(-0.38, 0, 0), up + Vector3(0.2, 0, 0.44), up + Vector3(-0.02, 0, 0)], ARROW)
			_flat(walk, [up + Vector3(-0.38, 0, 0), up + Vector3(-0.02, 0, 0), up + Vector3(0.2, 0, -0.44)], ARROW)
	_look(walk.mesh(), &"", Transform3D.IDENTITY)
	var course := LandKit.Facets.new()
	for side: float in [-1.0, 1.0]:
		var edge := top + Vector3(0, -0.18, side * width * 0.5)
		LandKit.edge_course(course, edge + Vector3.LEFT * length * 0.5, edge + Vector3.RIGHT * length * 0.5, SKY_STYLE)
	_look(course.mesh(), &"", Transform3D.IDENTITY)
	bank("a", top + Vector3.DOWN * 6.75, 0.0, Vector3(1.25, 1, 0.68))


func mill_tower(hub: Vector3, top_y: float) -> void:
	var foot := Vector3(hub.x - 4.6, top_y, hub.z)
	var high := top_y - (hub.y - 7.0)
	solid_prism(foot, 2.1, 2.1, high)
	# +Z faces the baskets. The 8.2 m hub stays centred on the original axle.
	var base := foot + Vector3.DOWN * high
	var mill := Noon.model("mill")
	_look(mill, &"", at(base, Vector3(1, 7.0 / 8.2, 1.04), Vector3(0, PI / 2, 0)))
	var crown := high - 7.6
	paint(cylinder(1.93, 1.58, crown, SIDES), Color(LANDING, MODEL_ALPHA),
		at(foot + Vector3.DOWN * (0.52 + crown * 0.5)))
	paint(cylinder(2.1, 2.07, 0.26, SIDES), Color(CREAM, MODEL_ALPHA), at(foot + Vector3.DOWN * 0.13))
	paint(cylinder(2.07, 1.93, 0.26, SIDES), Color(INLAY, MODEL_ALPHA), at(foot + Vector3.DOWN * 0.39))
	_cast(cylinder(1.3, 1.3, high, 8), at(foot + Vector3.DOWN * (high * 0.5 + 0.1)))
	paint(cylinder(1.97, 1.95, 0.16, SIDES), Color(GOLD, MODEL_ALPHA), at(foot + Vector3.DOWN * 0.6))
	for turn: float in [0.0, -PI * 0.5]:
		_look(_arch_slit(1.82, 0.32, 1.0), &"", Transform3D(Basis(Vector3.UP, turn), foot + Vector3.DOWN * 3.0))
	paint(cylinder(0.32, 0.32, 1.9, 8), Color(GOLD, MODEL_ALPHA),
		at(hub + Vector3(-2.5, 0, 0), Vector3.ONE, Vector3(0, 0, PI / 2)))
	bank("c", base + Vector3.DOWN * 3.0, 0.0, Vector3(1.34, 1.0, 1.55))


# --- Moving things ------------------------------------------------------------------------------

## Cloud pad (cloud_pad.gd) of radius 1, the top at y = 0.
static func pad_mesh() -> ArrayMesh:
	var dome := shaded(ball(1.0, 7), CLOUD_SHADE, CLOUD_WHITE)
	var ride: Array[Array] = [
		[painted(cylinder(1.0, 0.83, 0.30, 16), Color(PAD_BLUE, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.15)],
		[far_shaft(0.94, 0.94, 0.05, 16, Color(CLOUD_WHITE, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.023)],
		[far_shaft(0.84, 0.84, 0.05, 16, Color(GOLD, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.018)],
		[far_shaft(0.68, 0.68, 0.05, 16, Color(INLAY, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.013)],
		[far_shaft(0.56, 0.56, 0.05, 16, Color(CLOUD_WHITE, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.008)],
	]
	for i in 5:
		var angle := TAU * i / 5.0
		ride.append([dome, &"", at(Vector3(sin(angle) * 0.49, -0.49, cos(angle) * 0.49),
			Vector3(0.51, 0.31 - 0.04 * (i % 2), 0.51))])
	return merge(ride)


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
	var ride: Array[Array] = [
		[painted(box(size), Color(PAD_BLUE, MODEL_ALPHA)), &"", at(Vector3.DOWN * size.y * 0.5)],
		[painted(box(Vector3(size.x - 0.24, 0.06, size.z - 0.24)), Color(RIDE_GOLD, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.027)],
		[painted(box(Vector3(size.x - 0.53, 0.06, size.z - 0.53)), Color(CREAM, MODEL_ALPHA)), &"", at(Vector3.DOWN * 0.024)],
		[painted(box(Vector3(absf(sail_x) - size.x * 0.5 + 0.1, 0.12, 0.19)), Color(RIDE_GOLD, MODEL_ALPHA)), &"",
			at(Vector3((sail_x - size.x * 0.5) * 0.5, -size.y + 0.02, 0))],
	]
	return merge(ride)


## Four sails around the hub in the plane of Y and Z.
static func sail_mesh(reach: float) -> ArrayMesh:
	var pieces: Array[Array] = [[painted(cylinder(0.75, 0.75, 0.5, 12), GOLD), &"", at(Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI / 2))]]
	for i in 4:
		var turn := Transform3D(Basis(Vector3.RIGHT, i * PI / 2), Vector3.ZERO)
		pieces.append([painted(box(Vector3(0.16, 0.21, reach + 0.2)), Color(MILL_LOW, MODEL_ALPHA)), &"",
			turn * at(Vector3(-0.08, 0, reach * 0.5))])
		pieces.append([painted(box(Vector3(0.12, 0.62, reach - 1.6)), Color(INLAY, MODEL_ALPHA)), &"",
			turn * at(Vector3(-0.28, 0.35, reach * 0.5 + 0.35))])
	return merge(pieces)


## Break lines are inlaid on the existing square deck. Its visual moves with the plate.
static func court_plate(size: float, thickness: float) -> ArrayMesh:
	var piece := painted(box(Vector3(size, thickness, size)), Color(MARBLE_SHADE, MODEL_ALPHA))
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
			var a: Vector2 = fault[i] * size
			var b: Vector2 = fault[i + 1] * size
			var side := (b - a).orthogonal().normalized() * 0.037
			panels.quad(Vector3(a.x - side.x, 0.008, a.y - side.y), Vector3(b.x - side.x, 0.008, b.y - side.y),
				Vector3(b.x + side.x, 0.008, b.y + side.y), Vector3(a.x + side.x, 0.008, a.y + side.y),
				Vector3.UP, Color(Color("45659a"), MODEL_ALPHA))
	var deck := _colored_mesh(panels.verts, panels.normals, panels.colors, PackedInt32Array(range(panels.verts.size())))
	return merge([[piece, &"", at(Vector3.DOWN * thickness * 0.5)], [deck, &"", Transform3D.IDENTITY]])


## Props with original player shapes double as small landing places.
func thing(kind: String, foot: Vector3, size := 1.0, yaw := 0.0) -> void:
	var place := at(foot, Vector3.ONE * size, Vector3(0, yaw, 0))
	match kind:
		"hedge":
			var bounds := Vector3(3.0, 0.9, 0.9)
			solid_box(foot + Vector3.UP * bounds.y * size * 0.5, bounds * size)
			(_body.get_child(-1) as Node3D).rotation.y = yaw
			_cast(box(bounds * size - Vector3.ONE * 0.05), at(foot + Vector3.UP * bounds.y * size * 0.5, Vector3.ONE, Vector3(0, yaw, 0)))
			paint(box(Vector3(2.9, 0.34, 0.82)), Color(MARBLE_SHADE, MODEL_ALPHA), place * at(Vector3.UP * 0.17))
			paint(box(Vector3(3.0, 0.12, 0.9)), Color(CREAM, MODEL_ALPHA), place * at(Vector3.UP * 0.39))
			_look(_hedge_crown(), &"", place)
		"turret":
			solid_prism(foot + Vector3.UP * 4.0 * size, 1.05 * size, 1.05 * size, 4.0 * size)
			_cast(cylinder(0.66, 0.66, 4.05, 8), place * at(Vector3.UP * 2.025))
			# Alternate the old paired landings with open, fluted supports.
			if foot.x > 0.0:
				paint(cylinder(0.77, 1.05, 3.6, 8), Color(MARBLE_SHADE, MODEL_ALPHA), place * at(Vector3.UP * 1.8))
				for i in 4:
					var spoke := Vector3.RIGHT.rotated(Vector3.UP, i * PI * 0.5)
					paint(cylinder(0.16, 0.2, 3.6, 6), Color(CREAM, MODEL_ALPHA),
						place * at(spoke * 0.83 + Vector3.UP * 1.8))
			else:
				paint(cylinder(1.03, 1.05, 3.6, SIDES), Color(LANDING, MODEL_ALPHA), place * at(Vector3.UP * 1.8))
				_look(_arch_slit(1.053, 0.23, 0.94), &"", place * at(Vector3.UP * 1.68))
			paint(cylinder(1.07, 1.07, 0.22, SIDES), Color(CREAM, MODEL_ALPHA), place * at(Vector3.UP * 3.89))
			paint(cylinder(1.065, 1.065, 0.16, SIDES), Color(INLAY, MODEL_ALPHA), place * at(Vector3.UP * 3.68))
		"tree":
			solid_box(foot + Vector3.UP * 1.2 * size, Vector3(0.9, 2.4, 0.9) * size)
			var turn := PI if foot.x > 0.0 else 0.0
			var offset := -0.35 if turn > 0.0 else 0.35
			var planter := place * at(Vector3(offset, 0, 0), Vector3(0.76, 2.4 / 2.6, 0.80), Vector3(0, turn, 0))
			_place("topiary", planter)
			# The stone box of the planter is wider than the trunk's square.
			solid_hulls(Noon.model("topiary"), planter, 0.3, 0.7)
			# The clipped crown covers the original square landing.
			paint(cylinder(0.64, 0.36, 0.25, 8), Color(Color("4fa06a"), MODEL_ALPHA),
				place * at(Vector3.UP * 2.275))
			_cast(ball(0.65, 7), place * at(Vector3.UP * 1.67, Vector3(1, 1.13, 1)))
			_cast(cylinder(0.45, 0.38, 0.5, 6), place * at(Vector3.UP * 0.25))


func banner(foot: Vector3, yaw: float) -> void:
	_place("banner", at(foot, Vector3.ONE, Vector3(0, yaw, 0)), true)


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
			var tint := Color("6283bb") if border else Color("20447b").lerp(Color("6096d4"), point.y / (rise + half))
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
