extends "res://scripts/level_parts.gd"
## Building helpers of the meadow only: islands with free shapes, cliffs, bridges, arches, water,
## the great tree. A piece of land is a flat top made of overlapping ovals ("lobes"):
## [height, [[centre x, centre z, x radius, z radius], ...], kind, depth].
## Kinds: "root" hangs in the air and narrows downwards, "wall" stands on other land and has steep
## sides `depth` deep, "slab" is a thick plate with a flat underside, "base" is the rock under a slab.
## The collision is one upright prism per lobe with exactly the outline that is drawn.

const LOBE_SIDES := 13
const SMOOTH: Array[StringName] = [&"wood", &"wood_dark", &"leaf"]
const THICK := 2.2
const EARTH := Color(0.68, 0.49, 0.33)
const EARTH_DARK := Color(0.56, 0.39, 0.29)
const ROCK := Color(0.60, 0.57, 0.62)
const ROCK_DARK := Color(0.45, 0.42, 0.51)
const Kit := preload("res://scripts/levels/land_kit.gd")
const Style := preload("res://scripts/levels/world_style.gd")
const PALETTE: Dictionary = Style.ROWS["meadow"]
const KIT_LAND: bool = Style.V2["meadow"]
## True selects the newer model, false selects the earlier meadow silhouette.
const MEADOW_NEW := {
	"gate": true, "pillars": true, "cottage": true, "well": true,
	"bridges": true, "stones": true, "far": true,
	"log": false, "flag_pole": false, "rock": false, "fence": false,
}

## Colours of the cliffs and of the skirt that hangs over the edge; parts_snow.gd has others.
var earth := EARTH
var earth_dark := EARTH_DARK
var rock := ROCK
var rock_dark := ROCK_DARK
var skirt_light := Color(0.33, 0.58, 0.26)
var skirt_dark := Color(0.24, 0.45, 0.23)

var _stream_section := false

static var _outlines := {}
static var _water: ShaderMaterial
static var _fall: ShaderMaterial
static var _puff: ArrayMesh
static var _bark: ArrayMesh
static var _meadow_flowers: Array[ArrayMesh] = []
static var _old_props: Dictionary[String, ArrayMesh] = {}


func _init(parent: Node3D, section_name: String) -> void:
	super(parent, section_name)


## Wood and leaves stay smooth: without this the world shader draws rock cracks on them.
func _look(mesh: Mesh, key: StringName, xform: Transform3D) -> void:
	if key in SMOOTH:
		super(smooth(merge([[mesh, key, Transform3D.IDENTITY]])), &"", xform)
	else:
		super(mesh, key, xform)


## The same merged mesh with colours that the world shader leaves plain.
static func smooth(mesh: ArrayMesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		colors[i].a = MODEL_ALPHA
	return _colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], colors, arrays[Mesh.ARRAY_INDEX])


func prop(model_name: String, xform: Transform3D) -> bool:
	if model_name == "log" and not MEADOW_NEW["log"]:
		_look(old_meadow_prop("log"), &"", xform)
		_cast(cylinder(0.22, 0.24, 1.67, 6), xform * at(Vector3.UP * 0.16, Vector3.ONE, Vector3(0, 0, PI * 0.5)))
		return true
	return super(model_name, xform)


func front_fence(pose: Transform3D) -> void:
	if MEADOW_NEW["fence"]:
		prop("fence", pose)
		return
	_look(old_meadow_prop("fence"), &"", pose)
	var shadow := model("fence")
	if shadow != null:
		_cast(shadow, pose)


# The section owns the merged visual. Only the tall parts need a camera surface.
func stream_prop(kind: String, pose: Transform3D, camera_from := INF) -> bool:
	var mesh := model("stream_" + kind)
	if mesh == null:
		return false
	_look(mesh, &"", pose)
	if camera_from < INF:
		camera_mesh(_root, mesh, pose, camera_from)
	return true


func stream_tree(foot: Vector3, size: float) -> void:
	solid_box(foot + Vector3.UP * 1.1 * size, Vector3(0.5, 2.2, 0.5) * size)
	if KIT_LAND:
		var kind := "oak"
		# Right of the raft's flag a tall poplar hid the way on.
		if is_equal_approx(foot.x, 48.0) and is_equal_approx(foot.z, -122.0):
			size *= 0.68
		elif foot.y >= 8.4 or is_equal_approx(foot.z, -18.0):
			kind = "poplar"
		elif foot.x < -6.0 and foot.z > -16.0:
			kind = "apple"
		var tree_scale := Vector3.ONE * size
		if kind == "apple":
			tree_scale.y *= 1.25
		var pose := at(foot, tree_scale, Vector3(0, foot.x * 0.41, 0))
		if stream_prop(kind, pose, foot.y + 1.6):
			_cast(cylinder(0.65, 0.32, 3.6, 6), at(foot + Vector3.UP * 1.8 * size, tree_scale))
			return
	tree_visual(foot, size)


func stream_banks(key: String) -> void:
	match key:
		"start":
			stream_prop("awning", at(Vector3(-7.3, 0, 6.7), Vector3.ONE * 0.88), 0.0)
			stream_house("b", Vector3(-10.2, 0, -2.5), 0.9)
			stream_prop("stones", at(Vector3(3.2, -0.32, 6.2), Vector3.ONE * 0.8))
			stream_prop("poppies", at(Vector3(2.25, 0, 4.7)))
			stream_prop("poppies", at(Vector3(2.7, 0, 4.1), Vector3.ONE * 0.66))
		"mill":
			stream_house("b", Vector3(-11.0, 2.4, -43.2))
			stream_house("a", Vector3(-12.0, 2.4, -56.4))
			stream_house("b", Vector3(-15.1, 2.4, -51.0), 0.0, 0.84)
			stream_prop("stones", at(Vector3(-5.9, 2.25, -60.6), Vector3.ONE * 0.6))
		"high":
			for x: float in [-15.3, -12.5, -9.6]:
				var pos := Vector3(x, 8.4, -113.7)
				var size := 0.93 + 0.12 * sin(x)
				solid_box(pos + Vector3.UP * 1.1 * size, Vector3(0.5, 2.2, 0.5) * size)
				stream_prop("poplar", at(pos, Vector3.ONE * size), 8.4)
		"tree":
			stream_prop("poppies", at(Vector3(40.4, 13.4, -174.5)))
			stream_prop("bush", at(Vector3(45.2, 13.4, -176.5), Vector3(0.8, 0.72, 0.8)))


## A cottage of the stream as drawn: walls at the size of the plinth, the roof above them.
func stream_house(kind: String, foot: Vector3, yaw := 0.0, size := 1.0) -> void:
	if not stream_prop("cottage_" + kind, at(foot, Vector3.ONE * size, Vector3(0, yaw, 0)), foot.y):
		return
	var wide := kind == "a"
	var walls := (Vector3(4.28, 4.6, 3.56) if wide else Vector3(3.48, 3.58, 3.04)) * size
	solid_turned(foot + Vector3.UP * walls.y * 0.5, walls, yaw)
	var half := (Vector2(2.5, 2.0) if wide else Vector2(2.0, 1.8)) * size
	var eaves := (2.12 if wide else 1.76) * size
	var ridge := (4.88 if wide else 3.84) * size
	var points := PackedVector3Array()
	for z: float in [-half.y, half.y]:
		points.append_array(PackedVector3Array([Vector3(-half.x, eaves, z), Vector3(half.x, eaves, z), Vector3(0, ridge, z)]))
	var roof := ConvexPolygonShape3D.new()
	roof.points = points
	_add_shape(roof, foot)
	(_body.get_child(_body.get_child_count() - 1) as Node3D).rotation.y = yaw


## The stones of the stream are solid in their own shapes, not as a drum round them.
func boulder(foot: Vector3, radius: float, height: float) -> void:
	var mesh := model("stream_stones") if _stream_section else null
	if mesh == null:
		super(foot, radius, height)
		return
	boulder_visual(foot, radius, height)
	# A little inside the drawing, as the sloping sides lean away from a body beside them.
	solid_hulls(mesh, at(foot, Vector3(radius * 0.94 / 1.23, height / 0.88, radius * 0.94 / 0.73)))


func boulder_visual(foot: Vector3, radius: float, height: float) -> void:
	# This comparison is for the large rock on the starting meadow.
	if _stream_section:
		var stone_scale := Vector3(radius / 1.23, height / 0.88, radius / 0.73)
		if stream_prop("stones", at(foot, stone_scale), foot.y):
			_cast(ball(0.7, 6), at(foot + Vector3.UP * height * 0.4, Vector3(radius, height * 0.65, radius)))
			return
	if MEADOW_NEW["rock"] or not is_zero_approx(foot.y):
		super(foot, radius, height)
		return
	var turn := absi(roundi(foot.x) + roundi(foot.z))
	var pose := at(foot, Vector3(radius, height, radius), Vector3(0, turn * 1.3, 0))
	var mesh := old_meadow_prop("rock_a" if turn % 2 == 0 else "rock_b")
	_look(mesh, &"", pose)
	_cast(ball(0.6, 7), pose.translated_local(Vector3.UP * 0.25))


## Use the original models when present. The packaged meadow draws the same features with the
## shared primitives because the comparison assets are outside the export.
static func old_meadow_prop(model_name: String) -> ArrayMesh:
	if _old_props.has(model_name):
		return _old_props[model_name]
	var mesh := _load_model("res://build/backup_world/%s.glb" % model_name)
	if mesh == null:
		var pieces: Array[Array] = []
		match model_name:
			"flag_pole":
				pieces = [
					[cylinder(0.49, 0.60, 0.22, 10), &"stone", at(Vector3.UP * 0.11)],
					[cylinder(0.23, 0.29, 0.14, 8), &"stone_dark", at(Vector3.UP * 0.28)],
					[cylinder(0.055, 0.067, 2.44, 7), &"white", at(Vector3.UP * 1.52)],
					[cylinder(0.077, 0.083, 0.12, 7), &"red", at(Vector3.UP * 1.02)],
					[ball(0.18, 6), &"gold", at(Vector3.UP * 2.82)],
				]
			"fence":
				for x: float in [-0.85, 0.0, 0.85]:
					pieces.append([cylinder(0.12, 0.15, 0.88, 4), &"wood", at(Vector3(x, 0.44, 0.0), Vector3.ONE, Vector3(0.0, PI * 0.25, 0.0))])
					pieces.append([cylinder(0.0, 0.12, 0.14, 4), &"wood", at(Vector3(x, 0.95, 0.0), Vector3.ONE, Vector3(0.0, PI * 0.25, 0.0))])
				pieces.append([box(Vector3(1.77, 0.14, 0.12)), &"wood", at(Vector3(0, 0.69, -0.065), Vector3.ONE, Vector3(0, 0, 0.026))])
				pieces.append([box(Vector3(1.72, 0.15, 0.12)), &"wood", at(Vector3(0, 0.38, -0.065), Vector3.ONE, Vector3(0, 0, -0.035))])
			"log":
				var turn := Vector3(0.0, 0.0, PI * 0.5)
				pieces = [
					[cylinder(0.245, 0.266, 1.76, 8), &"wood_dark", at(Vector3.UP * 0.16, Vector3.ONE, turn)],
					[cylinder(0.07, 0.105, 0.34, 5), &"wood_dark", at(Vector3(0.35, 0.50, 0.02), Vector3.ONE, Vector3(-0.16, 0, -0.20))],
					[ball(1.0, 6), &"grass", at(Vector3(-0.33, 0.402, 0.0), Vector3(0.46, 0.081, 0.19))],
				]
				for side: float in [-1.0, 1.0]:
					pieces.append([cylinder(0.206, 0.206, 0.012, 8), &"wood", at(Vector3(side * 0.886, 0.16, 0.0), Vector3.ONE, turn)])
					pieces.append([cylinder(0.087, 0.087, 0.008, 6), &"wood_dark", at(Vector3(side * 0.896, 0.145, 0.014), Vector3.ONE, turn)])
			"rock_a", "rock_b":
				var wide := Vector3(0.98, 0.72, 0.90) if model_name == "rock_a" else Vector3(0.94, 0.75, 0.91)
				pieces = [[ball(1.0, 8), &"stone", at(Vector3(0, 0.34, 0), wide)], [
					ball(1.0, 6), &"stone_dark", at(Vector3(-0.54, 0.22, 0.16), Vector3(0.44, 0.32, 0.49)),
				]]
		mesh = smooth(merge(pieces))
	_old_props[model_name] = mesh
	return mesh


# --- Shapes -------------------------------------------------------------------------------------

## Outline of one lobe on the ground plane (x, z): an oval with uneven corners, always convex.
static func lobe(data: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in LOBE_SIDES:
		var angle := TAU * i / LOBE_SIDES
		var bump := 1.02 + 0.05 * sin(i * 2.4 + data[0] * 1.7 + data[1])
		points.append(Vector2(data[0] + sin(angle) * data[2] * bump, data[1] + cos(angle) * data[3] * bump))
	var hull := Geometry2D.convex_hull(points)
	hull.remove_at(hull.size() - 1)
	return hull


## Outline of all lobes together.
static func outline(lobes: Array) -> PackedVector2Array:
	var key := hash(lobes)
	if _outlines.has(key):
		return _outlines[key]
	var whole := lobe(lobes[0])
	for i in range(1, lobes.size()):
		var best := whole
		var size := 0.0
		for shape in Geometry2D.merge_polygons(whole, lobe(lobes[i])):
			var bounds := _bounds(shape)
			if bounds.get_area() > size:
				size = bounds.get_area()
				best = shape
		whole = best
	_outlines[key] = whole
	return whole


static func _bounds(shape: PackedVector2Array) -> Rect2:
	var bounds := Rect2(shape[0], Vector2.ZERO)
	for point in shape:
		bounds = bounds.expand(point)
	return bounds


## How far a place is inside the outline; negative outside.
static func inside(shape: PackedVector2Array, spot: Vector2) -> float:
	var near := INF
	for i in shape.size():
		near = minf(near, spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, shape[i], shape[(i + 1) % shape.size()])))
	return near if Geometry2D.is_point_in_polygon(spot, shape) else -near


## The same outline with corners about `step` apart.
static func _even(shape: PackedVector2Array, step: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		var count := maxi(roundi(a.distance_to(b) / step), 1)
		for k in count:
			points.append(a.lerp(b, k / float(count)))
	return points


## Collects flat-shaded triangles that face the wanted way.
class Facets:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	func tri(a: Vector3, b: Vector3, c: Vector3, facing: Vector3, ca: Color, cb: Color, cc: Color, fixed := Vector3.ZERO) -> void:
		var normal := (c - a).cross(b - a)
		if normal.length_squared() < 0.000001:
			return
		var flip := normal.dot(facing) < 0.0
		normal = fixed if fixed != Vector3.ZERO else (-normal if flip else normal).normalized()
		verts.append_array(PackedVector3Array([a, c, b] if flip else [a, b, c]))
		colors.append_array(PackedColorArray([ca, cc, cb] if flip else [ca, cb, cc]))
		normals.append_array(PackedVector3Array([normal, normal, normal]))

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3, color: Color) -> void:
		tri(a, b, c, facing, color, color, color)
		tri(a, c, d, facing, color, color, color)


func _add_facets(facets: Facets) -> void:
	var order := PackedInt32Array(range(facets.verts.size()))
	_look(_colored_mesh(facets.verts, facets.normals, facets.colors, order), &"", Transform3D.IDENTITY)


# --- Land ---------------------------------------------------------------------------------------

func land(data: Array, key := "", openings: Array[PackedVector3Array] = []) -> void:
	var y: float = data[0]
	var lobes: Array = data[1]
	var kind: String = data[2]
	var depth: float = data[3] if data.size() > 3 else THICK
	for one: Array in lobes:
		var hull := PackedVector3Array()
		for point in lobe(one):
			hull.append(Vector3(point.x - one[0], 0, point.y - one[1]))
			hull.append(Vector3(point.x - one[0], -depth, point.y - one[1]))
		var shape := ConvexPolygonShape3D.new()
		shape.points = hull
		_add_shape(shape, Vector3(one[0], y, one[1]))
		_cast(cylinder(0.96, 0.92, depth - 0.2, 12), at(Vector3(one[0], y - 0.1 - depth * 0.5, one[1]), Vector3(one[2], 1, one[3])))
	var rim := outline(lobes)
	if KIT_LAND and not key.is_empty():
		_stream_section = true
		_kit_land(rim, y, key, lobes, depth, openings)
		return
	if kind != "base":
		_look(_top(rim, y), &"", Transform3D.IDENTITY)
		_skirt(rim, y)
	_cliff(rim, y, lobes, kind, depth)


func _kit_land(rim: PackedVector2Array, y: float, key: String, lobes: Array, depth: float, openings: Array[PackedVector3Array]) -> void:
	var style := PALETTE.duplicate()
	var limit := 8.2
	style.path_lift = 0.018
	# The loft rests on the mill. The high meadow sits on the massif beside the cave.
	# Short landings and the crown keep their exposed edge at the original step height.
	match key:
		"terrace", "loft", "high", "shelf_a", "crown":
			limit = depth
			style.cliff_overhang = 0.0
			style.lip_width = 0.0
			style.lip_tongues = Vector2(0.15, minf(0.5, depth * 0.33))
		"massif":
			limit = depth
			style.cliff_overhang = 0.0
		"mill":
			limit = 4.1
		"thorn", "tree":
			limit = 5.2
		"pillar_a", "pillar_b", "shelf_b", "shelf_c", "stone":
			limit = depth
			style.cliff_overhang = 0.0
			style.lip_width = 0.0
	var cliff := _chalk_banks(rim, y, limit, style)
	var top := _top(rim, y, true, key == "massif")
	_look(top, &"", Transform3D.IDENTITY)
	if cliff.get_surface_count() == 0:
		# Keep the face visible if a tight intersection defeats loft triangulation.
		_cliff(rim, y, lobes, "slab", limit, true)
	else:
		_look(cliff, &"", Transform3D.IDENTITY)
	if key != "massif":
		var border := _even(rim, 1.5)
		_look(Kit.lip(border, y, style), &"", Transform3D.IDENTITY)
	if key == "gate":
		style.kerb_group_spacing = 50.0
		style.inset_kerbs = true
		_look(Kit.kerbs(rim, y, style, openings), &"", Transform3D.IDENTITY)
	if MEADOW_NEW["stones"] and key != "massif":
		for leg in route:
			if absf(leg[0].y - y) < 0.05 and absf(leg[1].y - y) < 0.05:
				_edge_stones(rim, leg)


# Broad chalk courses in three warm tones, each ending in a narrow grassy ledge.
func _chalk_banks(rim: PackedVector2Array, y: float, depth: float, style: Dictionary) -> ArrayMesh:
	var edge := _even(rim, 1.5)
	var center := _bounds(rim).get_center()
	if Geometry2D.is_polygon_clockwise(edge):
		edge.reverse()
	var faces := Kit.Facets.new()
	var rings: Array[PackedVector3Array] = []
	var taper: float = style.get("cliff_overhang", 1.0)
	var rock_tone: Color = style.rock
	var base_tone: Color = style.rock_base
	# Depth share, how far the ring is drawn in, and the tone of the rock there.
	var courses: Array[Array] = [
		[0.0, 0.0, rock_tone.darkened(0.2)],
		[0.34, 0.03, rock_tone.darkened(0.17)], [0.38, -0.012, rock_tone.darkened(0.09)],
		[0.44, 0.015, rock_tone.lerp(base_tone, 0.45)], [0.64, 0.055, rock_tone.lerp(base_tone, 0.62)],
		[0.69, 0.03, rock_tone.lerp(base_tone, 0.3)], [0.76, 0.1, base_tone],
		[1.0, 0.34, base_tone.darkened(0.14)]]
	var tall := depth > 2.0
	for course in courses:
		var ring := PackedVector3Array()
		var fraction: float = course[0]
		var inset: float = course[1]
		for point in edge:
			var wave := 0.5 + 0.5 * sin(point.x * 0.45 + point.y * 0.32)
			var p := point.lerp(center, inset * taper * (0.7 + 0.3 * wave))
			var dip := 0.0
			if fraction > 0.0 and fraction < 1.0:
				dip = 0.09 * depth * sin(point.x * 0.27 - point.y * 0.36)
			ring.append(Vector3(p.x, y - clampf(depth * fraction + dip, 0.0, depth), p.y))
		rings.append(ring)
	for row in range(1, rings.size()):
		for i in edge.size():
			var j := (i + 1) % edge.size()
			var a := rings[row - 1][i]
			var b := rings[row - 1][j]
			var c := rings[row][j]
			var d := rings[row][i]
			var mottle_a := 1.0 + 0.05 * sin(i * 1.3 + row * 0.7)
			var mottle_b := 1.0 + 0.05 * sin((i + 1) * 1.3 + row * 0.7)
			var upper: Color = courses[row - 1][2]
			var lower: Color = courses[row][2]
			var ua := Color(upper * mottle_a, MODEL_ALPHA)
			var ub := Color(upper * mottle_b, MODEL_ALPHA)
			var la := Color(lower * mottle_a, MODEL_ALPHA)
			var lb := Color(lower * mottle_b, MODEL_ALPHA)
			faces.triangle(a, c, b, ua, lb, ub)
			faces.triangle(a, d, c, ua, la, lb)
	var low := Color(base_tone.darkened(0.14), MODEL_ALPHA)
	var floor_ring: PackedVector3Array = rings[rings.size() - 1]
	var floor_points := PackedVector2Array()
	for point in floor_ring:
		floor_points.append(Vector2(point.x, point.z))
	var triangles := Geometry2D.triangulate_polygon(floor_points)
	for i in range(0, triangles.size(), 3):
		var a := floor_ring[triangles[i]]
		var b := floor_ring[triangles[i + 1]]
		var c := floor_ring[triangles[i + 2]]
		faces.triangle(a, c, b, low, low, low)
	if tall and not faces.points.is_empty():
		# A few bunches of grass that hang over the upper ledge: blades from a narrow root, so that
		# they do not read as green patches on the wall.
		for i in edge.size():
			if posmod(i * 7 + int(y * 3.0), 11) != 0:
				continue
			var ledge: PackedVector3Array = rings[2]
			var spot := ledge[i].lerp(ledge[(i + 1) % edge.size()], 0.5)
			var along := (ledge[(i + 1) % edge.size()] - ledge[i]).normalized()
			var out := Vector3(spot.x - center.x, 0, spot.z - center.y)
			out = (out - along * out.dot(along)).normalized()
			var leaf: Color = style.ground if i % 3 != 0 else style.ground_shade
			var root := spot + Vector3.UP * 0.1 + out * 0.06
			for blade in 4:
				var side := (blade - 1.5) * 0.2
				var long := 0.42 + 0.16 * sin(i * 2.1 + blade * 2.4)
				var tip := root + along * side * 1.7 + out * 0.2 + Vector3.DOWN * long
				var a := root + along * (side - 0.15)
				var b := root + along * (side + 0.15)
				if (tip - a).cross(b - a).dot(out) < 0.0:
					var swap := a
					a = b
					b = swap
				faces.triangle(a, b, tip, Color(leaf, MODEL_ALPHA), Color(leaf, MODEL_ALPHA), Color(leaf.darkened(0.1), MODEL_ALPHA))
	return faces.mesh()


## Grass: a loose net of triangles, finer along the drawn path so its edge stays soft.
func _top(rim: PackedVector2Array, y: float, meadow := false, bare := false) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.16
	var points := _even(rim, 1.5)
	var border := points.size()
	var legs: Array[PackedVector2Array] = []
	for leg in route:
		if absf(leg[0].y - y) < 0.1 or absf(leg[1].y - y) < 0.1:
			legs.append(PackedVector2Array([Vector2(leg[0].x, leg[0].z), Vector2(leg[1].x, leg[1].z)]))
	for leg in legs:
		var along := leg[1] - leg[0]
		var side := along.normalized().orthogonal()
		for i in int(along.length() / 1.15):
			for offset: float in ([-1.6, -1.3, -0.98, 0.98, 1.3, 1.6] if meadow else [-1.55, -0.65, 0.65, 1.55]):
				var spot := leg[0] + along.normalized() * (i + 0.5) * 1.15 + side * offset
				if meadow:
					spot += side * signf(offset) * _path_wave(spot)
				if inside(rim, spot) > 0.5:
					points.append(spot)
	var bounds := _bounds(rim)
	var size := 1.9
	for i in int(bounds.size.x / size) + 1:
		for j in int(bounds.size.y / size) + 1:
			var spot := bounds.position + Vector2(i + 0.5 * (j % 2) + 0.2 * sin(i * 3.1 + j * 1.7), j + 0.2 * sin(i * 1.3 + j * 4.1)) * size
			var free := inside(rim, spot) > 0.9
			for leg in legs:
				free = free and spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, leg[0], leg[1])) > 2.3
			if free:
				points.append(spot)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var top := Vector3(bounds.get_center().x, y, bounds.get_center().y)
	for i in points.size():
		var place := Vector3(points[i].x, y, points[i].y)
		var reach := 1.0 if i < border else lerpf(1.0, 0.6, clampf(inside(rim, points[i]) / 2.6, 0.0, 1.0))
		verts.append(place)
		normals.append(Vector3.UP)
		if meadow:
			var patch := smoothstep(-0.45, 0.46, noise.get_noise_2d(place.x * 0.45, place.z * 0.45))
			var tint: Color = PALETTE.ground_shade.lerp(PALETTE.ground, patch * (1.0 - reach * 0.38))
			var nearest := INF
			for leg in legs:
				var near := Geometry2D.get_closest_point_to_segment(points[i], leg[0], leg[1])
				nearest = minf(nearest, near.distance_to(points[i]))
			var wear := _path_wave(points[i])
			var sand := 1.0 - smoothstep(1.02, 1.28, nearest - wear)
			var edge := smoothstep(0.0, 1.9, inside(rim, points[i]))
			tint = PALETTE.ground_shade.lerp(tint, edge)
			# A darker rim of trodden grass outlines the path.
			tint = tint.darkened(0.14 * (1.0 - smoothstep(1.3, 1.75, nearest - wear)))
			var trodden: Color = PALETTE.path.lerp(Color("d2b07c"), 0.35)
			tint = tint.lerp(trodden.darkened(0.05 * (1.0 - patch)), sand)
			# Alpha 1: the grass takes a little of the painted ground detail; bare rock none.
			colors.append(Color(PALETTE.rock, MODEL_ALPHA) if bare else Color(tint, 1.0))
		else:
			colors.append(_grass_color(noise, place, top, reach))
	var indices := PackedInt32Array()
	var net := Geometry2D.triangulate_delaunay(points)
	for i in range(0, net.size(), 3):
		var a := points[net[i]]
		var b := points[net[i + 1]]
		var c := points[net[i + 2]]
		var turn := (b - a).cross(c - a)
		if absf(turn) < 0.01 or not Geometry2D.is_point_in_polygon((a + b + c) / 3.0, rim):
			continue
		# Seen from above, front faces run clockwise; z points down on that map.
		indices.append_array(PackedInt32Array([net[i], net[i + 1], net[i + 2]] if turn > 0.0 else [net[i], net[i + 2], net[i + 1]]))
	return _colored_mesh(verts, normals, colors, indices)


## A low ball of one plain colour: pebbles and tufts.
func _blob(tone: Color, pose: Transform3D, segments := 5) -> void:
	var arrays := merge([[ball(1.0, segments), &"white", Transform3D.IDENTITY]]).surface_get_arrays(0)
	var tones: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	tones.fill(Color(tone, MODEL_ALPHA))
	_look(_colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], tones, arrays[Mesh.ARRAY_INDEX]), &"", pose)


## The slow wave of both path edges.
static func _path_wave(spot: Vector2) -> float:
	return 0.11 * sin(spot.x * 0.83 + spot.y * 0.61) + 0.05 * sin(spot.y * 1.9 - spot.x * 0.4)


## A few low stones beside the path.
func _edge_stones(rim: PackedVector2Array, leg: PackedVector3Array) -> void:
	var span := leg[0].distance_to(leg[1])
	if span < 4.0 or absf(leg[0].y - leg[1].y) > 0.05:
		return
	var side := (leg[1] - leg[0]).normalized().cross(Vector3.UP)
	var count := floori(span / 2.3)
	for i in count:
		var flip := -1.0 if i % 2 == 0 else 1.0
		var spot := leg[0].lerp(leg[1], (i + 0.6) / count)
		spot += side * flip * (1.28 + _path_wave(Vector2(spot.x, spot.z)))
		if inside(rim, Vector2(spot.x, spot.z)) < 0.8:
			continue
		var size := 0.2 + 0.06 * sin(i * 3.7 + spot.z)
		_blob((PALETTE.rock as Color).darkened(0.17), at(spot, Vector3(size * 1.35, size * 0.45, size), Vector3(0, i * 1.7, 0)))


## Tongues of grass that hang over the edge.
func _skirt(rim: PackedVector2Array, y: float) -> void:
	var facets := Facets.new()
	var points := _even(rim, 1.3)
	var light := skirt_light
	var dark := skirt_dark
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var out2 := (b - a).orthogonal().normalized()
		if Geometry2D.is_point_in_polygon((a + b) * 0.5 + out2 * 0.05, rim):
			out2 = -out2
		var out := Vector3(out2.x, 0.25, out2.y).normalized()
		var push := Vector3(out2.x, 0, out2.y) * 0.07
		var top_a := Vector3(a.x, y, a.y)
		var top_b := Vector3(b.x, y, b.y)
		var low_a := top_a + push + Vector3.DOWN * 0.3
		var low_b := top_b + push + Vector3.DOWN * 0.3
		var tip := (top_a + top_b) * 0.5 + push + Vector3.DOWN * (0.72 + 0.28 * sin(i * 2.7))
		facets.tri(top_a, top_b, low_b, out, light, light, dark, out)
		facets.tri(top_a, low_b, low_a, out, light, dark, dark, out)
		facets.tri(low_a, low_b, tip, out, dark, dark, dark, out)
	_add_facets(facets)


## Faceted earth and rock under the grass.
func _cliff(rim: PackedVector2Array, y: float, lobes: Array, kind: String, depth: float, plain := false) -> void:
	var points := _even(rim, 2.1)
	var count := points.size()
	var downs: Array[float] = [0.1, 1.1, 2.2, 3.7, 7.0]
	var pulls: Array[float] = [0.985, 0.985, 0.93, 0.66, 0.1]
	match kind:
		"wall":
			downs = [0.1, depth * 0.5, depth + 0.25]
			pulls = [0.98, 1.0, 1.01]
		"slab":
			downs = [0.1, depth * 0.5, depth]
			pulls = [0.985, 0.99, 0.95]
		"base":
			downs = [-0.1, depth * 0.35, depth * 0.75, depth + 1.8, depth + 7.0]
			pulls = [1.0, 1.0, 0.98, 0.72, 0.12]
	var rings: Array[PackedVector3Array] = []
	for k in downs.size():
		var ring := PackedVector3Array()
		for i in count:
			var center := Vector2.ZERO
			var width := 1.0
			var best := INF
			for one: Array in lobes:
				var away := Vector2((points[i].x - one[0]) / one[2], (points[i].y - one[1]) / one[3]).length()
				if away < best:
					best = away
					center = Vector2(one[0], one[1])
					width = minf(one[2], one[3])
			var mix := sin(i * 5.3 + k * 2.9 + y)
			var spot := center + (points[i] - center) * pulls[k]
			if k > 0:
				spot += (points[i] - center).normalized() * mix * (0.12 if kind in ["wall", "slab", "base"] and k < 3 else 0.35)
			var down := downs[k]
			# Small islands do not hang as deep as large ones.
			if kind == "root" and k >= 3:
				down = THICK + (down - THICK) * clampf(width / 7.0, 0.35, 1.5)
			ring.append(Vector3(spot.x, y - down - (0.25 * sin(i * 3.7 + k) if k > 0 and k < downs.size() - 1 else 0.0), spot.y))
		rings.append(ring)
	var facets := Facets.new()
	for k in range(1, rings.size()):
		for i in count:
			var next := (i + 1) % count
			var mid := (points[i] + points[next]) * 0.5
			var out2 := (points[next] - points[i]).orthogonal().normalized()
			if Geometry2D.is_point_in_polygon(mid + out2 * 0.05, rim):
				out2 = -out2
			var color := rock if k % 2 == 1 else rock_dark
			if kind == "root" or kind == "slab":
				color = [earth, earth_dark, rock, rock_dark][k - 1]
			color = color * (0.94 + 0.09 * sin(i * 4.1 + k * 2.2))
			color.a = MODEL_ALPHA if plain else 1.0
			var out := Vector3(out2.x, -0.35 if k > 2 else 0.0, out2.y)
			facets.quad(rings[k - 1][i], rings[k - 1][next], rings[k][next], rings[k][i], out, color)
	if kind == "slab":
		var under := rings[rings.size() - 1]
		var flat := PackedVector2Array()
		for point in under:
			flat.append(Vector2(point.x, point.z))
		var net := Geometry2D.triangulate_polygon(flat)
		for i in range(0, net.size(), 3):
			facets.tri(under[net[i]], under[net[i + 1]], under[net[i + 2]], Vector3.DOWN, rock_dark, rock_dark, rock_dark)
	_add_facets(facets)


# --- Bridges ------------------------------------------------------------------------------------

static func _curve(a: Vector3, b: Vector3, rise: float, t: float) -> Vector3:
	return a.lerp(b, t) + Vector3.UP * rise * 4.0 * t * (1.0 - t)


func _solid_way(a: Vector3, b: Vector3, width: float, rise: float) -> void:
	var side := (b - a).slide(Vector3.UP).normalized().cross(Vector3.UP) * width * 0.5
	var count := maxi(ceili(a.distance_to(b) / 1.6), 2)
	for i in count:
		var from := _curve(a, b, rise, i / float(count))
		var to := _curve(a, b, rise, (i + 1) / float(count))
		var hull := PackedVector3Array()
		for corner: Vector3 in [from - side, from + side, to - side, to + side]:
			hull.append(corner - from)
			hull.append(corner - from + Vector3.DOWN * 0.45)
		var shape := ConvexPolygonShape3D.new()
		shape.points = hull
		_add_shape(shape, from)


## Wooden bridge with posts and ropes. `broken` leaves the last planks crooked.
func bridge(a: Vector3, b: Vector3, width: float, rise: float) -> void:
	_solid_way(a, b, width, rise)
	_cast(box(Vector3(width, 0.15, a.distance_to(b))), Transform3D(Basis.looking_at(b - a), (a + b) * 0.5 + Vector3.DOWN * 0.2))
	if MEADOW_NEW["bridges"]:
		var support := PackedVector3Array()
		var segments := maxi(ceili(a.distance_to(b) / 1.6), 2)
		for i in segments + 1:
			support.append(_curve(a, b, rise, i / float(segments)))
		var style := PALETTE.duplicate()
		style.deck_support = support
		style.deck_post = model("bridge_post")
		style.deck_post_inset = 0.95
		_look(Kit.deck(a, b, width, rise, style), &"", Transform3D.IDENTITY)
		return
	var ahead := (b - a).slide(Vector3.UP).normalized()
	var side := ahead.cross(Vector3.UP)
	var count := roundi(a.distance_to(b) / 0.62)
	for i in count:
		var from := _curve(a, b, rise, i / float(count))
		var to := _curve(a, b, rise, (i + 1) / float(count))
		var along := (to - from).normalized()
		var turn := Basis(side, side.cross(along).normalized(), -along)
		var extra := 0.12 * sin(i * 2.6)
		_look(box(Vector3(width + 0.2 + extra, 0.14, 0.5)), &"wood" if i % 3 != 1 else &"wood_dark", Transform3D(turn, (from + to) * 0.5 + Vector3.DOWN * 0.07))
	var posts := maxi(roundi(a.distance_to(b) / 2.6), 1)
	for edge: float in [-1.0, 1.0]:
		for i in posts + 1:
			var foot := _curve(a, b, rise, i / float(posts)) + side * edge * (width * 0.5 + 0.05)
			_look(cylinder(0.09, 0.11, 1.15, 5), &"wood_dark", at(foot + Vector3.UP * 0.4))
			_look(ball(0.13, 5), &"wood", at(foot + Vector3.UP * 1.0))
			if i > 0:
				var last := _curve(a, b, rise, (i - 1) / float(posts)) + side * edge * (width * 0.5 + 0.05)
				var middle := (last + foot) * 0.5 + Vector3.UP * 0.62
				for half: Array in [[last + Vector3.UP * 0.85, middle], [middle, foot + Vector3.UP * 0.85]]:
					var rope: Vector3 = half[1] - half[0]
					_look(box(Vector3(0.06, 0.06, rope.length())), &"wood", Transform3D(Basis.looking_at(rope), (half[0] + half[1]) * 0.5))


## Bridge of living rock: thick at the ends, thin in the middle, grass on top.
func rock_arch(a: Vector3, b: Vector3, width: float, rise: float, thick := 3.0) -> void:
	var side := (b - a).slide(Vector3.UP).normalized().cross(Vector3.UP) * width * 0.5
	var facets := Facets.new()
	const PARTS := 9
	var grass := Color(0.41, 0.66, 0.29)
	for i in PARTS:
		var t0 := i / float(PARTS)
		var t1 := (i + 1) / float(PARTS)
		var p0 := _curve(a, b, rise, t0)
		var p1 := _curve(a, b, rise, t1)
		var low0 := p0 + Vector3.DOWN * lerpf(0.7, thick, pow(absf(t0 * 2.0 - 1.0), 2.0))
		var low1 := p1 + Vector3.DOWN * lerpf(0.7, thick, pow(absf(t1 * 2.0 - 1.0), 2.0))
		# As thick as it is drawn, so nobody walks into its ends from the land below.
		_hull(PackedVector3Array([p0 - side, p0 + side, p1 - side, p1 + side,
			low0 - side * 0.8, low0 + side * 0.8, low1 - side * 0.8, low1 + side * 0.8]))
		# One even tone on the meadow: alternating shades read as a chequered path.
		var shade := 1.0 if _stream_section else 0.95 + 0.07 * sin(i * 2.7)
		var border := 0.45 + 0.12 * sin(i * 1.7) if _stream_section else 0.45
		var soil: Color = PALETTE.path if _stream_section else Color(0.74, 0.58, 0.38)
		var next_border := 0.45 + 0.12 * sin((i + 1) * 1.7) if _stream_section else 0.45
		var left: Array[float] = [-1.0, -border, border, 1.0]
		var right: Array[float] = [-1.0, -next_border, next_border, 1.0]
		var turf: Color = (PALETTE.ground_shade as Color).lerp(PALETTE.ground, 0.4) if _stream_section else grass
		var colors: Array[Color] = [turf, soil, turf]
		for j in 3:
			facets.quad(p0 + side * left[j], p0 + side * left[j + 1], p1 + side * right[j + 1], p1 + side * right[j], Vector3.UP, colors[j] * shade)
		for s: float in [-1.0, 1.0]:
			var out := side * s
			var lip := out * 1.05 + Vector3.DOWN * (0.32 + 0.14 * sin(i * 3.0 + s))
			facets.quad(p0 + out, p1 + out, p1 + lip, p0 + lip, out + Vector3.UP * 0.1, Color(0.30, 0.54, 0.25))
			facets.quad(p0 + out * 0.97, p1 + out * 0.97, low1 + out * 0.8, low0 + out * 0.8, out, (PALETTE.rock if _stream_section else ROCK) * shade)
		facets.quad(low0 - side * 0.8, low0 + side * 0.8, low1 + side * 0.8, low1 - side * 0.8, Vector3.DOWN, (PALETTE.rock_base if _stream_section else ROCK_DARK) * shade)
	for i in facets.colors.size():
		facets.colors[i].a = MODEL_ALPHA if KIT_LAND else 1.0
	_add_facets(facets)
	_cast(box(Vector3(width * 0.9, 0.4, a.distance_to(b))), Transform3D(Basis.looking_at(b - a), (a + b) * 0.5 + Vector3.UP * rise * 0.4 + Vector3.DOWN * 0.4))


# --- Buildings ----------------------------------------------------------------------------------

func solid_turned(center: Vector3, size: Vector3, yaw: float) -> void:
	solid_box(center, size)
	(_body.get_child(_body.get_child_count() - 1) as Node3D).rotation.y = yaw


func cottage(foot: Vector3, yaw: float) -> void:
	solid_turned(foot + Vector3.UP * 1.35, Vector3(4.2, 2.7, 3.7), yaw)
	var roof := ConvexPolygonShape3D.new()
	roof.points = PackedVector3Array([Vector3(-2.4, 2.4, 2.2), Vector3(2.4, 2.4, 2.2), Vector3(0, 4.45, 2.2), Vector3(-2.4, 2.4, -2.2), Vector3(2.4, 2.4, -2.2), Vector3(0, 4.45, -2.2)])
	_add_shape(roof, foot)
	(_body.get_child(_body.get_child_count() - 1) as Node3D).rotation.y = yaw
	if _stream_section and stream_prop("cottage_a", at(foot, Vector3(0.93, 0.89, 1.02), Vector3(0, yaw, 0)), foot.y):
		return
	if not MEADOW_NEW["cottage"] or not prop("meadow_cottage", at(foot, Vector3(0.91, 1.0, 0.91), Vector3(0, yaw, 0))):
		_look(box(Vector3(4.2, 2.7, 3.7)), &"white", at(foot + Vector3.UP * 1.35, Vector3.ONE, Vector3(0, yaw, 0)))
		_look(cylinder(0.1, 3.2, 1.8, 4), &"red", at(foot + Vector3.UP * 3.5, Vector3.ONE, Vector3(0, yaw + PI / 4, 0)))


func windmill(foot: Vector3, yaw: float, size: float) -> void:
	var pose := at(foot, Vector3(0.83, 1.05, 0.94), Vector3(0, PI, 0))
	if _stream_section and stream_prop("mill", pose, foot.y):
		# The plinth, the tower and the cap, each as drawn; the beams and frames lie on them.
		for part: PackedVector3Array in mesh_parts(model("stream_mill")):
			if _extent(part).size.x >= 3.0:
				_hull(pose * part)
		return
	solid_prism(foot + Vector3.UP * 6.5 * size, 1.75 * size, 1.75 * size, 6.5 * size)
	if not prop("hub_mill", at(foot, Vector3.ONE * size, Vector3(0, yaw, 0))):
		_look(cylinder(1.2 * size, 1.8 * size, 6.5 * size, 10), &"white", at(foot + Vector3.UP * 3.25 * size))


func well(foot: Vector3, yaw: float) -> void:
	solid_prism(foot + Vector3.UP * 0.9, 1.0, 1.0, 0.9)
	if not MEADOW_NEW["well"] or not prop("meadow_well", at(foot, Vector3(0.89, 1.0, 0.95), Vector3(0, yaw, 0))):
		_look(cylinder(0.95, 1.0, 0.9, 10), &"stone", at(foot + Vector3.UP * 0.45))


func pillar(foot: Vector3, size: float) -> void:
	solid_prism(foot + Vector3.UP * 2.3 * size, 0.5 * size, 0.5 * size, 2.3 * size)
	if not MEADOW_NEW["pillars"] or not prop("meadow_pillar", at(foot, Vector3(0.76, 0.958, 0.76) * size, Vector3(0, foot.x * 2.1, 0))):
		_look(cylinder(0.45 * size, 0.55 * size, 2.3 * size, 8), &"stone", at(foot + Vector3.UP * 1.15 * size))


static func _extent(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box


func _hull(points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	_add_shape(shape, Vector3.ZERO)


## Ruined gateway to walk through, 4 m wide inside.
func gateway(foot: Vector3, yaw: float) -> void:
	for s: float in [-1.0, 1.0]:
		solid_turned(foot + Basis(Vector3.UP, yaw) * Vector3(2.75 * s, 1.3, 0), Vector3(1.2, 2.6, 1.3), yaw)
	var place := at(foot, Vector3(1.0, 1.0, 0.91), Vector3(0, yaw, 0))
	if MEADOW_NEW["gate"] and prop("meadow_arch", place):
		# The stones over the two piers are solid to who stands on a pier. The span overhead has no
		# collision for the player, only the camera has to stay out.
		for part: PackedVector3Array in mesh_parts(model("meadow_arch")):
			var box := _extent(part)
			if absf(box.get_center().x) > 1.9 and box.size.y >= 1.1 and box.position.y > 2.0 and box.position.y < 4.2:
				# Never further over the way through than the pier itself, so a jump is not caught.
				var side := signf(box.get_center().x)
				var inner := PackedVector3Array()
				for point in part:
					inner.append(place * Vector3(side * maxf(point.x * side, 2.15), point.y, point.z))
				_hull(inner)
		camera_mesh(_root, model("meadow_arch"), place, foot.y + 2.6)
	else:
		for s: float in [-1.0, 1.0]:
			_look(box(Vector3(1.2, 2.6, 1.3)), &"stone", at(foot + Basis(Vector3.UP, yaw) * Vector3(2.75 * s, 1.3, 0), Vector3.ONE, Vector3(0, yaw, 0)))


## Wall of the old tower: large stones in rows, battlements on top.
func old_wall(base: Vector3, size: Vector3, teeth := true) -> void:
	solid_box(base + Vector3.UP * size.y * 0.5, size)
	var middle := base + Vector3.UP * size.y * 0.5
	_look(box(size - Vector3(0.02, 0, 0.02)), &"stone_dark", at(middle))
	_cast(box(size - Vector3.ONE * 0.06), at(middle))
	for face in 4:
		var turn := Basis(Vector3.UP, face * PI / 2)
		var wide := size.x if face % 2 == 0 else size.z
		var out := (size.z if face % 2 == 0 else size.x) * 0.5
		var rows := int(size.y / 0.95)
		for row in rows:
			var stones := maxi(roundi(wide / 1.5), 1)
			for k in stones:
				# A stone is missing here and there.
				if (row * 5 + k * 3 + face) % 7 == 0:
					continue
				var x := -wide * 0.5 + (k + 0.5) * wide / stones
				_look(_front_box(Vector3(wide / stones - 0.12, size.y / rows - 0.12, 0.06)), &"stone", Transform3D(turn, base + turn * Vector3(x, (row + 0.5) * size.y / rows, out + 0.01)))
	_look(box(Vector3(size.x + 0.04, 0.12, size.z + 0.04)), &"grass", at(base + Vector3.UP * (size.y - 0.055)))
	if teeth:
		for x: float in [-1.0, 1.0]:
			_look(box(Vector3(0.6, 0.55, 0.6)), &"stone", at(base + Vector3(x * (size.x * 0.5 - 0.3), size.y + 0.27, -size.z * 0.5 + 0.3)))


## A plate of which only the front and the edges are built.
static func _front_box(size: Vector3) -> ArrayMesh:
	var h := size * 0.5
	var facets := Facets.new()
	var c := Color.WHITE
	var i := Vector3(0.05, 0.05, 0)
	var f: Array[Vector3] = [Vector3(-h.x, -h.y, h.z) + i, Vector3(h.x - i.x, -h.y + i.y, h.z), Vector3(h.x, h.y, h.z) - i, Vector3(-h.x + i.x, h.y - i.y, h.z)]
	var b: Array[Vector3] = [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]
	facets.quad(f[0], f[1], f[2], f[3], Vector3.BACK, c)
	for k in 4:
		var n := (k + 1) % 4
		facets.quad(f[k], f[n], b[n], b[k], (f[k] + f[n]) * 0.5 * Vector3(1, 1, 0), c)
	return _colored_mesh(facets.verts, facets.normals, facets.colors, PackedInt32Array(range(facets.verts.size())))


# --- The great tree -----------------------------------------------------------------------------

## `open_from`..`open_to` (degrees): the side where the crown leaves room for the last steps.
func landmark_tree(base: Vector3, radius: float, height: float, open_from: float, open_to: float) -> void:
	solid_prism(base + Vector3.UP * height, radius, radius, height)
	var trunk := _warm_trunk() if _stream_section else null
	if trunk != null:
		var trunk_pose := at(base, Vector3(1, height / 13.6, 1))
		_look(trunk, &"", trunk_pose)
		camera_mesh(_root, model("stream_trunk"), trunk_pose, base.y + 1.0)
		# The roots that stand out round the foot; the trunk itself has its prism.
		solid_hulls(trunk, trunk_pose, 0.6, 2.5)
		_cast(cylinder(radius * 0.72, radius * 0.72, height, 10), at(base + Vector3.UP * height * 0.5))
		# The outer lobes sit below the final eastern steps. The inner leaves
		# cover the branch stubs and end below the walkable crown.
		var offsets: Array[Vector3] = [
			Vector3(-2.5, -1.1, 0), Vector3(2.3, -1.1, 0.6),
			Vector3(0, -1.0, -2.8), Vector3(0, -1.4, 3.1),
			Vector3(-4.4, -0.8, 2.5), Vector3(3.6, -0.9, -2.8),
			Vector3(5.6, -5.0, 2.7), Vector3(0.4, -3.1, 5.7),
			Vector3(-5.6, -2.9, -1.4)]
		for i in offsets.size():
			var lobe_center := base + Vector3.UP * height + offsets[i]
			var kind := "leaf_a" if i < 2 or i >= 6 else "leaf_b"
			var lobe_scale := Vector3(0.96, 0.87, 0.96) if i >= 6 else Vector3(0.84, 0.68, 0.84)
			var yaw := 0.0 if i >= 6 else i * 1.8
			if stream_prop(kind, at(lobe_center, lobe_scale, Vector3(0, yaw, 0)), base.y):
				_cast(ball(1.65, 6), at(lobe_center))
		return
	var downs: Array[float] = [-0.1, 0.9, 2.6, height * 0.5, height - 2.5, height]
	var wide: Array[float] = [1.0, 0.98, 0.96, 0.97, 0.98, 1.0]
	var facets := Facets.new()
	for k in range(1, downs.size()):
		for i in SIDES:
			var corners: Array[Vector3] = []
			for step: Array in [[k - 1, i], [k - 1, i + 1], [k, i + 1], [k, i]]:
				var turn: float = TAU * step[1] / SIDES
				var flare := 0.055 * (1.0 + sin(float(step[1]) * TAU * 5.0 / SIDES)) * (1.0 - clampf(float(step[0]) / 2.0, 0.0, 1.0))
				corners.append(base + Vector3(sin(turn), 0, cos(turn)) * radius * (wide[step[0]] - flare) + Vector3.UP * downs[step[0]])
			var out := (corners[0] + corners[2]) * 0.5 - base
			var color: Color = COLORS.wood_dark.lerp(COLORS.wood, 0.25 + 0.22 * sin(i * 2.3 + k * 0.6))
			color.a = MODEL_ALPHA  # the world shader draws no stone wall on it
			facets.quad(corners[0], corners[1], corners[2], corners[3], out.slide(Vector3.UP), color)
	_add_facets(facets)
	_cast(cylinder(radius * 0.92, radius * 0.95, height, 10), at(base + Vector3.UP * height * 0.5))
	# The crown: full and wide on the sunny side, tucked in close where the steps pass, so that
	# neither the player nor the camera behind him ends up in the leaves.
	for ring: Array in [[11, 7.4, 2.4, 1.75, 0.0, false], [12, 11.0, 5.2, 1.45, 14.0, false], [11, 4.9, 2.0, 1.1, 0.0, true]]:
		for i: int in ring[0]:
			var degrees: float = 360.0 * i / ring[0] + ring[4]
			var climb := fposmod(degrees - open_from, 360.0) < fposmod(open_to - open_from, 360.0)
			if climb != ring[5]:
				continue
			var angle := deg_to_rad(degrees)
			var spot := base + Vector3(sin(angle) * ring[1], height - ring[2], cos(angle) * ring[1])
			var size: float = ring[3]
			var tree_scale := Vector3.ONE * size
			# The last three steps approach the nest from the east and pass under both rings.
			if degrees >= 46.0 and degrees <= 172.0:
				tree_scale *= Vector3(0.85, 0.58, 0.85)
				spot.y = maxf(spot.y + 1.8, base.y + height + 3.65 + 2.0 * tree_scale.y)
			var pose := at(spot, tree_scale, Vector3(0, angle * 2.0, 0))
			var leaves := _soft_puff()
			if leaves != null:
				_look(leaves, &"", pose)
				_cast(ball(1.3, 8), pose)
			else:
				_look(ball(2.0, 8), &"leaf", pose)


## The trunk model with rounded shading and a lighter, warmer bark: it stands in the crown's shade
## for most of the climb and read as black.
static func _warm_trunk() -> ArrayMesh:
	if _bark == null:
		var source := model("stream_trunk")
		if source == null:
			return null
		var arrays := source.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			var lifted := colors[i].lerp(Color(0.66, 0.42, 0.24), 0.36)
			lifted.a = colors[i].a
			colors[i] = lifted
		var normals := soft_normals(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 75.0)
		_bark = _colored_mesh(arrays[Mesh.ARRAY_VERTEX], normals, colors, arrays[Mesh.ARRAY_INDEX])
	return _bark


## The crown of the great tree: the light leaf model with rounded shading and a deeper green,
## as smooth as the old one at a fifth of its triangles.
static func _soft_puff() -> ArrayMesh:
	if _puff == null:
		var source := model("meadow_puff")
		if source == null:
			return null
		var arrays := source.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			colors[i] = Color(colors[i].r * 0.72, colors[i].g * 0.88, colors[i].b * 1.05, colors[i].a)
		var normals := soft_normals(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 75.0)
		_puff = _colored_mesh(arrays[Mesh.ARRAY_VERTEX], normals, colors, arrays[Mesh.ARRAY_INDEX])
	return _puff


func meadow_plant(kind: String, pose: Transform3D, yellow := false) -> void:
	if kind != "flower":
		var mesh := model(kind)
		if mesh != null:
			_look(mesh, &"", pose)
		return
	if _meadow_flowers.is_empty():
		var flower := model("flower")
		if flower == null:
			return
		var arrays := flower.surface_get_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for tone: Color in [Color("fff6de"), Color("ffe16c")]:
			var tinted := colors.duplicate()
			for i in tinted.size():
				if minf(tinted[i].r, tinted[i].b) > 0.9:
					tinted[i] = Color(tone, MODEL_ALPHA)
			_meadow_flowers.append(_colored_mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], tinted, arrays[Mesh.ARRAY_INDEX]))
	_look(_meadow_flowers[int(yellow)], &"", pose)


## Step of the climb: a wooden disc on a branch that grows out of the trunk.
func branch_step(top: Vector3, radius: float, trunk: Vector3, trunk_radius: float) -> void:
	solid_prism(top, radius, radius, 0.5)
	disc_visual(top, radius, 0.5)
	var flat := Vector3(trunk.x - top.x, 0, trunk.z - top.z)
	var from := top + Vector3.DOWN * 0.45
	var to := top + flat.normalized() * (flat.length() - trunk_radius + 0.3) + Vector3.DOWN * 1.7
	var up := (from - to).normalized()
	var x := up.cross(Vector3.UP).normalized()
	_look(cylinder(0.28, 0.5, from.distance_to(to), 6), &"wood_dark", Transform3D(Basis(x, up, x.cross(up)), (from + to) * 0.5))


# --- Water --------------------------------------------------------------------------------------

## Pieces for one water mesh: flat ponds with a pale edge. Add with water_mesh().
static func pond(center: Vector3, rx: float, rz: float) -> ArrayMesh:
	var facets := Facets.new()
	const CORNERS := 16
	for i in CORNERS:
		var a := TAU * i / CORNERS
		var b := TAU * (i + 1) / CORNERS
		var pa := Vector3(sin(a) * rx, 0, cos(a) * rz) * (1.0 + 0.06 * sin(i * 2.6))
		var pb := Vector3(sin(b) * rx, 0, cos(b) * rz) * (1.0 + 0.06 * sin(((i + 1) % CORNERS) * 2.6))
		var deep := Color(0, 0, 0)
		var edge := Color(1, 0, 0)
		facets.tri(center, center + pa * 0.8, center + pb * 0.8, Vector3.UP, Color(0, 1, 0), deep, deep)
		facets.tri(center + pa * 0.8, center + pa, center + pb, Vector3.UP, deep, edge, edge)
		facets.tri(center + pa * 0.8, center + pb, center + pb * 0.8, Vector3.UP, deep, edge, deep)
	return _colored_mesh(facets.verts, facets.normals, facets.colors, PackedInt32Array(range(facets.verts.size())))


static func water_material() -> ShaderMaterial:
	if _water == null:
		var shader := Shader.new()
		shader.code = WATER_SHADER
		_water = ShaderMaterial.new()
		_water.shader = shader
	return _water


static func fall_material() -> ShaderMaterial:
	if _fall == null:
		var shader := Shader.new()
		shader.code = FALL_SHADER
		_fall = ShaderMaterial.new()
		_fall.shader = shader
	return _fall


const WATER_SHADER := "
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
varying vec3 place;
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// red: 1 at the bank. Slow bent waves, a shallow greener rim and a thin broken line of foam.
	vec2 bent = place.xz + 0.45 * sin(place.zx * 1.9 + vec2(TIME * 0.7, -TIME * 0.6));
	float net = 1.0 - abs(sin(bent.x * 1.5 + bent.y * 0.7 + TIME * 0.35) + sin(bent.y * 1.7 - bent.x * 0.6 - TIME * 0.3)) * 0.5;
	vec3 color = mix(vec3(0.17, 0.52, 0.70), vec3(0.30, 0.65, 0.74), smoothstep(0.15, 0.75, COLOR.r));
	color = mix(color, vec3(0.55, 0.82, 0.88), smoothstep(0.84, 1.0, net) * 0.45 * (1.0 - COLOR.r));
	color = mix(color, vec3(0.25, 0.45, 0.42), smoothstep(0.82, 1.0, COLOR.r));
	float wobble = 0.05 * sin(place.x * 2.6 + TIME * 1.1) * sin(place.z * 2.3 - TIME * 0.8);
	float line = 1.0 - smoothstep(0.02, 0.09, abs(COLOR.r + wobble - 0.76));
	float broken = smoothstep(0.15, 0.55, sin(place.x * 2.9 + place.z * 1.3 - TIME * 0.9) * sin(place.z * 2.2 - place.x * 0.8 + TIME * 0.5));
	color = mix(color, vec3(0.84, 0.94, 0.94), line * broken * 0.85);
	if (!OUTPUT_IS_SRGB) {
		color = pow(color, vec3(2.2));
	}
	ALBEDO = color;
}"

const FALL_SHADER := "
shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
uniform float cover = 0.93;
void fragment() {
	float across = UV.x * 7.0 + 0.12 * sin(UV.y * 5.0 + TIME);
	float lane = floor(across);
	float speed = 0.75 + 0.3 * fract(sin(lane * 12.9) * 43.7);
	float run = fract(UV.y * 1.2 - TIME * speed + fract(sin(lane * 78.2) * 91.3));
	float streak = smoothstep(0.1, 0.7, run) * (1.0 - smoothstep(0.7, 1.0, run)) * pow(abs(sin(fract(across) * 3.1416)), 2.0);
	vec3 color = mix(vec3(0.34, 0.68, 0.84), vec3(0.82, 0.93, 0.95), streak * 0.75);
	float side = min(UV.x, 1.0 - UV.x) + 0.025 * sin(UV.y * 19.0 - TIME * 5.0 + step(0.5, UV.x) * 2.0);
	// A little foam where the water breaks over the lip, and where it lands in a pool.
	float foam = 1.0 - smoothstep(0.05, 0.13, UV.y + 0.025 * sin(UV.x * 31.0 + TIME * 3.0));
	foam = max(foam, smoothstep(0.35, 0.9, COLOR.g + 0.12 * sin(UV.x * 23.0 + TIME * 5.0) * COLOR.g));
	color = mix(color, vec3(0.90, 0.96, 0.96), foam * 0.9);
	if (!OUTPUT_IS_SRGB) {
		color = pow(color, vec3(2.2));
	}
	ALBEDO = color;
	ALPHA = cover * COLOR.a * smoothstep(0.0, 0.18, side);
}"


# --- Far away -----------------------------------------------------------------------------------

## One distant island with a few trees; about 90 triangles, no light needed.
static func far_island(hazy: Color) -> ArrayMesh:
	var pieces: Array[Array] = [
		[cylinder(1.0, 0.94, 0.16, 9), &"grass", at(Vector3.ZERO)],
		[cylinder(0.92, 0.12, 0.95, 7), &"stone", at(Vector3(0, -0.55, 0))],
		[cylinder(0.45, 0.5, 0.22, 7), &"grass_dark", at(Vector3(0.3, 0.18, 0.2))],
	]
	for spot: Vector3 in [Vector3(-0.45, 0.3, 0.1), Vector3(-0.2, 0.34, -0.45), Vector3(0.35, 0.5, 0.2)]:
		pieces.append([cylinder(0.0, 0.17, 0.5, 5), &"leaf", at(spot)])
	var mesh := merge(pieces)
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in colors.size():
		colors[i] = (colors[i] * (0.85 + 0.2 * normals[i].y)).lerp(hazy, 0.62)
		colors[i].a = 1.0
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	out.surface_set_material(0, mat)
	return out
